-----------------------------------------------------------------------------
--
-- unit name:     mem_ctrl
--
-- description:
--
--   This file implements the logic that controls writing to and reading from
--   the memory, based on the input signals.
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

--! @file mem_ctrl.vhd
--! @brief Memory access controller

library ieee;
use ieee.std_logic_1164.all;

--! @brief Entity of the memory access controller design
--! @details Based on several input control signals, the entity
--! decides which state the state machine goes to, that is, what we want to do
--! with the memory, and which values are on the output ports.

entity mem_ctrl is
  port (
    clk_i   : in    std_logic;  --! input clock signal
    rst_i   : in    std_logic;  --! input signal for reset
    mem_i   : in    std_logic;  --! signal that enables this controller
    rw_i    : in    std_logic;  --! signal for selection, read '1', write '0'
    burst_i : in    std_logic;  --! read in one clock cycle '0' or consecutive 4 clock cycles '1'
    oe_o    : out   std_logic;  --! output when reading from the memory
    we_o    : out   std_logic;  --! Moore output when writing to the memory
    we_me_o : out   std_logic); --! Mealy output when writing to the memory
end entity mem_ctrl;

--! @brief Architecture of the memory controller
--! @details The architecture is implemented as a three-segment finite state
--! machine (FSM). The first segment describes how the machine moves from one state to another
--! on the rising clock edge, and it keeps that state in the register state_reg until the next clock edge.
--! The second segment is combinational logic that calculates the next state (state_next) from
--! the current state and the inputs. This happens almost instantly, so the next state is ready before
--! the next clock edge. It is not memory, it is just logical gates and wires.
--! The third segment is the output logic, which gives values to the outputs based on the current state.
--! This architecture has two output logics, Moore and Mealy. The difference is that a Moore output
--! depends only on the current state (state_reg) and becomes 1 only when we enter that state,
--! while the Mealy output logic depends on the current state and also on the inputs, so it becomes 1 already
--! in idle, as soon as a write is requested, one clock cycle before we_o.
--! @image html 53_fsm.png "State diagram of the memory controller" width=600
--! @image html 53_fsm_quartus.png "State diagram of the memory controller from Quartus State Machine Viewer" width=600
--! @image html 53_waveform.png "Simulation of the burst read" width=100%
--! @image html 53_waveform_reset_mealy.png "Simulation of the reset and of the Mealy and Moore outputs" width=100%

architecture arch of mem_ctrl is

  --! user-defined type with all FSM states

  type t_state_type is (idle, read1, read2, read3, read4, write);

  --! internal signal of type t_state_type that represents the register of the current state
  signal state_reg : t_state_type;
  --! internal signal of type t_state_type that represents the next state
  signal state_next : t_state_type;

begin

  --! state register
  state_register : process(clk_i, rst_i) is
  begin

    if rst_i = '1' then
      state_reg <= idle;
    elsif rising_edge(clk_i) then
      state_reg <= state_next;
    end if;

  end process state_register;

  --! next-state logic
  next_state_logic : process(state_reg, mem_i, rw_i, burst_i) is
  begin

    state_next <= state_reg;

    case state_reg is

      when idle =>

        if mem_i = '1' and rw_i = '0' then
          state_next <= write;
        elsif mem_i = '1' and rw_i = '1' and burst_i = '0' then
          state_next <= read4;
        elsif mem_i = '1' and rw_i = '1' and burst_i = '1' then
          state_next <= read1;
        end if;

      when write =>

        state_next <= idle;

      when read1 =>

        state_next <= read2;

      when read2 =>

        state_next <= read3;

      when read3 =>

        state_next <= read4;

      when read4 =>

        state_next <= idle;

    end case;

  end process next_state_logic;

  --! Moore output logic
  output_logic_moore : process(state_reg) is
  begin

    we_o <= '0';
    oe_o <= '0';

    case state_reg is

      when idle =>

        null;

      when write =>

        we_o <= '1';

      when read1 | read2 | read3 | read4 =>

        oe_o <= '1';

    end case;

  end process output_logic_moore;

  --! Mealy output logic
  output_logic_mealy : process(state_reg, rw_i, mem_i) is
  begin

    we_me_o <= '0';

    case state_reg is

      when idle =>

        if mem_i = '1' and rw_i = '0' then
          we_me_o <= '1';
        end if;

      when others =>

        null;

    end case;

  end process output_logic_mealy;

end architecture arch;
