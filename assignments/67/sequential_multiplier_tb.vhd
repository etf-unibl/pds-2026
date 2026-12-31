-----------------------------------------------------------------------------
--
-- unit name:     SEQUENTIAL_MULTIPLIER_TB
--
-- description:
--
--   This file implements a self-checking testbench that verifies all three
--   realizations of the add-and-shift multiplier against an independent
--   reference model.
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
--! @brief Self-checking testbench of the three multiplier realizations

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Testbench of sequential_multiplier_basic, _area and _speed
--! @details All three realizations get the same inputs (rst, start, a, b)
--! at the same time. They do not accept operations in the same clock
--! periods (_speed in every clock period, _basic and _area only when
--! ready_o = '1'), so every realization has its own checker. On every
--! rising clock edge the checker:
--! - stores the expected product a * b of an accepted operation
--!   (start_i = '1' and ready_o = '1', not in reset) in its own queue; the
--!   reference model is the multiplication operator of numeric_std, which
--!   does not use the add-and-shift algorithm;
--! - when valid_o = '1', compares c_o with the oldest stored product, so the
--!   order of the results is checked as well;
--! - when valid_o = '0', checks that c_o keeps its value;
--! - reports a result without an accepted operation and a result that takes
--!   more than c_MAX_LATENCY clock periods;
--! - on reset discards the operations that wait for a result (the
--!   realizations discard them as well).
--!
--! The reported latency is counted from the clock edge that accepts the
--! operation to the clock edge after which valid_o = '1'.
--!
--! Stimulus: reset with start = '1', all pairs of corner-case operands given
--! one after another (start stays '1', the next pair is given as soon as all
--! three realizations have accepted the current one), random operands that
--! change in every clock period with start = '1' all the time (back-to-back
--! operations), random operands with random gaps, and a reset during an
--! operation. At the end start = '0' and the checkers must have no operation
--! without a result. Errors are reported with severity error. The
--! simulation stops by itself after less than 1 ms.

entity sequential_multiplier_tb is
end entity sequential_multiplier_tb;

--! @brief Testbench architecture with three devices under test and three checkers

architecture arch of sequential_multiplier_tb is

  --! Clock period (50 MHz)
  constant c_T : time := 20 ns;
  --! Number of devices under test
  constant c_DUTS : natural := 3;
  --! Size of the queue of the expected products
  constant c_QUEUE : natural := 64;
  --! Longest allowed latency in clock periods (with margin)
  constant c_MAX_LATENCY : natural := 40;
  --! Number of clock periods with back-to-back random operations
  constant c_N_BACK : natural := 6000;
  --! Number of clock periods with random gaps
  constant c_N_GAPS : natural := 6000;

  --! Basic realization
  component sequential_multiplier_basic is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      a_i     : in    std_logic_vector(15 downto 0);
      b_i     : in    std_logic_vector(15 downto 0);
      ready_o : out   std_logic;
      c_o     : out   std_logic_vector(31 downto 0);
      valid_o : out   std_logic);
  end component sequential_multiplier_basic;

  --! Area-optimized realization
  component sequential_multiplier_area is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      a_i     : in    std_logic_vector(15 downto 0);
      b_i     : in    std_logic_vector(15 downto 0);
      ready_o : out   std_logic;
      c_o     : out   std_logic_vector(31 downto 0);
      valid_o : out   std_logic);
  end component sequential_multiplier_area;

  --! Speed-optimized (pipelined) realization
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

  --! Products of the three realizations

  type t_products is array (0 to c_DUTS - 1) of std_logic_vector(31 downto 0);

  --! Counters of the three checkers

  type t_counters is array (0 to c_DUTS - 1) of natural;

  --! Names of the realizations in the messages

  type t_names is array (0 to c_DUTS - 1) of string(1 to 5);

  --! Queue of expected products

  type t_queue is array (0 to c_QUEUE - 1) of unsigned(31 downto 0);

  --! Queue of the clock periods in which the operations were accepted

  type t_times is array (0 to c_QUEUE - 1) of natural;

  --! Corner-case operands

  type t_corners is array (natural range <>) of std_logic_vector(15 downto 0);

  --! Names used in the messages
  constant c_NAMES : t_names := ("basic", "area ", "speed");

  --! Corner-case operands: zero, one, two, one high bit, patterns, maximum
  constant c_CORNERS : t_corners :=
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

  signal clk_s   : std_logic;                         --! clock
  signal rst_s   : std_logic;                         --! synchronous reset
  signal start_s : std_logic;                         --! start request
  signal a_s     : std_logic_vector(15 downto 0);     --! multiplicand
  signal b_s     : std_logic_vector(15 downto 0);     --! multiplier
  signal ready_s : std_logic_vector(0 to c_DUTS - 1); --! ready_o of the realizations
  signal valid_s : std_logic_vector(0 to c_DUTS - 1); --! valid_o of the realizations
  signal c_s     : t_products;                        --! c_o of the realizations
  signal done_s  : boolean;                           --! end of the simulation
  signal cycle_s : natural;                           --! number of the clock period
  signal acc_s   : t_counters;                        --! accepted operations
  signal res_s   : t_counters;                        --! checked results
  signal err_s   : t_counters;                        --! errors found
  signal pend_s  : t_counters;                        --! operations without a result
  signal lat_s   : t_counters;                        --! latency of the last result
  signal disc_s  : t_counters;                        --! operations discarded by a reset

