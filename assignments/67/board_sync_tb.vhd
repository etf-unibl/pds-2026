-----------------------------------------------------------------------------
--
-- unit name:     BOARD_SYNC_TB
--
-- description:
--
--   This file implements a self-checking testbench of board_sync.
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
--! @brief Self-checking testbench of board_sync

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;

--! @brief Testbench of board_sync
--! @details The testbench checks the asynchronous assertion and the
--! synchronous release of the reset, a one-clock pulse for every press of every
--! key (and no pulse when the key is released) and the delay of two clock
--! cycles of the switches.

entity board_sync_tb is
end entity board_sync_tb;

--! @brief Testbench architecture
--! @details The simulation ends with the message TEST PASSED when no error
--! has been found.

architecture arch of board_sync_tb is

  --! Synchronizer component
  component board_sync is
    port (
      clk_i   : in    std_logic;
      rst_n_i : in    std_logic;
      key_n_i : in    std_logic_vector(2 downto 0);
      sw_i    : in    std_logic_vector(9 downto 0);
      rst_o   : out   std_logic;
      key_o   : out   std_logic_vector(2 downto 0);
      sw_o    : out   std_logic_vector(9 downto 0));
  end component board_sync;

  --! Clock period (50 MHz)
  constant c_CLK_PERIOD : time := 20 ns;

  --! Clock
  signal clk_s : std_logic;
  --! Reset key
  signal rst_n_s : std_logic;
  --! Keys
  signal key_n_s : std_logic_vector(2 downto 0);
  --! Switches
  signal sw_s : std_logic_vector(9 downto 0);
  --! Synchronized reset
  signal rst_s : std_logic;
  --! Key pulses
  signal key_s : std_logic_vector(2 downto 0);
  --! Synchronized switches
  signal sw_o_s : std_logic_vector(9 downto 0);
  --! End of the simulation
  signal done_s : boolean;

begin

  --! Device under test
  dut : component board_sync
    port map (
      clk_i   => clk_s,
      rst_n_i => rst_n_s,
      key_n_i => key_n_s,
      sw_i    => sw_s,
      rst_o   => rst_s,
      key_o   => key_s,
      sw_o    => sw_o_s);

  --! Clock generator, stopped at the end of the simulation
  clock_generator : process is
  begin

    while not done_s loop

      clk_s <= '0';
      wait for c_CLK_PERIOD / 2;
      clk_s <= '1';
      wait for c_CLK_PERIOD / 2;

    end loop;

    wait;

  end process clock_generator;

  --! Stimulus and checks
  stimulus : process is

    variable errors_v : natural;
    variable pulse_v  : std_logic_vector(2 downto 0);

    -- Reports an error when the condition is false

    procedure check (
      cond : in boolean;
      msg  : in string
    ) is
    begin

      if not cond then
        report msg
          severity error;
        errors_v := errors_v + 1;
      end if;

    end procedure check;

    -- Waits for a number of falling clock edges

    procedure ticks (
      n : in natural
    ) is
    begin

      for i in 1 to n loop

        wait until falling_edge(clk_s);

      end loop;

    end procedure ticks;

    -- Releases the reset at a falling edge and checks the synchronous release

    procedure release_reset is
    begin

      wait until falling_edge(clk_s);
      rst_n_s <= '1';
      wait until rising_edge(clk_s);
      wait for 1 ns;
      check(rst_s = '1', "rst_o must stay '1' after the first clock edge of the release");
      wait until rising_edge(clk_s);
      wait for 1 ns;
      check(rst_s = '0', "rst_o must be '0' after the second clock edge of the release");

    end procedure release_reset;

  begin

    errors_v := 0;

    -- Test 1: the reset is asserted asynchronously before the first clock edge
    rst_n_s <= '0';
    key_n_s <= (others => '1');
    sw_s    <= (others => '0');
    wait for 1 ns;
    check(rst_s = '1', "rst_o must be '1' while rst_n_i = '0'");
    release_reset;

    -- Test 2: asynchronous assertion between two clock edges
    wait until rising_edge(clk_s);
    wait for 3 ns;
    rst_n_s <= '0';
    wait for 1 ns;
    check(rst_s = '1', "rst_o must be asserted without a clock edge");
    ticks(3);
    check(rst_s = '1', "rst_o must stay '1' while rst_n_i = '0'");
    release_reset;
    ticks(3);

    -- Test 3: one pulse for every press of every key, none on the release
    for k in 0 to 2 loop

      for n in 1 to 2 loop

        pulse_v    := (others => '0');
        pulse_v(k) := '1';

        wait until falling_edge(clk_s);
        key_n_s(k) <= '0';
        ticks(1);
        check(key_s = "000", "key_o must not change before the second flip-flop");
        ticks(1);
        check(key_s = pulse_v, "key_o must be '1' for the pressed key");
        ticks(1);
        check(key_s = "000", "key_o must last one clock cycle");
        ticks(4);
        check(key_s = "000", "key_o must stay '0' while the key is held");
        key_n_s(k) <= '1';
        ticks(5);
        check(key_s = "000", "the release of the key must not give a pulse");

      end loop;

    end loop;

    -- Test 4: the switches are delayed by two clock cycles
    wait until falling_edge(clk_s);
    sw_s <= "1010101010";
    ticks(1);
    check(sw_o_s = "0000000000", "sw_o must not change after one clock edge");
    ticks(1);
    check(sw_o_s = "1010101010", "sw_o must follow sw_i after two clock edges");
    sw_s <= "0101010101";
    ticks(2);
    check(sw_o_s = "0101010101", "sw_o must follow the new value");

    -- Test 5: the reset does not change the synchronized keys and switches
    wait until falling_edge(clk_s);
    rst_n_s <= '0';
    ticks(2);
    check(sw_o_s = "0101010101", "sw_o must not depend on the reset");
    release_reset;

    wait until falling_edge(clk_s);

    if errors_v = 0 then
      report "TEST PASSED"
        severity note;
    else
      report "TEST FAILED"
        severity failure;
    end if;

    done_s <= true;
    wait;

  end process stimulus;

end architecture arch;
