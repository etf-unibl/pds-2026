-----------------------------------------------------------------------------
--
-- unit name:     INTEGER_SQRT_AREA
--
-- description:
--
--   This file implements the integer square root of a 32-bit unsigned
--   number (digit-by-digit method), optimized for area by resource and
--   functionality sharing.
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

--! @file integer_sqrt_area.vhd
--! @brief integer square root, realization optimized for area

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief integer square root of a 32-bit unsigned number (area optimized)
--! @details Computes root_o = floor(sqrt(x_i)) with the digit-by-digit
--! method, without the * operator. Ports and handshake are the same as in
--! integer_sqrt_basic: start_i is accepted in a clock period in which
--! ready_o is '1', and x_i is sampled at the same clock edge; valid_o is '1'
--! for one clock period when root_o gets a new result, and root_o keeps the
--! result until the next one. Reset rst_i is synchronous and active high.

entity integer_sqrt_area is
  port (
    clk_i   : in    std_logic;                     --! clock (50 MHz)
    rst_i   : in    std_logic;                     --! synchronous reset, active high
    start_i : in    std_logic;                     --! start request
    x_i     : in    std_logic_vector(31 downto 0); --! input number
    ready_o : out   std_logic;                     --! '1' when start_i is accepted
    root_o  : out   std_logic_vector(15 downto 0); --! result floor(sqrt(x))
    valid_o : out   std_logic);                    --! '1' for one clock with a new result
end entity integer_sqrt_area;

--! @brief FSMD with shared functional units
--! @details The ASMD chart and the number of clock periods are the same as
--! in integer_sqrt_basic (states idle and op, one loop step per clock), so
--! the results are identical bit by bit and clock by clock. The data path is
--! reduced by two sharing techniques:
--!
--! 1. Functionality sharing of the subtractor and the comparator. Instead of
--!    a comparator rem >= trial and a separate subtractor rem - trial, only
--!    one subtractor with one extra bit is used:
--!    @verbatim
--!    diff = ('0' & rem) - ('0' & trial)      -- 19 bits
--!    rem >= trial  <=>  diff(18) = '0'       -- no borrow
--!    @endverbatim
--!
--! 2. No multiplexer for x(2i+1 downto 2i). The operand register is a shift
--!    register: the current pair of bits is always x_reg(31 downto 30), and
--!    x_reg is shifted left by two bits in every step. The 16-to-1
--!    multiplexer controlled by the loop index is removed; the loop index
--!    is only used to detect the last step.
--!
--! Latency: 16 clock periods from the edge on which start_i is accepted to
--! the edge on which the result appears; a new operation can be accepted
--! every 17 clock periods.
--!
--! ### Critical path and timing constraints
--!
--! Critical path (Report Timing, setup, clk_i to clk_i, Slow 1100mV 85C):
--! from x_reg[30] through the carry chain of the shared 19-bit subtractor
--! (Add0) to rem_reg[0]. Data delay 3.604 ns, setup slack 15.789 ns.
--! x_reg(31 downto 30) are the two least significant bits of rem_shift_s,
--! so a change of these bits can propagate through the whole carry chain to
--! the borrow bit diff_s(18). Compared to integer_sqrt_basic, the
--! multiplexer and the comparator are no longer on the path, so the
--! data delay is shorter (3.604 ns instead of 5.675 ns).
--!
--! Worst setup slack of all paths (2.852 ns, Slow 1100mV 85C Model): the
--! path from the input rst_i to the output ready_o (data delay 13.148 ns),
--! the same kind of path without a register as in integer_sqrt_basic.
--!
--! Timing constraints (integer_sqrt_area.sdc) are the same as for the basic
--! realization: 50 MHz clock, input and output delays relative to a virtual
--! 50 MHz clock, rst_i constrained as a synchronous input, no exceptions.
--!
--! @see integer_sqrt_basic for the comparison table of the three
--! realizations.
--!
--! @image html 68_asmd_area.png "ASMD chart of the area optimized realization" width=600