begin

  --! Device under test 0: basic realization
  dut_basic : component sequential_multiplier_basic
    port map (
      clk_i   => clk_s,
      rst_i   => rst_s,
      start_i => start_s,
      a_i     => a_s,
      b_i     => b_s,
      ready_o => ready_s(0),
      c_o     => c_s(0),
      valid_o => valid_s(0));

  --! Device under test 1: area-optimized realization
  dut_area : component sequential_multiplier_area
    port map (
      clk_i   => clk_s,
      rst_i   => rst_s,
      start_i => start_s,
      a_i     => a_s,
      b_i     => b_s,
      ready_o => ready_s(1),
      c_o     => c_s(1),
      valid_o => valid_s(1));

  --! Device under test 2: speed-optimized realization
  dut_speed : component sequential_multiplier_speed
    port map (
      clk_i   => clk_s,
      rst_i   => rst_s,
      start_i => start_s,
      a_i     => a_s,
      b_i     => b_s,
      ready_o => ready_s(2),
      c_o     => c_s(2),
      valid_o => valid_s(2));

  --! Clock generator, stops when the test is done
  clock_gen : process is
  begin

    clk_s   <= '0';
    cycle_s <= 0;

    while not done_s loop

      wait for c_T / 2;
      clk_s   <= '1';
      cycle_s <= cycle_s + 1;
      wait for c_T / 2;
      clk_s   <= '0';

    end loop;

    wait;

  end process clock_gen;

  --! One checker (scoreboard) for every realization

  checkers : for k in 0 to c_DUTS - 1 generate

    --! Checker of the realization k, works on the rising clock edges
    checker : process is

      variable v_queue    : t_queue;
      variable v_times    : t_times;
      variable v_wr       : natural;
      variable v_rd       : natural;
      variable v_count    : natural;
      variable v_acc      : natural;
      variable v_res      : natural;
      variable v_err      : natural;
      variable v_last_c   : std_logic_vector(31 downto 0);
      variable v_rst_prev : boolean;
      variable v_lat      : natural;
      variable v_disc     : natural;

    begin

      v_wr       := 0;
      v_rd       := 0;
      v_count    := 0;
      v_acc      := 0;
      v_res      := 0;
      v_err      := 0;
      v_rst_prev := true;
      v_lat      := 0;
      v_disc     := 0;
      v_last_c   := (others => '0');

      while not done_s loop

        -- The values read here are the values before the edge, the same
        -- values that the realization samples on this edge.
        wait until rising_edge(clk_s);

        -- 1. Result
        if valid_s(k) = '1' and not v_rst_prev then
          if v_count = 0 then
            v_err := v_err + 1;
            report c_NAMES(k) & ": valid_o = '1' without an accepted operation"
              severity error;
          else
            if unsigned(c_s(k)) /= v_queue(v_rd) then
              v_err := v_err + 1;
              report c_NAMES(k) & ": wrong product, expected " &
                     to_hstring(v_queue(v_rd)) & ", got " & to_hstring(c_s(k))
                severity error;
            end if;
            v_lat   := cycle_s - v_times(v_rd) - 1;
            v_rd    := (v_rd + 1) mod c_QUEUE;
            v_count := v_count - 1;
            v_res   := v_res + 1;
          end if;
        elsif valid_s(k) = '0' and not v_rst_prev then
          if c_s(k) /= v_last_c then
            v_err := v_err + 1;
            report c_NAMES(k) & ": c_o changed while valid_o = '0'"
              severity error;
          end if;
        end if;

        v_last_c := c_s(k);

        -- 2. Oldest operation waits too long
        if v_count > 0 then
          if cycle_s - v_times(v_rd) > c_MAX_LATENCY then
            v_err   := v_err + 1;
            report c_NAMES(k) & ": no result after " &
                   integer'image(c_MAX_LATENCY) & " clock periods"
              severity error;
            v_rd    := (v_rd + 1) mod c_QUEUE;
            v_count := v_count - 1;
          end if;
        end if;

        -- 3. Reset discards all operations, otherwise accept a new one
        if rst_s = '1' then
          v_disc     := v_disc + v_count;
          v_wr       := 0;
          v_rd       := 0;
          v_count    := 0;
          v_rst_prev := true;
        else
          v_rst_prev := false;
          if start_s = '1' and ready_s(k) = '1' then
            -- reference model: multiplication operator of numeric_std
            v_queue(v_wr) := unsigned(a_s) * unsigned(b_s);
            v_times(v_wr) := cycle_s;
            v_wr          := (v_wr + 1) mod c_QUEUE;
            v_count       := v_count + 1;
            v_acc         := v_acc + 1;
          end if;
        end if;

        acc_s(k)  <= v_acc;
        res_s(k)  <= v_res;
        err_s(k)  <= v_err;
        pend_s(k) <= v_count;
        lat_s(k)  <= v_lat;
        disc_s(k) <= v_disc;

      end loop;

      wait;

    end process checker;

  end generate checkers;

  --! Stimulus and final report
  stimulus : process is

    variable v_rnd     : unsigned(31 downto 0);
    variable v_guard   : natural;
    variable v_all_rdy : boolean;
    variable v_errors  : natural;

  begin

    done_s  <= false;
    rst_s   <= '1';
    start_s <= '1';
    a_s     <= x"1234";
    b_s     <= x"5678";
    v_rnd   := x"2545F491";

    -- Reset for 3 clock periods, start = '1' must be ignored
    for i in 1 to 3 loop

      wait until rising_edge(clk_s);

    end loop;

    rst_s <= '0';

    -- All pairs of corner-case operands, one after another: start stays '1'
    -- and the next pair is given after all three realizations accepted it
    for i in c_CORNERS'range loop

      for j in c_CORNERS'range loop

        a_s     <= c_CORNERS(i);
        b_s     <= c_CORNERS(j);
        start_s <= '1';
        v_guard := 0;

        loop

          wait until rising_edge(clk_s);
          v_all_rdy := ready_s = "111";
          exit when v_all_rdy;
          v_guard   := v_guard + 1;
          assert v_guard < 100
            report "realizations are never ready at the same time"
            severity failure;

        end loop;

      end loop;

    end loop;

    -- Back-to-back random operations: start = '1', new operands every clock
    for i in 1 to c_N_BACK loop

      v_rnd   := v_rnd xor shift_left(v_rnd, 13);
      v_rnd   := v_rnd xor shift_right(v_rnd, 17);
      v_rnd   := v_rnd xor shift_left(v_rnd, 5);
      a_s     <= std_logic_vector(v_rnd(31 downto 16));
      b_s     <= std_logic_vector(v_rnd(15 downto 0));
      start_s <= '1';
      wait until rising_edge(clk_s);

    end loop;

    -- Random operands with random gaps (start = '1' with probability 1/4)
    for i in 1 to c_N_GAPS loop

      v_rnd := v_rnd xor shift_left(v_rnd, 13);
      v_rnd := v_rnd xor shift_right(v_rnd, 17);
      v_rnd := v_rnd xor shift_left(v_rnd, 5);
      a_s   <= std_logic_vector(v_rnd(31 downto 16));
      b_s   <= std_logic_vector(v_rnd(15 downto 0));

      if v_rnd(3 downto 2) = "00" then
        start_s <= '1';
      else
        start_s <= '0';
      end if;

      wait until rising_edge(clk_s);

    end loop;

    -- Reset during an operation: start one operation in all realizations,
    -- reset after 7 clock periods, then one more operation
    a_s     <= x"FFFF";
    b_s     <= x"FFFF";
    start_s <= '1';
    v_guard := 0;

    loop

      wait until rising_edge(clk_s);
      v_all_rdy := ready_s = "111";
      exit when v_all_rdy;
      v_guard   := v_guard + 1;
      assert v_guard < 100
        report "realizations are never ready at the same time"
        severity failure;

    end loop;

    start_s <= '0';

    for i in 1 to 7 loop

      wait until rising_edge(clk_s);

    end loop;

    rst_s   <= '1';
    wait until rising_edge(clk_s);
    rst_s   <= '0';
    wait until rising_edge(clk_s);
    a_s     <= x"ABCD";
    b_s     <= x"1357";
    start_s <= '1';
    wait until rising_edge(clk_s);
    start_s <= '0';

    -- Wait for the last results
    for i in 1 to c_MAX_LATENCY + 5 loop

      wait until rising_edge(clk_s);

    end loop;

    -- Final report
    v_errors := 0;

    for k in 0 to c_DUTS - 1 loop

      report c_NAMES(k) & ": accepted " & integer'image(acc_s(k)) &
             ", checked " & integer'image(res_s(k)) &
             ", discarded by reset " & integer'image(disc_s(k)) &
             ", errors " & integer'image(err_s(k)) &
             ", latency " & integer'image(lat_s(k)) & " clock periods";
      assert acc_s(k) = res_s(k) + disc_s(k) + pend_s(k)
        report c_NAMES(k) & ": accepted operations are not all accounted for"
        severity error;
      assert pend_s(k) = 0
        report c_NAMES(k) & ": " & integer'image(pend_s(k)) &
               " operations without a result"
        severity error;
      assert res_s(k) > 0
        report c_NAMES(k) & ": no result was checked"
        severity error;
      v_errors := v_errors + err_s(k) + pend_s(k);

    end loop;

    if v_errors = 0 then
      report "TEST PASSED";
    else
      report "TEST FAILED, errors: " & integer'image(v_errors)
        severity error;
    end if;

    done_s <= true;
    wait;

  end process stimulus;

end architecture arch;
