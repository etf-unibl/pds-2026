-----------------------------------------------------------------------------
--
-- unit name:     polynomial_mac_tb
--
-- description:
--
--   This file implements a self checking testbench for the polynomial_mac_basic,
--   polynomial_mac_area and polynomial_mac_speed units.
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
--! @brief Self-checking testbench of the three polynomial MAC realizations

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

--! @brief Testbench of polynomial_mac_basic, _area and _speed
--! @details The units calculate the polynomial
--! y = c7 * x**7 + c6 * x**6 + ... + c1 * x + c0, where x_i is a signed
--! number in the Q1.15 format and c_i holds eight signed 16-bit coefficients,
--! c7 in the highest and c0 in the lowest 16 bits.
--!
--! Every realization has its own driver and its own monitor, so every
--! realization gets a new operation as soon as it is ready and does not wait
--! for the other two. The driver changes the inputs on the falling clock
--! edge. On every rising clock edge the monitor:
--! - stores the expected result of an accepted operation (start_i = '1' and
--!   ready_o = '1', not in reset) in its own queue; the expected result is
--!   calculated by the reference model f_model;
--! - when valid_o = '1', compares y_o with the oldest stored result, so the
--!   order of the results is checked as well;
--! - when valid_o = '0', checks that y_o keeps the last result;
--! - reports a result without an accepted operation;
--! - on reset discards the operations that wait for a result (the
--!   realizations must discard them as well).
--!
--! Stimulus: reset, the test vectors one by one (start = '0' for one clock
--! period between them), the test vectors with start = '1' all the time
--! (back-to-back operations), 500 random operations with start = '1' all the
--! time, and a reset during an operation followed by one more operation.
--! Before that the reference model is checked with the results written in the
--! test vectors. A realization that does not give all results is reported
--! after 5 ms.
--!
--! Errors are reported with severity error, there is no message when the test
--! passes. The simulation stops by itself.

entity polynomial_mac_tb is
end entity polynomial_mac_tb;

--! @brief Testbench architecture with three devices under test and three monitors

