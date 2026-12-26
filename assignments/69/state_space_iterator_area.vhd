-----------------------------------------------------------------------------
--
-- unit name:      state_space_iterator_area
--
-- description:
--
--   Realizacija iteratora sistema drugog reda u prostoru stanja
--   optimizovana po zauzecu resursa (dijeljenje jednog mnozaca i sabiraca).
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

--! @file state_space_iterator_area.vhd
--! @brief Realizacija iteratora u prostoru stanja optimizovana po povrsini

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Entitet realizacije iteratora u prostoru stanja optimizovane po povrsini
--! @details Izvrsava 8 iteracija sistema x(k+1) = A * x(k) u formatu Q1.15
--! dijeljenjem jednog mnozaca i jednog sabiraca kroz cetiri radna stanja.

entity state_space_iterator_area is
  port (
    clk_i   : in    std_logic;                     --! Takt (50 MHz)
    rst_i   : in    std_logic;                     --! Sinhroni reset ('1')
    start_i : in    std_logic;                     --! Zahtjev za pocetak
    a_i     : in    std_logic_vector(63 downto 0); --! Matrica A (Q1.15)
    x_i     : in    std_logic_vector(31 downto 0); --! Pocetni vektor x
    ready_o : out   std_logic;                     --! Spreman za prihvat
    y_o     : out   std_logic_vector(31 downto 0); --! Izlazni rezultat
    valid_o : out   std_logic);                    --! Oznaka novog rezultata
end entity state_space_iterator_area;

--! @brief Arhitektura realizacije optimizovane po zauzecu resursa
--! @details Koristi pet stanja (idle, op1 do op4), 1 dijeljeni mnozac
--! 16x16 bita, 1 dijeljeni sabirac od 33 bita, 33-bitni akumulator acc_reg
--! i pomocni 16-bitni registar x1_new_reg za ocuvanje stare vrijednosti x1
--! tokom racunanja s2. Latencija je 32 takta (8 * 4), od prihvatne ivice
--! do ivice nakon koje je valid_o = '1'.
--! @par
--! Vremenska ogranicenja zadata su u state_space_iterator_area.sdc za takt
--! od 50 MHz (period 20 ns), uz virtuelni takt clk_virt, nesigurnost takta
--! (derive_clock_uncertainty) i ulazna/izlazna kasnjenja (-max 0.550 ns,
--! -min 0.400 ns za ulaze, 0.350 ns za izlaze) za sve portove ukljucujuci
--! sinhroni reset rst_i. Virtuelni takt ima kasnjenje izvora 3.500 ns
--! (set_clock_latency -source), jer su spoljni registri u istom FPGA-u.
--! @par
--! Na slici ispod prikazan je ASMD dijagram realizacije optimizovane po
--! povrsini sa rasporedom operacija po stanjima op1 do op4.
--! @image html 69_asmd_area.png "ASMD dijagram realizacije optimizovane po povrsini" width=600
--! @par
--! Kriticna putanja (11.886 ns, Fmax = 82.02 MHz) pocinje na registru stanja
--! state_reg.op3 (one-hot kodiranje automata), prolazi kroz ulazne selektore
--! operanda (Selector11 i Selector5, oko 2.7 ns sa trasom), dijeljeni mnozac
--! u DSP bloku (Mult0~mac, oko 1.5 ns trase i 3.2 ns logike) i 33-bitni
--! sabirac realizovan u ALM logici kao carry chain (Add0~70 do Add0~25, oko
--! 2.8 ns sa trasom), a zavrsava na ulazu registra x2_reg[6] u jezgru cipa
--! (FF_X40_Y6_N41), nakon jos oko 1.7 ns trase i ulazne logike registra.
--! Za razliku od osnovne realizacije, gdje se i sabiranje
--! izvodi unutar DSP bloka a izlazni registar je u I/O celiji, ovdje se
--! sabirac nalazi u ALM-ovima, dok upravljacki signali i selektori ispred
--! mnozaca dodaju oko 2.7 ns kasnjenja prije racunanja. Putanja bi se skratila
--! ubacivanjem registra izmedju izlaznih multipleksera operanada i ulaza
--! mnozaca (uz preklapanje izbora sljedecih operanada sa tekucim
--! mnozenjem), cime bi svaka iteracija trajala 1 takt duze (5 umjesto 4
--! takta), pa bi se ukupna latencija za svih 8 iteracija povecala za 8
--! taktova, sa 32 na 40 taktova.
--! @image html 69_crit_area.png "Kriticna putanja (_area)" width=600
--! @see state_space_iterator_basic Tabela poredjenja resursa i vremenskih
--! parametara sve tri realizacije nalazi se u osnovnoj realizaciji.

