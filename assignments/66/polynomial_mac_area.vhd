-----------------------------------------------------------------------------
--
-- unit name:     polynomial_mac_area
--
-- description:
--
--   This file implements the evaluation of a polynomial of the seventh
--   degree with the Horner scheme. The area realization has no parallel
--   multiplier. The multiplication is done bit by bit with one adder, which
--   is also used to add the coefficient.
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

--! @file polynomial_mac_area.vhd
--! @brief Polynomial evaluator with a MAC unit, area realization

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Entity of the polynomial evaluator, area realization
--! @details The entity calculates y = c7*x^7 + c6*x^6 + ... + c1*x + c0
--! with the Horner scheme. All numbers are 16-bit signed, in the Q1.15 format.
--! The coefficient c7 is in the bits 127 downto 112 of c_i and c0 is in the
--! bits 15 downto 0. When ready_o is '1', start_i is accepted and x_i and c_i
--! are stored. The output valid_o is '1' for one clock cycle when y_o has
--! a new result. The result appears 120 clock cycles after the clock cycle
--! in which start_i is accepted.

entity polynomial_mac_area is
  port (
    clk_i   : in    std_logic;                      --! input clock signal
    rst_i   : in    std_logic;                      --! synchronous reset, active high
    start_i : in    std_logic;                      --! start of the calculation
    x_i     : in    std_logic_vector(15 downto 0);  --! variable x
    c_i     : in    std_logic_vector(127 downto 0); --! coefficients c7 to c0
    ready_o : out   std_logic;                      --! '1' when start_i is accepted
    y_o     : out   std_logic_vector(15 downto 0);  --! value of the polynomial
    valid_o : out   std_logic);                     --! '1' when y_o has a new result
end entity polynomial_mac_area;

--! @brief Architecture of the area realization
--! @details The architecture is a finite state machine with a data path (FSMD)
--! with three states: idle, mult and add_c. There is no multiplier. The
--! circuit has only one adder, which is used for the multiplication and for
--! adding the coefficient. It is never used for both in the same clock cycle,
--! so it only needs multiplexers on its inputs.
--! In idle the circuit waits for start_i. Then it stores x and the
--! coefficients c6 to c0, puts c7 into m_reg and sets k_reg to 6.
--! In mult the product of m_reg and x_reg is calculated bit by bit, in 16
--! clock cycles. If the lowest bit of m_reg is '1', xs_reg is added to
--! prod_reg. Then xs_reg is shifted to the left and m_reg to the right.
--! The highest bit of m_reg is the sign bit with a negative weight, so for
--! that bit xs_reg is subtracted. The subtraction uses the same adder: its
--! second input is the inverted xs_reg and its carry input is '1'.
--! In add_c the same adder adds the bits 30 downto 15 of the product to the
--! current coefficient. The sum is the new m_reg, or the result if k_reg is 0.
--! The register c_reg is shifted to the left by 16 bits in every add_c, so the
--! current coefficient is always in the bits 111 downto 96.
--! One step takes 17 clock cycles (16 in mult and 1 in add_c). With 7 steps
--! and one clock cycle for the start, the calculation takes 120 clock cycles.
--! The longest path is from i_reg[3] to m_reg[15], with a data delay of
--! 6.078 ns (Slow 1100mV 85C model). It goes through the comparison of i_reg
--! with 15, the multiplexer of the second operand, the carry chain of the
--! shared adder and the multiplexer in front of m_reg. It fits in the clock
--! cycle of 20 ns (register-to-register setup slack 13.660 ns).
--! @image html 66_asmd_area.png "ASMD chart of the area realization" width=600

