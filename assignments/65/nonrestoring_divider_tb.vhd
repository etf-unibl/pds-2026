-----------------------------------------------------------------------------
--
-- unit name:     nonrestoring_divider_tb
--
-- description:
--
--   Self-checking testbench for all three nonrestoring divider realizations
--   (basic, area and speed) driven by a shared stimulus and checked through
--   a single generate-instantiated FIFO scoreboard monitor.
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

--! @file nonrestoring_divider_tb.vhd
--! @brief Self-checking testbench for basic, area and speed dividers

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use ieee.math_real.all;

--! @brief Testbench entity (no ports)

entity nonrestoring_divider_tb is
end entity nonrestoring_divider_tb;

--! @brief Shared-stimulus testbench with parameterized FIFO monitors
--! @details Instantiates nonrestoring_divider_basic, nonrestoring_divider_area
--! and nonrestoring_divider_speed via component declarations so compilation
--! order does not matter. All three DUTs share the same clock, reset, start
--! and operand signals; while basic and area ignore start_i when busy, speed
--! keeps accepting one operation per clock cycle.
--!
--! Latency is defined as the number of rising clock edges after the acceptance
--! edge T0 (rst_i='0', start_i='1', ready_o='1') until valid_o becomes '1'
--! (sampled 1 ns after the edge). The expected latencies in C_DUT_CFGS
--! (33/0 for basic and area, 32/32 for speed) come from each realization's
--! documentation rather than the assignment specification itself; if a
--! realization's documented latency changes, C_DUT_CFGS must be updated.

