-----------------------------------------------------------------------------
--
-- unit name:     integer_sqrt_tb
--
-- description:
--
--   Self-checking testbench for the three realizations of the integer
--   square root (integer_sqrt_basic, integer_sqrt_area and
--   integer_sqrt_speed). All three get the same operands and every result
--   is compared with a reference model that does not use the digit-by-digit
--   method (the square root of a real number, rounded down).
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
use ieee.numeric_std.all;
use ieee.math_real.all;

-- Testbench for the integer square root circuits. It has no ports.
-- The three realizations (0 = basic, 1 = area, 2 = speed) are tested one
-- after another by the process stimuli_verifier. For every realization:
--   1. operations one by one: the latency and ready_o are checked;
--   2. back-to-back operations: start_i = '1' all the time;
--   3. reset in the middle of an operation.
-- The operands are made by the function get_vector. The results come in the
-- order of the operations, so the k-th result is compared with the square
-- root of the k-th operand.

entity integer_sqrt_tb is
end entity integer_sqrt_tb;

architecture arch of integer_sqrt_tb is

  component integer_sqrt_basic is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      x_i     : in    std_logic_vector(31 downto 0);
      ready_o : out   std_logic;
      root_o  : out   std_logic_vector(15 downto 0);
      valid_o : out   std_logic);
  end component integer_sqrt_basic;

  component integer_sqrt_area is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      x_i     : in    std_logic_vector(31 downto 0);
      ready_o : out   std_logic;
      root_o  : out   std_logic_vector(15 downto 0);
      valid_o : out   std_logic);
  end component integer_sqrt_area;

  component integer_sqrt_speed is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      x_i     : in    std_logic_vector(31 downto 0);
      ready_o : out   std_logic;
      root_o  : out   std_logic_vector(15 downto 0);
      valid_o : out   std_logic);
  end component integer_sqrt_speed;

  type t_slv32_array is array (natural range <>) of std_logic_vector(31 downto 0);

  type t_slv16_array is array (natural range <>) of std_logic_vector(15 downto 0);

  signal clk_test   : std_logic;                -- Clock
  signal test_rst   : std_logic_vector(0 to 2); -- Reset of every realization
  signal test_start : std_logic_vector(0 to 2); -- start_i
  signal test_x     : t_slv32_array(0 to 2);    -- x_i
  signal test_ready : std_logic_vector(0 to 2); -- ready_o
  signal test_root  : t_slv16_array(0 to 2);    -- root_o
  signal test_valid : std_logic_vector(0 to 2); -- valid_o
  signal finish     : boolean;                  -- Stops the clock

  constant c_T       : time    := 20 ns; -- Clock period (50 MHz)
  constant c_LATENCY : natural := 16;    -- Latency of all realizations

  -- Operands (function get_vector):
  --   special numbers, all numbers 0 to 255, numbers around the powers of two,
  --   numbers around perfect squares and pseudo random numbers.
  constant c_N_SPECIAL : natural := 8;
  constant c_N_SMALL   : natural := 256;
  constant c_N_POWERS  : natural := 96;
  constant c_N_SQUARES : natural := 384;
  constant c_N_RANDOM  : natural := 512;
  constant c_N         : natural := c_N_SPECIAL + c_N_SMALL + c_N_POWERS + c_N_SQUARES + c_N_RANDOM;

  constant c_N_ONE_BY_ONE : natural := 32; -- operations of phase 1

  constant c_SPECIAL : t_slv32_array(0 to c_N_SPECIAL - 1) :=
  (
    x"00000000",
    x"FFFFFFFF",
    x"80000000",
    x"7FFFFFFF",
    x"FFFE0001",
    x"FFFE0000",
    x"40000000",
    x"3FFFFFFF"
  );

  -- Reference model: the square root of a real number, rounded down.

  function ref_sqrt (
    x : std_logic_vector(31 downto 0)
  ) return unsigned
  is

    variable x_real : real;

  begin

    x_real := real(to_integer(unsigned(x(31 downto 16)))) * 65536.0 +
              real(to_integer(unsigned(x(15 downto 0))));

    return to_unsigned(integer(floor(sqrt(x_real))), 16);

  end function ref_sqrt;

  -- Operand number n

  function get_vector (
    n : natural
  ) return std_logic_vector
  is

    variable m : natural;
    variable r : unsigned(15 downto 0);
    variable v : unsigned(31 downto 0);
    variable h : unsigned(31 downto 0);

  begin

    if n < c_N_SPECIAL then
      -- special numbers
      return c_SPECIAL(n);
    elsif n < c_N_SPECIAL + c_N_SMALL then
      -- all numbers 0 to 255
      return std_logic_vector(to_unsigned(n - c_N_SPECIAL, 32));
    elsif n < c_N_SPECIAL + c_N_SMALL + c_N_POWERS then
      -- 2^k - 1, 2^k and 2^k + 1 for k = 0 to 31
      m := n - c_N_SPECIAL - c_N_SMALL;
      v := shift_left(to_unsigned(1, 32), m / 3);

      if m mod 3 = 0 then
        v := v - 1;
      elsif m mod 3 = 2 then
        v := v + 1;
      end if;

      return std_logic_vector(v);
    elsif n < c_N_SPECIAL + c_N_SMALL + c_N_POWERS + c_N_SQUARES then
      -- around the perfect square r * r (r = 1, 2, ...):
      -- r * r - 1, r * r and r * r + 2 * r (the last number before (r + 1) * (r + 1))
      m := n - c_N_SPECIAL - c_N_SMALL - c_N_POWERS;
      r := to_unsigned((m / 3) * 511 + 1, 16);

      if m mod 3 = 0 then
        v := r * r - 1;
      elsif m mod 3 = 1 then
        v := r * r;
      else
        v := r * r + shift_left(resize(r, 32), 1);
      end if;

      return std_logic_vector(v);
    else
      -- pseudo random numbers; shifted to the right by 0 to 31 positions,
      -- so that small numbers are tested as well
      m := n - c_N_SPECIAL - c_N_SMALL - c_N_POWERS - c_N_SQUARES;
      h := to_unsigned(m + 12345, 32);
      h := resize(h * x"9E3779B1", 32);
      h := h xor shift_right(h, 15);
      h := resize(h * x"85EBCA6B", 32);
      h := h xor shift_right(h, 13);

      return std_logic_vector(shift_right(h, m mod 32));
    end if;

  end function get_vector;

