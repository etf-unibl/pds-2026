-----------------------------------------------------------------------------
--
-- unit name:     SEQUENTIAL_MULTIPLIER_BASIC
--
-- description:
--
--   This file implements a 16-bit unsigned add-and-shift multiplier.
--   All steps of the loop are executed in a single ASMD state (run).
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
--! @brief Basic add-and-shift multiplier of two 16-bit unsigned numbers

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Basic sequential multiplier
--! @details The product c_o = a_i * b_i is computed by the add-and-shift
--! algorithm in 16 clock cycles. The operands are sampled in the clock cycle
--! in which start_i = '1' and ready_o = '1'. valid_o = '1' for one clock
--! cycle when c_o gets the new result, and c_o holds the result until the
--! next one. The latency is 16 clock cycles, counted as in latency_counter of
--! the DE1-SoC harness: from the clock edge that accepts the operation to the
--! edge after which valid_o = '1' (a register that samples valid_o sees it one
--! edge later, 17 edges after the accepting edge). A new operation can be
--! accepted every 18 clock cycles. ready_o = '0' during reset, because a start
--! request is not accepted then.

entity sequential_multiplier_basic is
  port (
    clk_i   : in    std_logic;                     --! Clock, rising edge active
    rst_i   : in    std_logic;                     --! Synchronous reset, active high
    start_i : in    std_logic;                     --! Start request, active high
    a_i     : in    std_logic_vector(15 downto 0); --! Multiplicand
    b_i     : in    std_logic_vector(15 downto 0); --! Multiplier
    ready_o : out   std_logic;                     --! '1' when a new operation can be accepted
    c_o     : out   std_logic_vector(31 downto 0); --! Product
    valid_o : out   std_logic);                    --! '1' for one clock cycle when c_o is new
end entity sequential_multiplier_basic;

--! @brief ASMD implementation with three states
--! @details State idle waits for start_i = '1' and loads the operands. State
--! run executes one iteration of the loop in every clock cycle: it adds a to
--! the upper half of p when b(0) = '1', shifts p and b to the right and
--! counts the iterations. In the last iteration the result is stored in the
--! output register. State done raises valid_o for one clock cycle.
--!
--! @image html 67_asmd_basic.png "ASMD diagram of the basic multiplier" width=600
--!
--! @par Critical path
--! The longest path between two registers goes from b_reg(0), which selects
--! whether a is added, through the 16-bit adder and the shift to the output
--! register c_reg(28). In the Slow 1100mV 85C model its data delay is
--! 4.581 ns, so with the clock period of 20 ns the setup slack is 14.809 ns and
--! Fmax is 192.64 MHz.
--!
--! @image html 67_basic_critical_path.png "Critical path of the basic multiplier" width=800
--!
--! @par Timing constraints (sequential_multiplier_basic.sdc)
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

architecture arch of sequential_multiplier_basic is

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
  --! Multiplier register, shifted right in every iteration
  signal b_reg : unsigned(15 downto 0);
  --! Next value of the multiplier register
  signal b_next : unsigned(15 downto 0);
  --! Partial product register
  signal p_reg : unsigned(31 downto 0);
  --! Next value of the partial product register
  signal p_next : unsigned(31 downto 0);
  --! Iteration counter
  signal cnt_reg : unsigned(3 downto 0);
  --! Next value of the iteration counter
  signal cnt_next : unsigned(3 downto 0);
  --! Output (product) register
  signal c_reg : unsigned(31 downto 0);

  --! Operand of the adder: a when b(0) = '1', otherwise 0
  signal adder_op_s : unsigned(15 downto 0);
  --! 17-bit sum of the upper half of p and the adder operand
  signal sum_s : unsigned(16 downto 0);
  --! Partial product after the shift to the right
  signal p_shift_s : unsigned(31 downto 0);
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
      b_reg   <= b_next;
      p_reg   <= p_next;
      cnt_reg <= cnt_next;
    end if;

  end process data_registers;

  --! Routing network: selects the next values of the data registers
  data_routing : process(state_reg, start_i, a_i, b_i, a_reg, b_reg, p_reg, cnt_reg, p_shift_s) is
  begin

    a_next   <= a_reg;
    b_next   <= b_reg;
    p_next   <= p_reg;
    cnt_next <= cnt_reg;

    case state_reg is

      when idle =>

        if start_i = '1' then
          a_next   <= unsigned(a_i);
          b_next   <= unsigned(b_i);
          p_next   <= (others => '0');
          cnt_next <= (others => '0');
        end if;

      when run =>

        b_next   <= '0' & b_reg(15 downto 1);
        p_next   <= p_shift_s;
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
        c_reg <= p_shift_s;
      end if;
    end if;

  end process output_register;

  -- Functional units
  adder_op_s <= a_reg when b_reg(0) = '1' else
                (others => '0');
  sum_s      <= resize(p_reg(31 downto 16), 17) + resize(adder_op_s, 17);
  p_shift_s  <= sum_s & p_reg(15 downto 1);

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
