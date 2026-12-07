-----------------------------------------------------------------------------
--
-- unit name:     manchester_encoder_top
--
-- description:
--
--   Connects the Manchester encoder to the DE1-SoC board peripherals.
--   Active-low buttons provide the manual clock and asynchronous reset.
--   Switches supply data and validity, LEDs display the output and clock,
--   and HEX0 displays a four-bit modulo-16 clock counter.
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

--! @file manchester_encoder_top.vhd
--! @brief DE1-SoC interface for the Manchester encoder.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Board-level interface for the Manchester encoder on the DE1-SoC board.
--! @details The Manchester encoder is connected to the board
--! peripherals, allowing manual control and observation of its
--! operation.
--!
--! - Manual clock (KEY[0]): The active-low pushbutton is inverted
--!   to generate a rising clock edge when pressed. Each press
--!   advances the state machine by one clock cycle. Two presses
--!   are required to transmit one Manchester-encoded bit.
--!
--! - Reset (KEY[1]): The active-low pushbutton is inverted to
--!   generate an active-high asynchronous reset. Pressing the
--!   button returns the state machine to its idle state and
--!   clears the clock counter.
--!
--! - Switches (SW[0] and SW[1]): SW[0] provides the input data
--!   bit, while SW[1] indicates its validity. Both switches
--!   should remain stable during the two clock cycles required
--!   to encode one bit.
--!
--! - LEDs (LEDR[0] and LEDR[9]): LEDR[0] displays the
--!   Manchester-encoded output. LEDR[9] displays the clock
--!   signal and remains illuminated while KEY[0] is pressed.
--!   All remaining LEDs are permanently turned off.
--!
--! - Hexadecimal display (HEX0): Displays the number of clock
--!   cycles since the last reset as a hexadecimal digit from
--!   0 to F. A four-bit modulo-16 counter is incremented on
--!   each rising clock edge and wraps around to zero after F.
--!   The counter value is decoded into seven active-low
--!   segment signals.
--!
--!

entity manchester_encoder_top is
  port (
    key_i  : in    std_logic_vector(1 downto 0);  --! Active-low buttons: bit 0 clock, bit 1 reset.
    sw_i   : in    std_logic_vector(1 downto 0);  --! Switches: bit 0 data, bit 1 validity.
    ledr_o : out   std_logic_vector(9 downto 0);  --! LEDs: bit 0 encoded output, bit 9 clock; others off.
    hex0_o : out   std_logic_vector(6 downto 0)); --! Active-low hexadecimal display segments (gfedcba).
end entity manchester_encoder_top;

