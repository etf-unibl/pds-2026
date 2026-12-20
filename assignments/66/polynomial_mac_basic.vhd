-----------------------------------------------------------------------------
--
-- unit name:     polynomial_mac_basic
--
-- description:
--
--   This file implements the evaluation of a polynomial of the seventh
--   degree with the Horner scheme. The basic realization does one
--   multiply-accumulate (MAC) step in every clock cycle.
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

--! @file polynomial_mac_basic.vhd
--! @brief Polynomial evaluator with a MAC unit, basic realization

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Entity of the polynomial evaluator, basic realization
--! @details The entity calculates y = c7*x^7 + c6*x^6 + ... + c1*x + c0
--! with the Horner scheme. All numbers are 16-bit signed, in the Q1.15 format.
--! The coefficient c7 is in the bits 127 downto 112 of c_i and c0 is in the
--! bits 15 downto 0. When ready_o is '1', start_i is accepted and x_i and c_i
--! are stored. The output valid_o is '1' for one clock cycle when y_o has
--! a new result. The result appears 8 clock cycles after the clock cycle
--! in which start_i is accepted.

entity polynomial_mac_basic is
  port (
    clk_i   : in    std_logic;                      --! input clock signal
    rst_i   : in    std_logic;                      --! synchronous reset, active high
    start_i : in    std_logic;                      --! start of the calculation
    x_i     : in    std_logic_vector(15 downto 0);  --! variable x
    c_i     : in    std_logic_vector(127 downto 0); --! coefficients c7 to c0
    ready_o : out   std_logic;                      --! '1' when start_i is accepted
    y_o     : out   std_logic_vector(15 downto 0);  --! value of the polynomial
    valid_o : out   std_logic);                     --! '1' when y_o has a new result
end entity polynomial_mac_basic;

--! @brief Architecture of the basic realization
--! @details The architecture is a finite state machine with a data path (FSMD)
--! with two states, idle and op. In idle the circuit waits for start_i. Then it
--! stores x and the coefficients c6 to c0, sets y_reg to c7 and sets k_reg to 6.
--! In op, one step of the Horner scheme is done in every clock cycle. The
--! product of y_reg and x_reg is calculated, its bits 30 downto 15 are added to
--! the current coefficient and the sum is the new y_reg. The register c_reg is
--! shifted to the left by 16 bits in every step, so the current coefficient is
--! always in the bits 111 downto 96. The counter k_reg counts from 6 to 0, so
--! there are seven steps. In the last step the result is stored in res_reg and
--! valid_reg is '1' for one clock cycle.
--! The longest path is from y_reg[15] to y_reg[14], with a data delay of
--! 7.244 ns (Slow 1100mV 85C model). The data goes from y_reg through the DSP
--! block of the multiplier (3.159 ns) and the carry chain of the adder back to
--! y_reg. It is one multiplication and one addition in one clock cycle, and it
--! fits in the clock cycle of 20 ns (register-to-register setup slack
--! 12.506 ns).
--! @image html 66_asmd_basic.png "ASMD chart of the basic realization" width=600

architecture arch of polynomial_mac_basic is

  --! user-defined type with all FSM states

  type t_state_type is (idle, op);

  --! current state
  signal state_reg : t_state_type;
  --! next state
  signal state_next : t_state_type;
  --! variable x
  signal x_reg : signed(15 downto 0);
  --! next value of x_reg
  signal x_next : signed(15 downto 0);
  --! coefficients c6 to c0
  signal c_reg : signed(111 downto 0);
  --! next value of c_reg
  signal c_next : signed(111 downto 0);
  --! intermediate value of the polynomial
  signal y_reg : signed(15 downto 0);
  --! next value of y_reg
  signal y_next : signed(15 downto 0);
  --! product of y_reg and x_reg
  signal p : signed(31 downto 0);
  --! last result, it is kept until the next result
  signal res_reg : signed(15 downto 0);
  --! next value of res_reg
  signal res_next : signed(15 downto 0);
  --! register for valid_o
  signal valid_reg : std_logic;
  --! next value of valid_reg
  signal valid_next : std_logic;
  --! counter of the steps
  signal k_reg : unsigned(2 downto 0);
  --! next value of k_reg
  signal k_next : unsigned(2 downto 0);
  --! result of one MAC step
  signal mac_out : signed(15 downto 0);

begin

  --! @brief Register process
  --! @details On the rising edge of the clock all registers get their next
  --! values. The reset is synchronous: when rst_i is '1', all registers are
  --! set to 0 and the state is idle.
  state_registers : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        state_reg <= idle;
        x_reg     <= (others => '0');
        y_reg     <= (others => '0');
        c_reg     <= (others => '0');
        res_reg   <= (others => '0');
        valid_reg <= '0';
        k_reg     <= (others => '0');
      else
        state_reg <= state_next;
        x_reg     <= x_next;
        y_reg     <= y_next;
        c_reg     <= c_next;
        res_reg   <= res_next;
        valid_reg <= valid_next;
        k_reg     <= k_next;
      end if;
    end if;

  end process state_registers;

  -- multiplier and adder of one MAC step
  p       <= y_reg * x_reg;
  mac_out <= p(30 downto 15) + c_reg(111 downto 96);

  --! @brief Next-state logic
  --! @details By default every register keeps its value and valid_next is '0'.
  --! In idle the process waits for start_i and takes x_i and c_i. In op it
  --! does one MAC step, shifts c_reg and counts k_reg down to 0.
  next_state_logic : process(all) is
  begin

    state_next <= state_reg;
    x_next     <= x_reg;
    c_next     <= c_reg;
    y_next     <= y_reg;
    res_next   <= res_reg;
    valid_next <= '0';
    k_next     <= k_reg;
    ready_o    <= '0';

    case state_reg is

      when idle =>

        ready_o <= '1';

        if start_i = '1' then
          state_next <= op;
          x_next     <= signed(x_i);
          y_next     <= signed(c_i(127 downto 112));
          c_next     <= signed(c_i(111 downto 0));
          k_next     <= to_unsigned(6, 3);
        end if;

      when op =>

        y_next <= mac_out;
        -- shift to the left by 16 bits, c_reg has 112 bits (7 * 16)
        c_next <= c_reg(95 downto 0) & "0000000000000000";

        if k_reg = 0 then
          valid_next <= '1';
          state_next <= idle;
          res_next   <= mac_out;
        else
          k_next <= k_reg - 1;
        end if;

    end case;

  end process next_state_logic;

  -- outputs
  y_o     <= std_logic_vector(res_reg);
  valid_o <= valid_reg;

end architecture arch;