begin

  -- Clock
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

  -- The three circuits under test

  uut_basic : component integer_sqrt_basic
    port map (
      clk_i   => clk_test,
      rst_i   => test_rst(0),
      start_i => test_start(0),
      x_i     => test_x(0),
      ready_o => test_ready(0),
      root_o  => test_root(0),
      valid_o => test_valid(0));

  uut_area : component integer_sqrt_area
    port map (
      clk_i   => clk_test,
      rst_i   => test_rst(1),
      start_i => test_start(1),
      x_i     => test_x(1),
      ready_o => test_ready(1),
      root_o  => test_root(1),
      valid_o => test_valid(1));

  uut_speed : component integer_sqrt_speed
    port map (
      clk_i   => clk_test,
      rst_i   => test_rst(2),
      start_i => test_start(2),
      x_i     => test_x(2),
      ready_o => test_ready(2),
      root_o  => test_root(2),
      valid_o => test_valid(2));

  -- Stimuli and verification process. All signals are changed and checked on
  -- the falling edge of the clock, so they are stable on the rising edge.
  stimuli_verifier : process is

    variable errors   : natural;                       -- number of errors
    variable idx      : natural;                       -- number of the next operand
    variable n_result : natural;                       -- number of the results received
    variable n_wait   : natural;                       -- clock periods since the start
    variable n_clk    : natural;                       -- clock periods in phase 2
    variable expected : unsigned(15 downto 0);
    variable old_root : std_logic_vector(15 downto 0); -- the last result

    -- Checks one result: it has to be the root of operand number n_result

    procedure check_result (
      constant g : in natural
    ) is

    begin

      expected := ref_sqrt(get_vector(n_result));

      if test_root(g) /= std_logic_vector(expected) then
        report "Wrong result (realization " & integer'image(g) &
               "): x_i = 0x" & to_hstring(get_vector(n_result)) &
               ", root_o = " & integer'image(to_integer(unsigned(test_root(g)))) &
               ", expected = " & integer'image(to_integer(expected))
          severity error;
        errors := errors + 1;
      end if;

      old_root := test_root(g);
      n_result := n_result + 1;

    end procedure check_result;

    -- Waits for the reset and the first clock periods

    procedure do_reset (
      constant g : in natural
    ) is

    begin

      test_rst(g)   <= '1';
      test_start(g) <= '0';
      test_x(g)     <= (others => '0');

      for i in 1 to 4 loop

        wait until falling_edge(clk_test);

      end loop;

      test_rst(g) <= '0';
      wait until falling_edge(clk_test);

    end procedure do_reset;

    -- Phase 1: sends operand number idx and waits for its result. It checks
    -- ready_o, valid_o, the result and the latency.

    procedure one_operation (
      constant g : in natural
    ) is

    begin

      -- the start is accepted on the next rising edge (ready_o = '1')
      test_start(g) <= '1';
      test_x(g)     <= get_vector(idx);
      wait until falling_edge(clk_test);
      test_start(g) <= '0';
      test_x(g)     <= not get_vector(idx);
      n_wait        := 1;

      -- basic and area are busy after the start, speed is always ready
      if (g < 2 and test_ready(g) /= '0') or (g = 2 and test_ready(g) /= '1') then
        report "Wrong ready_o after the start (realization " & integer'image(g) & ")"
          severity error;
        errors := errors + 1;
      end if;

      while test_valid(g) /= '1' and n_wait < 40 loop

        wait until falling_edge(clk_test);
        n_wait := n_wait + 1;

      end loop;

      if n_wait - 1 /= c_LATENCY then
        report "Wrong latency (realization " & integer'image(g) &
               "): x_i = 0x" & to_hstring(get_vector(idx)) &
               ", latency = " & integer'image(n_wait - 1)
          severity error;
        errors := errors + 1;
      end if;

      if test_valid(g) = '1' then
        check_result(g);
      end if;

      idx := idx + 1;

      -- wait until ready_o = '1' again
      wait until falling_edge(clk_test);
      n_wait := 0;

      while test_ready(g) /= '1' and n_wait < 40 loop

        wait until falling_edge(clk_test);
        n_wait := n_wait + 1;

      end loop;

    end procedure one_operation;

    -- Tests one realization

    procedure test_core (
      constant g : in natural
    ) is

    begin

      idx      := 0;
      n_result := 0;

      do_reset(g);

      -- phase 1: one operation at a time
      while idx < c_N_ONE_BY_ONE loop

        one_operation(g);

      end loop;

      -- phase 2: back-to-back operations. start_i is '1' all the time. When
      -- ready_o = '0' the operand is wrong on purpose: it must be ignored.
      -- On every clock period the result (if there is one) is checked.
      n_clk := 0;

      while n_result < c_N loop

        if test_valid(g) = '1' then
          if n_result >= idx then
            report "valid_o = '1' without an operation (realization " & integer'image(g) & ")"
              severity error;
            errors := errors + 1;
            exit;
          end if;

          check_result(g);
        elsif n_result > 0 and test_root(g) /= old_root then
          report "root_o changed without valid_o (realization " & integer'image(g) & ")"
            severity error;
          errors   := errors + 1;
          old_root := test_root(g);
        end if;

        if idx < c_N then
          test_start(g) <= '1';

          if test_ready(g) = '1' then
            test_x(g) <= get_vector(idx);
            idx       := idx + 1;
          else
            test_x(g) <= not get_vector(idx);
          end if;
        else
          -- all operands are sent, wait for the last results
          test_start(g) <= '0';
        end if;

        -- timeout: the circuit never gives all the results
        n_clk := n_clk + 1;

        if n_clk > c_N * 40 then
          report "Timeout in phase 2 (realization " & integer'image(g) & ")"
            severity error;
          errors := errors + 1;
          exit;
        end if;

        wait until falling_edge(clk_test);

      end loop;

      -- phase 3: reset in the middle of an operation, k clock periods after
      -- the start. After the reset there must be no result.
      for k in 1 to 18 loop

        test_start(g) <= '1';
        test_x(g)     <= get_vector(100 + k);
        wait until falling_edge(clk_test);
        test_start(g) <= '0';

        for j in 2 to k loop

          wait until falling_edge(clk_test);

        end loop;

        test_rst(g) <= '1';
        wait until falling_edge(clk_test);
        test_rst(g) <= '0';

        for i in 0 to 30 loop

          if test_valid(g) = '1' then
            report "Result after the reset (realization " & integer'image(g) & ")"
              severity error;
            errors := errors + 1;
          end if;

          wait until falling_edge(clk_test);

        end loop;

      end loop;

      -- after the resets the circuit has to work normally
      idx      := 500;
      n_result := 500;
      one_operation(g);

      report "Realization " & integer'image(g) & " finished"
        severity note;

    end procedure test_core;

  begin

    errors := 0;
    idx    := 0;

    test_rst   <= "111";
    test_start <= "000";

    wait until falling_edge(clk_test);

    for g in 0 to 2 loop

      test_core(g);

    end loop;

    if errors /= 0 then
      report "Test failed! Errors: " & integer'image(errors)
        severity error;
    else
      report "Test passed!"
        severity note;
    end if;

    finish <= true;
    wait;

  end process stimuli_verifier;

end architecture arch;