architecture arch of integer_sqrt_area is

  type t_state is (idle, op); --! idle: waiting for start, op: one loop step per clock

  signal state_reg   : t_state;               --! current state
  signal state_next  : t_state;               --! next state
  signal x_reg       : unsigned(31 downto 0); --! operand shift register
  signal x_next      : unsigned(31 downto 0); --! next value of the operand register
  signal i_reg       : unsigned(3 downto 0);  --! loop index i
  signal i_next      : unsigned(3 downto 0);  --! next value of the loop index
  signal rem_reg     : unsigned(17 downto 0); --! partial remainder
  signal rem_next    : unsigned(17 downto 0); --! next value of the remainder
  signal root_reg    : unsigned(15 downto 0); --! partial root
  signal root_next   : unsigned(15 downto 0); --! next value of the partial root
  signal out_reg     : unsigned(15 downto 0); --! output register (result)
  signal out_next    : unsigned(15 downto 0); --! next value of the output register
  signal valid_reg   : std_logic;             --! output register for valid_o
  signal valid_next  : std_logic;             --! next value of valid_reg
  signal rem_shift_s : unsigned(17 downto 0); --! 4 * rem + x(31 downto 30)
  signal trial_s     : unsigned(17 downto 0); --! 4 * root + 1
  signal diff_s      : unsigned(18 downto 0); --! shared subtractor, bit 18 is the borrow
  signal ge_s        : std_logic;             --! rem_shift_s >= trial_s (no borrow)
  signal root_step_s : unsigned(15 downto 0); --! root after the current step

begin

  --! Control registers with synchronous reset
  control_registers : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        state_reg <= idle;
        out_reg   <= (others => '0');
        valid_reg <= '0';
      else
        state_reg <= state_next;
        out_reg   <= out_next;
        valid_reg <= valid_next;
      end if;
    end if;

  end process control_registers;

  --! Data registers (no reset needed, they are loaded on start)
  data_registers : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      x_reg    <= x_next;
      i_reg    <= i_next;
      rem_reg  <= rem_next;
      root_reg <= root_next;
    end if;

  end process data_registers;

  --! Functional units: one shared subtractor, the borrow is the comparison
  rem_shift_s <= rem_reg(15 downto 0) & x_reg(31 downto 30);
  trial_s     <= root_reg & "01";
  diff_s      <= ('0' & rem_shift_s) - ('0' & trial_s);
  ge_s        <= not diff_s(18);
  root_step_s <= root_reg(14 downto 0) & ge_s;

  --! Next-state logic and routing multiplexers (ASMD chart)
  next_state_logic : process(state_reg, x_reg, i_reg, rem_reg, root_reg, out_reg,
                             start_i, x_i, ge_s, diff_s, rem_shift_s, root_step_s) is
  begin

    state_next <= state_reg;
    x_next     <= x_reg;
    i_next     <= i_reg;
    rem_next   <= rem_reg;
    root_next  <= root_reg;
    out_next   <= out_reg;
    valid_next <= '0';

    case state_reg is

      when idle =>

        if start_i = '1' then
          x_next     <= unsigned(x_i);
          i_next     <= (others => '1');
          rem_next   <= (others => '0');
          root_next  <= (others => '0');
          state_next <= op;
        end if;

      when op =>

        if ge_s = '1' then
          rem_next <= diff_s(17 downto 0);
        else
          rem_next <= rem_shift_s;
        end if;

        x_next    <= x_reg(29 downto 0) & "00";
        root_next <= root_step_s;
        i_next    <= i_reg - 1;

        if i_reg = 0 then
          out_next   <= root_step_s;
          valid_next <= '1';
          state_next <= idle;
        end if;

    end case;

  end process next_state_logic;

  ready_o <= '1' when state_reg = idle and rst_i = '0' else
             '0';
  root_o  <= std_logic_vector(out_reg);
  valid_o <= valid_reg;

end architecture arch;
