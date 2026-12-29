-----------------------------------------------------------------------------
--
-- unit name:     board_sync
--
-- description:
--
--   Input synchronization from the DE1-SoC board: reset with asynchronous assert
--   and synchronous deassert, single-cycle button pulses, and synchronized
--   switches.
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
--! - key_o(i) is an active-high pulse that lasts one clock cycle for every
--!   press of the key i (the keys are active low). Releasing the key or
--!   holding it gives no further pulse.
--! - sw_o are the switches synchronized to the clock.
--!
--! The keys and the switches pass through a chain of two flip-flops, so the
--! probability that a metastable value reaches the logic is very small
--! (Report Metastability of the Timing Analyzer gives its MTBF).
--!
--! <b>Report Metastability of nonrestoring_divider_board</b> (Quartus 20.1, 50 MHz)
--! - 14 synchronizer chains are found: 10 switches, 3 keys and the reset key.
--! - The worst-case and typical MTBF are both reported as greater than 1 billion years, for every chain.
--! - The shortest chain has 2 registers and the worst available settling time is 34.377 ns (key_n_i[1]).
--! - The report assumes 6.25 million input transitions per second, far more than a hand-operated key or switch
--!   makes, so the real MTBF is even higher and two flip-flops are enough.
--! @image html 65_board_mtbf.png "Report Metastability of the board design" width=800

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
--! flip-flops, which is filled with '0' after the release. The keys stay
--! active low (pressed = '0') and pass through two flip-flops, and a third
--! flip-flop remembers the previous value, so a falling edge of the
--! synchronized key is the key press. The previous value is reset to '0'
--! ("pressed"), so a key held during the reset gives no pulse when the reset
--! is released.

architecture arch of board_sync is

  --! First flip-flop of the reset synchronizer
  signal rst_reg1 : std_logic;
  --! Second flip-flop of the reset synchronizer, the internal reset
  signal rst_reg2 : std_logic;

  --! First flip-flop of the key synchronizer (may be metastable)
  signal key_reg1 : std_logic_vector(2 downto 0);
  --! Second flip-flop of the key synchronizer
  signal key_reg2 : std_logic_vector(2 downto 0);
  --! Previous value of the synchronized key
  signal key_prev : std_logic_vector(2 downto 0);

  --! First flip-flop of the switch synchronizer (may be metastable)
  signal sw_reg1 : std_logic_vector(9 downto 0);
  --! Second flip-flop of the switch synchronizer
  signal sw_reg2 : std_logic_vector(9 downto 0);

begin

  --! Asynchronous assertion and synchronous release of the reset
  rst_proc : process(clk_i, rst_n_i) is
  begin

    if rst_n_i = '0' then
      rst_reg1 <= '1';
      rst_reg2 <= '1';
    elsif rising_edge(clk_i) then
      rst_reg1 <= '0';
      rst_reg2 <= rst_reg1;
    end if;

  end process rst_proc;

  --! Two-flip-flop synchronizer of the switches
  sw_proc : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      sw_reg1 <= sw_i;
      sw_reg2 <= sw_reg1;
    end if;

  end process sw_proc;

  --! Two-flip-flop synchronizer of the keys and previous key value
  key_proc : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      key_reg1 <= key_n_i;
      key_reg2 <= key_reg1;
      -- Synchronous reset to "pressed", so a key held through reset gives no pulse
      if rst_reg2 = '1' then
        key_prev <= (others => '0');
      else
        key_prev <= key_reg2;
      end if;
    end if;

  end process key_proc;

  -- Outputs
  rst_o <= rst_reg2;
  sw_o  <= sw_reg2;
  key_o <= key_prev and not key_reg2; -- Falling edge of the active-low key

end architecture arch;
