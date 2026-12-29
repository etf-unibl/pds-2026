-----------------------------------------------------------------------------
--
-- unit name:     nonrestoring_divider_speed
--
-- description:
--
--   This file implements a pipelined nonrestoring divider.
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

--! @file nonrestoring_divider_speed.vhd
--! @brief Speed-optimized (pipelined) nonrestoring divider

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Divider of a 32-bit unsigned number by a 16-bit unsigned number
--! @details The divider computes the quotient and the remainder using the nonrestoring division algorithm.
--! A division is requested by setting start_i while ready_o is '1'; the operands are sampled in that clock cycle.
--! When a new result is placed on the outputs, valid_o is '1' for exactly one clock cycle.
--! The outputs hold the result until the next result is produced.
--! Division by zero gives quotient 0xFFFFFFFF and the lower 16 bits of the dividend as the remainder.
--! After a reset, the pipeline holds no divisions, valid_o is '0' and both outputs are zero.

entity nonrestoring_divider_speed is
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
end entity nonrestoring_divider_speed;

--! @brief Pipelined divider that accepts a new division in every clock cycle
--! @details The circuit unrolls the 32 loop steps of the nonrestoring algorithm into 32 pipeline stages,
--! followed by a last stage that produces the outputs.
--! Stage k, k = 1 .. 32, performs step 32 - k of the algorithm: stage 1 performs step 31 and stage 32 performs step 0.
--! Stage 1 takes its operands directly from the inputs (r = 0, q = dividend_i, d = divisor_i, flag = start_i),
--! and every other stage takes them from the registers of the previous stage.
--! Each stage doubles the partial remainder, brings in the next dividend bit from the top of q,
--! subtracts the divisor if the partial remainder is non-negative or adds it if it is negative,
--! and appends the quotient bit taken from the sign of the new partial remainder.
--! Because the quotient bit comes from the new partial remainder, no extra shift is needed at the end.
--! Every arrow between two stages passes through a register, so each stage is one clock cycle.
--!
--! Each division carries everything it needs with it through the pipeline,
--! because up to 33 different divisions are in flight at the same time:
--! - r (18 bits): the partial remainder of this division;
--! - q (32 bits): the dividend bits still to be brought in and the quotient bits produced so far;
--! - d (16 bits): the divisor, needed by every step and by the last stage, and different for every division;
--! - flag (1 bit): '1' if the slot holds a real division, '0' if start_i was '0' in that clock cycle.
--!
--! The last stage corrects the remainder by adding the divisor if the final partial remainder is negative,
--! and replaces the quotient with 0xFFFFFFFF if the divisor is zero.
--! For a zero divisor every step adds or subtracts zero, so the partial remainder simply collects the dividend bits
--! and the remainder is already the lower 16 bits of the dividend.
--! The output registers load only when the flag of stage 32 is '1', so an empty slot leaves the outputs unchanged,
--! and valid_reg loads that flag on every clock edge, so valid_o is '1' in exactly the cycle with a new result.
--!
--! Every division, including a division by zero, goes through all 32 step stages and the last stage,
--! so the result appears 32 clock cycles after the cycle in which start_i was accepted.
--! A division by zero gets no shortcut: it would leave the pipeline before earlier divisions
--! and break the rule that results come out in the order they were accepted.
--! ready_o is always '1': every stage hands its contents to the next stage on every clock edge
--! and never needs more than one cycle, so the pipeline never stalls and a new division can be accepted in every cycle.
--! This is also why Quartus warns that an output pin is stuck at VCC: ready_o is the constant '1', so the warning is expected.
--! The throughput is one division per clock cycle.
--!
--! The price is the register count: each stage holds 18 + 32 + 16 + 1 = 67 bits,
--! so the 32 stages hold 2144 bits and the last stage adds 49 (quotient 32, remainder 16, valid 1), 2193 bits in total.
--! Quartus turned the bits that pass unchanged through many stages into shift registers in block memory,
--! so the report shows 1744 registers and 690 memory bits instead of 2193 registers.
--! The table in the stage diagram counts the 2144 + 49 = 2193 bits of the VHDL description, not the registers after synthesis.
--! The basic divider uses 138 registers, so the pipeline uses about 13 times as many.
--! At the maximum clock frequency of each version, the pipeline performs about 91 million divisions per second
--! and the basic divider about 4.2 million, so the pipeline has about 21 times the throughput.
--! This probably underestimates the advantage, because placement of the I/O registers limits the Fmax of the pipeline:
--! at the same clock frequency, such as the 50 MHz of the board,
--! the ratio is 34 (one division per cycle against one per 34 cycles).
--!
--! The critical path goes from stages(32).d(7) to quotient_o_reg(26), in the last stage,
--! through the divisor = 0 comparator and the quotient multiplexer.
--! The comparator output drives the multiplexers of all 32 quotient bits (fanout 32),
--! and quotient_o_reg(26) is placed in the I/O output register.
--! Its data delay is 11.349 ns (Slow 1100mV 85C Model): about 1.31 ns of logic and 10.04 ns of wiring,
--! with 7.61 ns in the last wire alone, the hop from the pipeline to the I/O output register.
--! The step stages themselves are shorter: each holds a single 18-bit addition or subtraction between two registers,
--! so the path is limited by placement, not by the arithmetic, and no multicycle path is needed.
--! @image html 65_nonrestoring_divider_speed_stages.png "Stage diagram of the pipelined divider" width=800

