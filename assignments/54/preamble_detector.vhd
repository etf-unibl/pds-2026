-----------------------------------------------------------------------------
--
-- unit name:     PREAMBLE_DETECTOR
--
-- description:
--
--   This file implements a Moore state machine that detects the preamble
--   sequence "10101010" on a serial input, without overlapping.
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

--! @file preamble_detector.vhd
--! @brief preamble "10101010" detector

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;

--! @brief preamble "10101010" detector
--! @details Samples one bit of the serial input data_i on every rising edge
--! of clk_i and detects the sequence "10101010" (the first received bit is
--! '1'). The output match_o is '1' for exactly one clock period, in the clock
--! period after the edge on which the last bit of the sequence was sampled.
--! Detection is non-overlapping: after a detected sequence the search starts
--! from the beginning. Reset rst_i is asynchronous and active high.

entity preamble_detector is
  port (
    clk_i   : in    std_logic;  --! clock
    rst_i   : in    std_logic;  --! asynchronous reset, active high
    data_i  : in    std_logic;  --! serial input data
    match_o : out   std_logic); --! '1' for one clock period after detected sequence
end entity preamble_detector;

--! @brief Moore state machine with nine states
--! @details State sN means that the first N bits of the sequence "10101010"
--! have been received; state s8 means that the whole sequence was detected
--! and is the only state after which match_o is '1'. When a bit breaks the
--! started sequence, the machine does not always return to s0:
--! - a '1' received instead of '0' (in s1, s3, s5, s7) can be the first bit
--!   of a new sequence, so the next state is s1;
--! - a '0' received instead of '1' (in s2, s4, s6) cannot start a sequence,
--!   so the next state is s0.
--!
--! From s8 the machine continues as from s0 (non-overlapping detection).
--! The description follows the multi-segment style: state register,
--! next-state logic and Moore output logic in separate processes.
--!
--! @image html 54_fsm.png "State diagram of the preamble detector" width=600
--!
--! @image html 54_waveform.png "Simulation of the preamble detector" width=100%

architecture arch of preamble_detector is

  type t_state is (s0, s1, s2, s3, s4, s5, s6, s7, s8); --! sN = first N bits received

  signal state_reg  : t_state; --! current state
  signal state_next : t_state; --! next state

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
  next_state_logic : process(state_reg, data_i) is
  begin

    case state_reg is

      when s0 =>

        if data_i = '1' then
          state_next <= s1;
        else
          state_next <= s0;
        end if;

      when s1 =>

        if data_i = '0' then
          state_next <= s2;
        else
          state_next <= s1;
        end if;

      when s2 =>

        if data_i = '1' then
          state_next <= s3;
        else
          state_next <= s0;
        end if;

      when s3 =>

        if data_i = '0' then
          state_next <= s4;
        else
          state_next <= s1;
        end if;

      when s4 =>

        if data_i = '1' then
          state_next <= s5;
        else
          state_next <= s0;
        end if;

      when s5 =>

        if data_i = '0' then
          state_next <= s6;
        else
          state_next <= s1;
        end if;

      when s6 =>

        if data_i = '1' then
          state_next <= s7;
        else
          state_next <= s0;
        end if;

      when s7 =>

        if data_i = '0' then
          state_next <= s8;
        else
          state_next <= s1;
        end if;

      when s8 =>

        if data_i = '1' then
          state_next <= s1;
        else
          state_next <= s0;
        end if;

    end case;

  end process next_state_logic;

  --! Moore output logic
  output_logic : process(state_reg) is
  begin

    match_o <= '0';

    case state_reg is

      when s8 =>

        match_o <= '1';

      when others =>

        null;

    end case;

  end process output_logic;

end architecture arch;