architecture arch of polynomial_mac_area is

  --! user-defined type with all FSM states

  type t_state_type is (idle, mult, add_c);

  --! current state
  signal state_reg : t_state_type;
  --! next state
  signal state_next : t_state_type;
  --! variable x
  signal x_reg : signed(15 downto 0);
  --! next value of x_reg
  signal x_next : signed(15 downto 0);
  --! variable x extended to 32 bits, it is shifted to the left in mult
  signal xs_reg : signed(31 downto 0);
  --! next value of xs_reg
  signal xs_next : signed(31 downto 0);
  --! coefficients c6 to c0
  signal c_reg : signed(111 downto 0);
  --! next value of c_reg
  signal c_next : signed(111 downto 0);
  --! multiplier at the start, it is shifted to the right in mult
  signal m_reg : signed(15 downto 0);
  --! next value of m_reg
  signal m_next : signed(15 downto 0);
  --! product of the multiplication, 32 bits
  signal prod_reg : signed(31 downto 0);
  --! next value of prod_reg
  signal prod_next : signed(31 downto 0);
  --! counter of the bits of the multiplication
  signal i_reg : unsigned(3 downto 0);
  --! next value of i_reg
  signal i_next : unsigned(3 downto 0);
  --! counter of the steps of the Horner scheme
  signal k_reg : unsigned(2 downto 0);
  --! next value of k_reg
  signal k_next : unsigned(2 downto 0);
  --! last result, it is kept until the next result
  signal res_reg : signed(15 downto 0);
  --! next value of res_reg
  signal res_next : signed(15 downto 0);
  --! register for valid_o
  signal valid_reg : std_logic;
  --! next value of valid_reg
  signal valid_next : std_logic;
  --! first operand of the shared adder
  signal add_a : signed(31 downto 0);
  --! second operand of the shared adder
  signal add_b : signed(31 downto 0);
  --! output of the shared adder
  signal add_out : signed(31 downto 0);
  --! carry input of the shared adder, it is '1' only for the subtraction
  signal add_cin : std_logic;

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
        xs_reg    <= (others => '0');
        c_reg     <= (others => '0');
        m_reg     <= (others => '0');
        prod_reg  <= (others => '0');
        i_reg     <= (others => '0');
        k_reg     <= (others => '0');
        res_reg   <= (others => '0');
        valid_reg <= '0';
      else
        state_reg <= state_next;
        x_reg     <= x_next;
        xs_reg    <= xs_next;
        c_reg     <= c_next;
        m_reg     <= m_next;
        prod_reg  <= prod_next;
        i_reg     <= i_next;
        k_reg     <= k_next;
        res_reg   <= res_next;
        valid_reg <= valid_next;
      end if;
    end if;

  end process state_registers;

  -- the shared adder
  -- in mult: prod_reg + xs_reg, prod_reg - xs_reg for the last bit of m_reg,
  -- or prod_reg + 0 if the bit of m_reg is '0'
  -- in add_c: bits 30 downto 15 of the product + the current coefficient
  -- the subtraction is prod_reg + (not xs_reg) + 1, and the 1 is the carry input
  add_a <= prod_reg when state_reg = mult else
           resize(prod_reg(30 downto 15), 32);

  add_b <= resize(c_reg(111 downto 96), 32) when state_reg = add_c else
           xs_reg when m_reg(0) = '1' and i_reg /= 15 else
           not xs_reg when m_reg(0) = '1' else
           (others => '0');

  add_cin <= '1' when state_reg = mult and m_reg(0) = '1' and i_reg = 15 else
             '0';

  add_out <= add_a + add_b + signed'('0' & add_cin);

  --! @brief Next-state logic
  --! @details By default every register keeps its value and valid_next is '0'.
  --! In idle the process waits for start_i and takes x_i and c_i. In mult it
  --! stores the output of the adder in prod_reg, shifts xs_reg and m_reg and
  --! counts i_reg up to 15. In add_c it takes the output of the adder as the
  --! new m_reg, prepares the registers for the next multiplication, shifts
  --! c_reg and counts k_reg down.
  next_state_logic : process(all) is
  begin

    state_next <= state_reg;
    x_next     <= x_reg;
    xs_next    <= xs_reg;
    c_next     <= c_reg;
    m_next     <= m_reg;
    prod_next  <= prod_reg;
    i_next     <= i_reg;
    k_next     <= k_reg;
    res_next   <= res_reg;
    valid_next <= '0';
    ready_o    <= '0';

    case state_reg is

      when idle =>

        ready_o <= '1';

        if start_i = '1' then
          state_next <= mult;
          x_next     <= signed(x_i);
          xs_next    <= resize(signed(x_i), 32);
          m_next     <= signed(c_i(127 downto 112));
          c_next     <= signed(c_i(111 downto 0));
          prod_next  <= (others => '0');
          i_next     <= (others => '0');
          k_next     <= to_unsigned(6, 3);
        end if;

      when mult =>

        prod_next <= add_out;
        -- shift xs_reg to the left and m_reg to the right by one bit
        xs_next <= xs_reg(30 downto 0) & '0';
        m_next  <= '0' & m_reg(15 downto 1);
        i_next  <= i_reg + 1;

        if i_reg = 15 then
          state_next <= add_c;
        end if;

      when add_c =>

        if k_reg = 0 then
          valid_next <= '1';
          state_next <= idle;
          res_next   <= add_out(15 downto 0);
        else
          state_next <= mult;
          m_next     <= add_out(15 downto 0);
          prod_next  <= (others => '0');
          xs_next    <= resize(x_reg, 32);
          i_next     <= (others => '0');
          k_next     <= k_reg - 1;
          -- shift to the left by 16 bits, c_reg has 112 bits (7 * 16)
          c_next <= c_reg(95 downto 0) & "0000000000000000";
        end if;

    end case;

  end process next_state_logic;

  -- outputs
  y_o     <= std_logic_vector(res_reg);
  valid_o <= valid_reg;

end architecture arch;
