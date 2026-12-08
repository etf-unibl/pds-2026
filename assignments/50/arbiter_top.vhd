-----------------------------------------------------------------------------
--
-- unit name:     arbiter_top
--
-- description:
--
--   This file implements the top level module for the arbiter circuit.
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
--! @brief Top-level entity that connects the arbiter to the DE1-SoC board

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;          -- for the counter (unsigned + 1)

--! @brief Connects the alternating priority arbiter to the keys, switches, LEDs and HEX0 display of the DE1-SoC board
--! @details The top-level entity connects the arbiter to the keys, switches, LEDs and HEX0 display of the DE1-SoC board.
--! The push buttons are used as a manual clock and reset for the arbiter.
--! The switches are used as request inputs for the two users. The grants are displayed on the LEDs.
--! The clock is counted and displayed on HEX0 as a hexadecimal digit.

entity arbiter_top is
  port (
    key_i  : in    std_logic_vector(1 downto 0);  --! Push buttons, active low: bit 0 is the manual clock, bit 1 is the reset
    sw_i   : in    std_logic_vector(1 downto 0);  --! Switches SW1-SW0 that drive the requests of user 1 and user 0
    ledr_o : out   std_logic_vector(9 downto 0);  --! LEDs: bits 1-0 show the grants, bit 9 shows the clock, other bits are off
    hex0_o : out   std_logic_vector(6 downto 0)); --! HEX0 display shows the clock counter as a hexadecimal digit
end entity arbiter_top;

--! @brief Arbiter instance with an inverted key clock and reset, a 4-bit clock counter and a hexadecimal seven-segment decoder
--! @details Connects an instance of the `arbiter` circuit to the DE1-SoC board
--! peripherals and implements a 4-bit clock counter with a seven-segment decoder.
--!
--! ### Peripheral Mapping
--! - `KEY[0]` (`key_i(0)`): manual clock (`clk_i = not key_i(0)`), each press
--!   generates one rising clock edge;
--! - `KEY[1]` (`key_i(1)`): asynchronous reset (`rst_i = not key_i(1)`), active
--!   while pressed, resets both the arbiter and the clock counter;
--! - `SW[1..0]` (`sw_i(1 downto 0)`): user request inputs `r_i` (`SW[1]` for
--!   user 1, `SW[0]` for user 0);
--! - `LEDR[1..0]` (`ledr_o(1 downto 0)`): arbiter grant outputs `g_o` (`LEDR[1]`
--!   for user 1, `LEDR[0]` for user 0);
--! - `LEDR[9]` (`ledr_o(9)`): clock indicator (lit while `KEY[0]` is pressed);
--! - `LEDR[8..2]` (`ledr_o(8 downto 2)`): unused LEDs, tied to `'0'`;
--! - `HEX0` (`hex0_o`): number of clock cycles since reset modulo 16 (`0`-`F`),
--!   with active-low segments.
--!
--! ### Board Demonstration Scenario
--! After resetting with `KEY[1]`, `HEX0` displays `0`, `LEDR[1..0]` is `00`, and
--! priority is assigned to user 0. The table follows a representative input
--! sequence from the testbench:
--!
--! | HEX0 (after press) | SW[1..0] (before press) | Expected LEDR[1..0]                 |
--! | :----------------: | :---------------------: | :---------------------------------: |
--! | 1                  | 00                      | 00 (idle, priority 0)               |
--! | 2                  | 00                      | 00 (idle, priority 0)               |
--! | 3                  | 01                      | 01 (grant to user 0)                |
--! | 4                  | 01                      | 01 (user 0 holds grant)             |
--! | 5                  | 11                      | 01 (user 0 holds against user 1)    |
--! | 6                  | 00                      | 00 (release cycle, priority -> 1)   |
--! | 7                  | 00                      | 00 (idle, priority 1)               |
--! | 8                  | 01                      | 01 (grant to user 0, sole req.)     |
--! | 9                  | 11                      | 01 (user 0 holds against user 1)    |
--! | A                  | 10                      | 00 (release cycle, priority -> 1)   |
--! | B                  | 10                      | 10 (grant to user 1)                |
--! | C                  | 11                      | 10 (user 1 holds against user 0)    |
--!
--! @image html 50_board_1.png "Both users requesting, user 0 still holds the grant: HEX0=5, SW[1..0]=11, LEDR[1..0]=01" width=800
--! @image html 50_board_2.png "Both users requesting, user 1 still holds the grant: HEX0=C, SW[1..0]=11, LEDR[1..0]=10" width=800

architecture arch of arbiter_top is

  --! Alternating priority arbiter

  component arbiter is
    port (
      clk_i : in    std_logic;
      rst_i : in    std_logic;
      r_i   : in    std_logic_vector(1 downto 0);
      g_o   : out   std_logic_vector(1 downto 0));
  end component arbiter;

  signal clk_s   : std_logic;                    --! not key_i(0)
  signal rst_s   : std_logic;                    --! not key_i(1)
  signal g_s     : std_logic_vector(1 downto 0); --! grants from the arbiter
  signal cnt_reg : unsigned(3 downto 0);         --! clock counter, mod 16

begin

  clk_s <= not key_i(0); -- clock is inverted key_i(0)
  rst_s <= not key_i(1); -- reset is inverted key_i(1)

  --! Instance of the arbiter driven by the keys and switches
  u_arbiter : component arbiter
    port map (
      clk_i => clk_s,
      rst_i => rst_s,
      r_i   => sw_i,
      g_o   => g_s);

  --! 4-bit counter of clock edges with asynchronous reset
  counter_proc : process(rst_s, clk_s) is
  begin

    if rst_s = '1' then
      cnt_reg <= (others => '0');
    elsif rising_edge(clk_s) then
      cnt_reg <= cnt_reg + 1;
    end if;

  end process counter_proc;

  --! Decodes the counter value to the active-low segments of HEX0 as a hexadecimal digit
  decoder_proc : process(cnt_reg) is
  begin

    case cnt_reg is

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

        hex0_o <= "0000011"; -- b

      when "1100" =>

        hex0_o <= "1000110"; -- C

      when "1101" =>

        hex0_o <= "0100001"; -- d

      when "1110" =>

        hex0_o <= "0000110"; -- E

      when "1111" =>

        hex0_o <= "0001110"; -- F

      when others =>

        hex0_o <= "1111111"; -- blank

    end case;

  end process decoder_proc;

  ledr_o <= clk_s & "0000000" & g_s;

end architecture arch;
