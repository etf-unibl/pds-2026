-----------------------------------------------------------------------------
--
-- unit name:      state_space_iterator_basic
--
-- description:
--
--   Osnovna realizacija iteratora sistema drugog reda u prostoru stanja
--   (8 iteracija u formatu Q1.15) sa jednim radnim stanjem ASMD dijagrama.
--
-----------------------------------------------------------------------------
-- The MIT License
-----------------------------------------------------------------------------
-- Copyright (c) 2026 Faculty of Electrical Engineering
--
-- Permission is hereby granted, free of charge, to any person obtaining a
-- copy of this software and associated documentation files (the "Software"),
-- to deal in the Software without restriction, including without limitation
-- the rights to use, copy, modify, merge, publish, distribute, sublicense,
-- and/or sell copies of the Software, and to permit persons to whom
-- the Software is furnished to do so, subject to the following conditions:
--
-- The above copyright notice and this permission notice shall be included in
-- all copies or substantial portions of the Software.
--
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
-- IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
-- FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL
-- THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
-- LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE,
-- ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR
-- OTHER DEALINGS IN THE SOFTWARE
-----------------------------------------------------------------------------

--! @file state_space_iterator_basic.vhd
--! @brief Osnovna realizacija iteratora u prostoru stanja (Q1.15, 8 koraka)

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Entitet osnovne realizacije iteratora u prostoru stanja
--! @details Izvrsava 8 iteracija sistema x(k+1) = A * x(k) u formatu Q1.15
--! sa 33-bitnim medjuzbirovima i standardnim ready/valid rukovanjem.

entity state_space_iterator_basic is
  port (
    clk_i   : in    std_logic;                     --! Takt (50 MHz)
    rst_i   : in    std_logic;                     --! Sinhroni reset ('1')
    start_i : in    std_logic;                     --! Zahtjev za pocetak
    a_i     : in    std_logic_vector(63 downto 0); --! Matrica A (Q1.15)
    x_i     : in    std_logic_vector(31 downto 0); --! Pocetni vektor x
    ready_o : out   std_logic;                     --! Spreman za prihvat
    y_o     : out   std_logic_vector(31 downto 0); --! Rezultat nakon 8 koraka
    valid_o : out   std_logic);                    --! Oznaka novog rezultata
end entity state_space_iterator_basic;

