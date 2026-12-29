-----------------------------------------------------------------------------
--
-- unit name:     nonrestoring_divider_area
--
-- description:
--
--   This file implements an area optimized nonrestoring divider.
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

--! @file nonrestoring_divider_area.vhd
--! @brief Area-optimized nonrestoring divider

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Divider of a 32-bit unsigned number by a 16-bit unsigned number
--! @details The divider computes the quotient and the remainder using the nonrestoring division algorithm.
--! A division is requested by setting start_i while ready_o is '1'; the operands are sampled in that clock cycle.
--! When a new result is placed on the outputs, valid_o is '1' for exactly one clock cycle.
--! The outputs hold the result until the next result is produced.
--! Division by zero gives quotient 0xFFFFFFFF and the lower 16 bits of the dividend as the remainder.
--! After a reset, the divider is in the idle state, valid_o is '0' and both outputs are zero.
--! The remainder addition/subtraction and correction are performed by a single adder/subtractor,
--! which is shared between the loop steps and the final correction step.
--! This is possible because only one of the operations is needed in any clock cycle.

entity nonrestoring_divider_area is
  port (
    clk_i       : in    std_logic;                     --! Clock input, rising edge
    rst_i       : in    std_logic;                     --! Synchronous reset, active high
    start_i     : in    std_logic;                     --! Division request, accepted while ready_o is '1'
    dividend_i  : in    std_logic_vector(31 downto 0); --! Dividend, unsigned
    divisor_i   : in    std_logic_vector(15 downto 0); --! Divisor, unsigned
    ready_o     : out   std_logic;                     --! '1' while the divider can accept start_i
    quotient_o  : out   std_logic_vector(31 downto 0); --! Quotient of the last division
    remainder_o : out   std_logic_vector(15 downto 0); --! Remainder of the last division
    valid_o     : out   std_logic);                    --! '1' for one clock cycle when a new result appears on the outputs
end entity nonrestoring_divider_area;

--! @brief FSM with datapath (ASMD) with all loop steps in a single state optimized for area
--! @details The circuit implements the ASMD chart with three states: idle, calc and fix.
--! In the idle state the divider waits for start_i. A division by zero is answered immediately,
--! while any other division loads the datapath registers and moves to the calc state.
--! The calc state performs one step of the nonrestoring algorithm per clock cycle, 32 steps in total.
--! In each step the partial remainder is doubled, the next dividend bit is brought in from the top of q_reg,
--! and the divisor is subtracted if the partial remainder is non-negative, or added if it is negative.
--! The same q_reg holds the dividend bits that are still to be brought in and the quotient bits produced so far.
--! The quotient bit appended in each step is taken from the sign of the old partial remainder,
--! so the quotient bits are delayed by one step.
--! The fix state appends the missing last quotient bit, which also shifts out the extra first bit,
--! and corrects the remainder by adding the divisor if the final partial remainder is negative.
--! The results are written directly into the output registers together with valid_reg,
--! so valid_o is '1' in the same clock cycle in which the new result first appears on the outputs.
--! Three operations share one 18-bit adder/subtractor: the subtraction and the addition of the loop step
--! in the calc state, and the remainder correction in the fix state.
--! Sharing is possible because only one of them is needed in any clock cycle: the two loop operations exclude
--! each other by the sign of r_reg, and the correction happens in a different state.
--! All three use the same second operand b = "00" & d_reg, so only the first operand a needs a multiplexer.
--! In both states r_reg(17) selects between addition and subtraction, and in the fix state the correction
--! needs addition exactly when r_reg(17) is '1', so the sharing adds no control logic.
--! The correction only needs 16 bits and takes them from the lower 16 bits of the 18-bit sum, which are the same.
--! The loop counter keeps its own 5-bit decrementer, because i_reg - 1 is needed in every calc cycle,
--! in the same cycle as the loop step, so sharing the adder would add a clock cycle to every step.
--! A 5-bit decrementer is also smaller than the multiplexers that sharing would add in front of the 18-bit adder.
--! The gain is small: 75 ALMs instead of 78 for the basic divider, which is within the variation between two syntheses
--! (an independent synthesis with Quartus 25.1 gave 75 ALMs for both), because the multiplexer in front of a
--! costs about as much as the adder it saves.
--! The latency, counted in clock cycles from the clock edge that accepts start_i to the edge after which valid_o is '1',
--! is 33 clock cycles for a division by a nonzero divisor and 0 clock cycles for a division by zero.
--! The critical path goes from q_reg[31] to remainder_o_reg[2], through the shared adder/subtractor and the output multiplexer.
--! It enters the adder at bit 0 (q_reg(31) is the lowest bit of a in the calc state), ripples through the carry chain
--! to bit 2 and ends at remainder_o_reg[2], which is placed in the I/O output register.
--! remainder_o_reg takes the adder's result only in the fix state, while q_reg(31) reaches the adder only in the calc state,
--! so in operation no value travels along this whole path in one clock cycle and it is functionally a false path.
--! Static timing analysis still reports it, because the multiplexer in front of a is ordinary combinational logic.
--! Its data delay is 7.602 ns (Slow 1100mV 85C Model): about 1.93 ns of logic and 5.67 ns of wiring,
--! with 3.22 ns in the last wire alone, the hop to the I/O output register.
--!
--! In the ASMD chart r_reg is 18-bit signed, q_reg 32-bit unsigned, d_reg 16-bit unsigned (zero-extended to 18 bits)
--! and i_reg 5-bit unsigned; r_reg << 1 discards bit 17. ready_o is '1' only in the idle state and '0' in calc and fix.
--! @image html 65_nonrestoring_divider_area_asmd.png "ASMD chart of the area-optimized divider" width=800

