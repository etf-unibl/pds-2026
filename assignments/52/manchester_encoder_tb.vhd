-----------------------------------------------------------------------------
--
-- unit name:     manchester_encoder_tb
--
-- description:
--
--   Implements a self-checking testbench with a 10 ns clock period.
--   Checks valid and invalid inputs, consecutive bits, transmission
--   restart and asynchronous reset using assertions on the encoded
--   output. Clock generation stops after the tests are complete.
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

--! @file manchester_encoder_tb.vhd
--! @brief Self-checking testbench for the Manchester encoder.

library ieee;
use ieee.std_logic_1164.all;

--! @brief Self-checking simulation of the Manchester encoder.

entity manchester_encoder_tb is
end entity manchester_encoder_tb;

--! @brief Test stimulus, clock generation and output assertions.

architecture arch of manchester_encoder_tb is

  --! Simulated clock with a 10 ns period.
  signal clk_i : std_logic;
  --! Asynchronous reset stimulus.
  signal rst_i : std_logic;
  --! Input validity stimulus.
  signal v_i : std_logic;
  --! Serial input stimulus.
  signal d_i : std_logic;
  --! Observed encoder output.
  signal y_o : std_logic;
  --! Stops clock generation after testing.
  signal done : boolean;

  --! Interface of the design under test.
  component manchester_encoder is
    port (
      clk_i : in    std_logic;
      rst_i : in    std_logic;
      v_i   : in    std_logic;
      d_i   : in    std_logic;
      y_o   : out   std_logic);
  end component manchester_encoder;

begin

  --! Manchester encoder under test.
  dut : component manchester_encoder
    port map (
      clk_i => clk_i,
      rst_i => rst_i,
      v_i   => v_i,
      d_i   => d_i,
      y_o   => y_o);

  --! Generates the clock without declaration-time initialization.
  clock_gen : process is
  begin

    clk_i <= '0';
    wait for 5 ns;

    while not done loop

      clk_i <= '1';
      wait for 5 ns;
      clk_i <= '0';
      wait for 5 ns;

    end loop;

    wait;

  end process clock_gen;

  --! Applies test sequences and checks expected output values.
  stimulus : process is

    --! Checks one encoded half-bit after a rising edge.

    procedure check_half (
      expected : std_logic;
      msg      : string
    ) is
    begin

      wait until rising_edge(clk_i);
      wait for 1 ns;
      assert y_o = expected
        report msg & ": expected " & std_logic'image(expected)
               & ", got " & std_logic'image(y_o)
        severity failure;

    end procedure check_half;

    --! Drives a valid bit and checks both encoded halves.

    procedure send_bit (
      value : std_logic
    ) is
    begin

      wait until falling_edge(clk_i);
      v_i <= '1';
      d_i <= value;
      check_half(value, "First half of bit");
      check_half(not value, "Second half of bit");

    end procedure send_bit;

    --! Drives invalid data and checks two zero output cycles.

    procedure send_idle (
      value : std_logic
    ) is
    begin

      wait until falling_edge(clk_i);
      v_i <= '0';
      d_i <= value;
      check_half('0', "Idle first half");
      check_half('0', "Idle second half");

    end procedure send_idle;

  begin

    -- Initial asynchronous reset, before the first clock edge.
    done  <= false;
    v_i   <= '0';
    d_i   <= '0';
    rst_i <= '1';
    wait for 2 ns;
    assert y_o = '0'
      report "Initial reset failed"
      severity failure;
    rst_i <= '0';
    check_half('0', "Idle after reset");

    -- Invalid data must not produce any output pulses.
    send_idle('0');
    send_idle('1');

    -- Continuous transmission: 10 01 10 10 01 01.
    -- Covers all four transitions between consecutive data bits.
    send_bit('1');
    send_bit('0');
    send_bit('1');
    send_bit('1');
    send_bit('0');
    send_bit('0');

    -- Stop and restart transmission.
    send_idle('1');
    send_idle('0');
    send_bit('0');
    send_bit('1');
    send_idle('0');

    -- Assert reset during a high output, between rising edges.
    wait until falling_edge(clk_i);
    v_i   <= '1';
    d_i   <= '1';
    check_half('1', "Before asynchronous reset");
    wait for 1 ns;
    rst_i <= '1';
    wait for 1 ns;
    assert y_o = '0'
      report "Asynchronous reset did not clear output"
      severity failure;
    v_i   <= '0';
    check_half('0', "Reset held active");
    wait until falling_edge(clk_i);
    rst_i <= '0';
    check_half('0', "Idle after second reset");
    send_bit('1');
    send_idle('0');

    report "PASS: All Manchester encoder tests passed."
      severity note;
    done <= true;
    wait;

  end process stimulus;

end architecture arch;
