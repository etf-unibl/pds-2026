-----------------------------------------------------------------------------
--
-- unit name:     mem_ctrl_top
--
-- description:
--
--   This is the top-level design for the DE1-SoC board. It connects the
--   memory controller to the keys, switches, red LEDs and the 7-segment
--   display HEX0.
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

--! @file mem_ctrl_top.vhd
--! @brief Top-level design of the memory controller for the DE1-SoC board

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Entity of the top-level design
--! @details The entity connects the memory controller to the board.
--! KEY(0) is the manual clock, KEY(1) is the reset, SW(2 downto 0) are the
--! inputs of the controller, LEDR(2 downto 0) show its outputs and HEX0 shows
--! the number of the clock pulses. The keys are active low.

entity mem_ctrl_top is
  port (
    key_i  : in    std_logic_vector(1 downto 0);  --! keys, KEY(0) is the clock and KEY(1) is the reset
    sw_i   : in    std_logic_vector(2 downto 0);  --! switches, SW(0) is mem, SW(1) is rw and SW(2) is burst
    ledr_o : out   std_logic_vector(9 downto 0);  --! LEDR(0) is oe, LEDR(1) is we and LEDR(2) is we_me
    hex0_o : out   std_logic_vector(6 downto 0)); --! bits for 7-segment display HEX0, active low
end entity mem_ctrl_top;

--! @brief Architecture of the top-level design
--! @details The clock of the memory controller is made by hand, with the key
--! KEY(0), so every pulse can be seen. The reset is made with the key KEY(1).
--! The binary counter counts the clock pulses and the hex decoder shows its
--! value on the display as a hexadecimal digit, from 0 to F.
--!
--! Demonstration scenario (reset with KEY(1) first, HEX0 shows 0):
--!
--! | HEX0 after press | SW(2..0) before press | LEDR(2..0) after press |
--! |------------------|-----------------------|------------------------|
--! | 1                | 000                   | none                   |
--! | 2                | 111                   | LEDR(0)                |
--! | 3                | 111                   | LEDR(0)                |
--! | 4                | 111                   | LEDR(0)                |
--! | 5                | 000                   | LEDR(0)                |
--! | 6                | 100                   | none                   |
--! | 7                | 001                   | LEDR(1)                |
--! | 8                | 111                   | none                   |
--!
--! In the step 7, the switches are first set to 011 (a read request) without
--! pressing KEY(0), and LEDR(2) stays off. Then they are set to 001 (a write
--! request) and LEDR(2) lights up before the press of KEY(0).
--! The Mealy output we_me_o depends on the state and directly on the inputs,
--! so it becomes 1 as soon as the switches are set, one clock cycle before we_o.
--! The Moore output we_o (LEDR(1)) depends only on the state, so it becomes 1
--! only after the press of KEY(0), when the controller enters the write state.
--! @image html 53_board_1.png "HEX0 = 3, SW = 111: burst read, LEDR(0) is on" width=600
--! @image html 53_board_2.png "HEX0 = 4, SW = 111: burst read, LEDR(0) is on" width=600
--! @image html 53_board_3.png "HEX0 = 6, idle, SW = 011: LEDR(2) is off" width=600
--! @image html 53_board_4.png "HEX0 = 6, SW = 001 without a clock pulse: Mealy output LEDR(2) is on" width=600
--! @image html 53_board_5.png "HEX0 = 7, after the press of KEY(0): Moore output LEDR(1) is on" width=600

architecture arch of mem_ctrl_top is

  --! memory controller
  component mem_ctrl is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      mem_i   : in    std_logic;
      rw_i    : in    std_logic;
      burst_i : in    std_logic;
      oe_o    : out   std_logic;
      we_o    : out   std_logic;
      we_me_o : out   std_logic);
  end component mem_ctrl;

  --! clk_hand is the clock made by hand with the key KEY(0), active high
  signal clk_hand : std_logic;
  --! rst is the reset made with the key KEY(1), active high
  signal rst : std_logic;
  --! binary counter of the clock pulses
  signal counter : unsigned(3 downto 0);

begin

  -- the keys are active low, so they are inverted
  clk_hand <= not key_i(0);
  rst      <= not key_i(1);

  --! memory controller, inputs from the switches, outputs on the LEDs
  dut : component mem_ctrl
    port map (
      clk_i   => clk_hand,
      rst_i   => rst,
      mem_i   => sw_i(0),
      rw_i    => sw_i(1),
      burst_i => sw_i(2),
      oe_o    => ledr_o(0),
      we_o    => ledr_o(1),
      we_me_o => ledr_o(2));

  -- LEDR(9) is on while the key KEY(0) is pressed
  ledr_o(9) <= '1' when key_i(0) = '0' else
               '0';
  -- other LEDs are off
  ledr_o(8 downto 3) <= (others => '0');

  --! binary counter, it counts the pulses of the manual clock
  binary_counter : process(clk_hand, rst) is
  begin

    if rst = '1' then
      counter <= to_unsigned(0, 4);
    elsif rising_edge(clk_hand) then
      counter <= counter + 1;
    end if;

  end process binary_counter;

  --! hex decoder, it converts the counter value to the segments of HEX0
  hex_decoder : process(all) is
  begin

    case counter is

      when "0000" =>

        hex0_o <= "1000000";

      when "0001" =>

        hex0_o <= "1111001";

      when "0010" =>

        hex0_o <= "0100100";

      when "0011" =>

        hex0_o <= "0110000";

      when "0100" =>

        hex0_o <= "0011001";

      when "0101" =>

        hex0_o <= "0010010";

      when "0110" =>

        hex0_o <= "0000010";

      when "0111" =>

        hex0_o <= "1111000";

      when "1000" =>

        hex0_o <= "0000000";

      when "1001" =>

        hex0_o <= "0010000";

      when "1010" =>

        hex0_o <= "0001000";

      when "1011" =>

        hex0_o <= "0000011";

      when "1100" =>

        hex0_o <= "1000110";

      when "1101" =>

        hex0_o <= "0100001";

      when "1110" =>

        hex0_o <= "0000110";

      when "1111" =>

        hex0_o <= "0001110";

      when others =>

        hex0_o <= "1111111";

    end case;

  end process hex_decoder;

end architecture arch;
