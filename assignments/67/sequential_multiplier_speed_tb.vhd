-----------------------------------------------------------------------------
--
-- unit name:     SEQUENTIAL_MULTIPLIER_SPEED_TB
--
-- description:
--
--   This file implements a self-checking testbench of the pipelined
--   add-and-shift multiplier.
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
--! @brief Self-checking testbench of the pipelined add-and-shift multiplier

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

--! @brief Testbench of sequential_multiplier_speed
--! @details The testbench contains a scoreboard. Every operation accepted by
--! the multiplier (start_i = '1' and ready_o = '1' on a rising clock edge)
--! is stored together with the expected product a * b. Every time valid_o = '1'
--! the product on c_o is compared with the oldest stored one, and the latency
--! is checked. The testbench also checks that valid_o lasts one clock cycle
--! and that c_o holds its value between two results. Because the multiplier
--! accepts an operation in every clock cycle, up to 16 operations wait for
--! their results at the same time. The stimulus consists of
--! a reset with start_i = '1', all pairs of corner-case operands, random
--! operands with different start_i probabilities, and a reset in the middle
--! of an operation.

entity sequential_multiplier_speed_tb is
end entity sequential_multiplier_speed_tb;

--! @brief Testbench architecture
--! @details The simulation ends with the message TEST PASSED when no error
--! has been found.

architecture arch of sequential_multiplier_speed_tb is

  --! Multiplier component
  component sequential_multiplier_speed is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      a_i     : in    std_logic_vector(15 downto 0);
      b_i     : in    std_logic_vector(15 downto 0);
      ready_o : out   std_logic;
      c_o     : out   std_logic_vector(31 downto 0);
      valid_o : out   std_logic);
  end component sequential_multiplier_speed;

  --! Clock period (50 MHz)
  constant c_CLK_PERIOD : time := 20 ns;
  --! Expected distance in clock edges between the edge that accepts the operation and the
  --! edge at which valid_o = '1' is sampled (latency_counter of the board shows one less: 15)
  constant c_LATENCY : natural := 16;
  --! Size of the scoreboard queue
  constant c_QUEUE_SIZE : natural := 64;

  --! Array of operands

  type t_operands is array (natural range <>) of std_logic_vector(15 downto 0);

  --! Corner-case operands
  constant c_CORNERS : t_operands(0 to 7) :=
  (
    x"0000",
    x"0001",
    x"0002",
    x"8000",
    x"AAAA",
    x"5555",
    x"7FFF",
    x"FFFF"
  );

  --! Clock
  signal clk_s : std_logic;
  --! Reset
  signal rst_s : std_logic;
  --! Start request
  signal start_s : std_logic;
  --! Multiplicand
  signal a_s : std_logic_vector(15 downto 0);
  --! Multiplier
  signal b_s : std_logic_vector(15 downto 0);
  --! Multiplier is ready to accept an operation
  signal ready_s : std_logic;
  --! Product
  signal c_s : std_logic_vector(31 downto 0);
  --! Product is valid
  signal valid_s : std_logic;
  --! End of the simulation
  signal done_s : boolean;
  --! Number of errors found by the scoreboard
  signal errors_s : natural;
  --! Number of results checked by the scoreboard
  signal results_s : natural;
  --! Number of operations that wait for their result
  signal pending_s : natural;

