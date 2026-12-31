-----------------------------------------------------------------------------
--
-- unit name:     SEQUENTIAL_MULTIPLIER_AREA
--
-- description:
--
--   This file implements a 16-bit unsigned add-and-shift multiplier
--   with a minimal number of resources: the multiplier and the lower half
--   of the partial product share one register.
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
--! @brief Area-optimized add-and-shift multiplier of two 16-bit unsigned numbers

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Area-optimized sequential multiplier
--! @details The ports and the behavior are the same as in
--! sequential_multiplier_basic: the operands are sampled in the clock cycle
--! in which start_i = '1' and ready_o = '1', valid_o = '1' for one clock
--! cycle when c_o gets the new result, and c_o holds the result until the
--! next one. The latency is 16 clock cycles, counted as in latency_counter of
--! the DE1-SoC harness: from the clock edge that accepts the operation to the
--! edge after which valid_o = '1' (a register that samples valid_o sees it one
--! edge later, 17 edges after the accepting edge). A new operation can be
--! accepted every 18 clock cycles. Reset is synchronous and active high.
--! ready_o = '0' during reset, because a start
--! request is not accepted then.
--! The resources are shared: the multiplier and the lower half of the partial
--! product use the same 16 flip-flops (see the architecture).

entity sequential_multiplier_area is
  port (
    clk_i   : in    std_logic;                     --! Clock, rising edge active
    rst_i   : in    std_logic;                     --! Synchronous reset, active high
    start_i : in    std_logic;                     --! Start request, active high
    a_i     : in    std_logic_vector(15 downto 0); --! Multiplicand
    b_i     : in    std_logic_vector(15 downto 0); --! Multiplier
    ready_o : out   std_logic;                     --! '1' when a new operation can be accepted
    c_o     : out   std_logic_vector(31 downto 0); --! Product
    valid_o : out   std_logic);                    --! '1' for one clock cycle when c_o is new
end entity sequential_multiplier_area;

--! @brief ASMD implementation with shared register for b and the partial product
--! @details In the algorithm the multiplier b is shifted to the right and
--! its lowest bit b(0) is consumed in every iteration, while the lower half of
--! the partial product p is filled from the left with the new product bits.
--! The number of bits in use in the two halves is always 16 together, so both
--! of them can be stored in the same 16 flip-flops. The register r is 32 bits
--! wide: its upper half is the accumulator (the upper half of p), and its lower
--! half holds the remaining bits of b and the already computed lowest bits of
--! the product. The register is loaded with "0000h" & b_i, and in every
--! iteration r <= s & r(15 downto 1), where s is the 17-bit sum of the upper
--! half of r and a when r(0) = '1', or the upper half of r otherwise. After 16
--! iterations r holds the product. Compared with the basic realization, 16
--! flip-flops and their multiplexers are saved. The states, the timing and
--! the output register c_reg are the same.
--!
--! @image html 67_asmd_area.png "ASMD diagram of the area-optimized multiplier" width=600
--!
--! @par Critical path
--! The longest path between two registers goes from the state register
--! (state idle) through the logic that decides whether the shared register is
--! loaded, to the clock enable input of r_reg(18). In the Slow 1100mV 85C
--! model its data delay is 3.826 ns, so with the clock period of 20 ns the
--! setup slack is 15.926 ns and Fmax is 245.46 MHz. The enable signal drives
--! 40 inputs, and 2.329 ns of the path is the routing to them.
--!
--! @image html 67_area_critical_path.png "Critical path of the area-optimized multiplier" width=800
--!
--! @par Resources and timing
--! The values are taken from Quartus Prime Lite 20.1 (device 5CSEMA5F31C6,
--! clock of 50 MHz, timing model Slow 1100mV 85C). The column basic is
--! sequential_multiplier_basic, the column area is this realization. The
--! results with DSP Block Balancing = Logic Elements are the same as the
--! default ones, because neither realization contains a multiplier that could
--! be placed in a DSP block.
--!
--! | Quantity                       | basic                   | area                    |
--! | ------------------------------ | ----------------------- | ----------------------- |
--! | ALMs                           | 40                      | 35                      |
--! | Registers                      | 108                     | 92                      |
--! | DSP blocks                     | 0                       | 0                       |
--! | Fmax                           | 192.64 MHz              | 245.46 MHz              |
--! | Delay of the longest path      | 4.581 ns                | 3.826 ns                |
--! | Latency                        | 16 clock cycles         | 16 clock cycles         |
--! | Throughput                     | 1 operation / 18 cycles | 1 operation / 18 cycles |
--! | Worst setup slack (Slow 85C)   | 6.796 ns                | 5.245 ns                |
--! | Worst hold slack (Slow 85C)    | 0.153 ns                | 0.233 ns                |
--! | Worst setup slack (all models) | 4.329 ns                | 5.245 ns                |
--! | Worst hold slack (all models)  | 0.123 ns                | 0.124 ns                |
--!
--! The area-optimized realization uses 5 ALMs and 16 registers less. The
--! Fitter duplicates some registers, so the register count is higher than the
--! 86 flip-flops written in the code. The worst setup slack belongs to the
--! combinational path from the input rst_i to the output ready_o (relative to
--! clk_virt), not to a path between registers. The last two rows are the worst
--! values over all four timing models (Multicorner Timing Analysis Summary).
--! There are no unconstrained paths.
--!
--! @par Timing constraints (sequential_multiplier_area.sdc)
--! - create_clock on clk_i with the period of 20 ns sets the required
--!   frequency of 50 MHz.
--! - The virtual clock clk_virt has the same period and has no port. It is the
--!   clock of the external devices, and the input and output delays are
--!   given relative to it.
--! - derive_clock_uncertainty adds the clock uncertainty (jitter) calculated
--!   by Quartus.
--! - set_input_delay (max 0.550 ns, min 0.350 ns) on rst_i, start_i, a_i and
--!   b_i describes the delay of the external flip-flop and of the board
--!   wiring. The maximum value is used in the setup check, the minimum value
--!   in the hold check.
--! - set_output_delay (max 0.550 ns, min 0.350 ns) on ready_o, valid_o and c_o
--!   describes the time the external flip-flop needs, including its setup
--!   time.
--! - There is no false path, because rst_i is a synchronous reset and it is
--!   an ordinary constrained input.

