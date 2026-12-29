-----------------------------------------------------------------------------
--
-- unit name:     BOARD_SYNC
--
-- description:
--
--   This file implements the synchronization of the keys, the switches and
--   the reset of the DE1-SoC board to the system clock.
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
--! @brief Synchronizer of the board inputs (reset, keys and switches)

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;

--! @brief Synchronization of the asynchronous board inputs to the clock
--! @details The keys and the switches of the board are not related to the
--! clock, so they must not be connected directly to the synchronous logic.
--! - rst_o is the reset of the design, active high. It is asserted
--!   asynchronously, as soon as rst_n_i = '0', and released synchronously,
--!   two clock cycles after rst_n_i = '1'.
--! - key_o(i) is a pulse that lasts one clock cycle for every press of the
--!   key i (the keys are active low). Releasing the key gives no pulse.
--! - sw_o are the switches synchronized to the clock.
--!
--! The keys and the switches pass through a chain of two flip-flops, so the
--! probability that a metastable value reaches the logic is very small
--! (Report Metastability of the Timing Analyzer gives its MTBF).

entity board_sync is
  port (
    clk_i   : in    std_logic;                     --! Clock, rising edge active
    rst_n_i : in    std_logic;                     --! Reset key (KEY3), active low
    key_n_i : in    std_logic_vector(2 downto 0);  --! Keys KEY2 to KEY0, active low
    sw_i    : in    std_logic_vector(9 downto 0);  --! Switches SW9 to SW0
    rst_o   : out   std_logic;                     --! Reset, active high, synchronous release
    key_o   : out   std_logic_vector(2 downto 0);  --! One-clock pulse for every key press
    sw_o    : out   std_logic_vector(9 downto 0)); --! Synchronized switches
end entity board_sync;

--! @brief Reset synchronizer, input synchronizers and edge detectors
--! @details The reset synchronizer has an asynchronous set and a chain of two
--! flip-flops, which is filled with '0' after the release. The keys are
--! inverted (pressed = '1'), pass through two flip-flops and a third
--! flip-flop remembers the previous value, so a rising edge of the
--! synchronized key is the key press.
--!
--! @par Metastability (Report Metastability)
--! The values are taken from Quartus Prime Lite 20.1 for the board design
--! sequential_multiplier_board (device 5CSEMA5F31C6, clock of 50 MHz, model
--! Slow 1100mV 85C, Synchronizer Identification = Forced If Asynchronous).
--!
--! | Quantity                             | Value                    |
--! | ------------------------------------ | ------------------------ |
--! | Synchronizer chains found            | 14                       |
--! | Shortest chain                       | 2 registers              |
--! | Chains without a calculated MTBF     | 0                        |
--! | Worst case available settling time   | 34.574 ns                |
--! | Worst-case MTBF of the design        | 1e+09 years              |
--! | Typical MTBF of the design           | 1e+09 years              |
--!
--! The 14 chains are the reset (1), the keys (3) and the switches (10), so
--! every asynchronous input of the board has its synchronizer. The MTBF is the
--! same in all four timing models. A metastable value has 34.574 ns to settle,
--! more than one clock period, because there is almost no logic after the
--! synchronizers. In the worst case every additional 100 ps increases the MTBF
--! 79.4 times, so two flip-flops are enough at 50 MHz and a third one is not
--! needed.

architecture arch of board_sync is

  --! Reset synchronizer, asynchronous set and synchronous release
  signal rst_reg : std_logic_vector(1 downto 0);
  --! First flip-flop of the key synchronizer (may be metastable)
  signal key_meta_reg : std_logic_vector(2 downto 0);
  --! Second flip-flop of the key synchronizer
  signal key_sync_reg : std_logic_vector(2 downto 0);
  --! Previous value of the synchronized key
  signal key_prev_reg : std_logic_vector(2 downto 0);
  --! First flip-flop of the switch synchronizer (may be metastable)
  signal sw_meta_reg : std_logic_vector(9 downto 0);
  --! Second flip-flop of the switch synchronizer
  signal sw_sync_reg : std_logic_vector(9 downto 0);

begin

  --! Asynchronous assertion and synchronous release of the reset
  reset_synchronizer : process(clk_i, rst_n_i) is
  begin

    if rst_n_i = '0' then
      rst_reg <= (others => '1');
    elsif rising_edge(clk_i) then
      rst_reg <= rst_reg(0) & '0';
    end if;

  end process reset_synchronizer;

  --! Two-flip-flop synchronizers of the keys and the switches, previous key value
  input_synchronizers : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      key_meta_reg <= not key_n_i;
      key_sync_reg <= key_meta_reg;
      key_prev_reg <= key_sync_reg;
      sw_meta_reg  <= sw_i;
      sw_sync_reg  <= sw_meta_reg;
    end if;

  end process input_synchronizers;

  -- Outputs
  rst_o <= rst_reg(1);
  key_o <= key_sync_reg and not key_prev_reg;
  sw_o  <= sw_sync_reg;

end architecture arch;
