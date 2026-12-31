-----------------------------------------------------------------------------
--
-- unit name:     SEQUENTIAL_MULTIPLIER_SPEED
--
-- description:
--
--   This file implements a pipelined 16-bit unsigned add-and-shift
--   multiplier that accepts a new operation in every clock cycle.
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
--! @brief Pipelined add-and-shift multiplier of two 16-bit unsigned numbers

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Pipelined multiplier (speed-optimized realization)
--! @details The ports are the same as in sequential_multiplier_basic. The
--! multiplier is always ready, except during reset: ready_o = not rst_i, so an
--! operation is accepted in every clock cycle in which start_i = '1' and
--! rst_i = '0' (the operands are sampled at the rising edge). valid_o = '1' for one clock cycle for every result and c_o
--! holds the last result until the next one. The results come in the order
--! of acceptance. The latency is 15 clock cycles, counted as in
--! latency_counter of the DE1-SoC harness: from the clock edge that accepts
--! the operation to the edge after which valid_o = '1' (a register that
--! samples valid_o sees it 16 edges after the accepting edge). The throughput
--! is one operation per clock cycle. Reset is synchronous and active high and
--! it discards all operations that are in the pipeline.

entity sequential_multiplier_speed is
  port (
    clk_i   : in    std_logic;                     --! Clock, rising edge active
    rst_i   : in    std_logic;                     --! Synchronous reset, active high
    start_i : in    std_logic;                     --! Start request, active high
    a_i     : in    std_logic_vector(15 downto 0); --! Multiplicand
    b_i     : in    std_logic_vector(15 downto 0); --! Multiplier
    ready_o : out   std_logic;                     --! '1' except during reset
    c_o     : out   std_logic_vector(31 downto 0); --! Product
    valid_o : out   std_logic);                    --! '1' for one clock cycle when c_o is new
end entity sequential_multiplier_speed;

--! @brief Pipeline with one iteration of the algorithm in every stage
--! @details The loop of the add-and-shift algorithm is unrolled into 16
--! stages, one stage for every bit of the multiplier. Stage i performs
--! iteration i: it adds a to the upper half of the register r if r(0) = '1'
--! and shifts r to the right, r <= s & r(15 downto 1), as in the area-optimized
--! realization (r is loaded with "0000h" & b_i before the first stage).
--! Registers between the stages hold r, the operand a (the next stage needs
--! the operand of the same operation, while the previous stage already works
--! on another operation) and the valid bit of the operation. The operand a is
--! not needed after the last stage. The registers of a stage are loaded only
--! when the operation in front of it is valid, so a bubble in the pipeline
--! never changes the result register: c_o holds its value until the next
--! result. The reset clears the valid bits and the result register.
--!
--! @image html 67_phases_speed.png "Phases of the pipelined multiplier" width=800
--!
--! @par Critical path
--! The longest path between two registers starts at r_reg(15) (the register
--! after the stage 15), goes through the 17-bit adder and the load logic of
--! the stage 16, and ends at the result register r_reg(16). In the Slow
--! 1100mV 85C model its data delay is 6.788 ns, so with the clock period of
--! 20 ns the setup slack is 13.964 ns and Fmax is 165.67 MHz. Most of the delay
--! is not the adder: the result register r_reg(16) is placed in the output
--! cell of the FPGA, next to the pins, and 3.047 ns of the path is the routing
--! to it. Therefore Fmax is not higher than in the other two realizations,
--! although every stage has only one adder. The advantage of the pipeline is
--! the throughput, which is 18 times higher at the same clock frequency.
--!
--! @image html 67_speed_critical_path.png "Critical path of the pipelined multiplier" width=800
--!
--! @par Resources and timing
--! The values are taken from Quartus Prime Lite 20.1 (device 5CSEMA5F31C6,
--! clock of 50 MHz, timing model Slow 1100mV 85C). The results with DSP Block
--! Balancing = Logic Elements are the same as the default ones, because none
--! of the realizations contains a multiplier that could be placed in a DSP
--! block. Latency is counted as in latency_counter of the DE1-SoC harness.
--!
--! | Quantity                       | basic            | area             | speed        |
--! | ------------------------------ | ---------------- | ---------------- | ------------ |
--! | ALMs                           | 40               | 35               | 263          |
--! | Registers                      | 108              | 92               | 789          |
--! | DSP blocks                     | 0                | 0                | 0            |
--! | Fmax                           | 192.64 MHz       | 245.46 MHz       | 165.67 MHz   |
--! | Delay of the longest path      | 4.581 ns         | 3.826 ns         | 6.788 ns     |
--! | Latency                        | 16 cycles        | 16 cycles        | 15 cycles    |
--! | Throughput                     | 1 op / 18 cycles | 1 op / 18 cycles | 1 op / cycle |
--! | Worst setup slack (Slow 85C)   | 6.796 ns         | 5.245 ns         | 7.108 ns     |
--! | Worst hold slack (Slow 85C)    | 0.153 ns         | 0.233 ns         | 0.320 ns     |
--! | Worst setup slack (all models) | 4.329 ns         | 5.245 ns         | 7.108 ns     |
--! | Worst hold slack (all models)  | 0.123 ns         | 0.124 ns         | 0.138 ns     |
--!
--! The pipeline uses about 7 times more ALMs and registers than the basic
--! realization: every stage has its own adder and its own registers for r, a
--! and the valid bit (16 x 32 + 15 x 16 + 16 = 768 flip-flops in the code, the
--! rest is duplicated by the Fitter). In return, a new operation is accepted
--! in every clock cycle. The worst setup slack belongs to the combinational
--! path from the input rst_i to the output ready_o (relative to clk_virt). The
--! last two rows are the worst values over all four timing models (Multicorner
--! Timing Analysis Summary). The setup and hold slack of all paths is positive
--! in every model and there are no unconstrained paths.
--!
--! @par Timing constraints (sequential_multiplier_speed.sdc)
--! - create_clock on clk_i with the period of 20 ns sets the required
--!   frequency of 50 MHz.
--! - The virtual clock clk_virt has the same period and has no port. It is the
--!   clock of the external devices, and the input and output delays are
--!   given relative to it.
--! - derive_clock_uncertainty adds the clock uncertainty (jitter) calculated
--!   by Quartus.
--! - set_clock_uncertainty -add -hold (0.300 ns, from clk_virt to clk) is
--!   applied only in the Fitter. The inputs a_i and b_i go directly to the logic
--!   of the first stage, and the clock reaches the registers about 4 ns after
--!   the pin, so the Fitter must delay the inputs to meet the hold check.
--!   Without the margin it stops at a hold slack of about 0 ns. With it, the
--!   inputs are delayed a little more, and the Timing Analyzer, which does not
--!   use the margin, reports a positive hold slack.
--! - set_input_delay (max 0.550 ns, min 0.350 ns) on rst_i, start_i, a_i and
--!   b_i describes the delay of the external flip-flop and of the board
--!   wiring. The maximum value is used in the setup check, the minimum value
--!   in the hold check.
--! - set_output_delay (max 0.550 ns, min 0.350 ns) on ready_o, valid_o and c_o
--!   describes the time the external flip-flop needs, including its setup
--!   time.
--! - There is no false path, because rst_i is a synchronous reset and it is
--!   an ordinary constrained input.
--! - There is no multicycle path: every stage is one clock period between two
--!   registers, so the constraints are not relaxed anywhere.

