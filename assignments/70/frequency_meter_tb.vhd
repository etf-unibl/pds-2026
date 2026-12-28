-----------------------------------------------------------------------------
--
-- unit name:     frequency_meter_tb
--
-- description:
--
--   Self-checking testbench of the three frequency meter realizations.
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

--! @file frequency_meter_tb.vhd
--! @brief Self-checking testbench of the three frequency meter realizations

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

--! @brief Self-checking testbench of the three frequency meter realizations

entity frequency_meter_tb is
end entity frequency_meter_tb;

--! @brief Reference model, result checks and stimuli
--! @details The reference model follows the pseudocode of the task but uses
--! integer division instead of the long division of the designs. It puts the
--! expected results in a queue. Every realization must give the same results
--! in the same order, at the documented latency, and hold them until the next
--! one. The scoreboard observes the registered outputs before each rising edge,
--! so a result published on an edge is seen one clock later. The reference
--! model timestamps the measurement edge, one edge before divider acceptance.
--! @par Test cases
--! 1. Reset values; the first edge gives no result.
--! 2. Successive periods from 64 to 200, short and long periods in turn.
--! 3. Random periods and duty cycles, including one-clock pulses.
--! 4. Edges that are not aligned with the clock.
--! 5. Long periods up to 2**24 - 1.
--! 6. Longest period 2**24 - 1, one clock less, and a timeout with the
--!    signal low and high.
--! 7. Reset during a division and during a measurement.
--! @par Shortened counting
--! 2**24 clocks last 335 ms, more than the 10 ms allowed. In cases 5 and 6 the
--! period counter cnt of the designs is therefore moved forward with a VHDL-2008
--! force, together with the counter of the model. The test needs an internal
--! signal named cnt in every realization and assumes two synchronizer stages.

architecture arch of frequency_meter_tb is

  --! Tested realization: basic.
  component frequency_meter_basic is
    port (
      clk_i    : in    std_logic;
      rst_i    : in    std_logic;
      signal_i : in    std_logic;
      period_o : out   std_logic_vector(23 downto 0);
      freq_o   : out   std_logic_vector(19 downto 0);
      valid_o  : out   std_logic);
  end component frequency_meter_basic;

  --! Tested realization: area.
  component frequency_meter_area is
    port (
      clk_i    : in    std_logic;
      rst_i    : in    std_logic;
      signal_i : in    std_logic;
      period_o : out   std_logic_vector(23 downto 0);
      freq_o   : out   std_logic_vector(19 downto 0);
      valid_o  : out   std_logic);
  end component frequency_meter_area;

  --! Tested realization: speed.
  component frequency_meter_speed is
    port (
      clk_i    : in    std_logic;
      rst_i    : in    std_logic;
      signal_i : in    std_logic;
      period_o : out   std_logic_vector(23 downto 0);
      freq_o   : out   std_logic_vector(19 downto 0);
      valid_o  : out   std_logic);
  end component frequency_meter_speed;

  --! Clock period, 50 MHz.
  constant c_CLK_PERIOD : time := 20 ns;
  --! Reference frequency in hertz.
  constant c_REF_FREQ : natural := 50000000;
  --! Largest value of the 24-bit period counter.
  constant c_MAX_COUNT : natural := 2 ** 24 - 1;
  --! Number of places in the queue of expected results.
  constant c_QUEUE_SIZE : natural := 1024;

  --! Index of a realization: 0 basic, 1 area, 2 speed.

  subtype t_design is natural range 0 to 2;

  type t_period_vector is array (t_design) of std_logic_vector(23 downto 0);

  type t_freq_vector is array (t_design) of std_logic_vector(19 downto 0);

  type t_natural_vector is array (natural range <>) of natural;

  --! Expected pre-edge observation delays from the measurement event.
  --! Divider latency (32/26/27) + one request edge + one observation edge.
  constant c_RESULT_OBSERVE_DELAY : t_natural_vector(t_design) := (34, 28, 29);

  --! Clock.
  signal clk_tb : std_logic;
  --! Synchronous reset, active high.
  signal rst : std_logic;
  --! Measured signal.
  signal sig : std_logic;
  --! Periods given by the realizations.
  signal period : t_period_vector;
  --! Frequencies given by the realizations.
  signal freq : t_freq_vector;
  --! Result marks of the realizations.
  signal valid : std_logic_vector(t_design);
  --! Stops the clock after the last test.
  signal stopped : boolean;

  --! Moves the counter of the model to jump_count.
  signal jump : boolean;
  --! New value of the counters.
  signal jump_count : natural;
  --! Number of results expected so far.
  signal expected_total : natural;

  --! @brief Name of a realization for the messages

  function design_name (
    d : t_design
  ) return string is
  begin

    case d is

      when 0 =>

        return "basic";

      when 1 =>

        return "area";

      when 2 =>

        return "speed";

    end case;

  end function design_name;