architecture arch of polynomial_mac_tb is

  --! Clock period (50 MHz)
  constant c_CLK_PERIOD : time := 20 ns;

  --! Test vector: inputs and the expected result

  type t_vector is record
    x : std_logic_vector(15 downto 0);  --! operand x (Q1.15)
    c : std_logic_vector(127 downto 0); --! coefficients, c7 (highest bits) to c0 (lowest bits)
    y : std_logic_vector(15 downto 0);  --! expected result
  end record t_vector;

  --! Array of test vectors

  type t_vector_array is array (natural range <>) of t_vector;

  --! Test vectors with known results:
  --! - 0: x = 0, the result is c0;
  --! - 1: x = 0.5 and only c7 = 0.5, the result is 0.5**8;
  --! - 2: x and c1 are the smallest negative and positive step, the product is
  --!   rounded towards minus infinity;
  --! - 3: x = -1 and c7 = -1, the product +1 does not fit and wraps to -1;
  --! - 4: x = 0.5 and the largest c7 and c6, the sum does not fit and wraps to
  --!   a negative number
  constant c_VECTORS : t_vector_array :=
  (
    (
      x"0000",
      x"1111_2222_3333_4444_5555_6666_7777_1234",
      x"1234"
    ),
    (
      x"4000",
      x"4000_0000_0000_0000_0000_0000_0000_0000",
      x"0080"
    ),
    (
      x"FFFF",
      x"0000_0000_0000_0000_0000_0000_0001_0000",
      x"FFFF"
    ),
    (
      x"8000",
      x"8000_0000_0000_0000_0000_0000_0000_0000",
      x"8000"
    ),
    (
      x"4000",
      x"7FFF_7FFF_0000_0000_0000_0000_0000_0000",
      x"FEFF"
    )
  );

  --! start_i of the three realizations (0 - basic, 1 - area, 2 - speed)

  type t_start_array is array (0 to 2) of std_logic;

  --! x_i of the three realizations

  type t_x_array is array (0 to 2) of std_logic_vector(15 downto 0);

  --! c_i of the three realizations

  type t_c_array is array (0 to 2) of std_logic_vector(127 downto 0);

  --! ready_o of the three realizations

  type t_ready_array is array (0 to 2) of std_logic;

  --! y_o of the three realizations

  type t_y_array is array (0 to 2) of std_logic_vector(15 downto 0);

  --! valid_o of the three realizations

  type t_valid_array is array (0 to 2) of std_logic;

  --! Numbers of operations without a result

  type t_pending is array (0 to 2) of integer;

  signal clk_tb : std_logic; --! clock
  signal rst    : std_logic; --! synchronous reset

  signal start_array   : t_start_array; --! start requests
  signal x_array       : t_x_array;     --! operands x
  signal c_array       : t_c_array;     --! coefficients
  signal ready_array   : t_ready_array; --! ready_o of the realizations
  signal y_array       : t_y_array;     --! results of the realizations
  signal valid_array   : t_valid_array; --! valid_o of the realizations
  signal pending_array : t_pending;     --! operations without a result

  signal done     : boolean; --! end of the simulation, stops the clock
  signal rst_test : boolean; --! start of the reset test

  signal finished : std_logic_vector(0 to 2); --! '1' when the driver has all results

  --! Basic realization
  component polynomial_mac_basic is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      x_i     : in    std_logic_vector(15 downto 0);
      c_i     : in    std_logic_vector(127 downto 0);
      ready_o : out   std_logic;
      y_o     : out   std_logic_vector(15 downto 0);
      valid_o : out   std_logic);
  end component polynomial_mac_basic;

  --! Area-optimized realization
  component polynomial_mac_area is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      x_i     : in    std_logic_vector(15 downto 0);
      c_i     : in    std_logic_vector(127 downto 0);
      ready_o : out   std_logic;
      y_o     : out   std_logic_vector(15 downto 0);
      valid_o : out   std_logic);
  end component polynomial_mac_area;

  --! Speed-optimized realization
  component polynomial_mac_speed is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      x_i     : in    std_logic_vector(15 downto 0);
      c_i     : in    std_logic_vector(127 downto 0);
      ready_o : out   std_logic;
      y_o     : out   std_logic_vector(15 downto 0);
      valid_o : out   std_logic);
  end component polynomial_mac_speed;

  --! @brief Reference model of the polynomial
  --! @details Horner's scheme with integers: y = c7, then seven times
  --! y = y * x / 2**15 + c(k - 1). The quotient is rounded towards minus
  --! infinity and the sum is reduced to 16 bits in every step.
  --! @param x operand
  --! @param c coefficients, c7 in the highest 16 bits
  --! @return expected value of y_o

  function f_model (
    x : std_logic_vector(15 downto 0);
    c : std_logic_vector(127 downto 0)
  )
  return std_logic_vector
  is

    variable v_x : integer;
    variable v_y : integer;
    variable v_p : integer;

  begin

    -- start with the highest coefficient c7
    v_y := to_integer(signed(c(127 downto 112)));
    v_x := to_integer(signed(x));

    for k in 7 downto 1 loop

      -- v_p - (v_p mod 32768) is divisible by 32768, so this division is the
      -- same as an arithmetic shift right by 15 bits
      v_p := v_y * v_x;
      v_y := (v_p - (v_p mod 32768)) / 32768 + to_integer(signed(c(k * 16 - 1 downto (k - 1) * 16)));

      -- keep the lowest 16 bits as a signed number (wraps, no saturation)
      v_y := v_y mod 65536;

      if v_y > 32767 then
        v_y := v_y - 65536;
      end if;

    end loop;

    return std_logic_vector(to_signed(v_y, 16));

  end function f_model;