--! @brief Arhitektura osnovne realizacije (RT opis sa vise segmenata)
--! @details Koristi dva stanja (idle i op), 4 mnozaca 16x16 bita,
--! 2 sabiraca od 33 bita i 4-bitni brojac iteracija. Operandi se uzorkuju
--! pri prelazu iz idle u op, a svih 8 koraka izvrsava se u stanju op
--! (latencija 8 taktova od prihvatne ivice do ivice nakon koje je
--! valid_o = '1').
--! @par
--! Vremenska ogranicenja zadata su u state_space_iterator_basic.sdc za takt
--! od 50 MHz (period 20 ns). Virtuelni takt clk_virt iste periode sluzi kao
--! referenca za spoljne registre, dok derive_clock_uncertainty racuna
--! nesigurnost takta (jitter). Svi ulazi i izlazi ograniceni su sa
--! set_input_delay i set_output_delay (-max 0.550 ns za setup, -min 0.400 ns
--! za ulaze, 0.350 ns za izlaze) da ne ostanu neogranicene putanje. Sinhroni
--! reset rst_i aktivan je na ivici takta, pa nije asinhrona putanja i ne
--! stavlja se u set_false_path, vec dobija ulazno kasnjenje kao ostali
--! sinhroni ulazi.
--! Virtuelni takt ima kasnjenje izvora 3.500 ns (set_clock_latency -source),
--! jer su spoljni registri pretpostavljeni kao susjedi u istom FPGA-u.
--! @par
--! Na slici ispod prikazan je ASMD dijagram osnovne realizacije sa stanjima
--! idle i op, uslovnim upisom operanada i rezultata te kontrolom petlje.
--! @image html 69_asmd_basic.png "ASMD dijagram osnovne realizacije" width=600
--! @par
--! Kriticna putanja (8.779 ns, Fmax = 118.76 MHz) pocinje na izlazu registra
--! operanda (x2_reg[11]), prolazi kroz DSP blok koji u rezimu
--! mnozenje-sabiranje (Add0~8) izvodi i mnozenje i sabiranje, i zavrsava u
--! registru y_reg[30] koji Quartus smjesta u I/O celiju. Glavni uzrok duzine
--! putanje nije logika (DSP blok trosi oko 3.0 ns), vec trasiranje signala:
--! oko 1.5 ns od registra do DSP bloka i oko 3.7 ns od DSP bloka do I/O
--! registra. Putanja bi se skratila smjestanjem y_reg u jezgro (ALM registar)
--! umjesto u I/O celiju (pri cemu veza do pina postaje zasebna putanja
--! registar - izlaz koja se ocjenjuje prema clk_virt) ili dodavanjem jos
--! jednog izlaznog registra u jezgru, sto povecava latenciju za jedan takt
--! (sa 8 na 9 taktova).
--! @image html 69_crit_basic.png "Kriticna putanja (_basic)" width=600
--! @par
--! Poredjenje zauzeca resursa i vremenskih parametara sve tri realizacije
--! na FPGA cipu Cyclone V (5CSEMA5F31C6): Fmax i najduza putanja su iz
--! modela Slow 1100mV 85C, dok su najgori setup i hold slack minimum po
--! svim radnim modelima (setup je najgori u modelu Slow 85C, hold u
--! modelu Fast 0C; registri su ukupan broj iz Fitter Summary):
--! <table>
--! <tr>
--!   <th>Parametar</th>
--!   <th><code>_basic</code></th>
--!   <th><code>_area</code></th>
--!   <th><code>_speed</code></th>
--! </tr>
--! <tr>
--!   <td>Default (ALM / registri / DSP)</td>
--!   <td>29 / 76 / 2</td>
--!   <td>84 / 191 / 1</td>
--!   <td>113 / 482 / 16</td>
--! </tr>
--! <tr>
--!   <td>DSP Block Balancing = Logic Elements (ALM / registri / DSP)</td>
--!   <td>536 / 157 / 0</td>
--!   <td>236 / 203 / 0</td>
--!   <td>4144 / 1008 / 0</td>
--! </tr>
--! <tr>
--!   <td>Fmax (Slow 85C)</td>
--!   <td>118.76 MHz</td>
--!   <td>82.02 MHz</td>
--!   <td>103.66 MHz</td>
--! </tr>
--! <tr>
--!   <td>Najduza putanja</td>
--!   <td>8.779 ns</td>
--!   <td>11.886 ns</td>
--!   <td>9.733 ns</td>
--! </tr>
--! <tr>
--!   <td>Najgori setup slack</td>
--!   <td>9.315 ns</td>
--!   <td>7.808 ns</td>
--!   <td>8.956 ns</td>
--! </tr>
--! <tr>
--!   <td>Najgori hold slack</td>
--!   <td>0.168 ns</td>
--!   <td>0.132 ns</td>
--!   <td>0.106 ns</td>
--! </tr>
--! <tr>
--!   <td>Latencija</td>
--!   <td>8 taktova</td>
--!   <td>32 takta</td>
--!   <td>8 taktova</td>
--! </tr>
--! <tr>
--!   <td>Propusnost</td>
--!   <td>1 na 9 taktova</td>
--!   <td>1 na 33 takta</td>
--!   <td>1 po taktu</td>
--! </tr>
--! <tr>
--!   <td>Fitter podesavanja</td>
--!   <td>default</td>
--!   <td>default</td>
--!   <td>default</td>
--! </tr>
--! </table>

architecture arch of state_space_iterator_basic is

  --! Stanja upravljacke masine

  type t_state is (idle, op);

  -- Trenutno i sljedece stanje masine
  signal state_reg  : t_state; --! Trenutno stanje masine
  signal state_next : t_state; --! Sljedece stanje masine

  -- Registri koeficijenata matrice A (Q1.15)
  signal a11_reg  : signed(15 downto 0); --! Registar koeficijenta a11
  signal a12_reg  : signed(15 downto 0); --! Registar koeficijenta a12
  signal a21_reg  : signed(15 downto 0); --! Registar koeficijenta a21
  signal a22_reg  : signed(15 downto 0); --! Registar koeficijenta a22
  signal a11_next : signed(15 downto 0); --! Naredna vrijednost a11
  signal a12_next : signed(15 downto 0); --! Naredna vrijednost a12
  signal a21_next : signed(15 downto 0); --! Naredna vrijednost a21
  signal a22_next : signed(15 downto 0); --! Naredna vrijednost a22

  -- Registri vektora stanja x (Q1.15)
  signal x1_reg  : signed(15 downto 0); --! Registar komponente stanja x1
  signal x2_reg  : signed(15 downto 0); --! Registar komponente stanja x2
  signal x1_next : signed(15 downto 0); --! Naredna vrijednost x1
  signal x2_next : signed(15 downto 0); --! Naredna vrijednost x2

  -- Cetvorobitni brojac preostalih iteracija (8 do 0)
  signal n_reg  : unsigned(3 downto 0); --! Brojac preostalih iteracija
  signal n_next : unsigned(3 downto 0); --! Naredna vrijednost brojaca

  -- Izlazni registri rezultata i signala validnosti
  signal y_reg      : std_logic_vector(31 downto 0); --! Izlazni rezultat
  signal y_next     : std_logic_vector(31 downto 0); --! Naredna vrijednost rezultata
  signal valid_reg  : std_logic;                     --! Izlazna validnost
  signal valid_next : std_logic;                     --! Naredna validnost

  -- Proizvodi (32 bita) i medjuzbirovi (33 bita) funkcionalnih jedinica
  signal p11_s     : signed(31 downto 0);  --! Proizvod a11 * x1 (32 bita)
  signal p12_s     : signed(31 downto 0);  --! Proizvod a12 * x2 (32 bita)
  signal p21_s     : signed(31 downto 0);  --! Proizvod a21 * x1 (32 bita)
  signal p22_s     : signed(31 downto 0);  --! Proizvod a22 * x2 (32 bita)
  signal s1_s      : signed(32 downto 0);  --! Medjuzbir s1 (33 bita)
  signal s2_s      : signed(32 downto 0);  --! Medjuzbir s2 (33 bita)
  signal sub_out_s : unsigned(3 downto 0); --! Izlaz dekrementora (n_reg - 1)

  signal count_0_s : std_logic; --! Statusni signal zavrsetka osme iteracije