architecture arch of sequential_multiplier_speed is

  --! Number of stages: one for every bit of the multiplier
  constant c_STAGES : positive := 16;

  --! Array of operands

  type t_operands is array (natural range <>) of unsigned(15 downto 0);

  --! Array of 32-bit registers

  type t_products is array (natural range <>) of unsigned(31 downto 0);

  --! Array of 17-bit sums

  type t_sums is array (natural range <>) of unsigned(16 downto 0);

  --! Operand a at the output of the pipeline registers 1 to 15
  signal a_reg : t_operands(1 to c_STAGES - 1);
  --! Register r (accumulator, remaining bits of b and product bits) after every stage
  signal r_reg : t_products(1 to c_STAGES);
  --! Valid bit of the operation after every stage
  signal v_reg : std_logic_vector(1 to c_STAGES);

  --! Operand a at the input of every stage (index 0: the input port)
  signal a_src : t_operands(0 to c_STAGES - 1);
  --! Register r at the input of every stage (index 0: "0000h" and the input b_i)
  signal r_src : t_products(0 to c_STAGES - 1);
  --! Valid bit at the input of every stage (index 0: start_i)
  signal v_src : std_logic_vector(0 to c_STAGES - 1);
  --! 17-bit sum in every stage
  signal sum_s : t_sums(1 to c_STAGES);
  --! Register r after the addition and the shift in every stage
  signal r_next_s : t_products(1 to c_STAGES);

begin

  -- Input of the first stage
  a_src(0) <= unsigned(a_i);
  r_src(0) <= x"0000" & unsigned(b_i);
  v_src(0) <= start_i;

  -- Inputs of the stages 2 to 16 are the outputs of the pipeline registers

  stage_inputs : for i in 1 to c_STAGES - 1 generate

    a_src(i) <= a_reg(i);
    r_src(i) <= r_reg(i);
    v_src(i) <= v_reg(i);

  end generate stage_inputs;

  -- Combinational logic of the stages: one iteration of the algorithm

  stage_logic : for i in 1 to c_STAGES generate

    sum_s(i)    <= resize(r_src(i - 1)(31 downto 16), 17) + resize(a_src(i - 1), 17)
                   when r_src(i - 1)(0) = '1' else
                   resize(r_src(i - 1)(31 downto 16), 17);
    r_next_s(i) <= sum_s(i) & r_src(i - 1)(15 downto 1);

  end generate stage_logic;

  --! Pipeline registers with synchronous reset
  pipeline_registers : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        v_reg           <= (others => '0');
        r_reg(c_STAGES) <= (others => '0');
      else

        for i in 1 to c_STAGES loop

          v_reg(i) <= v_src(i - 1);

          if v_src(i - 1) = '1' then
            r_reg(i) <= r_next_s(i);
          end if;

        end loop;

        for i in 1 to c_STAGES - 1 loop

          if v_src(i - 1) = '1' then
            a_reg(i) <= a_src(i - 1);
          end if;

        end loop;

      end if;
    end if;

  end process pipeline_registers;

  -- Outputs
  ready_o <= not rst_i;
  valid_o <= v_reg(c_STAGES);
  c_o     <= std_logic_vector(r_reg(c_STAGES));

end architecture arch;