begin

  --! Device under test 0: basic realization
  basic_dut : component polynomial_mac_basic
    port map (
      clk_i   => clk_tb,
      rst_i   => rst,
      start_i => start_array(0),
      x_i     => x_array(0),
      c_i     => c_array(0),
      ready_o => ready_array(0),
      y_o     => y_array(0),
      valid_o => valid_array(0));

  --! Device under test 1: area-optimized realization
  area_dut : component polynomial_mac_area
    port map (
      clk_i   => clk_tb,
      rst_i   => rst,
      start_i => start_array(1),
      x_i     => x_array(1),
      c_i     => c_array(1),
      ready_o => ready_array(1),
      y_o     => y_array(1),
      valid_o => valid_array(1));

  --! Device under test 2: speed-optimized realization
  speed_dut : component polynomial_mac_speed
    port map (
      clk_i   => clk_tb,
      rst_i   => rst,
      start_i => start_array(2),
      x_i     => x_array(2),
      c_i     => c_array(2),
      ready_o => ready_array(2),
      y_o     => y_array(2),
      valid_o => valid_array(2));

  --! Clock generator, stops when the test is done
  clk_gen : process is
  begin

    while not done loop

      clk_tb <= '0';
      wait for c_CLK_PERIOD / 2;
      clk_tb <= '1';
      wait for c_CLK_PERIOD / 2;

    end loop;

    wait;

  end process clk_gen;

  --! Reset, check of the reference model and time limits of the test
  stim_proc : process is
  begin

    -- Check the reference model with the results from the test vectors
    for i in c_VECTORS'range loop

      assert f_model(c_VECTORS(i).x, c_VECTORS(i).c) = c_VECTORS(i).y
        report "f_model is wrong, row " & integer'image(i)
        severity error;

    end loop;

    -- Reset for 3 clock periods
    rst <= '1';
    wait for 3 * c_CLK_PERIOD;
    rst <= '0';
    wait for 3 * c_CLK_PERIOD;

    -- All realizations must be ready before the first operation
    for i in ready_array'range loop

      assert ready_array(i) = '1'
        report "ready_o is not '1' after reset, realization " & integer'image(i)
        severity error;

    end loop;

    -- Wait until all drivers have all results, a realization that never
    -- gives a result is reported after 5 ms
    wait until finished = "111" for 5 ms;
    assert finished = "111"
      report "timeout, finished = " & to_string(finished)
      severity error;

    -- Reset during an operation: every driver starts one operation, the
    -- reset comes 4 clock periods after a realization accepts it
    rst_test <= true;
    wait for 4 * c_CLK_PERIOD;
    wait until falling_edge(clk_tb);
    rst      <= '1';
    wait for 2 * c_CLK_PERIOD;
    rst      <= '0';

    -- Wait for the result of the operation after the reset
    wait until finished = "111" for 5 ms;
    assert finished = "111"
      report "timeout after reset, finished = " & to_string(finished)
      severity error;

    done <= true;

    wait;

  end process stim_proc;

  --! One driver and one monitor for every realization

  gen_check : for g in 0 to 2 generate

    --! Driver of the realization g, changes the inputs on the falling clock edges
    driver : process is

      variable v_seed1 : positive;
      variable v_seed2 : positive;
      variable v_r     : real;

    begin

      finished(g)    <= '0';
      start_array(g) <= '0';
      x_array(g)     <= (others => '0');
      c_array(g)     <= (others => '0');

      -- different seeds, every realization gets its own random operands
      v_seed1 := g + 1;
      v_seed2 := 2;

      -- wait for the end of the reset and for the check of ready_o
      wait until rst = '1';
      wait until rst = '0';
      wait for 3 * c_CLK_PERIOD;

      -- Test vectors one by one, start = '0' for one clock period between them
      for i in c_VECTORS'range loop

        wait until falling_edge(clk_tb);
        start_array(g) <= '1';
        x_array(g)     <= c_VECTORS(i).x;
        c_array(g)     <= c_VECTORS(i).c;

        -- keep the inputs until the realization accepts them
        wait until rising_edge(clk_tb) and ready_array(g) = '1';

        wait until falling_edge(clk_tb);
        start_array(g) <= '0';

      end loop;

      -- Test vectors once more, back-to-back:
      -- start stays '1' between the operations.
      for i in c_VECTORS'range loop

        wait until falling_edge(clk_tb);
        start_array(g) <= '1';
        x_array(g)     <= c_VECTORS(i).x;
        c_array(g)     <= c_VECTORS(i).c;

        wait until rising_edge(clk_tb) and ready_array(g) = '1';

      end loop;

      -- Back-to-back random operations: random x and random coefficients
      for i in 1 to 500 loop

        wait until falling_edge(clk_tb);
        start_array(g) <= '1';

        uniform(v_seed1, v_seed2, v_r);
        x_array(g) <= std_logic_vector(to_unsigned(integer(floor(v_r * 65536.0)), 16));

        for j in 1 to 8 loop

          uniform(v_seed1, v_seed2, v_r);
          c_array(g)(16 * j - 1 downto 16 * (j - 1)) <= std_logic_vector(to_unsigned(integer(floor(v_r * 65536.0)), 16));

        end loop;

        wait until rising_edge(clk_tb) and ready_array(g) = '1';

      end loop;

      wait until falling_edge(clk_tb);
      start_array(g) <= '0';

      -- wait until the monitor has the results of all accepted operations
      if pending_array(g) /= 0 then
        wait until pending_array(g) = 0;
      end if;

      finished(g) <= '1';

      -- Reset during an operation: this operation must not give a result
      wait until rst_test = true;
      finished(g) <= '0';

      wait until falling_edge(clk_tb);
      start_array(g) <= '1';
      x_array(g)     <= c_VECTORS(4).x;
      c_array(g)     <= c_VECTORS(4).c;

      wait until rising_edge(clk_tb) and ready_array(g) = '1';

      wait until falling_edge(clk_tb);
      start_array(g) <= '0';

      -- end of the reset, then one more operation
      wait until rst = '0';

      wait until falling_edge(clk_tb);
      start_array(g) <= '1';
      x_array(g)     <= c_VECTORS(1).x;
      c_array(g)     <= c_VECTORS(1).c;

      wait until rising_edge(clk_tb) and ready_array(g) = '1';

      wait until falling_edge(clk_tb);
      start_array(g) <= '0';

      if pending_array(g) /= 0 then
        wait until pending_array(g) = 0;
      end if;

      finished(g) <= '1';

      wait;

    end process driver;

    --! Monitor (scoreboard) of the realization g, works on the rising edges
    monitor : process is

      type t_queue is array (0 to 15) of std_logic_vector(15 downto 0);

      variable v_queue : t_queue;
      variable v_wr    : integer;                          -- index where the next expected result is written
      variable v_rd    : integer;                          -- index from which the oldest expected result is read

      variable v_last     : std_logic_vector(15 downto 0); -- last checked result
      variable v_has_last : boolean;                       -- true after the first result since reset

    begin

      -- The values read here are the values before the edge, the same
      -- values that the realization samples on this edge.
      wait until rising_edge(clk_tb);

      if rst = '1' then
        -- 1. Reset discards all operations
        v_queue    := (others => (others => '0'));
        v_wr       := 0;
        v_rd       := 0;
        v_has_last := false;
      else
        -- 2. Result, or no change of y_o when there is no result
        if valid_array(g) = '1' then
          if v_wr = v_rd then
            report "unexpected result, realization " & integer'image(g)
              severity error;
          else
            assert y_array(g) = v_queue(v_rd)
              report "realization " & integer'image(g) &
                     ": expected " & to_hstring(v_queue(v_rd)) &
                     ", got " & to_hstring(y_array(g))
              severity error;

            v_rd := (v_rd + 1) mod 16;

            v_last     := y_array(g);
            v_has_last := true;
          end if;
        else
          if v_has_last = true then
            assert y_array(g) = v_last
              report "y doesn't match the last result, realization " & integer'image(g) & ": y_o changed without valid_o"
              severity error;
          end if;
        end if;

        -- 3. Store the expected result of an accepted operation; this is after
        -- the check, so a result can only belong to an earlier operation
        if start_array(g) = '1' and ready_array(g) = '1' then
          v_queue(v_wr) := f_model(x_array(g), c_array(g));
          v_wr          := (v_wr + 1) mod 16;
        end if;
      end if;

      -- the queue has 16 places, so at most 15 operations can wait for a result
      pending_array(g) <= (v_wr - v_rd) mod 16;

    end process monitor;

  end generate gen_check;

end architecture arch;
