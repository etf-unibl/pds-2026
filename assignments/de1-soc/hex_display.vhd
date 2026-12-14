-----------------------------------------------------------------------------
--
-- unit name:     HEX_DISPLAY
--
-- description:
--
--   Shows a 24-bit value as six hexadecimal digits on the displays
--   HEX5-HEX0 of the DE1-SoC board (common harness of assignment 4).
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
--! @brief Six-digit hexadecimal display (DE1-SoC harness)

--! Use standard library

library ieee;
--! Use logic elements
use ieee.std_logic_1164.all;

--! @brief Six-digit hexadecimal display
--! @details value_i(3 downto 0) is shown on HEX0 and value_i(23 downto 20)
--! on HEX5. Segments light up for '0'.

entity hex_display is
  port (
    value_i : in    std_logic_vector(23 downto 0); --! Value to show
    hex0_o  : out   std_logic_vector(6 downto 0);  --! Display HEX0, digit 0
    hex1_o  : out   std_logic_vector(6 downto 0);  --! Display HEX1, digit 1
    hex2_o  : out   std_logic_vector(6 downto 0);  --! Display HEX2, digit 2
    hex3_o  : out   std_logic_vector(6 downto 0);  --! Display HEX3, digit 3
    hex4_o  : out   std_logic_vector(6 downto 0);  --! Display HEX4, digit 4
    hex5_o  : out   std_logic_vector(6 downto 0)); --! Display HEX5, digit 5
end entity hex_display;

--! @brief Six hex_digit decoders

architecture arch of hex_display is

  component hex_digit is
    port (
      digit_i : in    std_logic_vector(3 downto 0);
      seg_n_o : out   std_logic_vector(6 downto 0));
  end component hex_digit;

begin

  digit0_inst : component hex_digit
    port map (
      digit_i => value_i(3 downto 0),
      seg_n_o => hex0_o);

  digit1_inst : component hex_digit
    port map (
      digit_i => value_i(7 downto 4),
      seg_n_o => hex1_o);

  digit2_inst : component hex_digit
    port map (
      digit_i => value_i(11 downto 8),
      seg_n_o => hex2_o);

  digit3_inst : component hex_digit
    port map (
      digit_i => value_i(15 downto 12),
      seg_n_o => hex3_o);

  digit4_inst : component hex_digit
    port map (
      digit_i => value_i(19 downto 16),
      seg_n_o => hex4_o);

  digit5_inst : component hex_digit
    port map (
      digit_i => value_i(23 downto 20),
      seg_n_o => hex5_o);

end architecture arch;
