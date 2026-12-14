-----------------------------------------------------------------------------
--
-- unit name:     LATENCY_COUNTER
--
-- description:
--
--   Counts the clock cycles from an accepted start to the next valid
--   result (common harness of assignment 4).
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
--! @brief Latency counter for the LEDs (DE1-SoC harness)

--! Use standard library

library ieee;
--! Use logic elements
use ieee.std_logic_1164.all;
--! Use numeric types
use ieee.numeric_std.all;

--! @brief Counts the clock cycles from an accepted start to the next result
--! @details The count starts at the rising clock edge at which start_i and
--! ready_i are both '1' (the operation is accepted) and stops when valid_i is
--! '1'; cycles_o then holds the latency: the number of clock cycles from the
--! accepting edge to the edge after which valid_i = '1'. It keeps this value
--! until the next accepted start; starts accepted while counting are ignored.
--! The count saturates at 2**g_WIDTH - 1.

entity latency_counter is
  generic (
    g_WIDTH : positive := 8);                                 --! Counter width in bits
  port (
    clk_i    : in    std_logic;                               --! Clock
    rst_i    : in    std_logic;                               --! Reset, active high
    start_i  : in    std_logic;                               --! start_i of the core
    ready_i  : in    std_logic;                               --! ready_o of the core
    valid_i  : in    std_logic;                               --! valid_o of the core
    cycles_o : out   std_logic_vector(g_WIDTH - 1 downto 0)); --! Latency in clock cycles
end entity latency_counter;

--! @brief Saturating counter that runs between start and valid

architecture arch of latency_counter is

  constant c_MAX : unsigned(g_WIDTH - 1 downto 0) := (others => '1');

  signal count_reg : unsigned(g_WIDTH - 1 downto 0);
  signal running   : std_logic;

begin

  count : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        count_reg <= (others => '0');
        running   <= '0';
      elsif start_i = '1' and ready_i = '1' and running = '0' then
        count_reg <= (others => '0');
        running   <= '1';
      elsif running = '1' then
        if valid_i = '1' then
          running <= '0';
        elsif count_reg /= c_MAX then
          count_reg <= count_reg + 1;
        end if;
      end if;
    end if;

  end process count;

  cycles_o <= std_logic_vector(count_reg);

end architecture arch;
