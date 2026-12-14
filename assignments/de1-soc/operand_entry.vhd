-----------------------------------------------------------------------------
--
-- unit name:     OPERAND_ENTRY
--
-- description:
--
--   Operand register filled from the switches SW9-SW0, ten bits at a time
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
--! @brief Operand entry from the switches (DE1-SoC harness)

--! Use standard library

library ieee;
--! Use logic elements
use ieee.std_logic_1164.all;

--! @brief Operand register filled from the switches, ten bits at a time
--! @details Every load_i pulse shifts the register ten bits to the left and
--! writes sw_i into the ten lowest bits, so a wide operand is entered from
--! its highest ten bits down. clear_i sets the register to zero. The inputs
--! come from board_sync (synchronized switches, one pulse per key press).

entity operand_entry is
  generic (
    g_WIDTH : positive := 128);                                --! Operand width in bits (at least 10)
  port (
    clk_i     : in    std_logic;                               --! Clock
    rst_i     : in    std_logic;                               --! Reset, active high
    load_i    : in    std_logic;                               --! Shift in sw_i (one-clock pulse)
    clear_i   : in    std_logic;                               --! Clear the register (one-clock pulse)
    sw_i      : in    std_logic_vector(9 downto 0);            --! Synchronized switches
    operand_o : out   std_logic_vector(g_WIDTH - 1 downto 0)); --! Operand
end entity operand_entry;

--! @brief Shift register with a ten-bit step

architecture arch of operand_entry is

  signal operand_reg : std_logic_vector(g_WIDTH - 1 downto 0);

begin

  shift_reg : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' or clear_i = '1' then
        operand_reg <= (others => '0');
      elsif load_i = '1' then
        operand_reg <= operand_reg(g_WIDTH - 11 downto 0) & sw_i;
      end if;
    end if;

  end process shift_reg;

  operand_o <= operand_reg;

end architecture arch;
