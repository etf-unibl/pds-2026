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

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

entity polynomial_mac_tb is
end entity polynomial_mac_tb;

architecture arch of polynomial_mac_tb is

  constant c_CLK_PERIOD : time := 20 ns;

  type t_vector is record
    x : std_logic_vector(15 downto 0);
    c : std_logic_vector(127 downto 0);
    y : std_logic_vector(15 downto 0);
  end record t_vector;

  type t_vector_array is array (natural range <>) of t_vector;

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

  type t_start_array is array (0 to 2) of std_logic;

  type t_x_array is array (0 to 2) of std_logic_vector(15 downto 0);

  type t_c_array is array (0 to 2) of std_logic_vector(127 downto 0);

  type t_ready_array is array (0 to 2) of std_logic;

  type t_y_array is array (0 to 2) of std_logic_vector(15 downto 0);

  type t_valid_array is array (0 to 2) of std_logic;

  type t_pending is array (0 to 2) of integer;

  signal clk_tb : std_logic;
  signal rst    : std_logic;

  signal start_array   : t_start_array;
  signal x_array       : t_x_array;
  signal c_array       : t_c_array;
  signal ready_array   : t_ready_array;
  signal y_array       : t_y_array;
  signal valid_array   : t_valid_array;
  signal pending_array : t_pending;

  signal done     : boolean;
  signal rst_test : boolean;

  signal finished : std_logic_vector(0 to 2);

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

    v_y := to_integer(signed(c(127 downto 112)));
    v_x := to_integer(signed(x));

    for k in 7 downto 1 loop

      v_p := v_y * v_x;
      v_y := (v_p - (v_p mod 32768)) / 32768 + to_integer(signed(c(k * 16 - 1 downto (k - 1) * 16)));

      v_y := v_y mod 65536;

      if v_y > 32767 then
        v_y := v_y - 65536;
      end if;

    end loop;

    return std_logic_vector(to_signed(v_y, 16));

  end function f_model;

begin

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

  stim_proc : process is
  begin

    for i in c_VECTORS'range loop

      assert f_model(c_VECTORS(i).x, c_VECTORS(i).c) = c_VECTORS(i).y
        report "f_model is wrong, row " & integer'image(i)
        severity error;

    end loop;

    rst <= '1';
    wait for 3 * c_CLK_PERIOD;
    rst <= '0';
    wait for 3 * c_CLK_PERIOD;

    for i in ready_array'range loop

      assert ready_array(i) = '1'
        report "ready_o is not '1' after reset, realization " & integer'image(i)
        severity error;

    end loop;

    wait until finished = "111" for 5 ms;
    assert finished = "111"
      report "timeout, finished = " & to_string(finished)
      severity error;

    rst_test <= true;
    wait for 4 * c_CLK_PERIOD;
    wait until falling_edge(clk_tb);
    rst      <= '1';
    wait for 2 * c_CLK_PERIOD;
    rst      <= '0';

    wait until finished = "111" for 5 ms;
    assert finished = "111"
      report "timeout after reset, finished = " & to_string(finished)
      severity error;

    done <= true;

    wait;

  end process stim_proc;

  gen_check : for g in 0 to 2 generate

    driver : process is

      variable v_seed1 : positive;
      variable v_seed2 : positive;
      variable v_r     : real;

    begin

      finished(g)    <= '0';
      start_array(g) <= '0';
      x_array(g)     <= (others => '0');
      c_array(g)     <= (others => '0');

      v_seed1 := g + 1;
      v_seed2 := 2;

      wait until rst = '1';
      wait until rst = '0';
      wait for 3 * c_CLK_PERIOD;

      for i in c_VECTORS'range loop

        wait until falling_edge(clk_tb);
        start_array(g) <= '1';
        x_array(g)     <= c_VECTORS(i).x;
        c_array(g)     <= c_VECTORS(i).c;

        wait until rising_edge(clk_tb) and ready_array(g) = '1';

        wait until falling_edge(clk_tb);
        start_array(g) <= '0';

      end loop;

      -- start stays '1' between the operations.
      for i in c_VECTORS'range loop

        wait until falling_edge(clk_tb);
        start_array(g) <= '1';
        x_array(g)     <= c_VECTORS(i).x;
        c_array(g)     <= c_VECTORS(i).c;

        wait until rising_edge(clk_tb) and ready_array(g) = '1';

      end loop;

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

      if pending_array(g) /= 0 then
        wait until pending_array(g) = 0;
      end if;

      finished(g) <= '1';

      wait until rst_test = true;
      finished(g) <= '0';

      wait until falling_edge(clk_tb);
      start_array(g) <= '1';
      x_array(g)     <= c_VECTORS(4).x;
      c_array(g)     <= c_VECTORS(4).c;

      wait until rising_edge(clk_tb) and ready_array(g) = '1';

      wait until falling_edge(clk_tb);
      start_array(g) <= '0';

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

    monitor : process is

      type t_queue is array (0 to 15) of std_logic_vector(15 downto 0);

      variable v_queue : t_queue;
      variable v_wr    : integer; -- index where the next expected result is written
      variable v_rd    : integer; -- index from which the oldest expected result is read

      variable v_last     : std_logic_vector(15 downto 0);
      variable v_has_last : boolean;

    begin

      wait until rising_edge(clk_tb);

      if rst = '1' then
        v_queue    := (others => (others => '0'));
        v_wr       := 0;
        v_rd       := 0;
        v_has_last := false;
      else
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

        if start_array(g) = '1' and ready_array(g) = '1' then
          v_queue(v_wr) := f_model(x_array(g), c_array(g));
          v_wr          := (v_wr + 1) mod 16;
        end if;
      end if;

      pending_array(g) <= (v_wr - v_rd) mod 16;

    end process monitor;

  end generate gen_check;

end architecture arch;