architecture arch of nonrestoring_divider_speed is

  --! Registers of one pipeline stage: everything one division carries with it

  type t_regs is record
    r    : std_logic_vector(17 downto 0);
    q    : std_logic_vector(31 downto 0);
    d    : std_logic_vector(15 downto 0);
    flag : std_logic;
  end record t_regs;

  --! Registers of the 32 step stages, index k is stage k

  type t_regs_array is array (1 to 32) of t_regs;

  signal stages : t_regs_array; --! Pipeline registers of the step stages

  signal remainder_o_reg : std_logic_vector(15 downto 0); --! Output register that drives remainder_o
  signal quotient_o_reg  : std_logic_vector(31 downto 0); --! Output register that drives quotient_o
  signal valid_reg       : std_logic;                     --! Register that drives valid_o, loads the flag of stage 32

  --! One step of the nonrestoring algorithm: computes the registers of a stage from those of the previous stage

  function step (
    prev : t_regs
  ) return t_regs
  is

    variable nxt : t_regs;

  begin

    if prev.r(17) = '0' then
      nxt.r := std_logic_vector(signed(prev.r(16 downto 0) & prev.q(31)) - signed("00" & prev.d));
    else
      nxt.r := std_logic_vector(signed(prev.r(16 downto 0) & prev.q(31)) + signed("00" & prev.d));
    end if;

    nxt.q := prev.q(30 downto 0) & (not nxt.r(17));

    nxt.d := prev.d;

    nxt.flag := prev.flag;

    return nxt;

  end function step;

begin

  --! Pipeline registers of the 32 step stages and the last stage, with synchronous reset
  pipeline_proc : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      -- Stage 1: one step on the operands taken straight from the inputs
      stages(1) <= step((r => (others => '0'), q => dividend_i, d => divisor_i, flag => start_i));

      -- Stages 2 .. 32: one step on the registers of the previous stage
      for k in 2 to 32 loop

        stages(k) <= step(stages(k - 1));

      end loop;

      -- Last stage: valid_reg follows the flag of stage 32 on every clock edge
      valid_reg <= stages(32).flag;

      -- The output registers load only when stage 32 holds a real division
      if stages(32).flag = '1' then
        -- Divide by zero: the quotient is all ones, the remainder is already the lower dividend bits
        if unsigned(stages(32).d) = 0 then
          quotient_o_reg <= x"FFFFFFFF";
        else
          quotient_o_reg <= stages(32).q;
        end if;

        -- Correct the remainder if the final partial remainder is negative
        if stages(32).r(17) = '0' then
          remainder_o_reg <= stages(32).r(15 downto 0);
        else
          remainder_o_reg <= std_logic_vector(unsigned(stages(32).r(15 downto 0)) + unsigned(stages(32).d));
        end if;
      end if;

      -- Synchronous reset overrides the assignments above;
      -- r, q and d of every stage are never used while their flag is '0'
      if rst_i = '1' then

        for k in 1 to 32 loop

          stages(k).flag <= '0';

        end loop;

        valid_reg       <= '0';
        quotient_o_reg  <= (others => '0');
        remainder_o_reg <= (others => '0');
      end if;
    end if;

  end process pipeline_proc;

  ready_o     <= '1';
  quotient_o  <= quotient_o_reg;
  remainder_o <= remainder_o_reg;
  valid_o     <= valid_reg;

end architecture arch;