architecture arch of nonrestoring_divider_tb is

  constant c_CLK_PERIOD      : time     := 20 ns;
  constant c_POST_EDGE_CHECK : time     := 1 ns;
  constant c_POST_EDGE_DRIVE : time     := 2 ns;
  constant c_FIFO_DEPTH      : positive := 64;
  constant c_WATCHDOG_MARGIN : positive := 10;
  constant c_READY_TIMEOUT   : positive := 50;
  constant c_BURST_LEN       : positive := 64;
  constant c_NUM_RANDOM      : positive := 1000;
  constant c_NUM_STREAM      : positive := 500;

  constant c_IDX_BASIC : natural  := 0;
  constant c_IDX_AREA  : natural  := 1;
  constant c_IDX_SPEED : natural  := 2;
  constant c_NUM_DUTS  : positive := 3;

  type t_dut_cfg is record
    lat_nz       : natural;
    lat_z        : natural;
    is_pipelined : boolean;
  end record t_dut_cfg;

  type t_dut_cfg_array is array (natural range <>) of t_dut_cfg;

  -- Expected latencies taken from the realizations' documentation:
  -- basic/area: 33 cycles after T0 for divisor /= 0, 0 cycles for divisor = 0
  -- speed:      32 cycles after T0 for all divisors (including divisor = 0)
  constant c_DUT_CFGS : t_dut_cfg_array(0 to c_NUM_DUTS - 1) :=
  (
    c_IDX_BASIC => (lat_nz => 33, lat_z => 0,  is_pipelined => false),
    c_IDX_AREA  => (lat_nz => 33, lat_z => 0,  is_pipelined => false),
    c_IDX_SPEED => (lat_nz => 32, lat_z => 32, is_pipelined => true)
  );

  --! Map DUT array index to a readable label for report messages

  function dut_name (
    idx : natural
  ) return string is
  begin

    case idx is

      when C_IDX_BASIC =>

        return "basic";

      when C_IDX_AREA =>

        return "area";

      when C_IDX_SPEED =>

        return "speed";

      when others =>

        return "unknown";

    end case;

  end function dut_name;

  component nonrestoring_divider_basic is
    port (
      clk_i       : in    std_logic;
      rst_i       : in    std_logic;
      start_i     : in    std_logic;
      dividend_i  : in    std_logic_vector(31 downto 0);
      divisor_i   : in    std_logic_vector(15 downto 0);
      ready_o     : out   std_logic;
      quotient_o  : out   std_logic_vector(31 downto 0);
      remainder_o : out   std_logic_vector(15 downto 0);
      valid_o     : out   std_logic);
  end component nonrestoring_divider_basic;

  component nonrestoring_divider_area is
    port (
      clk_i       : in    std_logic;
      rst_i       : in    std_logic;
      start_i     : in    std_logic;
      dividend_i  : in    std_logic_vector(31 downto 0);
      divisor_i   : in    std_logic_vector(15 downto 0);
      ready_o     : out   std_logic;
      quotient_o  : out   std_logic_vector(31 downto 0);
      remainder_o : out   std_logic_vector(15 downto 0);
      valid_o     : out   std_logic);
  end component nonrestoring_divider_area;

  component nonrestoring_divider_speed is
    port (
      clk_i       : in    std_logic;
      rst_i       : in    std_logic;
      start_i     : in    std_logic;
      dividend_i  : in    std_logic_vector(31 downto 0);
      divisor_i   : in    std_logic_vector(15 downto 0);
      ready_o     : out   std_logic;
      quotient_o  : out   std_logic_vector(31 downto 0);
      remainder_o : out   std_logic_vector(15 downto 0);
      valid_o     : out   std_logic);
  end component nonrestoring_divider_speed;

  type t_slv32_array is array (natural range <>) of std_logic_vector(31 downto 0);

  type t_slv16_array is array (natural range <>) of std_logic_vector(15 downto 0);

  type t_nat_array is array (natural range <>) of natural;

  type t_bool_array is array (natural range <>) of boolean;

  type t_exp_result is record
    q : std_logic_vector(31 downto 0);
    r : std_logic_vector(15 downto 0);
  end record t_exp_result;

  type t_fifo_entry is record
    q            : std_logic_vector(31 downto 0);
    r            : std_logic_vector(15 downto 0);
    accept_cycle : natural;
    exp_cycle    : natural;
  end record t_fifo_entry;

  type t_fifo_array is array (0 to c_FIFO_DEPTH - 1) of t_fifo_entry;

  type t_test_case is record
    a : std_logic_vector(31 downto 0);
    d : std_logic_vector(15 downto 0);
  end record t_test_case;

  type t_test_case_array is array (natural range <>) of t_test_case;

  -- Directed edge cases covering 0, 1, 65535, 0xFFFFFFFF and <, =, > relations
  constant c_DIRECTED_CASES : t_test_case_array :=
  (
    (
      x"00000000",
      x"0000"
    ),
    (
      x"FFFFFFFF",
      x"0000"
    ),
    (
      x"12345678",
      x"0000"
    ),
    (
      x"00000000",
      x"0001"
    ),
    (
      x"FFFFFFFF",
      x"0001"
    ),
    (
      x"00000000",
      x"FFFF"
    ),
    (
      x"0000FFFE",
      x"FFFF"
    ),
    (
      x"0000FFFF",
      x"FFFF"
    ),
    (
      x"00010000",
      x"FFFF"
    ),
    (
      x"FFFFFFFF",
      x"FFFF"
    ),
    (
      x"FFFFFFFE",
      x"FFFF"
    ),
    (
      x"80000000",
      x"8000"
    ),
    (
      x"80000001",
      x"8000"
    ),
    (
      x"7FFFFFFF",
      x"7FFF"
    ),
    (
      x"FFFFFFFF",
      x"8000"
    ),
    (
      x"00000001",
      x"FFFF"
    ),
    (
      x"DEADBEEF",
      x"ABCD"
    ),
    (
      x"00010000",
      x"0001"
    )
  );

  --! Report an error and always increment the caller's error counter

  procedure record_err (
    variable err_cnt : inout natural;
    constant msg     : in    string
  ) is
  begin

    assert false
      report msg
      severity error;
    err_cnt := err_cnt + 1;

  end procedure record_err;

  --! Independent unsigned reference model (avoids 32-bit signed natural overflow)

  function ref_div (
    dividend : std_logic_vector(31 downto 0);
    divisor  : std_logic_vector(15 downto 0)
  ) return t_exp_result
  is

    variable a_u : unsigned(31 downto 0);
    variable d_u : unsigned(31 downto 0);
    variable q_u : unsigned(31 downto 0);
    variable r_u : unsigned(31 downto 0);
    variable res : t_exp_result;

  begin

    if unsigned(divisor) = 0 then
      res.q := x"FFFFFFFF";
      res.r := dividend(15 downto 0);
    else
      a_u   := unsigned(dividend);
      d_u   := resize(unsigned(divisor), 32);
      q_u   := a_u / d_u;
      r_u   := a_u mod d_u;
      res.q := std_logic_vector(q_u);
      res.r := std_logic_vector(r_u(15 downto 0));
      assert (q_u * unsigned(divisor)) + resize(r_u(15 downto 0), 48) =
             resize(a_u, 48) and r_u < d_u
        report "Reference model invariant failed!"
        severity failure;
    end if;

    return res;

  end function ref_div;

  --! Generate an integer uniformly in 0 .. hi_val inclusive

  procedure rand_range (
    variable seed1  : inout positive;
    variable seed2  : inout positive;
    constant hi_val : in    natural;
    variable res    : out   natural
  )
  is

    variable r : real;
    variable v : integer;

  begin

    uniform(seed1, seed2, r);
    v := integer(floor(r * real(hi_val + 1)));

    if v < 0 then
      v := 0;
    elsif v > hi_val then
      v := hi_val;
    end if;

    res := natural(v);

  end procedure rand_range;

  --! Generate a uniformly distributed 16-bit vector with fixed seeds

  procedure rand_u16 (
    variable seed1 : inout positive;
    variable seed2 : inout positive;
    variable res   : out   std_logic_vector(15 downto 0)
  )
  is

    variable v : natural;

  begin

    rand_range(seed1, seed2, 65535, v);
    res := std_logic_vector(to_unsigned(v, 16));

  end procedure rand_u16;

  --! Generate a vector with a random active bit width in 0 .. max_bits

  procedure rand_bits (
    variable seed1    : inout positive;
    variable seed2    : inout positive;
    constant max_bits : in    positive;
    variable res      : out   std_logic_vector
  )
  is

    variable v_w : natural;
    variable v_b : std_logic_vector(res'length - 1 downto 0);
    variable v_r : real;

  begin

    rand_range(seed1, seed2, max_bits, v_w);
    v_b := (others => '0');

    if v_w > 0 then

      for b in 0 to v_w - 1 loop

        uniform(seed1, seed2, v_r);
        if v_r >= 0.5 then
          v_b(b) := '1';
        end if;

      end loop;

    end if;

    res := v_b;

  end procedure rand_bits;

  --! Generate mixed operand pairs: edge divisors, narrow widths, a < d and exact multiples

  procedure rand_operand_pair (
    variable seed1 : inout positive;
    variable seed2 : inout positive;
    variable a_out : out   std_logic_vector(31 downto 0);
    variable d_out : out   std_logic_vector(15 downto 0)
  )
  is

    variable v_pick : natural;
    variable v_tmp  : natural;
    variable v_hi   : std_logic_vector(15 downto 0);
    variable v_lo   : std_logic_vector(15 downto 0);
    variable v_a    : std_logic_vector(31 downto 0);
    variable v_d    : std_logic_vector(15 downto 0);
    variable v_d32  : unsigned(31 downto 0);
    variable v_k    : unsigned(31 downto 0);
    variable v_prod : unsigned(47 downto 0);

  begin

    rand_range(seed1, seed2, 99, v_pick);

    if v_pick < 5 then
      -- Divisor = 0 with varied dividend bit widths
      rand_bits(seed1, seed2, 32, v_a);
      v_d := x"0000";
    elsif v_pick < 10 then
      -- Divisor = 1 with varied dividend bit widths
      rand_bits(seed1, seed2, 32, v_a);
      v_d := x"0001";
    elsif v_pick < 15 then
      -- Divisor = 65535 with varied dividend bit widths
      rand_bits(seed1, seed2, 32, v_a);
      v_d := x"FFFF";
    elsif v_pick < 40 then
      -- Random narrow-to-wide bit widths (covers large quotients and small operands)
      rand_bits(seed1, seed2, 32, v_a);
      rand_bits(seed1, seed2, 16, v_d);
    elsif v_pick < 60 then
      -- Forced dividend < divisor (quotient = 0, remainder = dividend)
      rand_bits(seed1, seed2, 16, v_d);
      if unsigned(v_d) = 0 then
        v_d := x"0001";
      end if;
      rand_range(seed1, seed2, to_integer(unsigned(v_d)) - 1, v_tmp);
      v_a := std_logic_vector(to_unsigned(v_tmp, 32));
    elsif v_pick < 75 then
      -- Exact multiples (remainder = 0) and k*d - 1 (remainder = d - 1)
      rand_bits(seed1, seed2, 32, v_a);
      rand_bits(seed1, seed2, 16, v_d);
      if unsigned(v_d) = 0 then
        v_d := x"0001";
      end if;
      v_d32  := resize(unsigned(v_d), 32);
      v_k    := unsigned(v_a) / v_d32;
      v_prod := v_k * unsigned(v_d);
      if v_pick >= 67 and v_prod(31 downto 0) > 0 then
        v_a := std_logic_vector(v_prod(31 downto 0) - 1);
      else
        v_a := std_logic_vector(v_prod(31 downto 0));
      end if;
    else
      -- Full uniform range
      rand_u16(seed1, seed2, v_hi);
      rand_u16(seed1, seed2, v_lo);
      rand_u16(seed1, seed2, v_d);
      v_a := v_hi & v_lo;
    end if;

    a_out := v_a;
    d_out := v_d;

  end procedure rand_operand_pair;

  signal clk_s      : std_logic;
  signal rst_s      : std_logic;
  signal start_s    : std_logic;
  signal dividend_s : std_logic_vector(31 downto 0);
  signal divisor_s  : std_logic_vector(15 downto 0);

  signal ready_s : std_logic_vector(0 to c_NUM_DUTS - 1);
  signal q_s     : t_slv32_array(0 to c_NUM_DUTS - 1);
  signal r_s     : t_slv16_array(0 to c_NUM_DUTS - 1);
  signal valid_s : std_logic_vector(0 to c_NUM_DUTS - 1);

  signal mon_err_s      : t_nat_array(0 to c_NUM_DUTS - 1);
  signal mon_done_s     : t_bool_array(0 to c_NUM_DUTS - 1);
  signal stim_err_cnt_s : natural;
  signal test_done_s    : boolean;
  signal sim_done_s     : boolean;

begin

  dut_basic : component nonrestoring_divider_basic
    port map (
      clk_i       => clk_s,
      rst_i       => rst_s,
      start_i     => start_s,
      dividend_i  => dividend_s,
      divisor_i   => divisor_s,
      ready_o     => ready_s(C_IDX_BASIC),
      quotient_o  => q_s(C_IDX_BASIC),
      remainder_o => r_s(C_IDX_BASIC),
      valid_o     => valid_s(C_IDX_BASIC));

  dut_area : component nonrestoring_divider_area
    port map (
      clk_i       => clk_s,
      rst_i       => rst_s,
      start_i     => start_s,
      dividend_i  => dividend_s,
      divisor_i   => divisor_s,
      ready_o     => ready_s(C_IDX_AREA),
      quotient_o  => q_s(C_IDX_AREA),
      remainder_o => r_s(C_IDX_AREA),
      valid_o     => valid_s(C_IDX_AREA));

  dut_speed : component nonrestoring_divider_speed
    port map (
      clk_i       => clk_s,
      rst_i       => rst_s,
      start_i     => start_s,
      dividend_i  => dividend_s,
      divisor_i   => divisor_s,
      ready_o     => ready_s(C_IDX_SPEED),
      quotient_o  => q_s(C_IDX_SPEED),
      remainder_o => r_s(C_IDX_SPEED),
      valid_o     => valid_s(C_IDX_SPEED));

  --! 50 MHz clock generator
  clk_proc : process is
  begin

    while not sim_done_s loop

      clk_s <= '0';
      wait for c_CLK_PERIOD / 2;
      clk_s <= '1';
      wait for c_CLK_PERIOD / 2;

    end loop;

    wait;

  end process clk_proc;

  --! Parameterized FIFO scoreboard, latency, ready_o, reset and watchdog monitor

  gen_monitors : for idx in 0 to c_NUM_DUTS - 1 generate

    monitor_proc : process is

      constant c_NAME         : string    := dut_name(idx);
      constant c_CFG          : t_dut_cfg := C_DUT_CFGS(idx);
      variable v_fifo         : t_fifo_array;
      variable v_head         : natural;
      variable v_tail         : natural;
      variable v_count        : natural;
      variable v_cycle        : natural;
      variable v_accepted_cnt : natural;
      variable v_flushed_cnt  : natural;
      variable v_valid_cnt    : natural;
      variable v_err_cnt      : natural;
      variable v_rst          : std_logic;
      variable v_start        : std_logic;
      variable v_ready        : std_logic;
      variable v_a            : std_logic_vector(31 downto 0);
      variable v_d            : std_logic_vector(15 downto 0);
      variable v_ref          : t_exp_result;
      variable v_exp          : t_fifo_entry;
      variable v_exp_lat      : natural;
      variable v_have_last    : boolean;
      variable v_bad_reset    : boolean;
      variable v_hold_err     : boolean;
      variable v_timeout      : boolean;
      variable v_last_q       : std_logic_vector(31 downto 0);
      variable v_last_r       : std_logic_vector(15 downto 0);

    begin

      loop

        wait until rising_edge(clk_s) or test_done_s;
        exit when test_done_s;

        -- Sample inputs and ready_o before DUT registers update on this edge
        v_rst   := rst_s;
        v_start := start_s;
        v_ready := ready_s(idx);
        v_a     := dividend_s;
        v_d     := divisor_s;
        v_cycle := v_cycle + 1;

        if v_rst = '1' then
          -- Synchronous reset discards all in-flight operations
          v_flushed_cnt := v_flushed_cnt + v_count;
          v_head        := 0;
          v_tail        := 0;
          v_count       := 0;
        elsif v_start = '1' and v_ready = '1' then
          if v_count >= c_FIFO_DEPTH then
            record_err(
                       v_err_cnt,
                       C_NAME & ": FIFO overflow at cycle " & integer'image(v_cycle)
                     );
          else
            v_ref := ref_div(v_a, v_d);
            if unsigned(v_d) = 0 then
              v_exp_lat := C_CFG.lat_z;
            else
              v_exp_lat := C_CFG.lat_nz;
            end if;
            v_fifo(v_tail).q            := v_ref.q;
            v_fifo(v_tail).r            := v_ref.r;
            v_fifo(v_tail).accept_cycle := v_cycle;
            v_fifo(v_tail).exp_cycle    := v_cycle + v_exp_lat;
            v_tail                      := (v_tail + 1) mod c_FIFO_DEPTH;
            v_count                     := v_count + 1;
            v_accepted_cnt              := v_accepted_cnt + 1;
          end if;
        end if;

        -- Wait for DUT flip-flops and combinational outputs to settle
        wait for c_POST_EDGE_CHECK;

        if v_rst = '1' then
          v_bad_reset := valid_s(idx) /= '0' or
                         q_s(idx) /= x"00000000" or
                         r_s(idx) /= x"0000" or
                         ready_s(idx) /= '1';

          if v_bad_reset then
            record_err(
                       v_err_cnt,
                       C_NAME & ": bad reset state at cycle " & integer'image(v_cycle) &
                       " valid=" & std_logic'image(valid_s(idx)) &
                       " ready=" & std_logic'image(ready_s(idx)) &
                       " q=0x" & to_hstring(q_s(idx)) &
                       " r=0x" & to_hstring(r_s(idx))
                     );
          end if;
          v_last_q    := (others => '0');
          v_last_r    := (others => '0');
          v_have_last := true;
        else
          if valid_s(idx) = '1' then
            if v_count = 0 then
              record_err(
                         v_err_cnt,
                         C_NAME & ": unexpected valid_o='1' with empty FIFO at cycle " &
                         integer'image(v_cycle)
                       );
            else
              v_exp       := v_fifo(v_head);
              v_head      := (v_head + 1) mod c_FIFO_DEPTH;
              v_count     := v_count - 1;
              v_valid_cnt := v_valid_cnt + 1;

              if v_cycle /= v_exp.exp_cycle then
                record_err(
                           v_err_cnt,
                           C_NAME & ": latency mismatch (expected " &
                           integer'image(v_exp.exp_cycle - v_exp.accept_cycle) &
                           ", got " &
                           integer'image(v_cycle - v_exp.accept_cycle) &
                           ") at cycle " & integer'image(v_cycle)
                         );
              end if;

              if q_s(idx) /= v_exp.q or r_s(idx) /= v_exp.r then
                record_err(
                           v_err_cnt,
                           C_NAME & ": result mismatch at cycle " &
                           integer'image(v_cycle) &
                           " got q=0x" & to_hstring(q_s(idx)) &
                           " r=0x" & to_hstring(r_s(idx)) &
                           " exp q=0x" & to_hstring(v_exp.q) &
                           " r=0x" & to_hstring(v_exp.r)
                         );
              end if;

              v_last_q    := q_s(idx);
              v_last_r    := r_s(idx);
              v_have_last := true;
            end if;
          else
            -- Outputs must hold their previous value while valid_o is '0'
            v_hold_err := v_have_last and (q_s(idx) /= v_last_q or r_s(idx) /= v_last_r);

            if v_hold_err then
              record_err(
                         v_err_cnt,
                         C_NAME & ": output changed while valid_o='0' at cycle " &
                         integer'image(v_cycle) &
                         " got q=0x" & to_hstring(q_s(idx)) &
                         " r=0x" & to_hstring(r_s(idx)) &
                         " exp q=0x" & to_hstring(v_last_q) &
                         " r=0x" & to_hstring(v_last_r)
                       );
            end if;

            -- Watchdog: pop and flag any operation whose valid_o never arrived
            v_timeout := v_count > 0 and v_cycle >= v_fifo(v_head).exp_cycle + c_WATCHDOG_MARGIN;

            if v_timeout then
              record_err(
                         v_err_cnt,
                         C_NAME & ": watchdog timeout waiting for valid_o " &
                         "(accepted at cycle " &
                         integer'image(v_fifo(v_head).accept_cycle) &
                         ", expired at cycle " & integer'image(v_cycle) & ")"
                       );
              v_head  := (v_head + 1) mod c_FIFO_DEPTH;
              v_count := v_count - 1;
            end if;
          end if;

          -- Check ready_o protocol on every active clock cycle
          if C_CFG.is_pipelined then
            if ready_s(idx) /= '1' then
              record_err(
                         v_err_cnt,
                         C_NAME & ": pipelined ready_o must stay '1' (got " &
                         std_logic'image(ready_s(idx)) & ") at cycle " &
                         integer'image(v_cycle)
                       );
            end if;
          elsif v_count > 0 then
            if ready_s(idx) /= '0' then
              record_err(
                         v_err_cnt,
                         C_NAME & ": expected ready_o='0' while operation is active " &
                         "(got " & std_logic'image(ready_s(idx)) & ") at cycle " &
                         integer'image(v_cycle)
                       );
            end if;
          else
            if ready_s(idx) /= '1' then
              record_err(
                         v_err_cnt,
                         C_NAME & ": expected ready_o='1' when idle (got " &
                         std_logic'image(ready_s(idx)) & ") at cycle " &
                         integer'image(v_cycle)
                       );
            end if;
          end if;
        end if;

      end loop;

      -- End-of-test FIFO and handshake counter checks
      if v_count /= 0 then
        record_err(
                   v_err_cnt,
                   C_NAME & ": FIFO not empty at end of test (" &
                   integer'image(v_count) & " pending)"
                 );
      end if;

      if v_valid_cnt /= v_accepted_cnt - v_flushed_cnt then
        record_err(
                   v_err_cnt,
                   C_NAME & ": count mismatch: accepted=" &
                   integer'image(v_accepted_cnt) &
                   " flushed=" & integer'image(v_flushed_cnt) &
                   " valid=" & integer'image(v_valid_cnt)
                 );
      end if;

      if v_valid_cnt = 0 then
        record_err(
                   v_err_cnt,
                   C_NAME & ": no valid results observed during simulation"
                 );
      end if;

      report c_NAME & " summary: cycles=" & integer'image(v_cycle) &
             " accepted=" & integer'image(v_accepted_cnt) &
             " flushed=" & integer'image(v_flushed_cnt) &
             " valid=" & integer'image(v_valid_cnt) &
             " errors=" & integer'image(v_err_cnt)
        severity note;

      mon_err_s(idx)  <= v_err_cnt;
      mon_done_s(idx) <= true;
      wait;

    end process monitor_proc;

  end generate gen_monitors;

  --! Aggregate errors from stimulus and all monitors, then stop the clock
  summary_proc : process is

    variable v_all_done  : boolean;
    variable v_total_err : natural;

  begin

    loop

      wait on mon_done_s;
      v_all_done := true;

      for i in mon_done_s'range loop

        v_all_done := v_all_done and mon_done_s(i);

      end loop;

      exit when v_all_done;

    end loop;

    wait for 0 ns;

    v_total_err := stim_err_cnt_s;

    for i in mon_err_s'range loop

      v_total_err := v_total_err + mon_err_s(i);

    end loop;

    report "total summary: stim_errors=" & integer'image(stim_err_cnt_s) &
           " total_errors=" & integer'image(v_total_err)
      severity note;

    if v_total_err > 0 then
      assert false
        report "TEST FAILED with " & integer'image(v_total_err) & " error(s)."
        severity failure;
    else
      report "TEST PASSED: all checks succeeded."
        severity note;
    end if;

    sim_done_s <= true;
    wait;

  end process summary_proc;

  --! Shared stimulus generator for directed, protocol, burst and random tests
  stim_proc : process is

    variable v_seed1    : positive;
    variable v_seed2    : positive;
    variable v_stim_err : natural;
    variable v_a        : std_logic_vector(31 downto 0);
    variable v_d        : std_logic_vector(15 downto 0);
    variable v_go       : natural;
    variable v_gap      : natural;

    function all_ready (
      rvec : std_logic_vector
    ) return boolean is
    begin

      for i in rvec'range loop

        if rvec(i) /= '1' then
          return false;
        end if;

      end loop;

      return true;

    end function all_ready;

    procedure wait_cycles (
      constant n : in natural
    ) is
    begin

      if n > 0 then

        for k in 1 to n loop

          wait until rising_edge(clk_s);

        end loop;

        wait for C_POST_EDGE_DRIVE;
      end if;

    end procedure wait_cycles;

    procedure reset_dut (
      constant n_cycles : in positive
    ) is
    begin

      rst_s      <= '1';
      start_s    <= '0';
      dividend_s <= (others => '0');
      divisor_s  <= (others => '0');
      wait_cycles(n_cycles);
      rst_s      <= '0';

    end procedure reset_dut;

    procedure wait_all_ready
    is

      variable v_waited : natural;

    begin

      while not all_ready(ready_s) loop

        if v_waited >= C_READY_TIMEOUT then
          record_err(v_stim_err, "Stimulus timeout waiting for all ready_o='1'");
          return;
        end if;

        wait until rising_edge(clk_s);
        wait for C_POST_EDGE_DRIVE;
        v_waited := v_waited + 1;

      end loop;

    end procedure wait_all_ready;

    procedure send_op (
      constant a          : in std_logic_vector(31 downto 0);
      constant d          : in std_logic_vector(15 downto 0);
      constant hold_start : in boolean := false
    ) is
    begin

      wait_all_ready;
      rst_s      <= '0';
      start_s    <= '1';
      dividend_s <= a;
      divisor_s  <= d;
      wait until rising_edge(clk_s);
      wait for C_POST_EDGE_DRIVE;

      if not hold_start then
        start_s <= '0';
      end if;

    end procedure send_op;

  begin

    v_seed1    := 12345;
    v_seed2    := 67890;
    v_stim_err := 0;

    -- 1. Initial reset check
    reset_dut(3);
    wait_cycles(2);

    -- 2. Directed corner cases (idle gap checks output hold on basic/area)
    for k in c_DIRECTED_CASES'range loop

      send_op(C_DIRECTED_CASES(k).a, C_DIRECTED_CASES(k).d);
      wait_all_ready;
      wait_cycles(2);

    end loop;

    -- 3. Back-to-back division by zero followed by nonzero op and immediate d=0
    send_op(x"11112222", x"0000", hold_start => true);
    send_op(x"33334444", x"0000", hold_start => true);
    send_op(x"00010003", x"0005", hold_start => false);
    wait_all_ready;
    send_op(x"ABCD1234", x"0000");
    wait_cycles(3);

    -- 4. start_i ignored while ready_o='0' on basic/area (accepted by speed)
    send_op(x"12345678", x"0007");
    wait_cycles(5);

    if ready_s(c_IDX_BASIC) /= '0' or ready_s(c_IDX_AREA) /= '0' then
      record_err(v_stim_err, "Expected basic/area ready_o='0' during calc");
    end if;

    start_s    <= '1';
    dividend_s <= x"DEADBEEF";
    divisor_s  <= x"0000";
    wait_cycles(1);
    start_s    <= '0';

    wait_cycles(15);

    if ready_s(c_IDX_BASIC) /= '0' or ready_s(c_IDX_AREA) /= '0' then
      record_err(
                 v_stim_err,
                 "Expected basic/area ready_o='0' during calc (second ignore check)"
               );
    end if;

    start_s    <= '1';
    dividend_s <= x"CAFEBABE";
    divisor_s  <= x"0003";
    wait_cycles(1);
    start_s    <= '0';

    wait_all_ready;
    wait_cycles(35);

    -- 5. Reset mid-operation in calc (also verifies rst_i overrides start_i)
    send_op(x"12345678", x"0007");
    wait_cycles(10);
    rst_s      <= '1';
    start_s    <= '1';
    dividend_s <= x"AAAAAAAA";
    divisor_s  <= x"0000";
    wait_cycles(2);
    rst_s      <= '0';
    start_s    <= '0';
    wait_cycles(40);

    -- 6. Reset right before fix executes on basic/area (cycle 32 after T0)
    send_op(x"87654321", x"000B");
    wait_cycles(32);

    if ready_s(c_IDX_BASIC) /= '0' or ready_s(c_IDX_AREA) /= '0' then
      record_err(
                 v_stim_err,
                 "Expected basic/area ready_o='0' in fix state before reset"
               );
    end if;

    reset_dut(1);
    wait_cycles(40);

    -- 7. Back-to-back streaming burst (fills speed pipeline and checks ordering)
    wait_all_ready;

    for k in 1 to c_BURST_LEN loop

      if k = 1 then
        v_a := x"FFFFFFFF";
        v_d := x"0001";
      elsif k = 2 then
        v_a := x"12345678";
        v_d := x"0000";
      elsif k = 3 then
        v_a := x"00000005";
        v_d := x"000A";
      elsif k = 4 then
        v_a := x"FFFFFFFF";
        v_d := x"FFFF";
      else
        rand_operand_pair(v_seed1, v_seed2, v_a, v_d);
      end if;

      start_s    <= '1';
      dividend_s <= v_a;
      divisor_s  <= v_d;
      wait until rising_edge(clk_s);
      wait for c_POST_EDGE_DRIVE;

    end loop;

    start_s <= '0';
    wait_all_ready;
    wait_cycles(45);

    -- 8. Reset mid-full-pipeline burst (discards in-flight ops across all DUTs)
    wait_all_ready;

    for k in 1 to 45 loop

      rand_operand_pair(v_seed1, v_seed2, v_a, v_d);
      start_s    <= '1';
      dividend_s <= v_a;
      divisor_s  <= v_d;
      wait until rising_edge(clk_s);
      wait for c_POST_EDGE_DRIVE;

    end loop;

    rst_s      <= '1';
    start_s    <= '1';
    dividend_s <= x"55AA55AA";
    divisor_s  <= x"0003";
    wait_cycles(1);
    start_s    <= '0';
    wait_cycles(1);
    rst_s      <= '0';
    wait_cycles(45);

    -- 9. Randomized single-operation phase with fixed seeds and varied bit widths
    for k in 1 to c_NUM_RANDOM loop

      rand_operand_pair(v_seed1, v_seed2, v_a, v_d);
      send_op(v_a, v_d);
      wait_all_ready;

      rand_range(v_seed1, v_seed2, 2, v_gap);
      wait_cycles(v_gap);

    end loop;

    -- 10. Randomized back-to-back streaming phase with idle bubbles
    for k in 1 to c_NUM_STREAM loop

      rand_range(v_seed1, v_seed2, 3, v_go);

      if v_go > 0 then
        rand_operand_pair(v_seed1, v_seed2, v_a, v_d);
        start_s    <= '1';
        dividend_s <= v_a;
        divisor_s  <= v_d;
      else
        start_s <= '0';
      end if;

      wait until rising_edge(clk_s);
      wait for c_POST_EDGE_DRIVE;

    end loop;

    start_s <= '0';

    -- Final drain to flush all pipelines and check idle hold behavior
    wait_all_ready;
    wait_cycles(45);

    stim_err_cnt_s <= v_stim_err;
    wait_cycles(1);
    test_done_s    <= true;
    wait;

  end process stim_proc;

end architecture arch;
