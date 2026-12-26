-----------------------------------------------------------------------------
--
-- unit name:      state_space_iterator_speed
--
-- description:
--
--   Realizacija iteratora sistema drugog reda u prostoru stanja
--   optimizovana po brzini (protocna obrada u 8 faza).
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

--! @file state_space_iterator_speed.vhd
--! @brief Realizacija iteratora u prostoru stanja optimizovana po brzini

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Entitet realizacije iteratora optimizovane po brzini
--! @details Izvrsava 8 iteracija sistema x(k+1) = A * x(k) u formatu Q1.15
--! pomocu protocne obrade (pipeline) u 8 faza, prihvatajuci novi zahtjev u
--! svakom taktu.

entity state_space_iterator_speed is
  port (
    clk_i   : in    std_logic;                     --! Takt (50 MHz)
    rst_i   : in    std_logic;                     --! Sinhroni reset ('1')
    start_i : in    std_logic;                     --! Zahtjev za pocetak
    a_i     : in    std_logic_vector(63 downto 0); --! Matrica A (Q1.15)
    x_i     : in    std_logic_vector(31 downto 0); --! Pocetni vektor x
    ready_o : out   std_logic;                     --! Stalno spreman ('1')
    y_o     : out   std_logic_vector(31 downto 0); --! Izlazni rezultat
    valid_o : out   std_logic);                    --! Oznaka novog rezultata
end entity state_space_iterator_speed;

--! @brief Arhitektura realizacije optimizovane po brzini (8-fazni pipeline)
--! @details Svaka od 8 faza izvrsava jednu iteraciju petlje pomocu 4 mnozaca
--! 16x16 bita i 2 sabiraca od 33 bita (ukupno 32 mnozaca i 16 sabiraca).
--! Koeficijenti matrice A i bit validnosti putuju kroz registre zajedno sa
--! vektorom stanja x. Latencija iznosi 8 taktova, a propusnost 1 rezultat/takt.
--! @par
--! Vremenska ogranicenja zadata su u state_space_iterator_speed.sdc za takt
--! od 50 MHz (period 20 ns), uz virtuelni takt clk_virt, nesigurnost takta
--! (derive_clock_uncertainty) i ulazna/izlazna kasnjenja (-max 0.550 ns,
--! -min 0.400 ns za ulaze, 0.350 ns za izlaze) za sve portove ukljucujuci
--! sinhroni reset rst_i. Virtuelni takt ima kasnjenje izvora 3.500 ns
--! (set_clock_latency -source), jer su spoljni registri u istom FPGA-u.
--! @par
--! Na slici ispod prikazan je dijagram faza protocne obrade sa ulaznim i
--! medjufaznim registrima i zadrzavanjem izlaza.
--! @image html 69_stages_speed.png "Dijagram faza protocne obrade" width=600
--! @par
--! Kriticna putanja (9.733 ns, Fmax = 103.66 MHz) pocinje na registru
--! x1_reg[7][6], koji je izlazni registar DSP bloka prethodnog stepena
--! (ugradjen u DSP), ide trasom (oko 1.5 ns) do DSP bloka posljednje (osme)
--! faze (koji unutar sebe izvodi i mnozenje i sabiranje, oko 2.9 ns) i
--! zavrsava u registru y_reg[1] smjestenom u I/O celiji, do kojeg je trasa
--! oko 4.0 ns. Iako su sve faze medjusobno odvojene registrima
--! i nemaju upravljackih multipleksera, ova putanja je najduza u dizajnu
--! zbog kombinacije kasnjenja DSP bloka i dugog trasiranja od posljednjeg
--! DSP bloka do I/O celije. Putanja bi se mogla skratiti razdvajanjem svake
--! iteracije na dvije faze cjevovoda (posebno mnozenje, a posebno sabiranje,
--! sto bi povecalo latenciju sa 8 na 16 taktova) ili dodavanjem registra u
--! jezgru prije I/O celije.
--! @image html 69_crit_speed.png "Kriticna putanja (_speed)" width=600
--! @see state_space_iterator_basic Tabela poredjenja resursa i vremenskih
--! parametara sve tri realizacije nalazi se u osnovnoj realizaciji.