--! @brief Board wiring, clock counter and display decoder.
--! @details The functionality of the Manchester encoder is additionally
--! verified on the DE1-SoC development board. The input data
--! and validity signals are controlled using switches SW[0]
--! and SW[1], respectively. Each press of KEY[0] generates
--! one rising clock edge, allowing individual state machine
--! transitions to be observed.
--!
--! The encoded output is displayed on LEDR[0], the manual
--! clock signal is displayed on LEDR[9], and the hexadecimal
--! display HEX0 indicates the number of clock cycles since
--! the last reset, modulo 16.
--!
--! Demonstration scenario (reset with KEY(1) first, HEX0 shows 0):
--!
--! | HEX0 after press | SW(1..0) before press | LEDR[0] after press |
--! |------------------|-----------------------|------------------------|
--! | 0                | 00                    | LOW                    |
--! | 1                | 01                    | LOW                    |
--! | 2                | 01                    | LOW                    |
--! | 3                | 11                    | HIGH                   |
--! | 4                | 11                    | LOW                    |
--! | 5                | 10                    | LOW                    |
--! | 6                | 10                    | HIGH                   |
--! | 7                | 11                    | HIGH                   |
--! | 8                | 11                    | LOW                    |
--! | 9                | 01                    | LOW                    |
--! | A                | 01                    | LOW                    |
--! | B                | 00                    | LOW                    |
--! | C                | 00                    | LOW                    |
--!
--! The following photographs illustrate different operating
--! conditions of the implemented circuit.
--!
--! Initial condition
--! Both input switches are set to '0', indicating that no
--! valid data is available for transmission. The hexadecimal
--! display shows zero, and the output and clock LEDs are
--! turned off. This condition corresponds to the initial
--! idle state of the encoder and a cleared clock counter.
--!
--! @image html 52_board_1.png "Initial idle condition with a cleared counter" width=600
--!
--! Transmission of a valid logic one
--! Both SW[0] and SW[1] are set to '1', indicating that
--! a valid logic one is available for transmission.
--! The hexadecimal display shows 3, and LEDR[0] is
--! illuminated, indicating a high encoded output.
--! LEDR[9] is turned off because the clock button has
--! been released. This demonstrates that the encoded
--! output remains stable between rising clock edges.
--!
--! @image html 52_board_2.png "Valid data transmission with the counter at 3" width=600
--!
--! Manual clock activation
--! The manual clock button KEY[0] is pressed, causing
--! LEDR[9] to illuminate. Both input switches are set
--! to '1', and LEDR[0] is illuminated, indicating a
--! high encoded output. The hexadecimal display shows 7,
--! representing the current value of the clock counter.
--! This demonstrates the simultaneous observation of
--! the clock signal, encoded output and counter value.
--!
--! @image html 52_board_3.png "Active manual clock with the counter at 7" width=600
--!
--! Additional verification
--! A complete Manchester-encoded bit can be observed by
--! pressing KEY[0] twice while keeping the input switches
--! unchanged. A valid logic one produces the output sequence
--! "10", while a valid logic zero produces "01".
--! Deasserting SW[1] before the beginning of a new bit
--! causes the encoder to return to its idle state.
--!
--! Counter wraparound can be verified by incrementing the
--! counter from hexadecimal F to zero. Pressing KEY[1]
--! verifies the asynchronous reset by clearing both the
--! state machine and the counter without requiring an
--! additional clock edge.

architecture arch of manchester_encoder_top is

  --! Manchester encoder component interface.
  component manchester_encoder is
    port (
      clk_i : in    std_logic;
      rst_i : in    std_logic;
      v_i   : in    std_logic;
      d_i   : in    std_logic;
      y_o   : out   std_logic);
  end component manchester_encoder;

  --! Manual rising-edge clock derived from KEY[0].
  signal clk_s : std_logic;
  --! Active-high reset derived from KEY[1].
  signal rst_s : std_logic;
  --! Encoded output from the Manchester encoder.
  signal y_s : std_logic;
  --! Four-bit clock counter, modulo 16.
  signal count_reg : unsigned(3 downto 0);

begin

  -- Active-low pushbuttons.
  clk_s <= not key_i(0);
  rst_s <= not key_i(1);

  --! Instance of the Manchester encoder connected to board peripherals.
  u_encoder : component manchester_encoder
    port map (
      clk_i => clk_s,
      rst_i => rst_s,
      v_i   => sw_i(1),
      d_i   => sw_i(0),
      y_o   => y_s);

  ledr_o(0)          <= y_s;
  ledr_o(9)          <= clk_s;
  ledr_o(8 downto 1) <= (others => '0');

  --! Four-bit modulo-16 clock counter with asynchronous reset.
  -- Counts manual clock edges and resets asynchronously.
  clk_counter : process(clk_s, rst_s) is
  begin

    if rst_s = '1' then
      count_reg <= (others => '0');
    elsif rising_edge(clk_s) then
      count_reg <= count_reg + 1;
    end if;

  end process clk_counter;

  --! Active-low seven-segment decoder, bit order gfedcba.
  -- Decodes the counter into active-low hexadecimal segments.
  seven_seg : process(count_reg) is
  begin

    case count_reg is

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

        hex0_o <= "1111111";

    end case;

  end process seven_seg;

end architecture arch;