begin

  basic_inst : component frequency_meter_basic
    port map (
      clk_i    => clk_tb,
      rst_i    => rst,
      signal_i => sig,
      period_o => period(0),
      freq_o   => freq(0),
      valid_o  => valid(0));

  area_inst : component frequency_meter_area
    port map (
      clk_i    => clk_tb,
      rst_i    => rst,
      signal_i => sig,
      period_o => period(1),
      freq_o   => freq(1),
      valid_o  => valid(1));

  speed_inst : component frequency_meter_speed
    port map (
      clk_i    => clk_tb,
      rst_i    => rst,
      signal_i => sig,
      period_o => period(2),
      freq_o   => freq(2),
      valid_o  => valid(2));

  --! @brief Clock that stops after the last test
  clock : process is
  begin

    while not stopped loop

      clk_tb <= '0';
      wait for c_CLK_PERIOD / 2;
      clk_tb <= '1';
      wait for c_CLK_PERIOD / 2;

    end loop;

    wait;

  end process clock;

  --! @brief Reference model and checks of all outputs in every clock
  --! @details Checks reference values, result order, exact publication timing,
  --! missing/extra valid pulses and output stability. Reset discards queued
  --! requests and resets the expected output values.
  check : process(clk_tb) is

    variable samples     : std_logic_vector(0 to 2);
    variable armed       : boolean;
    variable cnt         : natural;
    variable push        : boolean;
    variable t_new       : natural;
    variable exp_period  : t_natural_vector(0 to c_QUEUE_SIZE - 1);
    variable exp_freq    : t_natural_vector(0 to c_QUEUE_SIZE - 1);
    variable exp_time    : t_natural_vector(0 to c_QUEUE_SIZE - 1);
    variable written     : natural;
    variable read_count  : t_natural_vector(t_design);
    variable last_period : t_natural_vector(t_design);
    variable last_freq   : t_natural_vector(t_design);
    variable now_clk     : natural;
    variable slot        : natural;
    variable in_reset    : boolean;

  begin

    if rising_edge(clk_tb) then
      now_clk := now_clk + 1;

      -- Outputs before this clock edge
      if in_reset or rst = '0' then

        for d in t_design loop

          if valid(d) = '1' then
            if read_count(d) = written then
              report design_name(d) & ": unexpected result"
                severity error;
            else
              slot           := read_count(d) mod c_QUEUE_SIZE;
              assert now_clk - exp_time(slot) = c_RESULT_OBSERVE_DELAY(d)
                report design_name(d) & ": unexpected latency, observed " &
                       integer'image(now_clk - exp_time(slot)) &
                       " clocks; expected " & integer'image(c_RESULT_OBSERVE_DELAY(d))
                severity error;
              last_period(d) := exp_period(slot);
              last_freq(d)   := exp_freq(slot);
              read_count(d)  := read_count(d) + 1;
            end if;
          else
            assert valid(d) = '0'
              report design_name(d) & ": valid_o is not '0' or '1'"
              severity error;
          end if;

          assert period(d) = std_logic_vector(to_unsigned(last_period(d), 24)) and
                 freq(d) = std_logic_vector(to_unsigned(last_freq(d), 20))
            report design_name(d) & ": period_o = " & to_hstring(period(d)) &
                   ", freq_o = " & to_hstring(freq(d)) &
                   " (hex), expected T = " & integer'image(last_period(d)) &
                   ", F = " & integer'image(last_freq(d))
            severity error;

          if read_count(d) /= written then
            assert now_clk - exp_time(read_count(d) mod c_QUEUE_SIZE) < c_RESULT_OBSERVE_DELAY(d)
              report design_name(d) & ": missing result"
              severity failure;
          end if;

        end loop;

      end if;

      -- Reference model
      if rst = '1' then
        in_reset    := true;
        samples     := "000";
        armed       := false;
        cnt         := 0;
        read_count  := (others => written);
        last_period := (others => 0);
        last_freq   := (others => 0);
      else
        in_reset := false;
        push     := false;
        t_new    := 0;
        if jump then
          cnt := jump_count;
        end if;
        if samples(1) = '1' and samples(2) = '0' then
          push  := armed;
          t_new := cnt;
          cnt   := 1;
          armed := true;
        elsif armed then
          if cnt = c_MAX_COUNT then
            push  := true;
            armed := false;
          else
            cnt := cnt + 1;
          end if;
        end if;
        samples := sig & samples(0 to 1);
        if push then
          slot             := written mod c_QUEUE_SIZE;
          exp_period(slot) := t_new;
          exp_time(slot)   := now_clk;
          if t_new = 0 then
            exp_freq(slot) := 0;
          else
            exp_freq(slot) := c_REF_FREQ / t_new;
          end if;
          written        := written + 1;
          expected_total <= written;
        end if;
      end if;
    end if;

  end process check;

  --! @brief Stimuli of all test cases
  stimuli : process is

    variable seed1 : positive;
    variable seed2 : positive;
    variable total : natural;

    --! @brief Waits for a number of falling clock edges

    procedure wait_clocks (
      n : natural
    ) is
    begin

      for i in 1 to n loop

        wait until falling_edge(clk_tb);

      end loop;

    end procedure wait_clocks;

    --! @brief One period of the signal, high first

    procedure pulse (
      t    : positive;
      high : positive
    ) is
    begin

      sig <= '1';
      wait_clocks(high);
      sig <= '0';
      wait_clocks(t - high);

    end procedure pulse;

    --! @brief Random number from low to high

    impure function random (
      low  : natural;
      high : natural
    ) return natural
    is

      variable x : real;

    begin

      uniform(seed1, seed2, x);
      return low + integer(floor(x * real(high - low + 1)));

    end function random;

    --! @brief Moves all period counters to a value

    procedure move_counters (
      value : natural
    ) is
    begin

      jump_count                                          <= value;
      jump                                                <= true;
      << signal basic_inst.cnt : unsigned(23 downto 0) >> <= force to_unsigned(value, 24);
      << signal area_inst.cnt : unsigned(23 downto 0) >>  <= force to_unsigned(value, 24);
      << signal speed_inst.cnt : unsigned(23 downto 0) >> <= force to_unsigned(value, 24);
      wait_clocks(1);
      jump                                                <= false;
      << signal basic_inst.cnt : unsigned(23 downto 0) >> <= release;
      << signal area_inst.cnt : unsigned(23 downto 0) >>  <= release;
      << signal speed_inst.cnt : unsigned(23 downto 0) >> <= release;

    end procedure move_counters;

    --! @brief Period of about t clocks with a shortened simulation

    procedure long_pulse (
      t : natural
    ) is
    begin

      sig <= '1';
      wait_clocks(20);
      move_counters(t - 40);
      sig <= '0';
      wait_clocks(50);

    end procedure long_pulse;

    --! @brief Checks how many results the last test case should have given

    procedure expect_results (
      n    : natural;
      name : string
    ) is
    begin

      wait_clocks(100);
      assert expected_total - total = n
        report name & ": the model gave " & integer'image(expected_total - total) &
               " results instead of " & integer'image(n)
        severity error;
      report name & ": finished";
      total := expected_total;

    end procedure expect_results;

    variable t : positive;

  begin

    -- 1. Reset and the first edge
    seed1 := 70;
    seed2 := 2026;
    total := 0;
    rst   <= '1';
    sig   <= '0';
    wait_clocks(5);
    rst   <= '0';
    wait_clocks(100);
    pulse(64, 32);
    expect_results(0, "Reset and first edge");

    -- 2. Successive periods; the first edge ends the pause above
    for i in 64 to 200 loop

      pulse(i, i / 2);

    end loop;

    for i in 1 to 20 loop

      pulse(64, 32);
      pulse(1000 + i, 7);
      pulse(64, 63);

    end loop;

    expect_results(137 + 60, "Successive periods");

    -- 3. Random periods and duty cycles
    for i in 1 to 60 loop

      t := random(64, 1000);
      pulse(t, random(1, t - 1));

    end loop;

    pulse(64, 1);
    pulse(64, 63);
    expect_results(62, "Random periods");

    -- 4. Edges that are not aligned with the clock
    for i in 1 to 40 loop

      sig <= '1';
      wait for 700.3 ns + i * 1.7 ns;
      sig <= '0';
      wait for 811.9 ns;

    end loop;

    wait_clocks(1);
    expect_results(40, "Unaligned edges");

    -- 5. Long periods, one in each range from 2**k to 2**(k + 1) - 1 and
    -- random ones
    for k in 10 to 23 loop

      long_pulse(random(2 ** k, 2 ** (k + 1) - 100));

    end loop;

    for i in 1 to 60 loop

      long_pulse(random(1000, c_MAX_COUNT - 100));

    end loop;

    expect_results(74, "Long periods");

    -- 6. Longest period and timeout; the counters are moved while the signal
    -- is steady. An edge driven now is seen by the counters two clocks later.
    pulse(64, 32);
    move_counters(c_MAX_COUNT - 50);
    wait_clocks(47);
    pulse(64, 32);
    move_counters(c_MAX_COUNT - 50);
    wait_clocks(46);
    pulse(64, 32);
    expect_results(3, "Longest period");
    move_counters(c_MAX_COUNT - 50);
    wait_clocks(100);
    expect_results(1, "Timeout, signal low");
    pulse(100, 50);
    pulse(100, 50);
    sig <= '1';
    wait_clocks(10);
    move_counters(c_MAX_COUNT - 50);
    wait_clocks(200);
    sig <= '0';
    expect_results(3, "Timeout, signal high");
    pulse(777, 100);
    pulse(777, 100);
    expect_results(1, "Measurement after a timeout");

    -- 7. Reset during a division, then during a measurement
    sig <= '1';
    wait_clocks(15);
    rst <= '1';
    sig <= '0';
    wait_clocks(3);
    rst <= '0';
    expect_results(1, "Reset during a division");
    pulse(500, 250);
    rst <= '1';
    wait_clocks(2);
    rst <= '0';
    wait_clocks(100);
    pulse(300, 20);
    expect_results(0, "Reset during a measurement");
    pulse(400, 20);
    pulse(64, 20);
    expect_results(2, "Measurement after reset");

    report "Test finished, " & integer'image(expected_total) &
           " results of each realization checked";
    stopped <= true;
    wait;

  end process stimuli;

end architecture arch;