architecture arch of state_space_iterator_speed is

  --! Niz 16-bitnih oznacenih koeficijenata matrice A kroz faze (0 do 7)

  type t_coeff_arr is array (0 to 7) of signed(15 downto 0);

  --! Niz 16-bitnih oznacenih komponenti vektora stanja x kroz faze (0 do 7)

  type t_state_arr is array(0 to 7) of signed(15 downto 0);

  --! Niz 32-bitnih oznacenih proizvoda po fazama (0 do 7)

  type t_prod_arr is array(0 to 7) of signed (31 downto 0);

  --! Niz 33-bitnih oznacenih medjuzbirova po fazama (0 do 7)

  type t_sum_arr is array(0 to 7) of signed(32 downto 0);

  signal a11_reg : t_coeff_arr; --! Registar koeficijenta a11 kroz faze
  signal a12_reg : t_coeff_arr; --! Registar koeficijenta a12 kroz faze
  signal a21_reg : t_coeff_arr; --! Registar koeficijenta a21 kroz faze
  signal a22_reg : t_coeff_arr; --! Registar koeficijenta a22 kroz faze

  signal x1_reg    : t_state_arr; --! Registar komponente x1 kroz faze
  signal x2_reg    : t_state_arr; --! Registar komponente x2 kroz faze
  signal x1_next_s : t_state_arr; --! Kombinacioni izlaz x1 po fazama
  signal x2_next_s : t_state_arr; --! Kombinacioni izlaz x2 po fazama

  signal p11_s : t_prod_arr; --! Proizvodi a11 * x1 po fazama (32 bita)
  signal p12_s : t_prod_arr; --! Proizvodi a12 * x2 po fazama (32 bita)
  signal p21_s : t_prod_arr; --! Proizvodi a21 * x1 po fazama (32 bita)
  signal p22_s : t_prod_arr; --! Proizvodi a22 * x2 po fazama (32 bita)

  signal s1_s : t_sum_arr; --! Medjuzbirovi s1 po fazama (33 bita)
  signal s2_s : t_sum_arr; --! Medjuzbirovi s2 po fazama (33 bita)

  signal v_reg     : std_logic_vector(0 to 7);      --! Registri validnosti faza
  signal y_reg     : std_logic_vector(31 downto 0); --! Izlazni rezultat
  signal valid_reg : std_logic;                     --! Izlazna validnost

begin

  -- Kolo bez zastoja prihvata novi zahtjev u svakom taktu
  ready_o <= '1';

  --! @brief Kombinaciona logika za svih 8 faza protocne obrade

  stage_gen : for idx in 0 to 7 generate
    p11_s(idx)     <= a11_reg(idx) * x1_reg(idx);
    p12_s(idx)     <= a12_reg(idx) * x2_reg(idx);
    p21_s(idx)     <= a21_reg(idx) * x1_reg(idx);
    p22_s(idx)     <= a22_reg(idx) * x2_reg(idx);
    s1_s(idx)      <= resize(p11_s(idx), 33) + resize(p12_s(idx), 33);
    s2_s(idx)      <= resize(p21_s(idx), 33) + resize(p22_s(idx), 33);
    x1_next_s(idx) <= s1_s(idx)(30 downto 15);
    x2_next_s(idx) <= s2_s(idx)(30 downto 15);

  end generate stage_gen;

  --! @brief Ulazni, medjufazni i izlazni registri protocne obrade
  --! @details Registri podataka a_reg i x_reg se ne resetuju jer su maskirani
  --! pomjerackim registrom validnosti v_reg i prepisuju se novim ulazima.
  --! Resetuju se v_reg, y_reg i valid_reg kako bi izlazi poslije reseta
  --! bili definisani, a y_reg zadrzava prethodni rezultat kada v_reg(7) = '0'.
  pipe_reg_proc : process(clk_i) is
  begin

    -- Faza 0 i pomak a/x kroz faze: bez reseta (maskirano sa v_reg)
    if rising_edge(clk_i) then
      a11_reg(0) <= signed(a_i(63 downto 48));
      a12_reg(0) <= signed(a_i(47 downto 32));
      a21_reg(0) <= signed(a_i(31 downto 16));
      a22_reg(0) <= signed(a_i(15 downto 0));
      x1_reg(0)  <= signed(x_i(31 downto 16));
      x2_reg(0)  <= signed(x_i(15 downto 0));

      for idx in 1 to 7 loop

        a11_reg(idx) <= a11_reg(idx - 1);
        a12_reg(idx) <= a12_reg(idx - 1);
        a21_reg(idx) <= a21_reg(idx - 1);
        a22_reg(idx) <= a22_reg(idx - 1);
        x1_reg(idx)  <= x1_next_s(idx - 1);
        x2_reg(idx)  <= x2_next_s(idx - 1);

      end loop;

      if rst_i = '1' then
        v_reg     <= (others => '0');
        y_reg     <= (others => '0');
        valid_reg <= '0';
      else
        v_reg(0) <= start_i;

        for idx in 1 to 7 loop

          v_reg(idx) <= v_reg(idx - 1);

        end loop;

        -- Izlazni registri: azuriranje rezultata samo kada je faza 8 validna

        valid_reg <= v_reg(7);
        if v_reg(7) = '1' then
          y_reg <= std_logic_vector(x1_next_s(7)) &
                   std_logic_vector(x2_next_s(7));
        end if;
      end if;
    end if;

  end process pipe_reg_proc;

  -- Povezivanje izlaznih portova
  y_o     <= y_reg;
  valid_o <= valid_reg;

end architecture arch;
