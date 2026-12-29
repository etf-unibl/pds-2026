-----------------------------------------------------------------------------
--
-- unit name:     nonrestoring_divider_basic
--
-- description:
--
--   This file implements a simple nonrestoring divider.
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

--! @file nonrestoring_divider_basic.vhd
--! @brief Simple nonrestoring divider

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

entity nonrestoring_divider_basic is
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
end entity nonrestoring_divider_basic;

--! @brief FSM with datapath (ASMD) with all loop steps in a single state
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
--! The latency, counted in clock cycles from the clock edge that accepts start_i to the edge after which valid_o is '1',
--! is 33 clock cycles for a division by a nonzero divisor and 0 clock cycles for a division by zero.
--! The critical path goes from r_reg[0] to remainder_o_reg[0], in the fix state, through the adder that corrects the remainder.
--! Its data delay is 7.347 ns (Slow 1100mV 85C Model).
--! Of the 7.35 ns data path, only about 2.06 ns is logic.
--! The other ~5.3 ns is interconnect, and a single hop accounts for 4.27 ns of it.
--!
--! <b>Comparison of the three realizations</b>
--!
--! Resources, with the default settings and with DSP Block Balancing = Logic Elements (LE):
--!
--! | Realization | ALMs | Registers | DSP blocks | ALMs (LE) | Registers (LE) | DSP blocks (LE) |
--! | ----------- | ---- | --------- | ---------- | --------- | -------------- | --------------- |
--! | basic       | 78   | 138       | 0          | 78        | 138            | 0               |
--! | area        | 75   | 137       | 0          | 75        | 137            | 0               |
--! | speed       | 609  | 1744      | 0          | 609       | 1744           | 0               |
--!
--! Timing (Fmax and path delay from the Slow 1100mV 85C Model, slack the worst over all corners):
--!
--! | Realization | Fmax       | Longest path delay | Latency | Throughput | Worst setup slack | Worst hold slack |
--! | ----------- | ---------- | ------------------ | ------- | ---------- | ----------------- | ---------------- |
--! | basic       | 144.03 MHz |  7.347 ns          | 33      | 1/34       | 4.009 ns          | 0.123 ns         |
--! | area        | 138.43 MHz |  7.602 ns          | 33      | 1/34       | 4.016 ns          | 0.125 ns         |
--! | speed       |  90.86 MHz | 11.349 ns          | 32      | 1          | 3.996 ns          | 0.141 ns         |
--!
--! basic uses one adder/subtractor for the loop and a separate 16-bit adder for the correction.
--! area shares them, but an adder is cheap in Cyclone V (each ALM has two dedicated adder bits with a carry chain),
--! so removing one saves little, while the multiplexer that sharing puts in front of the adder costs LUTs
--! and lengthens the critical path. The two are therefore about the same size: the difference of 3 ALMs is within
--! the variation between two syntheses, and an independent synthesis (Quartus 25.1) gave 75 ALMs for both.
--! speed unrolls the loop, so every step has its own adder and registers that carry the operands of its division.
--! That makes it many times larger, but it accepts a new division every cycle instead of every 34,
--! and it saves one cycle of latency because stage 1 performs the first step on the edge that samples the operands.
--! Its lower Fmax comes not from the arithmetic but from the last stage, where the divisor = 0 test drives all 32 quotient bits
--! and the result travels far across the larger design to the I/O registers.
--! In all three versions the last wire to an output register in an I/O cell dominates the critical path, so placement limits Fmax.
--! The absolute Fmax values therefore change from one compilation to another and are not a property of the design alone:
--! in the board design, where the results go to internal registers, all three dividers together reach 182.35 MHz
--! (measured in the review with Quartus 25.1).
--! The worst setup slack does not follow Fmax because Fmax counts only clk-to-clk paths,
--! while I/O paths are timed against clk_virt.
--! The internal critical paths would leave 9 to 13 ns of slack, so in all three versions the worst slack is on an I/O path
--! that does not depend on the realization,
--! such as an output register in an I/O cell driving its pin against the 8 ns output delay,
--! which is why it is almost the same everywhere.
--! All three meet 50 MHz, so basic suits occasional divisions and speed suits divisions that arrive back to back.
--!
--! <b>Timing constraints (nonrestoring_divider_basic.sdc)</b>
--! - create_clock clk, 20 ns: 50 MHz is the DE1-SoC board clock that clocks the system; it is the requirement, not the goal.
--! - create_clock clk_virt, 20 ns: models the clock of the neighbouring registers outside the divider
--!   (operand_entry, board_sync, latency_counter, page_select); the I/O delays are referenced to it.
--! - derive_clock_uncertainty: subtracts Quartus' device-specific jitter margin from every setup and hold check.
--! - set_input_delay -max 5 / -min 2: -max is the neighbour's slowest clock-to-output delay plus wiring (setup check);
--!   -min is the earliest the input can change after the clock edge (hold check).
--! - set_output_delay -max 8 / -min 0: -max is the wiring, extra logic and setup time on the receiving side,
--!   leaving the divider 12 ns (setup check); -min assumes the receiver's wiring adds nothing beyond its hold time,
--!   the cautious case (hold check).
--!
--! In the ASMD chart r_reg is 18-bit signed, q_reg 32-bit unsigned, d_reg 16-bit unsigned (zero-extended to 18 bits)
--! and i_reg 5-bit unsigned; r_reg << 1 discards bit 17. ready_o is '1' only in the idle state and '0' in calc and fix.
--! @image html 65_nonrestoring_divider_basic_asmd.png "ASMD chart of the basic divider" width=800

architecture arch of nonrestoring_divider_basic is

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

        -- One step of the algorithm: r = 2 * r + q(31) - d if r >= 0, otherwise r = 2 * r + q(31) + d;
        -- the appended quotient bit comes from the sign of the old r
        if r_reg(17) = '0' then
          q_next <= q_reg(30 downto 0) & '1';
          r_next <= std_logic_vector(signed(r_reg(16 downto 0) & q_reg(31)) - signed("00" & d_reg));
        else
          q_next <= q_reg(30 downto 0) & '0';
          r_next <= std_logic_vector(signed(r_reg(16 downto 0) & q_reg(31)) + signed("00" & d_reg));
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
          remainder_o_next <= std_logic_vector(unsigned(r_reg(15 downto 0)) + unsigned(d_reg));
        end if;

    end case;

  end process state_next_proc;

  valid_o     <= valid_reg;
  quotient_o  <= quotient_o_reg;
  remainder_o <= remainder_o_reg;

end architecture arch;
