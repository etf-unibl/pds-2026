-----------------------------------------------------------------------------
--
-- unit name:     BOARD_SYNC
--
-- description:
--
--   This file implements the synchronization of the DE1-SoC board inputs
--   (reset key, keys and switches) to the system clock.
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

--! @file board_sync.vhd
--! @brief synchronization of the DE1-SoC board inputs

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;

--! @brief synchronization of keys and switches of the DE1-SoC board
--! @details Keys and switches change independently of the clock, so every
--! input bit is brought into the clock domain through a two flip-flop
--! synchronizer. The outputs are:
--! - rst_o: reset with asynchronous assertion and synchronous release,
--!   active high, from KEY3 (rst_n_i);
--! - key_o: one pulse lasting one clock period for every press of KEY2-KEY0;
--! - sw_o: synchronized values of the switches SW9-SW0.

entity board_sync is
  port (
    clk_i   : in    std_logic;                     --! system clock
    rst_n_i : in    std_logic;                     --! reset key KEY3, active low
    key_n_i : in    std_logic_vector(2 downto 0);  --! keys KEY2-KEY0, active low
    sw_i    : in    std_logic_vector(9 downto 0);  --! switches SW9-SW0
    rst_o   : out   std_logic;                     --! reset, asynchronous set, synchronous release
    key_o   : out   std_logic_vector(2 downto 0);  --! one clock pulse per key press
    sw_o    : out   std_logic_vector(9 downto 0)); --! synchronized switches
end entity board_sync;

--! @brief Two flip-flop synchronizers, reset synchronizer and edge detector
--! @details
--! Reset: while KEY3 is pressed both flip-flops of the reset synchronizer
--! are set asynchronously, so rst_o becomes '1' immediately, without a
--! clock. After KEY3 is released, '0' passes through the two flip-flops,
--! so rst_o is released synchronously, on a clock edge, and every register
--! of the design leaves the reset in the same clock period.
--!
--! Keys: key_n_i is inverted (pressed = '1') and synchronized with two
--! flip-flops (key_meta_s, key_sync_s). A third register (key_prev_s) keeps
--! the value from the previous clock period, and a pulse is generated on the
--! transition from not pressed to pressed.
--!
--! Switches: two flip-flop synchronizer for every switch. The switches are
--! treated as independent single-bit signals.
--!
--! The reset of the key and switch synchronizers is the synchronized reset
--! rst_sync_s.
--!
--! ### Metastability (MTBF)
--!
--! Metastability Summary of the Timing Analyzer (Slow 1100mV 85C Model,
--! Quartus Prime Lite 25.1) for the design for the board, integer_sqrt_board
--! (with its SDC file and the modules of assignments/de1-soc), with
--! Synchronizer Identification set to Forced If Asynchronous:
--!
--! - number of synchronizer chains found: 14;
--! - shortest synchronizer chain: 2 registers;
--! - worst-case MTBF of the design: 1e+09 years (3.15e+16 s);
--! - typical MTBF of the design: 1e+09 years (3.15e+16 s);
--! - worst-case available settling time: 36.146 ns.
--!
--! Comment: 14 chains is the number of synchronizers in this entity
--! (1 reset synchronizer, 3 key synchronizers and 10 switch synchronizers).
--! There is no logic between the two flip-flops of a chain, and the
--! worst-case available settling time is 36.146 ns. According to the report,
--! every additional 100 ps of settling time multiplies the worst-case MTBF
--! by 79.4, so the MTBF is very large and metastability of the board inputs
--! is not a practical problem for this design.
--!
--! @image html 68_mtbf_report.png "Metastability Summary of the design for the board" width=600

architecture arch of board_sync is

  signal rst_meta_s : std_logic;                    --! reset synchronizer, first flip-flop
  signal rst_sync_s : std_logic;                    --! reset synchronizer, second flip-flop
  signal key_meta_s : std_logic_vector(2 downto 0); --! key synchronizer, first flip-flop
  signal key_sync_s : std_logic_vector(2 downto 0); --! key synchronizer, second flip-flop
  signal key_prev_s : std_logic_vector(2 downto 0); --! synchronized keys, previous clock period
  signal sw_meta_s  : std_logic_vector(9 downto 0); --! switch synchronizer, first flip-flop
  signal sw_sync_s  : std_logic_vector(9 downto 0); --! switch synchronizer, second flip-flop

begin

  --! Reset synchronizer: asynchronous assertion, synchronous release
  reset_sync : process(clk_i, rst_n_i) is
  begin

    if rst_n_i = '0' then
      rst_meta_s <= '1';
      rst_sync_s <= '1';
    elsif rising_edge(clk_i) then
      rst_meta_s <= '0';
      rst_sync_s <= rst_meta_s;
    end if;

  end process reset_sync;

  --! Key synchronizers and edge detector (keys are active low)
  key_sync : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_sync_s = '1' then
        key_meta_s <= (others => '0');
        key_sync_s <= (others => '0');
        key_prev_s <= (others => '0');
      else
        key_meta_s <= not key_n_i;
        key_sync_s <= key_meta_s;
        key_prev_s <= key_sync_s;
      end if;
    end if;

  end process key_sync;

  --! Switch synchronizers
  switch_sync : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      sw_meta_s <= sw_i;
      sw_sync_s <= sw_meta_s;
    end if;

  end process switch_sync;

  rst_o <= rst_sync_s;
  key_o <= key_sync_s and not key_prev_s;
  sw_o  <= sw_sync_s;

end architecture arch;
