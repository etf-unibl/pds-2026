-----------------------------------------------------------------------------
--
-- unit name:      state_space_iterator_tb
--
-- description:
--
--   Samoprovjerljivi testbench koji provjerava sve tri realizacije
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

--! @file state_space_iterator_tb.vhd
--! @brief Self-checking verification of all three state-space iterators.
--! @details A wide signed arithmetic model computes eight simultaneous
--! state updates. Independent transaction queues check the order, exact
--! result, latency, output retention and reset behaviour of each DUT.
--! Back-to-back requests use a different matrix and vector every cycle.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity state_space_iterator_tb is
end entity state_space_iterator_tb;

architecture arch of state_space_iterator_tb is

  subtype t_matrix is std_logic_vector(63 downto 0);

  subtype t_vector is std_logic_vector(31 downto 0);

  type t_results is array (0 to 2) of t_vector;

  type t_counts is array (0 to 2) of natural;

  type t_queue is array (0 to 2, 0 to 2047) of t_vector;

  type t_due is array (0 to 2, 0 to 2047) of natural;

  constant c_LATENCY        : t_counts := (8, 32, 8);
  constant c_INTERVAL       : t_counts := (9, 33, 1);
  signal   clk_s            : std_logic;
  signal   rst_s            : std_logic;
  signal   start_s          : std_logic;
  signal   a_s              : t_matrix;
  signal   x_s              : t_vector;
  signal   ready_s, valid_s : std_logic_vector(0 to 2);
  signal   y_s              : t_results;

  --! Independent reference: arithmetic shift of a 64-bit sum implements
  --! floor division by 32768; retaining its low 16 bits implements wrap.
  --! Both rows use the same old vector, not an already updated x1.

  function independentreference (
    a : t_matrix;
    x : t_vector
  ) return t_vector
  is

    variable a11    : signed(15 downto 0);
    variable a12    : signed(15 downto 0);
    variable a21    : signed(15 downto 0);
    variable a22    : signed(15 downto 0);
    variable u      : signed(15 downto 0);
    variable v      : signed(15 downto 0);
    variable r1, r2 : signed(63 downto 0);

  begin

    a11 := signed(a(63 downto 48));
    a12 := signed(a(47 downto 32));
    a21 := signed(a(31 downto 16));
    a22 := signed(a(15 downto 0));
    u   := signed(x(31 downto 16));
    v   := signed(x(15 downto 0));

    for k in 1 to 8 loop

      r1 := shift_right(resize(a11 * u, 64) + resize(a12 * v, 64), 15);
      r2 := shift_right(resize(a21 * u, 64) + resize(a22 * v, 64), 15);
      u  := r1(15 downto 0);
      v  := r2(15 downto 0);

    end loop;

    return std_logic_vector(u) & std_logic_vector(v);

  end function independentreference;

  --! Deterministic pseudo-random sequence, including negative operands.

  function advance (
    s : unsigned(31 downto 0)
  ) return unsigned is

  begin

    return s(30 downto 0) & (s(31) xor s(21) xor s(1) xor s(0));

  end function advance;

  component state_space_iterator_basic is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      a_i     : in    std_logic_vector(63 downto 0);
      x_i     : in    std_logic_vector(31 downto 0);
      ready_o : out   std_logic;
      y_o     : out   std_logic_vector(31 downto 0);
      valid_o : out   std_logic);
  end component state_space_iterator_basic;

  component state_space_iterator_area is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      a_i     : in    std_logic_vector(63 downto 0);
      x_i     : in    std_logic_vector(31 downto 0);
      ready_o : out   std_logic;
      y_o     : out   std_logic_vector(31 downto 0);
      valid_o : out   std_logic);
  end component state_space_iterator_area;

  component state_space_iterator_speed is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      a_i     : in    std_logic_vector(63 downto 0);
      x_i     : in    std_logic_vector(31 downto 0);
      ready_o : out   std_logic;
      y_o     : out   std_logic_vector(31 downto 0);
      valid_o : out   std_logic);
  end component state_space_iterator_speed;

