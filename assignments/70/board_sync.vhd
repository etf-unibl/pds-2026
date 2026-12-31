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
--! @details Provides the interface between the 50 MHz clock domain and
--! the DE1-SoC board inputs. KEY3 drives rst_n_i, KEY2 through KEY0
--! drive key_n_i, and SW9 through SW0 drive sw_i. The keys are active
--! low. Reset asserts asynchronously and releases synchronously.
--! The remaining keys produce active-high single-clock press pulses
--! and the switch inputs are returned as synchronized levels.
--! The board keys are assumed to be hardware-debounced. The synchronizer
--! does not implement a separate debounce filter.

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

--! @brief Reset synchronizer, input synchronizers and edge detector.
--! @details The reset_sync process uses two registers to produce an
--! active-high reset. Asserting KEY3 low sets both stages immediately.
--! Releasing the key shifts zero through both stages on rising clock
--! edges, so rst_o deasserts synchronously after two edges.
--! The inputs_sync process uses two stages per key and switch input.
--! A third key register stores the previous synchronized sample for
--! falling-edge detection, generating one pulse for a press.
--! Each switch is synchronized independently; simultaneous changes
--! of multiple switches are not guaranteed to form an atomic word.

architecture arch of board_sync is

  --! First reset stage; asynchronously set, synchronously cleared.
  signal rst_meta : std_logic;
  --! Second reset stage, driving the active-high board reset.
  signal rst_sync : std_logic;
  --! First sampling stage for the three active-low keys.
  signal key_meta : std_logic_vector(2 downto 0);
  --! Second sampling stage for the three keys.
  signal key_sync : std_logic_vector(2 downto 0);
  --! Previous synchronized key values, used to detect a press.
  signal key_prev : std_logic_vector(2 downto 0);
  --! First sampling stage for the ten asynchronous switches.
  signal sw_meta : std_logic_vector(9 downto 0);
  --! Second sampling stage, driving the synchronized switch levels.
  signal sw_sync : std_logic_vector(9 downto 0);

begin

  rst_o <= rst_sync;
  sw_o  <= sw_sync;
  --! @brief Generates an active-high reset with synchronous release.
  --! @details The process is sensitive to clk_i and rst_n_i. When rst_n_i
  --! is low, both rst_meta and rst_sync are asserted immediately without
  --! a clock edge. When rst_n_i is released, the first rising clock edge
  --! clears rst_meta while rst_sync still samples its previous high
  --! value. The second rising edge clears rst_sync. Reset assertion
  --! therefore has priority, and deassertion is synchronized to clk_i.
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

  --! @brief Samples board inputs and produces one pulse per key press.
  --! @details On each rising edge, rst_sync has priority. During reset
  --! the key samples and their history are set high (released), key_o
  --! is cleared, and both switch stages are cleared. Outside reset,
  --! key_meta samples the raw active-low keys, key_sync samples key_meta
  --! and key_prev records the previous synchronized value.
  --! For each key, key_prev AND NOT key_sync detects the transition
  --! from released ('1') to pressed ('0'). The registered key_o pulse
  --! lasts one clock for a single stable falling edge; holding the
  --! button low does not repeat the pulse. Releasing the button only
  --! updates the sample history. The switches are sampled through
  --! sw_meta and sw_sync without edge detection, so sw_o reports the
  --! synchronized level rather than a pulse.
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