architecture arch of state_space_iterator_area is

  --! Stanja upravljacke masine

  type t_state is (idle, op1, op2, op3, op4);

  signal state_reg  : t_state; --! Trenutno stanje masine
  signal state_next : t_state; --! Sljedece stanje masine

  signal a11_reg  : signed(15 downto 0); --! Registar koeficijenta a11
  signal a12_reg  : signed(15 downto 0); --! Registar koeficijenta a12
  signal a21_reg  : signed(15 downto 0); --! Registar koeficijenta a21
  signal a22_reg  : signed(15 downto 0); --! Registar koeficijenta a22
  signal a11_next : signed(15 downto 0); --! Naredna vrijednost a11
  signal a12_next : signed(15 downto 0); --! Naredna vrijednost a12
  signal a21_next : signed(15 downto 0); --! Naredna vrijednost a21
  signal a22_next : signed(15 downto 0); --! Naredna vrijednost a22

  signal x1_reg      : signed(15 downto 0); --! Registar komponente x1
  signal x2_reg      : signed(15 downto 0); --! Registar komponente x2
  signal x1_next     : signed(15 downto 0); --! Naredna vrijednost x1
  signal x2_next     : signed(15 downto 0); --! Naredna vrijednost x2
  signal x1_new_reg  : signed(15 downto 0); --! Privremeni registar novog x1
  signal x1_new_next : signed(15 downto 0); --! Naredni privremeni x1

  signal acc_reg  : signed(32 downto 0); --! Akumulator medjuzbira (33 bita)
  signal acc_next : signed(32 downto 0); --! Naredna vrijednost akumulatora

  signal n_reg  : unsigned(3 downto 0); --! Brojac preostalih iteracija
  signal n_next : unsigned(3 downto 0); --! Naredna vrijednost brojaca

  signal y_reg      : std_logic_vector(31 downto 0); --! Izlazni rezultat
  signal y_next     : std_logic_vector(31 downto 0); --! Naredni rezultat
  signal valid_reg  : std_logic;                     --! Izlazna validnost
  signal valid_next : std_logic;                     --! Naredna validnost

  signal mul_a_s   : signed(15 downto 0);  --! Prvi ulaz dijeljenog mnozaca
  signal mul_b_s   : signed(15 downto 0);  --! Drugi ulaz dijeljenog mnozaca
  signal prod_s    : signed(31 downto 0);  --! Izlaz mnozaca (32 bita)
  signal sum_s     : signed(32 downto 0);  --! Izlaz sabiraca (33 bita)
  signal sub_out_s : unsigned(3 downto 0); --! Izlaz dekrementora (n_reg - 1)

  signal count_0_s : std_logic; --! Statusni signal kraja petlje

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
          state_next <= op1;
        end if;

      when op1 =>

        state_next <= op2;

      when op2 =>

        state_next <= op3;

      when op3 =>

        state_next <= op4;

      when op4 =>

        if count_0_s = '1' then
          state_next <= idle;
        else
          state_next <= op1;
        end if;

    end case;

  end process next_state_proc;

  -- Murov izlaz spremnosti
  ready_o <= '1' when state_reg = idle else
             '0';

  --! @brief Registri podataka i izlazni registri (n_reg, y_reg i valid_reg)
  --! @details Registri a, x, x1_new i acc se ne resetuju jer se prepisuju
  --! pri prihvatu start_i ili u stanju op1, dok se n_reg, y_reg i valid_reg
  --! resetuju da izlaz poslije reseta bude definisan, a poredjenje u
  --! count_0_s bez metavrijednosti.
  dp_reg_proc : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      a11_reg    <= a11_next;
      a12_reg    <= a12_next;
      a21_reg    <= a21_next;
      a22_reg    <= a22_next;
      x1_reg     <= x1_next;
      x2_reg     <= x2_next;
      x1_new_reg <= x1_new_next;
      acc_reg    <= acc_next;
      n_reg      <= n_next;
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

  --! @brief Multiplekseri na ulazima dijeljenog mnozaca prema stanju
  alu_mux_proc : process(state_reg, a11_reg, a12_reg, a21_reg, a22_reg,
                         x1_reg, x2_reg) is
  begin

    case state_reg is

      when op1 =>

        mul_a_s <= a11_reg;
        mul_b_s <= x1_reg;

      when op2 =>

        mul_a_s <= a12_reg;
        mul_b_s <= x2_reg;

      when op3 =>

        mul_a_s <= a21_reg;
        mul_b_s <= x1_reg;

      -- op4 (i idle, gdje je rezultat nebitan)
      when others =>

        mul_a_s <= a22_reg;
        mul_b_s <= x2_reg;

    end case;

  end process alu_mux_proc;

  --! @brief Multiplekseri za izbor narednih vrijednosti registara po stanju
  dp_mux_proc : process(state_reg, start_i, a_i, x_i, a11_reg, a12_reg,
                        a21_reg, a22_reg, x1_reg, x2_reg, x1_new_reg,
                        acc_reg, n_reg, y_reg, prod_s, sum_s,
                        sub_out_s, count_0_s) is
  begin

    a11_next    <= a11_reg;
    a12_next    <= a12_reg;
    a21_next    <= a21_reg;
    a22_next    <= a22_reg;
    x1_next     <= x1_reg;
    x2_next     <= x2_reg;
    x1_new_next <= x1_new_reg;
    acc_next    <= acc_reg;
    n_next      <= n_reg;
    y_next      <= y_reg;
    valid_next  <= '0';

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

      when op1 =>

        acc_next <= resize(prod_s, 33);

      when op2 =>

        x1_new_next <= sum_s(30 downto 15);

      when op3 =>

        acc_next <= resize(prod_s, 33);

      when op4 =>

        x1_next <= x1_new_reg;
        x2_next <= sum_s(30 downto 15);
        n_next  <= sub_out_s;

        if count_0_s = '1' then
          y_next     <= std_logic_vector(x1_new_reg) &
                        std_logic_vector(sum_s(30 downto 15));
          valid_next <= '1';
        end if;

    end case;

  end process dp_mux_proc;

  -- Funkcionalne jedinice (1 mnozac 16x16, 1 sabirac 33 bita i dekrementor)
  prod_s    <= mul_a_s * mul_b_s;
  sum_s     <= acc_reg + resize(prod_s, 33);
  sub_out_s <= n_reg - 1;

  -- Statusni signal zavrsetka brojanja
  count_0_s <= '1' when state_reg = op4 and sub_out_s = 0 else
               '0';

  -- Povezivanje izlaznih portova
  y_o     <= y_reg;
  valid_o <= valid_reg;

end architecture arch;
