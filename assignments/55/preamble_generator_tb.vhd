-----------------------------------------------------------------------------
--
-- unit name:     PREAMBLE_GENERATOR_TB
--
-- description:
--
--   This file implements a self-checking testbench for the preamble
--   generator.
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
--! @brief Self-checking testbench for the preamble generator

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;

--! @brief Testbench for preamble_generator

entity preamble_generator_tb is
end entity preamble_generator_tb;

--! @brief Self-checking testbench
--! @details Inputs change away from the rising clock edge and the output is
--! checked a quarter of a period after it.

architecture arch of preamble_generator_tb is

  --! Preamble generator component
  component preamble_generator is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      data_o  : out   std_logic);
  end component preamble_generator;

  --! Clock period
  constant c_CLK_PERIOD : time := 20 ns;
  --! Expected sequence
  constant c_PREAMBLE : std_logic_vector(0 to 7) := "10101010";

  --! Clock
  signal clk_s : std_logic;
  --! Reset
  signal rst_s : std_logic;
  --! Start request
  signal start_s : std_logic;
  --! Generator output
  signal data_s : std_logic;
  --! Stops the clock at the end of the test
  signal done_s : boolean;

begin

  --! Generator under test
  dut : component preamble_generator
    port map (
      clk_i   => clk_s,
      rst_i   => rst_s,
      start_i => start_s,
      data_o  => data_s);

  --! Clock generator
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

  --! Applies the inputs and checks the output
  stimulus : process is

    variable errors_v : natural;

    -- Compares data_s with the expected value and counts errors

    procedure check_output (
      expected : std_logic;
      message  : string
    ) is
    begin

      if data_s /= expected then
        errors_v := errors_v + 1;
        report message & ": expected " & std_logic'image(expected) &
               ", got " & std_logic'image(data_s)
          severity error;
      end if;

    end procedure check_output;

    -- Checks that data_s stays '0' for the given number of clock cycles

    procedure check_idle (
      cycles  : positive;
      message : string
    ) is
    begin

      for i in 1 to cycles loop

        wait until rising_edge(clk_s);
        wait for c_CLK_PERIOD / 4;
        check_output('0', message);

      end loop;

    end procedure check_idle;

    -- Sets start_s low long enough to reach state s0, then sets it high

    procedure trigger is
    begin

      wait until falling_edge(clk_s);
      start_s <= '0';
      wait until falling_edge(clk_s);
      wait until falling_edge(clk_s);
      start_s <= '1';

    end procedure trigger;

    -- Checks all eight bits of a sequence that has just been started.
    -- Element i of start_values is applied to start_s after bit i has been
    -- checked. Element 7 is sampled on the clock edge that leaves state s8.

    procedure check_bits (
      start_values : std_logic_vector(0 to 7);
      message      : string
    ) is
    begin

      for i in c_PREAMBLE'range loop

        wait until rising_edge(clk_s);
        wait for c_CLK_PERIOD / 4;
        check_output(c_PREAMBLE(i), message & ", bit " & integer'image(i + 1));
        start_s <= start_values(i);

      end loop;

    end procedure check_bits;

    -- Starts a sequence and checks all eight bits

    procedure check_sequence (
      start_values : std_logic_vector(0 to 7);
      message      : string
    ) is
    begin

      trigger;
      check_bits(start_values, message);

    end procedure check_sequence;

  begin

    errors_v := 0;

    -- Test 1: reset has priority over start_s
    rst_s   <= '1';
    start_s <= '1';
    wait for 2 * c_CLK_PERIOD;
    check_output('0', "Test 1, output during reset");
    start_s <= '0';
    rst_s   <= '0';
    check_idle(3, "Test 1, idle after reset");

    -- Test 2: one sequence, then idle
    check_sequence("00000000", "Test 2");
    check_idle(4, "Test 2, idle after sequence");

    -- Test 3: start_s held high gives only one sequence
    check_sequence("11111111", "Test 3");
    check_idle(12, "Test 3, start held high");

    -- Test 4: a new rising edge of start_s gives a new sequence
    check_sequence("00000000", "Test 4");

    -- Test 5: changes of start_s during the sequence are ignored
    check_sequence("01010100", "Test 5");
    check_idle(4, "Test 5, idle after sequence");

    -- Test 6: asynchronous reset while data_s is '1' (third bit)
    trigger;

    for i in 0 to 2 loop

      wait until rising_edge(clk_s);
      wait for c_CLK_PERIOD / 4;
      check_output(c_PREAMBLE(i), "Test 6, before reset");
      start_s <= '0';

    end loop;

    rst_s <= '1';
    wait for 1 ns;
    check_output('0', "Test 6, asynchronous reset");
    check_idle(2, "Test 6, reset active");
    rst_s <= '0';
    check_idle(3, "Test 6, idle after reset");

    -- Test 7: normal operation after reset
    check_sequence("00000000", "Test 7");
    check_idle(2, "Test 7, idle after sequence");

    -- Test 8: shortest gap between sequences, without trigger. start_s is
    -- '0' only on the edge that leaves s8 and '1' again on the next edge,
    -- so every sequence starts immediately after the previous one
    check_sequence("00000000", "Test 8, sequence 1");

    for n in 2 to 4 loop

      wait until rising_edge(clk_s);
      wait for c_CLK_PERIOD / 4;
      check_output('0', "Test 8, edge that leaves s8");
      start_s <= '1';
      check_bits("00000000", "Test 8, sequence " & integer'image(n));

    end loop;

    check_idle(3, "Test 8, idle after sequences");

    -- Test 9: start_s stays '1' on the edge that leaves s8, so there is no
    -- new sequence until start_s falls to '0' and rises again
    check_sequence("00000001", "Test 9");
    check_idle(6, "Test 9, start held high");

    if errors_v = 0 then
      report "TEST PASSED"
        severity note;
    else
      report "TEST FAILED: number of errors = " & integer'image(errors_v)
        severity failure;
    end if;

    done_s <= true;
    wait;

  end process stimulus;

end architecture arch;