begin

  --! Device under test
  dut : component sequential_multiplier_speed
    port map (
      clk_i   => clk_s,
      rst_i   => rst_s,
      start_i => start_s,
      a_i     => a_s,
      b_i     => b_s,
      ready_o => ready_s,
      c_o     => c_s,
      valid_o => valid_s);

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

  --! Scoreboard: checks every result of the multiplier
  scoreboard : process is

    type t_products is array (0 to c_QUEUE_SIZE - 1) of unsigned(31 downto 0);

    type t_cycles is array (0 to c_QUEUE_SIZE - 1) of natural;

    variable expected_v : t_products;
    variable accepted_v : t_cycles;
    variable head_v     : natural;
    variable tail_v     : natural;
    variable count_v    : natural;
    variable cycle_v    : natural;
    variable errors_v   : natural;
    variable results_v  : natural;
    variable have_c_v   : boolean;
    variable rst_prev_v : boolean;
    variable c_last_v   : std_logic_vector(31 downto 0);

  begin

    head_v     := 0;
    tail_v     := 0;
    count_v    := 0;
    cycle_v    := 0;
    errors_v   := 0;
    results_v  := 0;
    have_c_v   := false;
    rst_prev_v := false;

    loop

      wait until rising_edge(clk_s);
      cycle_v := cycle_v + 1;

      if rst_s = '1' then
        -- Reset removes all operations in progress
        head_v     := 0;
        tail_v     := 0;
        count_v    := 0;
        have_c_v   := false;
        rst_prev_v := true;
        -- No operation can be accepted during reset
        if ready_s /= '0' then
          report "ready_o must be '0' during reset"
            severity error;
          errors_v := errors_v + 1;
        end if;
      else
        if rst_prev_v then
          if valid_s /= '0' or ready_s /= '1' then
            report "After reset valid_o must be '0' and ready_o must be '1'"
              severity error;
            errors_v := errors_v + 1;
          end if;
          rst_prev_v := false;
        end if;

        if valid_s = '1' then
          if count_v = 0 then
            report "valid_o = '1' without an accepted operation"
              severity error;
            errors_v := errors_v + 1;
          else
            if unsigned(c_s) /= expected_v(head_v) then
              report "Wrong product: c_o = " & to_hstring(c_s) &
                     ", expected " & to_hstring(expected_v(head_v))
                severity error;
              errors_v := errors_v + 1;
            end if;
            if cycle_v - accepted_v(head_v) /= c_LATENCY then
              report "Wrong latency: " & integer'image(cycle_v - accepted_v(head_v)) &
                     " clock cycles, expected " & integer'image(c_LATENCY)
                severity error;
              errors_v := errors_v + 1;
            end if;
            head_v    := (head_v + 1) mod c_QUEUE_SIZE;
            count_v   := count_v - 1;
            results_v := results_v + 1;
          end if;
          c_last_v := c_s;
          have_c_v := true;
        elsif valid_s = '0' then
          if have_c_v and c_s /= c_last_v then
            report "c_o changed while valid_o = '0'"
              severity error;
            errors_v := errors_v + 1;
          end if;
        else
          report "valid_o is not '0' or '1'"
            severity error;
          errors_v := errors_v + 1;
        end if;

        if ready_s /= '1' then
          report "ready_o must always be '1' in the pipelined multiplier"
            severity error;
          errors_v := errors_v + 1;
        end if;

        if start_s = '1' and ready_s = '1' then
          if count_v = c_QUEUE_SIZE then
            report "Scoreboard queue is full"
              severity failure;
          end if;
          expected_v(tail_v) := unsigned(a_s) * unsigned(b_s);
          accepted_v(tail_v) := cycle_v;
          tail_v             := (tail_v + 1) mod c_QUEUE_SIZE;
          count_v            := count_v + 1;
        end if;
      end if;

      errors_s  <= errors_v;
      results_s <= results_v;
      pending_s <= count_v;

    end loop;

  end process scoreboard;

  --! Stimulus
  stimulus : process is

    variable seed1_v : positive;
    variable seed2_v : positive;
    variable rand_v  : real;
    variable wait_v  : natural;

    -- Drives new random operands

    procedure random_operands is
    begin

      uniform(seed1_v, seed2_v, rand_v);
      a_s <= std_logic_vector(to_unsigned(integer(floor(rand_v * 65536.0)), 16));
      uniform(seed1_v, seed2_v, rand_v);
      b_s <= std_logic_vector(to_unsigned(integer(floor(rand_v * 65536.0)), 16));

    end procedure random_operands;

    -- Random operands in every clock cycle, start_s = '1' with probability prob

    procedure random_run (
      cycles : in natural;
      prob   : in real
    ) is
    begin

      for i in 1 to cycles loop

        wait until falling_edge(clk_s);
        uniform(seed1_v, seed2_v, rand_v);

        if rand_v < prob then
          start_s <= '1';
        else
          start_s <= '0';
        end if;

        random_operands;

      end loop;

    end procedure random_run;

    -- Waits until the multiplier accepts the operation on the bus

    procedure wait_accept is
    begin

      wait_v := 0;

      loop

        wait until rising_edge(clk_s);
        exit when ready_s = '1';
        wait_v := wait_v + 1;
        assert wait_v < 1000
          report "ready_o is stuck at '0'"
          severity failure;

      end loop;

    end procedure wait_accept;

  begin

    seed1_v := 12345;
    seed2_v := 67890;

    -- Test 1: reset has priority over start_i
    rst_s   <= '1';
    start_s <= '1';
    a_s     <= x"1234";
    b_s     <= x"5678";
    wait until rising_edge(clk_s);
    wait until rising_edge(clk_s);
    wait until rising_edge(clk_s);
    wait until falling_edge(clk_s);
    rst_s   <= '0';
    start_s <= '0';
    wait until rising_edge(clk_s);
    wait until rising_edge(clk_s);
    wait until rising_edge(clk_s);

    -- Test 2: all pairs of corner-case operands, one after another
    for i in c_CORNERS'range loop

      for j in c_CORNERS'range loop

        wait until falling_edge(clk_s);
        a_s     <= c_CORNERS(i);
        b_s     <= c_CORNERS(j);
        start_s <= '1';
        wait_accept;

      end loop;

    end loop;

    wait until falling_edge(clk_s);
    start_s <= '0';

    -- Test 3: random operands, start_i always '1', then 90 %, 50 % and 10 %
    random_run(2000, 1.0);
    random_run(300, 0.9);
    random_run(2000, 0.5);
    random_run(3000, 0.1);

    -- Test 4: reset in the middle of an operation, then normal operation
    random_run(25, 1.0);
    wait until falling_edge(clk_s);
    rst_s   <= '1';
    start_s <= '0';
    wait until falling_edge(clk_s);
    wait until falling_edge(clk_s);
    rst_s   <= '0';
    random_run(500, 1.0);

    -- Wait for the last results
    wait until falling_edge(clk_s);
    start_s <= '0';
    wait for 100 * c_CLK_PERIOD;

    assert pending_s = 0
      report "Some operations did not produce a result"
      severity error;
    assert results_s >= 200
      report "Too few results were checked"
      severity error;

    if errors_s = 0 and pending_s = 0 and results_s >= 200 then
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
