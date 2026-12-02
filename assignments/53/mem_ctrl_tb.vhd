-----------------------------------------------------------------------------
--
-- unit name:     mem_ctrl_tb
--
-- description:
--
--   Self-checking testbench for the memory access controller. It applies
--   the inputs on the falling edge of the clock and checks the outputs
--   before and after the rising edge, for all transitions of the state
--   machine and for the critical cases.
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

library ieee;
use ieee.std_logic_1164.all;

-- Testbench for the memory access controller.

entity mem_ctrl_tb is
end entity mem_ctrl_tb;

-- Self-checking testbench architecture.
-- The process stimuli_verifier applies the inputs in the order that leads
-- the controller through all states. After every step it compares the
-- outputs with the expected values and counts the failed checks.

architecture arch of mem_ctrl_tb is

  component mem_ctrl is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      mem_i   : in    std_logic;
      rw_i    : in    std_logic;
      burst_i : in    std_logic;
      oe_o    : out   std_logic;
      we_o    : out   std_logic;
      we_me_o : out   std_logic);
  end component mem_ctrl;

  signal clk_test   : std_logic; -- Clock signal
  signal test_rst   : std_logic; -- Reset signal
  signal test_mem   : std_logic; -- Memory enable signal
  signal test_rw    : std_logic; -- Read '1' or write '0'
  signal test_burst : std_logic; -- Single read '0' or burst read '1'
  signal test_oe    : std_logic; -- Read output
  signal test_we    : std_logic; -- Moore write output
  signal test_we_me : std_logic; -- Mealy write output

  constant c_T    : time := 20 ns; -- Clock period
  signal   finish : boolean;       -- Stops the clock when the test is finished

begin

  -- Instanca mem_ctrl
  uut : component mem_ctrl
    port map (
      clk_i   => clk_test,
      rst_i   => test_rst,
      mem_i   => test_mem,
      rw_i    => test_rw,
      burst_i => test_burst,
      oe_o    => test_oe,
      we_o    => test_we,
      we_me_o => test_we_me);

  -- Clock generator
  clk_gen : process is
  begin

    while finish = false loop

      clk_test <= '0';
      wait for c_T / 2;
      clk_test <= '1';
      wait for c_T / 2;

    end loop;

    wait;

  end process clk_gen;

  -- Stimuli and verification process.
  stimuli_verifier : process is

    variable errors : integer; -- number of failed checks

    -- Sets the inputs on the falling edge and checks the outputs before
    -- and after the next rising edge.
    -- The inputs and the outputs are the vectors (burst, rw, mem) and
    -- (we_me, we, oe)

    procedure step (
      inputs          : std_logic_vector(2 downto 0);
      expected_before : std_logic_vector(2 downto 0);
      expected_after  : std_logic_vector(2 downto 0)
    ) is

    begin

      -- writing the inputs on the falling edge
      wait until falling_edge(clk_test);
      test_burst <= inputs(2);
      test_rw    <= inputs(1);
      test_mem   <= inputs(0);
      wait for c_T / 4;        -- waiting for the input to settle

      -- check
      assert (test_we_me & test_we & test_oe) = expected_before
        report "Before rising edge: outputs => " & to_string(test_we_me & test_we & test_oe) &
               ", expected => " & to_string(expected_before)
        severity error;

      if (test_we_me & test_we & test_oe) /= expected_before then
        errors := errors + 1;
      end if;

      -- check of the outputs after the rising edge of the clock
      wait until rising_edge(clk_test);
      wait for c_T / 4;        -- waiting for the outputs to settle

      assert (test_we_me & test_we & test_oe) = expected_after
        report "After rising edge: outputs => " & to_string(test_we_me & test_we & test_oe) &
               ", expected => " & to_string(expected_after)
        severity error;

      if (test_we_me & test_we & test_oe) /= expected_after then
        errors := errors + 1;
      end if;

    end procedure step;

  begin

    errors := 0;

    -- reset takes the controller to idle
    test_rst <= '1';
    step("000", "000", "000");
    test_rst <= '0';

    -- transitions from state to state:
    -- idle -> idle
    step("000", "000", "000");

    -- idle -> read1 (burst read)
    step("111", "000", "001");

    -- read1 -> read2 (the input is not used, it is changed on purpose)
    step("101", "001", "001");

    -- read2 -> read3 (the input is not used)
    step("001", "001", "001");

    -- read3 -> read4 (the input is not used)
    step("000", "001", "001");

    -- read4 -> idle (the input is not used)
    step("100", "001", "000");

    -- idle -> write
    step("001", "100", "010");

    -- write -> idle (the input is not used)
    step("111", "010", "000");

    -- idle -> read4 (single read, one clock cycle)
    step("011", "000", "001");

    -- read4 -> idle (the input is not used)
    step("111", "001", "000");

    -- critical cases:
    -- reset in the middle of a burst read
    step("111", "000", "001");
    step("111", "001", "001");

    test_rst <= '1';
    step("000", "000", "000");
    test_rst <= '0';

    -- idle after the reset, it has to stay in idle
    step("000", "000", "000");

    -- Mealy output: the write request stays on the inputs when the
    -- controller returns to idle, so we_me is high again
    -- idle -> write
    step("101", "100", "010");
    -- write -> idle
    step("101", "010", "100");

    if errors /= 0 then
      report "Test failed! Errors: " & to_string(errors)
        severity error;
    else
      report "Test passed!"
        severity note;
    end if;

    finish <= true;
    wait;

  end process stimuli_verifier;

end architecture arch;
