-----------------------------------------------------------------------------
--
-- unit name:     arbiter
--
-- description:
--
--   This file implements simple arbiter logic.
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

--! @file arbiter.vhd
--! @brief Alternating priority arbiter for two users

library ieee;
use ieee.std_logic_1164.all;

--! @brief Arbiter that grants a shared resource to one of two users
--! @details The arbiter alternates priority between two users.
--! It has a two bit request input and a two bit grant output.
--! When only one user requests access, the arbiter grants access to that user.
--! When both users request access, the arbiter grants access to the user that was not granted access last time.
--! After a user releases the resource, the arbiter returns to the idle state and gives priority to the other user.
--! After a reset, the arbiter starts in the idle state with priority given to user 0.
--! The grant appears one clock cycle after the request, and the grant is held until the user releases the resource.

entity arbiter is
  port (
    clk_i : in    std_logic;                     --! Clock input, rising edge
    rst_i : in    std_logic;                     --! Asynchronous reset, active high
    r_i   : in    std_logic_vector(1 downto 0);  --! Request inputs, bit i is the request of user i
    g_o   : out   std_logic_vector(1 downto 0)); --! Grant outputs, bit i is '1' while user i holds the resource
end entity arbiter;

--! @brief Moore FSM with a look-ahead output buffer
--! @details The circuit implements a Moore finite state machine with a look-ahead output buffer.
--! The state register stores the current state, and the output buffer stores the grant values.
--! The next-state logic determines the transition based on the current state and request inputs.
--! The look-ahead buffer solves the problem of the grant output being one clock cycle late,
--! as the grant is determined by the next state rather than the current state.
--! The look-ahead output logic decodes the grant values from the next state.
--! The FSM has four states: idle_0, idle_1, granted_0, and granted_1.
--! The idle states indicate that no user is granted access,
--! while the granted states indicate that a user has been granted access.
--! The minimum number of states is four, as the arbiter must remember which user was last granted access
--! along with the current state of g_o to alternate priority correctly.
--! @image html 50_fsm.png "State diagram of the arbiter" width=600
--! @image html 50_waveform.png "Waveform of the arbiter" width=800
--! Input signals clk_s, rst_s and r_s as well as output signal g_s are shown on the time diagram.
--! Every transition of the FSM is shown, along with the corresponding grant output.

architecture arch of arbiter is

  --! States of the arbiter FSM

  type t_state is (idle_0, idle_1, granted_0, granted_1);

  signal state_reg  : t_state;                      --! Current state of the FSM
  signal state_next : t_state;                      --! Next state of the FSM
  signal g_o_reg    : std_logic_vector(1 downto 0); --! Output buffer register that drives g_o
  signal g_o_next   : std_logic_vector(1 downto 0); --! Grant value decoded from the next state, loaded into g_o_reg

begin

  --! State register and output buffer register with asynchronous reset
  state_reg_proc : process(clk_i, rst_i) is
  begin

    if rst_i = '1' then
      state_reg <= idle_0;
      g_o_reg   <= "00";
    elsif rising_edge(clk_i) then
      state_reg <= state_next;
      g_o_reg   <= g_o_next;
    end if;

  end process state_reg_proc;

  --! Next-state logic of the FSM
  state_next_proc : process(state_reg, r_i) is
  begin

    case state_reg is

      when idle_0 =>

        if r_i = "00" then
          state_next <= idle_0;
        elsif r_i = "01" or r_i = "11" then
          state_next <= granted_0;
        elsif r_i = "10" then
          state_next <= granted_1;
        else
          state_next <= idle_0;
        end if;

      when idle_1 =>

        if r_i = "00" then
          state_next <= idle_1;
        elsif r_i = "10" or r_i = "11" then
          state_next <= granted_1;
        elsif r_i = "01" then
          state_next <= granted_0;
        else
          state_next <= idle_1;
        end if;

      when granted_0 =>

        if r_i = "00" or r_i = "10" then
          state_next <= idle_1;
        elsif r_i = "01" or r_i = "11" then
          state_next <= granted_0;
        else
          state_next <= granted_0;
        end if;

      when granted_1 =>

        if r_i = "00" or r_i = "01" then
          state_next <= idle_0;
        elsif r_i = "10" or r_i = "11" then
          state_next <= granted_1;
        else
          state_next <= granted_1;
        end if;

    end case;

  end process state_next_proc;

  --! Look-ahead output logic: grant value decoded from the next state
  g_o_next_proc : process(state_next) is
  begin

    case state_next is

      when idle_0 =>

        g_o_next <= "00";

      when idle_1 =>

        g_o_next <= "00";

      when granted_0 =>

        g_o_next <= "01";

      when granted_1 =>

        g_o_next <= "10";

    end case;

  end process g_o_next_proc;

  g_o <= g_o_reg;

end architecture arch;