begin

  dut_basic : component state_space_iterator_basic
    port map (
      clk_i   => clk_s,
      rst_i   => rst_s,
      start_i => start_s,
      a_i     => a_s,
      x_i     => x_s,
      ready_o => ready_s(0),
      y_o     => y_s(0),
      valid_o => valid_s(0));

  dut_area : component state_space_iterator_area
    port map (
      clk_i   => clk_s,
      rst_i   => rst_s,
      start_i => start_s,
      a_i     => a_s,
      x_i     => x_s,
      ready_o => ready_s(1),
      y_o     => y_s(1),
      valid_o => valid_s(1));

  dut_speed : component state_space_iterator_speed
    port map (
      clk_i   => clk_s,
      rst_i   => rst_s,
      start_i => start_s,
      a_i     => a_s,
      x_i     => x_s,
      ready_o => ready_s(2),
      y_o     => y_s(2),
      valid_o => valid_s(2));

  --! @brief Drive a 50 MHz clock and verify transactions on every edge.
  --! @details Scoreboards record only accepted starts. Reset cancels
  --! pending work, and each valid result must match the oldest request.
  stimulus_proc : process is

    variable expected   : t_queue;
    variable due        : t_due;
    variable wr         : t_counts;
    variable rd         : t_counts;
    variable next_ready : t_counts;
    variable previous   : t_results;
    variable cycle      : natural;
    variable rng        : unsigned(31 downto 0);
    variable a_rand     : t_matrix;
    variable x_rand     : t_vector;

    procedure tick (
      s,
      r : std_logic;
      a : t_matrix;
      x : t_vector
    )
    is

      variable must_valid : boolean;

    begin

      clk_s   <= '0';
      start_s <= s;
      rst_s   <= r;
      a_s     <= a;
      x_s     <= x;
      wait for 10 ns;
      cycle   := cycle + 1;

      if r = '0' then

        for d in 0 to 2 loop

          if cycle >= next_ready(d) then
            assert ready_s(d) = '1'
              report "Ready missing, DUT " & integer'image(d)
              severity failure;
          else
            assert ready_s(d) = '0'
              report "Unexpected ready, DUT " & integer'image(d)
              severity failure;
          end if;
          if s = '1' and ready_s(d) = '1' then
            assert wr(d) < 2048
              report "Queue overflow"
              severity failure;
            expected(d, wr(d)) := independentReference(a, x);
            due(d, wr(d))      := cycle + c_latency(d);
            wr(d)              := wr(d) + 1;
            next_ready(d)      := cycle + c_interval(d);
          end if;

        end loop;

      end if;

      clk_s <= '1';
      wait for 10 ns;

      for d in 0 to 2 loop

        if r = '1' then
          wr(d)         := 0;
          rd(d)         := 0;
          next_ready(d) := cycle + 1;
          previous(d)   := (others => '0');
          assert valid_s(d) = '0' and y_s(d) = x"00000000"
            report "Reset failed, DUT " & integer'image(d)
            severity failure;
        else
          must_valid := false;
          if rd(d) < wr(d) then
            must_valid := due(d, rd(d)) = cycle;
          end if;
          if must_valid then
            assert valid_s(d) = '1'
              report "Missing result, DUT " & integer'image(d)
              severity failure;
            assert y_s(d) = expected(d, rd(d))
              report "Incorrect result, DUT " & integer'image(d) &
                     ", transaction " & integer'image(rd(d))
              severity failure;
            previous(d) := expected(d, rd(d));
            rd(d)       := rd(d) + 1;
          else
            assert valid_s(d) = '0'
              report "Unexpected valid, DUT " & integer'image(d)
              severity failure;
            assert y_s(d) = previous(d)
              report "Output changed without valid, DUT " & integer'image(d)
              severity failure;
          end if;
        end if;

      end loop;

    end procedure tick;

    --! All DUTs accept these directed cases. Inputs change during execution
    --! to verify they were sampled at the handshake, not later.

    procedure common_case (
      a : t_matrix;
      x : t_vector
    ) is
    begin

      tick('1', '0', a, x);

      for k in 1 to 33 loop

        tick('0', '0', x"DEADBEEF12345678", x"87654321");

      end loop;

    end procedure common_case;

    procedure drain is
    begin

      for k in 1 to 34 loop

        tick('0', '0', x"0000000000000000", x"00000000");

      end loop;

      for d in 0 to 2 loop

        assert rd(d) = wr(d)
          report "Pending results, DUT " & integer'image(d)
          severity failure;

      end loop;

    end procedure drain;

    procedure random_operands is
    begin

      for k in 0 to 5 loop

        -- Multiple LFSR steps decorrelate adjacent operand words.
        for j in 1 to 17 loop

          rng := advance(rng);

        end loop;

        if k < 4 then
          a_rand(63 - 16 * k downto 48 - 16 * k) := std_logic_vector(rng(15 downto 0));
        else
          x_rand(31 - 16 * (k - 4) downto 16 - 16 * (k - 4)) := std_logic_vector(rng(15 downto 0));
        end if;

      end loop;

    end procedure random_operands;

  begin

    cycle := 0;
    rng   := x"1ACEB00C";
    tick('0', '1', x"0000000000000000", x"00000000");
    common_case(x"0000000000000000", x"7FFF8000");
    common_case(x"7FFF000000007FFF", x"4000C000");
    common_case(x"8000000000008000", x"4000C000");
    common_case(x"0000800080000000", x"1234FEDC");
    common_case(x"8000800080008000", x"80008000");
    common_case(x"40002000C0006000", x"6000D000");
    common_case(x"7FFF800080007FFF", x"7FFF8000");
    common_case(x"0001000100010001", x"FFFF0000");

    for k in 1 to 100 loop

      random_operands;
      common_case(a_rand, x_rand);

    end loop;

    drain;

    -- Sustained requests: speed must accept one every cycle, while
    -- basic/area accept only at their ready edges.
    for k in 1 to 200 loop

      random_operands;
      tick('1', '0', a_rand, x_rand);

    end loop;

    drain;

    -- Pipeline bubbles, including consecutive valid results.
    for k in 1 to 64 loop

      random_operands;

      if k mod 3 = 0 then
        tick('0', '0', a_rand, x_rand);
      else
        tick('1', '0', a_rand, x_rand);
      end if;

    end loop;

    drain;

    -- Reset during work, with start asserted simultaneously.
    for k in 1 to 5 loop

      random_operands;
      tick('1', '0', a_rand, x_rand);

    end loop;

    tick('1', '1', x"FFFFFFFFFFFFFFFF", x"FFFFFFFF");
    drain;
    common_case(x"8000000000008000", x"1111EEEE");
    drain;
    report "PASS: all three implementations, arithmetic and handshake"
      severity note;
    wait;

  end process stimulus_proc;

end architecture arch;
