-----------------------------------------------------------------------------
--
-- unit name:      board_sync
--
-- description:
--
--   Sinhronizacija ulaza sa ploce DE1-SoC: reset sa asinhronim postavljanjem
--   i sinhronim otpustanjem, jednotaktni impulsi tastera i sinhronizovani
--   prekidaci.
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

--! @file board_sync.vhd
--! @brief Modul za sinhronizaciju tastera, prekidaca i reseta na ploci DE1-SoC

--! @section mtbf Metastabilnost (Report Metastability)
--!
--! Izvjestaj je dobijen nad pomocnim dizajnom za plocu DE1-SoC
--! (5CSEMA5F31C6), koji povezuje `board_sync` sa
--! `state_space_iterator_basic`, na taktu od 50 MHz. Asinhroni ulazi (tasteri
--! KEY0 - KEY3 i prekidaci SW9 - SW0) imaju `set_false_path` u `.sdc` fajlu,
--! bez kojeg Quartus ne prepoznaje sinhronizatore.
--! Slika: `images/69_mtbf_report.png` (Slow 1100mV 85C Model).
--!
--! | Parametar                              | Vrijednost   |
--! | -------------------------------------- | ------------ |
--! | MTBF dizajna (najgori i tipicni)       | 1e+09 godina |
--! | Broj pronadjenih lanaca sinhronizatora | 14           |
--! | Najkraci lanac                         | 2 registra   |
--! | Lanci bez izracunatog MTBF-a           | 0            |
--! | Najgore raspolozivo vrijeme smirivanja | 35,092 ns    |
--!
--! Komentar: lanaca je 14 jer se sinhronizuje 3 tastera, 10 prekidaca i reset,
--! a svaki lanac ima po dva registra. MTBF od 1e+09 godina je gornja granica
--! koju Quartus prikazuje, pa je vjerovatnoca kvara zbog metastabilnosti
--! zanemarljiva. Svako povecanje raspolozivog vremena smirivanja za 100 ps
--! povecava najgori MTBF 79,4 puta, pa dvostepeni sinhronizator ima veliku
--! rezervu.

library ieee;
use ieee.std_logic_1164.all;

--! @brief Entitet za sinhronizaciju ulaznih signala sa ploce
--! @details Generise reset sa asinhronim postavljanjem i sinhronim
--! otpustanjem (`rst_o`), jednotaktne impulse pri pritisku tastera (`key_o`)
--! i dvostepeno sinhronizovane vrijednosti prekidaca (`sw_o`).

entity board_sync is
  port (
    clk_i   : in    std_logic;                     --! Takt (50 MHz)
    rst_n_i : in    std_logic;                     --! Taster KEY3 (aktivna '0')
    key_n_i : in    std_logic_vector(2 downto 0);  --! Tasteri KEY2-KEY0 ('0')
    sw_i    : in    std_logic_vector(9 downto 0);  --! Prekidaci SW9-SW0
    rst_o   : out   std_logic;                     --! Sinhronizovani reset ('1')
    key_o   : out   std_logic_vector(2 downto 0);  --! Impulsi tastera (1 takt)
    sw_o    : out   std_logic_vector(9 downto 0)); --! Sinhronizovani prekidaci
end entity board_sync;

--! @brief Arhitektura modula za sinhronizaciju periferija ploce
--! @details Koristi dvostepene sinhronizatore sa dva flip-flopa za sve
--! asinhrone ulaze sa ploce kako bi se sprijecila pojava metastabilnosti,
--! uz dodatni registar za detekciju opadajuce ivice tastera `key_n_i`.

architecture arch of board_sync is

  signal rst_sync1_reg : std_logic; --! Prvi stepen sinhronizatora reseta
  signal rst_sync2_reg : std_logic; --! Drugi stepen sinhronizatora reseta

  signal key_sync1_reg : std_logic_vector(2 downto 0); --! 1. stepen za KEY
  signal key_sync2_reg : std_logic_vector(2 downto 0); --! 2. stepen za KEY
  signal key_prev_reg  : std_logic_vector(2 downto 0); --! Prethodni KEY

  signal sw_sync1_reg : std_logic_vector(9 downto 0); --! 1. stepen za SW
  signal sw_sync2_reg : std_logic_vector(9 downto 0); --! 2. stepen za SW

begin

  --! @brief Sinhronizator reseta (asinhrono postavljanje, sinhrono otpustanje)
  --! @details Aktivna nula na `rst_n_i` asinhrono postavlja oba flip-flopa na
  --! `'1'`, dok se nakon otpustanja tastera `'0'` pomjera kroz dva takta.
  rst_sync_proc : process(clk_i, rst_n_i) is
  begin

    if rst_n_i = '0' then
      rst_sync1_reg <= '1';
      rst_sync2_reg <= '1';
    elsif rising_edge(clk_i) then
      rst_sync1_reg <= '0';
      rst_sync2_reg <= rst_sync1_reg;
    end if;

  end process rst_sync_proc;

  --! @brief Dvostepeni sinhronizator i registar prethodnog stanja tastera
  --! @details Koristi vec sinhronizovani reset (`rst_sync2_reg`) kako bi
  --! otpustanje bilo uskladjeno sa taktom i postavlja registre u neaktivno
  --! stanje `'1'` da se izbjegne lazni impuls nakon izlaska iz reseta.
  key_sync_proc : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_sync2_reg = '1' then
        key_sync1_reg <= (others => '1');
        key_sync2_reg <= (others => '1');
        key_prev_reg  <= (others => '1');
      else
        key_sync1_reg <= key_n_i;
        key_sync2_reg <= key_sync1_reg;
        key_prev_reg  <= key_sync2_reg;
      end if;
    end if;

  end process key_sync_proc;

  --! @brief Dvostepeni sinhronizator polozaja prekidaca SW9-SW0
  --! @details Svaki bit prekidaca prolazi kroz dva kaskadno vezana flip-flopa
  --! sa sinhronim resetom iz `rst_sync2_reg`.
  sw_sync_proc : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_sync2_reg = '1' then
        sw_sync1_reg <= (others => '0');
        sw_sync2_reg <= (others => '0');
      else
        sw_sync1_reg <= sw_i;
        sw_sync2_reg <= sw_sync1_reg;
      end if;
    end if;

  end process sw_sync_proc;

  -- Povezivanje sinhronizovanih izlaza i detekcija opadajuce ivice tastera
  rst_o <= rst_sync2_reg;
  key_o <= key_prev_reg and (not key_sync2_reg);
  sw_o  <= sw_sync2_reg;

end architecture arch;
