-----------------------------------------------------------------------------
--
-- unit name:     manchester_encoder
--
-- description:
--
--   Implements a five-state Moore machine for serial Manchester encoding.
--   Each valid bit is transmitted over two clock cycles, first unchanged
--   and then complemented. An active-high asynchronous reset returns the
--   machine to its idle state, where the output is zero.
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

--! @file manchester_encoder.vhd
--! @brief Manchester encoder using a Moore state machine.

library ieee;
use ieee.std_logic_1164.all;

--! @brief Serial Manchester encoder.
--! @details Implements the G. E. Thomas convention: a valid '1' is encoded
--! as "10" and a valid '0' as "01". Each half-bit lasts one clock cycle.
--! The inputs are sampled on a rising clock edge in idle or after the
--! second half of a valid bit. If v_i is not asserted, the machine enters
--! or remains in idle and drives y_o low. The asynchronous reset returns
--! the machine to idle independently of the clock.
--! @image html 52_waveform.png "Manchester encoder simulation waveform" width=100%

entity manchester_encoder is
  port (
    clk_i : in    std_logic;  --! Rising-edge clock; one cycle per encoded half-bit.
    rst_i : in    std_logic;  --! Active-high asynchronous reset.
    v_i   : in    std_logic;  --! Active-high input data validity.
    d_i   : in    std_logic;  --! Serial input data bit.
    y_o   : out   std_logic); --! Manchester-coded serial output.
end entity manchester_encoder;

--! @brief Moore finite-state machine implementation.
--! @details The Moore machine has five states, each with a fixed output:
--! - idle: waits for valid data; y_o = '0'.
--! - bit0_first: first half of a zero bit; y_o = '0'.
--! - bit0_second: second half of a zero bit; y_o = '1'.
--! - bit1_first: first half of a one bit; y_o = '1'.
--! - bit1_second: second half of a one bit; y_o = '0'.
--! In idle and either second-half state, v_i = '0' selects idle.
--! With v_i = '1', d_i selects bit0_first or bit1_first.
--! Each first-half state transitions unconditionally to its corresponding
--! second-half state on the next rising edge, regardless of the inputs.
--! Direct transitions from second-half states to first-half states allow
--! consecutive valid bits to be encoded without an extra idle cycle.
--! The state register stores the current state, the next-state process
--! determines transitions, and the output process decodes the state.
--! Because y_o depends only on the current state, this is a Moore machine.
--! @image html 52_fsm.png "Manchester encoder state diagram" width=600
--! FSM diagram is generated from this file using ChatGPT.
--! @image html 52_fsm_quartus.png "Manchester encoder state diagram in quartus" width=600

architecture arch of manchester_encoder is

  --! Five states representing idle and the two halves of each bit.

  type t_state is (
    idle,
    bit0_first,
    bit0_second,
    bit1_first,
    bit1_second
  );

  --! Current state of the Moore machine.
  signal state_reg : t_state;
  --! Next state selected by the transition logic.
  signal state_reg_next : t_state;

begin

  --! State register with active-high asynchronous reset.
  manchester_register : process(clk_i, rst_i) is
  begin

    if rst_i = '1' then
      state_reg <= idle;
    elsif rising_edge(clk_i) then
      state_reg <= state_reg_next;
    end if;

  end process manchester_register;

  --! Combinational state transition logic.
  next_state_logic : process(state_reg, v_i, d_i) is
  begin

    state_reg_next <= state_reg;

    case state_reg is

      when idle | bit0_second | bit1_second =>

        if v_i = '1' then
          if d_i = '0' then
            state_reg_next <= bit0_first;
          else
            state_reg_next <= bit1_first;
          end if;
        else
          state_reg_next <= idle;
        end if;

      when bit0_first =>

        state_reg_next <= bit0_second;

      when bit1_first =>

        state_reg_next <= bit1_second;

    end case;

  end process next_state_logic;

  --! Moore output decoder driven only by the current state.
  output_process : process(state_reg) is
  begin

    case state_reg is

      when bit0_second | bit1_first =>

        y_o <= '1';

      when others =>

        y_o <= '0';

    end case;

  end process output_process;

end architecture arch;
