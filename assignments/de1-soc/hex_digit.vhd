-----------------------------------------------------------------------------
--
-- unit name:     HEX_DIGIT
--
-- description:
--
--   Seven-segment decoder of one hexadecimal digit for the DE1-SoC board
--   (common harness of assignment 4).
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
--! @brief Seven-segment decoder of one hexadecimal digit (DE1-SoC harness)

--! Use standard library

library ieee;
--! Use logic elements
use ieee.std_logic_1164.all;

--! @brief Seven-segment decoder of one hexadecimal digit
--! @details Segments of the DE1-SoC displays light up for '0': bit 0 is
--! segment a, bit 6 is segment g.

entity hex_digit is
  port (
    digit_i : in    std_logic_vector(3 downto 0);  --! Hexadecimal digit
    seg_n_o : out   std_logic_vector(6 downto 0)); --! Segments g-a, active low
end entity hex_digit;

--! @brief Look-up table of the sixteen digits

architecture arch of hex_digit is

begin

  with digit_i select seg_n_o <=
    "1000000" when "0000",
    "1111001" when "0001",
    "0100100" when "0010",
    "0110000" when "0011",
    "0011001" when "0100",
    "0010010" when "0101",
    "0000010" when "0110",
    "1111000" when "0111",
    "0000000" when "1000",
    "0010000" when "1001",
    "0001000" when "1010",
    "0000011" when "1011",
    "1000110" when "1100",
    "0100001" when "1101",
    "0000110" when "1110",
    "0001110" when others;

end architecture arch;
