-----------------------------------------------------------------------------
--
-- unit name:     arbiter_tb
--
-- description:
--
--   This file implements a self-checking testbench for the arbiter.vhd module.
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

library ieee;
use ieee.std_logic_1164.all;

entity arbiter_tb is
end entity arbiter_tb;

architecture arch of arbiter_tb is

  -- arbiter under test (component, so the files can compile in any order)
  component arbiter is
    port (
      clk_i : in    std_logic;
      rst_i : in    std_logic;
      r_i   : in    std_logic_vector(1 downto 0);
      g_o   : out   std_logic_vector(1 downto 0));
  end component arbiter;

  -- clock period
  constant c_T : time := 20 ns;

  signal clk_s   : std_logic;                    -- clock of the arbiter
  signal rst_s   : std_logic;                    -- async reset, active high
  signal r_s     : std_logic_vector(1 downto 0); -- request inputs
  signal g_s     : std_logic_vector(1 downto 0); -- grant outputs (checked)
  signal sim_end : boolean;                      -- stops the clock at the end

  -- one test step: request before a rising edge, expected grant after it

  type t_vector is record
    r : std_logic_vector(1 downto 0); -- request applied before the edge
    g : std_logic_vector(1 downto 0); -- expected grant after the edge
  end record t_vector;

  -- test steps applied in order, one per clock cycle

  type t_vector_array is array (natural range <>) of t_vector;

  -- test vectors: one path through the FSM that covers all 16 transitions
  -- (4 states x 4 request values); comments show the state transition
  constant c_VECTORS : t_vector_array :=
  (
    (
      "00",
      "00"
    ), -- idle_0 -> idle_0 (first state)
    (
      "00",
      "00"
    ), -- idle_0 -> idle_0 (no request)
    (
      "01",
      "01"
    ), -- idle_0 -> granted_0 (user 0 requests)
    (
      "01",
      "01"
    ), -- granted_0 -> granted_0 (user 0 keeps requesting)
    (
      "11",
      "01"
    ), -- granted_0 -> granted_0 (both users request, user 0 still holding)
    (
      "00",
      "00"
    ), -- granted_0 -> idle_1 (back to idle, user 0 releases, user 1 has priority)
    (
      "00",
      "00"
    ), -- idle_1 -> idle_1 (no request)
    (
      "01",
      "01"
    ), -- idle_1 -> granted_0 (only user 0 requests, gets grant despite user 1 priority)
    (
      "11",
      "01"
    ), -- granted_0 -> granted_0 (both users request, user 0 still holding)
    (
      "10",
      "00"
    ), -- granted_0 -> idle_1 (user 0 releases while user 1 requests, back to idle, user 1 has priority)
    (
      "10",
      "10"
    ), -- idle_1 -> granted_1 (user 1 requests)
    (
      "11",
      "10"
    ), -- granted_1 -> granted_1 (both users request, user 1 still holding)
    (
      "10",
      "10"
    ), -- granted_1 -> granted_1 (user 0 drops request, user 1 keeps requesting)
    (
      "00",
      "00"
    ), -- granted_1 -> idle_0 (back to idle, user 1 releases, user 0 has priority)
    (
      "10",
      "10"
    ), -- idle_0 -> granted_1 (only user 1 requests, gets grant despite user 0 priority)
    (
      "01",
      "00"
    ), -- granted_1 -> idle_0 (user 1 releases while user 0 requests, back to idle, user 0 has priority)
    (
      "01",
      "01"
    ), -- idle_0 -> granted_0 (user 0 requests)
    (
      "00",
      "00"
    ), -- granted_0 -> idle_1 (back to idle, user 0 releases, user 1 has priority)
    (
      "11",
      "10"
    ), -- idle_1 -> granted_1 (both users request, user 1 has priority)
    (
      "00",
      "00"
    ), -- granted_1 -> idle_0 (back to idle, user 1 releases, user 0 has priority)
    (
      "11",
      "01"
    ), -- idle_0 -> granted_0 (both users request, user 0 has priority)
    (
      "00",
      "00"
    ), -- granted_0 -> idle_1 (back to idle, user 0 releases, user 1 has priority)
    (
      "10",
      "10"
    )  -- idle_1 -> granted_1 (only user 1 requests)
  );

begin

  -- unit under test
  uut : component arbiter
    port map (
      clk_i => clk_s,
      rst_i => rst_s,
      r_i   => r_s,
      g_o   => g_s);

  -- clock generator, runs until sim_end is set
  clk_proc : process is
  begin

    while not sim_end loop

      clk_s <= '0';
      wait for c_T / 2;
      clk_s <= '1';
      wait for c_T / 2;

    end loop;

    wait;

  end process clk_proc;

  -- stimulus and checks: reset, test vectors, asynchronous reset test
  stim_proc : process is
  begin

    -- apply reset, release it on a falling edge (away from the rising edge)
    rst_s <= '1';
    r_s   <= "00";
    wait until falling_edge(clk_s);
    rst_s <= '0';

    -- each step: apply request on a falling edge, check grant after the
    -- next rising edge
    for i in c_VECTORS'range loop

      wait until falling_edge(clk_s);
      r_s <= c_VECTORS(i).r;
      wait until rising_edge(clk_s);
      wait for 1 ns; -- small delay to allow g_s to settle
      assert g_s = c_VECTORS(i).g
        report "Vector " & integer'image(i) & ": wrong grant"
        severity error;

    end loop;

    -- asynchronous reset test, starting from granted_1 with both users
    -- requesting: reset is raised between clock edges
    wait until falling_edge(clk_s);
    r_s   <= "11";
    wait for 5 ns;
    rst_s <= '1';
    wait for 1 ns;

    -- no clock edge since the reset: grant must already be cleared
    assert g_s = "00"
      report "Reset, grant should be 00"
      severity error;

    wait until rising_edge(clk_s);
    wait for 1 ns;

    -- reset held over a rising edge: reset has priority over the clock
    assert g_s = "00"
      report "After reset and rising edge, grant should be 00"
      severity error;

    wait until falling_edge(clk_s);
    rst_s <= '0';
    wait until rising_edge(clk_s);
    wait for 1 ns;

    -- release reset; with both users requesting, user 0 must win
    -- (priority back on user 0 after reset)
    assert g_s = "01"
      report "After reset, user 0 should have priority over user 1"
      severity error;

    -- stop the clock and end the simulation
    report "Test completed"
      severity note;
    sim_end <= true;
    wait;

  end process stim_proc;

end architecture arch;
