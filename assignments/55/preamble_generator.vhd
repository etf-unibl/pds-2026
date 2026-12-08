-----------------------------------------------------------------------------
--
-- unit name:     PREAMBLE_GENERATOR
--
-- description:
--
--   This file implements a Moore state machine with a look-ahead output
--   buffer that generates the preamble sequence "10101010" on data_o.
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
--! @brief Preamble "10101010" generator with a look-ahead output buffer

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;

--! @brief Preamble "10101010" generator
--! @details When start_i = '1' is sampled on a rising clock edge, the bits
--! 1, 0, 1, 0, 1, 0, 1, 0 appear on data_o in the next eight clock cycles.
--! Outside of the sequence data_o is '0'. During the sequence start_i is
--! ignored. A new sequence can start only after start_i returns to '0' and
--! is set to '1' again.

entity preamble_generator is
  port (
    clk_i   : in    std_logic;  --! Clock, rising edge active
    rst_i   : in    std_logic;  --! Asynchronous reset, active high
    start_i : in    std_logic;  --! Start request, active high
    data_o  : out   std_logic); --! Serial preamble output
end entity preamble_generator;

--! @brief Moore state machine with a look-ahead output buffer
--! @details State sN (N = 1 to 8) means that bit N of the sequence is on the
--! output. State s0 waits for start_i = '1' and state s_wait waits for
--! start_i = '0'. The output logic decodes state_next and its result is
--! stored in a register, so data_o is free of glitches and changes on the
--! same clock edge as the state.
--!
--! @image html 55_fsm.png "State diagram of the preamble generator" width=400
--! @image html 55_waveform.png "Simulation waveform of the testbench" width=100%

architecture arch of preamble_generator is

  --! States: s0 (idle), s1 to s8 (sequence bits), s_wait (wait for start_i = '0')

  type t_state is (s0, s1, s2, s3, s4, s5, s6, s7, s8, s_wait);

  --! Current state
  signal state_reg : t_state;
  --! Next state
  signal state_next : t_state;
  --! Value of data_o in the next clock cycle
  signal data_next : std_logic;

begin

  --! State register with asynchronous reset
  state_register : process(clk_i, rst_i) is
  begin

    if rst_i = '1' then
      state_reg <= s0;
    elsif rising_edge(clk_i) then
      state_reg <= state_next;
    end if;

  end process state_register;

  --! Next-state logic
  next_state_logic : process(state_reg, start_i) is
  begin

    state_next <= state_reg;

    case state_reg is

      when s0 =>

        if start_i = '1' then
          state_next <= s1;
        end if;

      when s1 =>

        state_next <= s2;

      when s2 =>

        state_next <= s3;

      when s3 =>

        state_next <= s4;

      when s4 =>

        state_next <= s5;

      when s5 =>

        state_next <= s6;

      when s6 =>

        state_next <= s7;

      when s7 =>

        state_next <= s8;

      when s8 =>

        if start_i = '0' then
          state_next <= s0;
        else
          state_next <= s_wait;
        end if;

      when s_wait =>

        if start_i = '0' then
          state_next <= s0;
        end if;

    end case;

  end process next_state_logic;

  --! Look-ahead output logic, decodes the next state
  output_logic : process(state_next) is
  begin

    case state_next is

      when s1 | s3 | s5 | s7 =>

        data_next <= '1';

      when others =>

        data_next <= '0';

    end case;

  end process output_logic;

  --! Output buffer with asynchronous reset
  output_buffer : process(clk_i, rst_i) is
  begin

    if rst_i = '1' then
      data_o <= '0';
    elsif rising_edge(clk_i) then
      data_o <= data_next;
    end if;

  end process output_buffer;

end architecture arch;