architecture arch of nonrestoring_divider_area is

  --! States of the divider FSM

  type t_state is (idle, calc, fix);

  --! Current state of the FSM
  signal state_reg : t_state;
  --! Next state of the FSM
  signal state_next : t_state;

  --! Register that drives valid_o
  signal valid_reg : std_logic;
  --! Next value of valid_reg
  signal valid_next : std_logic;
  --! @brief Partial remainder, 18-bit two's complement
  --! @details After every step the partial remainder stays in the range -d .. d - 1, which fits in 17 bits.
  --! The intermediate value 2 * r + q(31) reaches up to 2 * d - 1 before the divisor is added or subtracted,
  --! and needs 18 bits, so with 18 bits no value in the computation overflows.
  signal r_reg : std_logic_vector(17 downto 0);
  --! Next value of the partial remainder
  signal r_next : std_logic_vector(17 downto 0);
  --! Dividend bits still to be brought in and quotient bits produced so far
  signal q_reg : std_logic_vector(31 downto 0);
  --! Next value of q_reg
  signal q_next : std_logic_vector(31 downto 0);
  --! Divisor sampled when the division is accepted, 16-bit unsigned (zero-extended to 18 bits before it is added or subtracted)
  signal d_reg : std_logic_vector(15 downto 0);
  --! Next value of d_reg
  signal d_next : std_logic_vector(15 downto 0);
  --! Loop counter, counts from 31 down to 0
  signal i_reg : unsigned(4 downto 0);
  --! Next value of the loop counter
  signal i_next : unsigned(4 downto 0);
  --! Output register that drives quotient_o
  signal quotient_o_reg : std_logic_vector(31 downto 0);
  --! Next value of quotient_o_reg
  signal quotient_o_next : std_logic_vector(31 downto 0);
  --! Output register that drives remainder_o
  signal remainder_o_reg : std_logic_vector(15 downto 0);
  --! Next value of remainder_o_reg
  signal remainder_o_next : std_logic_vector(15 downto 0);
  --! First operand of the adder/subtractor
  signal a : signed(17 downto 0);
  --! Second operand of the adder/subtractor
  signal b : signed(17 downto 0);
  --! Result of the adder/subtractor
  signal sum : signed(17 downto 0);

begin

  --! State register, datapath registers and output registers with synchronous reset
  state_reg_proc : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      state_reg       <= state_next;
      valid_reg       <= valid_next;
      r_reg           <= r_next;
      q_reg           <= q_next;
      d_reg           <= d_next;
      i_reg           <= i_next;
      quotient_o_reg  <= quotient_o_next;
      remainder_o_reg <= remainder_o_next;

      -- Synchronous reset overrides the assignments above;
      -- r_reg, q_reg, d_reg and i_reg are always loaded before they are used
      if rst_i = '1' then
        state_reg       <= idle;
        valid_reg       <= '0';
        quotient_o_reg  <= (others => '0');
        remainder_o_reg <= (others => '0');
      end if;
    end if;

  end process state_reg_proc;

  --! Next-state logic, datapath logic and Moore output ready_o
  state_next_proc : process(all) is
  begin

    -- Default assignments: ready_o is '0' and every register holds its value
    ready_o          <= '0';
    state_next       <= state_reg;
    valid_next       <= valid_reg;
    r_next           <= r_reg;
    q_next           <= q_reg;
    d_next           <= d_reg;
    i_next           <= i_reg;
    quotient_o_next  <= quotient_o_reg;
    remainder_o_next <= remainder_o_reg;
    a                <= signed(r_reg);

    case state_reg is

      when idle =>

        ready_o <= '1';

        if start_i = '1' then
          if unsigned(divisor_i) = 0 then
            -- Division by zero: the result is produced immediately
            state_next       <= idle;
            valid_next       <= '1';
            quotient_o_next  <= x"FFFFFFFF";
            remainder_o_next <= dividend_i(15 downto 0);
          else
            -- Sample the operands and initialize the loop
            state_next <= calc;
            valid_next <= '0';
            r_next     <= (others => '0');
            q_next     <= dividend_i;
            d_next     <= divisor_i;
            i_next     <= to_unsigned(31, 5);
          end if;
        else
          state_next <= idle;
          valid_next <= '0';
        end if;

      when calc =>

        i_next <= i_reg - 1;
        a      <= signed(r_reg(16 downto 0) & q_reg(31));

        -- One step of the algorithm: r = 2 * r + q(31) - d if r >= 0, otherwise r = 2 * r + q(31) + d;
        -- the appended quotient bit comes from the sign of the old r
        if r_reg(17) = '0' then
          q_next <= q_reg(30 downto 0) & '1';
          r_next <= std_logic_vector(sum);
        else
          q_next <= q_reg(30 downto 0) & '0';
          r_next <= std_logic_vector(sum);
        end if;

        -- The test sees the old value of i_reg, so the loop runs for i = 31 .. 0
        if i_reg = 0 then
          state_next <= fix;
        else
          state_next <= calc;
        end if;

      when fix =>

        -- Append the last quotient bit and publish the result
        quotient_o_next <= q_reg(30 downto 0) & (not r_reg(17));
        valid_next      <= '1';
        state_next      <= idle;

        -- Correct the remainder if the final partial remainder is negative
        if r_reg(17) = '0' then
          remainder_o_next <= r_reg(15 downto 0);
        else
          remainder_o_next <= std_logic_vector(sum(15 downto 0));
        end if;

    end case;

  end process state_next_proc;

  b   <= signed("00" & d_reg);
  sum <= a - b when r_reg(17) = '0' else
         a + b;

  valid_o     <= valid_reg;
  quotient_o  <= quotient_o_reg;
  remainder_o <= remainder_o_reg;

end architecture arch;
