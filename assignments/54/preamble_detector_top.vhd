-----------------------------------------------------------------------------
--
-- unit name:     PREAMBLE_DETECTOR_TOP
--
-- description:
--
--   This file implements the top-level entity that connects the preamble
--   detector with the keys, switches, LEDs and the HEX0 display of the
--   DE1-SoC board.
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

--! @file preamble_detector_top.vhd
--! @brief top-level entity for testing the preamble detector on the DE1-SoC board

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief top-level entity for the DE1-SoC board
--! @details Connects the preamble detector with the board peripherals:
--! KEY[0] is a manual clock, KEY[1] is the reset, SW[0] is the serial input,
--! LEDR[0] shows match_o, LEDR[9] shows the clock and HEX0 shows the number
--! of clock edges since reset, modulo 16. Keys and display segments are
--! active low.

entity preamble_detector_top is
  port (
    key_i  : in    std_logic_vector(1 downto 0);  --! KEY[0] clock, KEY[1] reset (active low)
    sw_i   : in    std_logic_vector(0 downto 0);  --! SW[0] serial input data
    ledr_o : out   std_logic_vector(9 downto 0);  --! LEDR[0] match, LEDR[9] clock
    hex0_o : out   std_logic_vector(6 downto 0)); --! HEX0 segments g..a (active low)
end entity preamble_detector_top;

--! @brief Structural architecture with a clock counter and a display decoder
--! @details The clock of the detector is not(key_i(0)), so every press of
--! KEY[0] gives exactly one rising edge (the keys are debounced on the board).
--! This manual clock is used for this demonstration, because it is slow
--! enough to follow every step of the state machine. The reset is
--! not key_i(1) and it also clears the 4-bit clock counter, whose value is
--! shown on HEX0 as a hexadecimal digit (segment hex0_o(0) is a, hex0_o(6)
--! is g; a segment is lit for '0').
--!
--! Segments of the HEX0 display and their bits in hex0_o:
--! @verbatim
--!       a               hex0_o bit:  6 5 4 3 2 1 0
--!     -----             segment:     g f e d c b a
--!    |     |
--!  f |     | b          example, digit 1 (only b and c lit):
--!    |  g  |            hex0_o = "1111001"
--!     -----
--!    |     |            example, digit A (all except d lit):
--!  e |     | c          hex0_o = "0001000"
--!    |     |
--!     -----
--!       d
--! @endverbatim
--!
--! Demonstration scenario: the first 18 bits of the testbench stream
--! ("1110101010" followed by "10101010"). Press KEY[1] first (HEX0 shows 0,
--! all LEDs are off). Then, for every row, set SW[0] and press KEY[0];
--! LEDR[9] is lit while KEY[0] is pressed.
--!
--! | Press | HEX0 after press | SW[0] before press | LEDR[0] after press |
--! |------:|:----:|:--------------:|:---------:|
--! |    1 |  1   |     up (1)     |    off    |
--! |    2 |  2   |     up (1)     |    off    |
--! |    3 |  3   |     up (1)     |    off    |
--! |    4 |  4   |    down (0)    |    off    |
--! |    5 |  5   |     up (1)     |    off    |
--! |    6 |  6   |    down (0)    |    off    |
--! |    7 |  7   |     up (1)     |    off    |
--! |    8 |  8   |    down (0)    |    off    |
--! |    9 |  9   |     up (1)     |    off    |
--! |   10 |  A   |    down (0)    |    on     |
--! |   11 |  b   |     up (1)     |    off    |
--! |   12 |  C   |    down (0)    |    off    |
--! |   13 |  d   |     up (1)     |    off    |
--! |   14 |  E   |    down (0)    |    off    |
--! |   15 |  F   |     up (1)     |    off    |
--! |   16 |  0   |    down (0)    |    off    |
--! |   17 |  1   |     up (1)     |    off    |
--! |   18 |  2   |    down (0)    |    on     |
--!
--! The output is active after press 10 (HEX0 = A) and after press 18
--! (HEX0 = 2, the counter has wrapped around after F).
--!
--! @image html 54_board_1.png "Board after press 10: HEX0 = A, LEDR[0] lit" width=600
--!
--! @image html 54_board_2.png "Board after press 18: HEX0 = 2, LEDR[0] lit" width=600

architecture arch of preamble_detector_top is

  --! preamble detector component
  component preamble_detector is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      data_i  : in    std_logic;
      match_o : out   std_logic);
  end component preamble_detector;

  signal clk_s     : std_logic;            --! Manual clock (KEY[0] pressed = '1')
  signal rst_s     : std_logic;            --! Reset (KEY[1] pressed = '1')
  signal match_s   : std_logic;            --! Detector output
  signal count_reg : unsigned(3 downto 0); --! Clock counter
  signal count_nxt : unsigned(3 downto 0); --! Next value of the clock counter

begin

  clk_s <= not key_i(0);
  rst_s <= not key_i(1);

  --! Preamble detector
  detector : component preamble_detector
    port map (
      clk_i   => clk_s,
      rst_i   => rst_s,
      data_i  => sw_i(0),
      match_o => match_s);

  --! Clock counter register with asynchronous reset
  counter_register : process(clk_s, rst_s) is
  begin

    if rst_s = '1' then
      count_reg <= (others => '0');
    elsif rising_edge(clk_s) then
      count_reg <= count_nxt;
    end if;

  end process counter_register;

  --! Next value of the counter (wraps around from 15 to 0)
  count_nxt <= count_reg + 1;

  --! LEDs: LEDR[0] is the detector output, LEDR[9] shows the clock
  ledr_o(0)          <= match_s;
  ledr_o(8 downto 1) <= (others => '0');
  ledr_o(9)          <= clk_s;

  --! Seven-segment decoder for HEX0 (segments g..a, active low)
  with std_logic_vector(count_reg) select hex0_o <=
    "1000000" when "0000", -- 0
    "1111001" when "0001", -- 1
    "0100100" when "0010", -- 2
    "0110000" when "0011", -- 3
    "0011001" when "0100", -- 4
    "0010010" when "0101", -- 5
    "0000010" when "0110", -- 6
    "1111000" when "0111", -- 7
    "0000000" when "1000", -- 8
    "0010000" when "1001", -- 9
    "0001000" when "1010", -- A
    "0000011" when "1011", -- b
    "1000110" when "1100", -- C
    "0100001" when "1101", -- d
    "0000110" when "1110", -- E
    "0001110" when others; -- F

end architecture arch;
