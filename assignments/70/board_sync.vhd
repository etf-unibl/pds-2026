-----------------------------------------------------------------------------
--
-- unit name:     board_sync
--
-- description:
--
--   Synchronizes asynchronous board inputs and generates key pulses.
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
--! @brief Synchronizes DE1-SoC switches, keys and reset.

library ieee;
use ieee.std_logic_1164.all;

--! @brief Board input synchronizer.
--! @details Reset asserts asynchronously and releases synchronously.
--! Each active-low key produces a single active-high press pulse.

entity board_sync is
  port (
    clk_i   : in    std_logic;                     --! System clock
    rst_n_i : in    std_logic;                     --! Active-low reset key
    key_n_i : in    std_logic_vector(2 downto 0);  --! Active-low keys
    sw_i    : in    std_logic_vector(9 downto 0);  --! Asynchronous switches
    rst_o   : out   std_logic;                     --! Active-high reset
    key_o   : out   std_logic_vector(2 downto 0);  --! Key press pulses
    sw_o    : out   std_logic_vector(9 downto 0)); --! Synchronized switches
end entity board_sync;

--! @brief Two-stage synchronizers and key edge detection.

architecture arch of board_sync is

  signal rst_meta : std_logic;
  signal rst_sync : std_logic;
  signal key_meta : std_logic_vector(2 downto 0);
  signal key_sync : std_logic_vector(2 downto 0);
  signal key_prev : std_logic_vector(2 downto 0);
  signal sw_meta  : std_logic_vector(9 downto 0);
  signal sw_sync  : std_logic_vector(9 downto 0);

begin

  rst_o <= rst_sync;
  sw_o  <= sw_sync;
  --! Asynchronous assertion, two-clock synchronous release.
  reset_sync : process(clk_i, rst_n_i) is
  begin

    if rst_n_i = '0' then
      rst_meta <= '1';
      rst_sync <= '1';
    elsif rising_edge(clk_i) then
      rst_meta <= '0';
      rst_sync <= rst_meta;
    end if;

  end process reset_sync;

  --! Synchronizes the keys and switches and detects key presses.
  inputs_sync : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_sync = '1' then
        key_meta <= (others => '1');
        key_sync <= (others => '1');
        key_prev <= (others => '1');
        key_o    <= (others => '0');
        sw_meta  <= (others => '0');
        sw_sync  <= (others => '0');
      else
        key_meta <= key_n_i;
        key_sync <= key_meta;
        key_prev <= key_sync;
        key_o    <= key_prev and not key_sync;
        sw_meta  <= sw_i;
        sw_sync  <= sw_meta;
      end if;
    end if;

  end process inputs_sync;

end architecture arch;