begin

  --! @brief Registar stanja sa sinhronim resetom
  state_reg_proc : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        state_reg <= idle;
      else
        state_reg <= state_next;
      end if;
    end if;

  end process state_reg_proc;

  --! @brief Kombinaciona logika prelaza upravljacke masine
  next_state_proc : process(state_reg, start_i, count_0_s) is
  begin

    state_next <= state_reg;

    case state_reg is

      when idle =>

        if start_i = '1' then
          state_next <= op;
        end if;

      when op =>

        if count_0_s = '1' then
          state_next <= idle;
        end if;

    end case;

  end process next_state_proc;

  -- Murov izlaz spremnosti
  ready_o <= '1' when state_reg = idle else
             '0';

  --! @brief Registri podataka i izlazni registri (n_reg, y_reg i valid_reg)
  --! @details Registri a i x se ne resetuju jer se prepisuju pri prihvatu
  --! start_i. Brojac n_reg, y_reg i valid_reg se resetuju da izlaz poslije
  --! reseta bude definisan, a poredjenje u count_0_s bez metavrijednosti.
  dp_reg_proc : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      a11_reg <= a11_next;
      a12_reg <= a12_next;
      a21_reg <= a21_next;
      a22_reg <= a22_next;
      x1_reg  <= x1_next;
      x2_reg  <= x2_next;
      n_reg   <= n_next;
      if rst_i = '1' then
        y_reg     <= (others => '0');
        valid_reg <= '0';
        n_reg     <= (others => '0');
      else
        y_reg     <= y_next;
        valid_reg <= valid_next;
      end if;
    end if;

  end process dp_reg_proc;

  --! @brief Multiplekseri za izbor narednih vrijednosti registara prema stanju
  dp_mux_proc : process(state_reg, start_i, a_i, x_i, a11_reg, a12_reg,
                        a21_reg, a22_reg, x1_reg, x2_reg, n_reg, y_reg,
                        s1_s, s2_s, sub_out_s, count_0_s) is
  begin

    a11_next   <= a11_reg;
    a12_next   <= a12_reg;
    a21_next   <= a21_reg;
    a22_next   <= a22_reg;
    x1_next    <= x1_reg;
    x2_next    <= x2_reg;
    n_next     <= n_reg;
    y_next     <= y_reg;
    valid_next <= '0';

    case state_reg is

      when idle =>

        if start_i = '1' then
          a11_next <= signed(a_i(63 downto 48));
          a12_next <= signed(a_i(47 downto 32));
          a21_next <= signed(a_i(31 downto 16));
          a22_next <= signed(a_i(15 downto 0));
          x1_next  <= signed(x_i(31 downto 16));
          x2_next  <= signed(x_i(15 downto 0));
          n_next   <= to_unsigned(8, 4);
        end if;

      when op =>

        x1_next <= s1_s(30 downto 15);
        x2_next <= s2_s(30 downto 15);
        n_next  <= sub_out_s;

        if count_0_s = '1' then
          y_next     <= std_logic_vector(s1_s(30 downto 15)) &
                        std_logic_vector(s2_s(30 downto 15));
          valid_next <= '1';
        end if;

    end case;

  end process dp_mux_proc;

  -- Funkcionalne jedinice (4 mnozaca 16x16 i 2 sabiraca od 33 bita)
  p11_s     <= a11_reg * x1_reg;
  p12_s     <= a12_reg * x2_reg;
  p21_s     <= a21_reg * x1_reg;
  p22_s     <= a22_reg * x2_reg;
  s1_s      <= resize(p11_s, 33) + resize(p12_s, 33);
  s2_s      <= resize(p21_s, 33) + resize(p22_s, 33);
  sub_out_s <= n_reg - 1;

  -- Statusni signal zavrsetka brojanja
  count_0_s <= '1' when state_reg = op and sub_out_s = 0 else
               '0';

  -- Povezivanje izlaznih portova
  y_o     <= y_reg;
  valid_o <= valid_reg;

end architecture arch;
