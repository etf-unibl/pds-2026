-----------------------------------------------------------------------------
--
-- unit name:      dual_edge_detector_top
--
-- description:
--
--   Top-level entitet za verifikaciju kola dual_edge_detector na DE1-SoC.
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

--! @file dual_edge_detector_top.vhd
--! @brief Top-level entitet za testiranje kola dual_edge_detector na DE1-SoC

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Top-level entitet za plocu DE1-SoC
--! @details Povezuje detektor obje ivice sa tasterima KEY[1..0], prekidacem
--! SW[0], LED diodama LEDR[9..0] i sedmosegmentnim displejom HEX0 na ploci.

entity dual_edge_detector_top is
  port (
    key_i  : in    std_logic_vector(1 downto 0);  --! KEY[0] takt, KEY[1] reset
    sw_i   : in    std_logic_vector(0 downto 0);  --! SW[0]: ulaz strobe_i
    ledr_o : out   std_logic_vector(9 downto 0);  --! LEDR[0] p_o, LEDR[9] takt
    hex0_o : out   std_logic_vector(6 downto 0)); --! HEX0: brojac taktova
end entity dual_edge_detector_top;

--! @brief Arhitektura top-level entiteta za plocu DE1-SoC
--! @details Povezuje instancu kola `dual_edge_detector` sa periferijama ploce
--! DE1-SoC i implementira 4-bitni brojac taktova sa sedmosegmentnim dekoderom.
--!
--! ### Mapiranje periferija
--! - `KEY[0]` (`key_i(0)`): rucni takt (`clk_i = not key_i(0)`), svaki pritisak
--!   daje jednu rastucu ivicu takta;
--! - `KEY[1]` (`key_i(1)`): asinhroni reset (`rst_i = not key_i(1)`), aktivan
--!   dok je taster pritisnut, resetuje i detektor i brojac taktova;
--! - `SW[0]` (`sw_i(0)`): ulazni signal `strobe_i`;
--! - `LEDR[0]` (`ledr_o(0)`): izlaz `p_o` detektora ivica;
--! - `LEDR[9]` (`ledr_o(9)`): indikator takta (svijetli dok je `KEY[0]` pritisnut);
--! - `LEDR[8..1]` (`ledr_o(8 downto 1)`): nekoristene diode, postavljene na `'0'`;
--! - `HEX0` (`hex0_o`): broj taktova od reseta po modulu 16 (`0`-`F`),
--!   sa segmentima aktivnim na `'0'`.
--!
--! ### Scenario demonstracije na ploci
--! Nakon reseta tasterom `KEY[1]`, `HEX0` pokazuje `0`, a `LEDR[0]` je `0`.
--! Tabela prati glavnu sekvencu iz *testbench*-a (`01110010110`):
--!
--! | HEX0 (poslije pritiska) | SW[0] (prije pritiska) | Ocekivano LEDR[0]   |
--! | :---------------------: | :--------------------: | :-----------------: |
--! | 1                       | 0                      | 0 (nema ivice)      |
--! | 2                       | 1                      | 1 (rastuca ivica)   |
--! | 3                       | 1                      | 0 (stabilna '1')    |
--! | 4                       | 1                      | 0 (stabilna '1')    |
--! | 5                       | 0                      | 1 (opadajuca ivica) |
--! | 6                       | 0                      | 0 (stabilna '0')    |
--! | 7                       | 1                      | 1 (rastuca ivica)   |
--! | 8                       | 0                      | 1 (opadajuca ivica) |
--! | 9                       | 1                      | 1 (rastuca ivica)   |
--! | A                       | 1                      | 0 (stabilna '1')    |
--! | B                       | 0                      | 1 (opadajuca ivica) |
--!
--! @image html 51_board_1.png "Rastuca ivica: HEX0=2, SW[0]=1, LEDR[0]=1" width=600
--! @image html 51_board_2.png "Opadajuca ivica: HEX0=5, SW[0]=0, LEDR[0]=1" width=600

architecture arch of dual_edge_detector_top is

  --! Deklaracija komponente detektora obje ivice
  component dual_edge_detector is
    port (
      clk_i    : in    std_logic;
      rst_i    : in    std_logic;
      strobe_i : in    std_logic;
      p_o      : out   std_logic);
  end component dual_edge_detector;

  --! Interni signal takta (aktivan na rastucu ivicu)
  signal clk_s : std_logic;
  --! Interni signal asinhronog reseta (aktivan na '1')
  signal rst_s : std_logic;
  --! Izlazni impuls iz detektora ivica
  signal p_s : std_logic;
  --! Cetvorobitni brojac taktova po modulu 16
  signal cnt_reg : unsigned(3 downto 0);

begin

  -- Tasteri su aktivni na '0', pa se invertuju za interni takt i reset
  clk_s <= not key_i(0);
  rst_s <= not key_i(1);

  --! Instanca detektora obje ivice
  dut : component dual_edge_detector
    port map (
      clk_i    => clk_s,
      rst_i    => rst_s,
      strobe_i => sw_i(0),
      p_o      => p_s);

  --! @brief Cetvorobitni brojac taktova po modulu 16 sa asinhronim resetom
  cnt_proc : process(clk_s, rst_s) is
  begin

    if rst_s = '1' then
      cnt_reg <= (others => '0');
    elsif rising_edge(clk_s) then
      cnt_reg <= cnt_reg + 1;
    end if;

  end process cnt_proc;

  -- Dekoder za sedmosegmentni displej HEX0 (aktivna nula, g f e d c b a)
  with cnt_reg select hex0_o <=
    "1000000" when x"0", -- 0
    "1111001" when x"1", -- 1
    "0100100" when x"2", -- 2
    "0110000" when x"3", -- 3
    "0011001" when x"4", -- 4
    "0010010" when x"5", -- 5
    "0000010" when x"6", -- 6
    "1111000" when x"7", -- 7
    "0000000" when x"8", -- 8
    "0010000" when x"9", -- 9
    "0001000" when x"A", -- A
    "0000011" when x"B", -- b
    "1000110" when x"C", -- C
    "0100001" when x"D", -- d
    "0000110" when x"E", -- E
    "0001110" when x"F", -- F
    "1111111" when others;

  -- Povezivanje LED dioda
  ledr_o(0)          <= p_s;
  ledr_o(8 downto 1) <= (others => '0');
  ledr_o(9)          <= clk_s;

end architecture arch;
