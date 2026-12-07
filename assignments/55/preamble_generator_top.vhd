-----------------------------------------------------------------------------
--
-- unit name:     PREAMBLE_GENERATOR_TOP
--
-- description:
--
--   This file implements the DE1-SoC top level of the preamble generator.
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

--! @file
--! @brief DE1-SoC top level of the preamble generator

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief DE1-SoC top level of the preamble generator
--! @details KEY[0] is a manual clock, KEY[1] is the reset and SW[0] is the
--! start input. LEDR[0] shows the serial output, LEDR[9] shows the clock and
--! HEX0 shows the number of clock cycles since reset, modulo 16.

entity preamble_generator_top is
  port (
    key_i  : in    std_logic_vector(1 downto 0);  --! KEY[1:0], active low
    sw_i   : in    std_logic_vector(0 downto 0);  --! SW[0], start input
    ledr_o : out   std_logic_vector(9 downto 0);  --! LEDR[9:0], active high
    hex0_o : out   std_logic_vector(6 downto 0)); --! HEX0 segments g to a, active low
end entity preamble_generator_top;

--! @brief Structural description with a clock cycle counter
--! @details The scenario below follows test 3 of the testbench (start held
--! high, so only one sequence is generated) and then starts a new sequence.
--! Press KEY[1] with SW[0] down. Then, in each row, set SW[0] as shown and
--! press KEY[0] once. HEX0 and LEDR[0] are the values after that press.
--! In most rows LEDR[0] differs from SW[0], so the circuit is not a wire.
--!
--! | HEX0        | SW[0] before press | LEDR[0] after press |
--! | :---------: | :----------------: | :-----------------: |
--! |  0 (reset)  |         0         |          0          |
--! |  1          |         1         |          1          |
--! |  2          |         1         |          0          |
--! |  3          |         1         |          1          |
--! |  4          |         1         |          0          |
--! |  5          |         1         |          1          |
--! |  6          |         1         |          0          |
--! |  7          |         1         |          1          |
--! |  8          |         1         |          0          |
--! |  9          |         1         |          0          |
--! |  A          |         1         |          0          |
--! |  B          |         0         |          0          |
--! |  C          |         1         |          1          |
--! |  D          |         1         |          0          |
--! |  E          |         1         |          1          |
--!
--! @image html 55_board_1.png "HEX0 = 3, SW[0] up, LEDR[0] on (third bit)" width=600
--! @image html 55_board_2.png "HEX0 = 9, SW[0] up, LEDR[0] off (sequence over)" width=600
--! @image html 55_board_3.png "HEX0 = B, SW[0] down, LEDR[0] off (before new sequence)" width=600
--! @image html 55_board_4.png "HEX0 = C, SW[0] up again, LEDR[0] on (new sequence)" width=600

architecture arch of preamble_generator_top is

  --! Preamble generator component
  component preamble_generator is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      data_o  : out   std_logic);
  end component preamble_generator;

  --! Manual clock, one rising edge per press of KEY[0]
  signal clk_s : std_logic;
  --! Reset, active while KEY[1] is pressed
  signal rst_s : std_logic;
  --! Serial output of the generator
  signal data_s : std_logic;
  --! Number of clock cycles since reset, modulo 16
  signal count_s : unsigned(3 downto 0);

begin

  clk_s <= not key_i(0);
  rst_s <= not key_i(1);

  --! Preamble generator instance
  generator : component preamble_generator
    port map (
      clk_i   => clk_s,
      rst_i   => rst_s,
      start_i => sw_i(0),
      data_o  => data_s);

  --! Clock cycle counter with asynchronous reset
  cycle_counter : process(clk_s, rst_s) is
  begin

    if rst_s = '1' then
      count_s <= (others => '0');
    elsif rising_edge(clk_s) then
      count_s <= count_s + 1;
    end if;

  end process cycle_counter;

  --! Seven-segment decoder
  hex_decoder : process(count_s) is
  begin

    case count_s is

      when "0000" =>

        hex0_o <= "1000000"; -- 0

      when "0001" =>

        hex0_o <= "1111001"; -- 1

      when "0010" =>

        hex0_o <= "0100100"; -- 2

      when "0011" =>

        hex0_o <= "0110000"; -- 3

      when "0100" =>

        hex0_o <= "0011001"; -- 4

      when "0101" =>

        hex0_o <= "0010010"; -- 5

      when "0110" =>

        hex0_o <= "0000010"; -- 6

      when "0111" =>

        hex0_o <= "1111000"; -- 7

      when "1000" =>

        hex0_o <= "0000000"; -- 8

      when "1001" =>

        hex0_o <= "0010000"; -- 9

      when "1010" =>

        hex0_o <= "0001000"; -- A

      when "1011" =>

        hex0_o <= "0000011"; -- B

      when "1100" =>

        hex0_o <= "1000110"; -- C

      when "1101" =>

        hex0_o <= "0100001"; -- D

      when "1110" =>

        hex0_o <= "0000110"; -- E

      when others =>

        hex0_o <= "0001110"; -- F

    end case;

  end process hex_decoder;

  ledr_o(0)          <= data_s;
  ledr_o(8 downto 1) <= (others => '0');
  ledr_o(9)          <= clk_s;

end architecture arch;
