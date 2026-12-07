-----------------------------------------------------------------------------
--
-- unit name:     PREAMBLE_DETECTOR_TB
--
-- description:
--
--   This file implements a self-checking testbench for the preamble
--   detector, with a reference stream of input bits.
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

--! @file preamble_detector_tb.vhd
--! @brief self-checking testbench for the preamble detector

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;

--! @brief testbench for preamble_detector

entity preamble_detector_tb is
end entity preamble_detector_tb;

--! @brief Self-checking testbench
--! @details The procedure check_sequence applies a group of bits to the
--! serial input, one bit per clock period, and checks match_o after every
--! rising edge against a string of expected values. The groups are applied
--! as one continuous stream (without reset between them), and
--! together they cover all 18 transitions of the state diagram. The last
--! part of the stream is chosen so that any single wrong transition in the
--! design would change match_o somewhere in the test. The first
--! group ("1110101010") is the scenario that is also demonstrated on the
--! DE1-SoC board. At the end, the asynchronous reset is checked: it is
--! activated between two clock edges while the machine is in state s8, and
--! match_o must become '0' immediately, without a clock edge.

architecture arch of preamble_detector_tb is

  --! preamble detector component
  component preamble_detector is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      data_i  : in    std_logic;
      match_o : out   std_logic);
  end component preamble_detector;

  constant c_CLK_PERIOD : time := 20 ns; --! Clock period

  signal clk_s   : std_logic; --! Clock
  signal rst_s   : std_logic; --! Reset
  signal data_s  : std_logic; --! Serial input data
  signal match_s : std_logic; --! Detector output
  signal done_s  : boolean;   --! Stops the clock generator at the end of the test

begin

  --! Preamble detector under test
  dut : component preamble_detector
    port map (
      clk_i   => clk_s,
      rst_i   => rst_s,
      data_i  => data_s,
      match_o => match_s);

  --! Clock generator, stops when the test is done
  clock_generator : process is
  begin

    clk_s <= '0';
    wait for c_CLK_PERIOD / 2;

    while not done_s loop

      clk_s <= '1';
      wait for c_CLK_PERIOD / 2;
      clk_s <= '0';
      wait for c_CLK_PERIOD / 2;

    end loop;

    wait;

  end process clock_generator;

  --! Applies the input sequences and checks the output
  stimulus : process is

    variable errors_v : natural;

    --! Applies the bits of data one by one (from left to right) and checks
    --! that match_o after each rising edge equals the bit of expected

    procedure check_sequence (
      data     : std_logic_vector;
      expected : std_logic_vector
    ) is
    begin

      for i in 0 to data'length - 1 loop

        wait until falling_edge(clk_s);
        data_s <= data(data'left + i);
        wait until rising_edge(clk_s);
        wait for c_CLK_PERIOD / 4;

        if match_s /= expected(expected'left + i) then
          errors_v := errors_v + 1;
          report "Sequence " & to_string(data) & ", bit " & integer'image(i + 1) &
                 ": expected match_o = " & std_logic'image(expected(expected'left + i)) &
                 ", got " & std_logic'image(match_s)
            severity error;
        end if;

      end loop;

    end procedure check_sequence;

  begin

    errors_v := 0;
    done_s   <= false;

    -- Reset at the beginning
    rst_s  <= '1';
    data_s <= '0';
    wait for c_CLK_PERIOD;
    rst_s  <= '0';

    assert match_s = '0'
      report "match_o is not '0' after reset"
      severity error;

    -- Bits are applied as one continuous stream (no reset between the
    -- groups); each bit is applied after the falling edge and match_o is
    -- checked a quarter of a period after the rising edge

    -- task example: leading ones are not lost (board demo)
    check_sequence("1110101010",
                   "0000000001");

    -- task example: two non-overlapping detections
    check_sequence("1010101010101010",
                   "0000000100000001");

    -- s8 -> s0 on '0', then s0 stays in s0 on '0'
    check_sequence("00",
                   "00");

    -- sequence broken in s2 by '0'
    check_sequence("100",
                   "000");

    -- broken in s3 by '1', which starts a new sequence
    check_sequence("10110101010",
                   "00000000001");

    -- sequence broken in s4 by '0'
    check_sequence("10100",
                   "00000");

    -- broken in s5 by '1', which starts a new sequence
    check_sequence("1010110101010",
                   "0000000000001");

    -- sequence broken in s6 by '0'
    check_sequence("1010100",
                   "0000000");

    -- broken in s7 by '1', which starts a new sequence
    check_sequence("101010110101010",
                   "000000000000001");

    -- detection followed by '0'
    check_sequence("101010100",
                   "000000010");

    -- Additional stream: every single wrong transition in the state
    -- diagram changes match_o somewhere in this part of the test
    check_sequence("001010100010101001101",
                   "000000000000000000000");
    check_sequence("010101000101010010010",
                   "000010000000000000000");
    check_sequence("100010101001010010101",
                   "000000000000000000000");
    check_sequence("01000101010100101010",
                   "00100000000010000000");

    -- Asynchronous reset: start from s0 (short reset pulse), bring the
    -- machine to s8 with "10101010", then activate reset between two clock
    -- edges, while match_o is '1'
    wait until falling_edge(clk_s);
    rst_s <= '1';
    wait for c_CLK_PERIOD / 4;
    rst_s <= '0';

    check_sequence("10101010",
                   "00000001");

    rst_s <= '1';
    wait for 1 ns;

    if match_s /= '0' then
      errors_v := errors_v + 1;
      report "Asynchronous reset does not clear match_o without a clock edge"
        severity error;
    end if;

    wait until falling_edge(clk_s);
    rst_s <= '0';

    -- End of the test
    assert errors_v /= 0
      report "TEST PASSED: all sequences give the expected results"
      severity note;
    assert errors_v = 0
      report "TEST FAILED: number of errors = " & integer'image(errors_v)
      severity failure;

    done_s <= true;
    wait;

  end process stimulus;

end architecture arch;