architecture arch of sequential_multiplier_area is

  --! States: idle (ready), run (16 iterations), done (result is valid)

  type t_state is (idle, run, done);

  --! Current state
  signal state_reg : t_state;
  --! Next state
  signal state_next : t_state;

  --! Multiplicand register
  signal a_reg : unsigned(15 downto 0);
  --! Next value of the multiplicand register
  signal a_next : unsigned(15 downto 0);
  --! Shared register: accumulator in the upper half, multiplier and product bits in the lower half
  signal r_reg : unsigned(31 downto 0);
  --! Next value of the shared register
  signal r_next : unsigned(31 downto 0);
  --! Iteration counter
  signal cnt_reg : unsigned(3 downto 0);
  --! Next value of the iteration counter
  signal cnt_next : unsigned(3 downto 0);
  --! Output (product) register
  signal c_reg : unsigned(31 downto 0);

  --! Operand of the adder: a when r(0) = '1', otherwise 0
  signal adder_op_s : unsigned(15 downto 0);
  --! 17-bit sum of the upper half of r and the adder operand
  signal sum_s : unsigned(16 downto 0);
  --! Shared register after the shift to the right
  signal r_shift_s : unsigned(31 downto 0);
  --! '1' in the last iteration
  signal cnt_last_s : std_logic;

begin

  --! State register with synchronous reset
  state_register : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        state_reg <= idle;
      else
        state_reg <= state_next;
      end if;
    end if;

  end process state_register;

  --! Next-state logic
  next_state_logic : process(state_reg, start_i, cnt_last_s) is
  begin

    state_next <= state_reg;

    case state_reg is

      when idle =>

        if start_i = '1' then
          state_next <= run;
        end if;

      when run =>

        if cnt_last_s = '1' then
          state_next <= done;
        end if;

      when done =>

        state_next <= idle;

    end case;

  end process next_state_logic;

  --! Data registers
  data_registers : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      a_reg   <= a_next;
      r_reg   <= r_next;
      cnt_reg <= cnt_next;
    end if;

  end process data_registers;

  --! Routing network: selects the next values of the data registers
  data_routing : process(state_reg, start_i, a_i, b_i, a_reg, r_reg, cnt_reg, r_shift_s) is
  begin

    a_next   <= a_reg;
    r_next   <= r_reg;
    cnt_next <= cnt_reg;

    case state_reg is

      when idle =>

        if start_i = '1' then
          a_next   <= unsigned(a_i);
          r_next   <= x"0000" & unsigned(b_i);
          cnt_next <= (others => '0');
        end if;

      when run =>

        r_next   <= r_shift_s;
        cnt_next <= cnt_reg + 1;

      when done =>

        null;

    end case;

  end process data_routing;

  --! Output register with synchronous reset, loaded in the last iteration
  output_register : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        c_reg <= (others => '0');
      elsif state_reg = run and cnt_last_s = '1' then
        c_reg <= r_shift_s;
      end if;
    end if;

  end process output_register;

  -- Functional units
  adder_op_s <= a_reg when r_reg(0) = '1' else
                (others => '0');
  sum_s      <= resize(r_reg(31 downto 16), 17) + resize(adder_op_s, 17);
  r_shift_s  <= sum_s & r_reg(15 downto 1);

  -- Status signal
  cnt_last_s <= '1' when cnt_reg = 15 else
                '0';

  -- Outputs
  ready_o <= '1' when state_reg = idle and rst_i = '0' else
             '0';
  valid_o <= '1' when state_reg = done else
             '0';
  c_o     <= std_logic_vector(c_reg);

end architecture arch;
