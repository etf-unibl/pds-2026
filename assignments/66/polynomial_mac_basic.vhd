-----------------------------------------------------------------------------
--
-- unit name:     polynomial_mac_basic
--
-- description:
--
--   This file implements the evaluation of a polynomial of the seventh
--   degree with the Horner scheme, in the Q1.15 format. The basic
--   realization uses one multiply-accumulate (MAC) step per clock cycle,
--   and all steps of the loop are in one state of the ASMD chart.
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
use ieee.numeric_std.all;

entity polynomial_mac_basic is
  port (
    clk_i   : in    std_logic;
    rst_i   : in    std_logic;
    start_i : in    std_logic;
    x_i     : in    std_logic_vector(15 downto 0);
    c_i     : in    std_logic_vector(127 downto 0);
    ready_o : out   std_logic;
    y_o     : out   std_logic_vector(15 downto 0);
    valid_o : out   std_logic);
end entity polynomial_mac_basic;

architecture arch of polynomial_mac_basic is

  type state_type is (idle, op);

  signal state_reg, state_next : state_type;
  signal x_reg,     x_next     : signed(15 downto 0);
  signal c_reg,     c_next     : signed(111 downto 0);
  signal y_reg,     y_next     : signed(15 downto 0);
  signal p                     : signed(31 downto 0);
  signal res_reg,   res_next   : signed(15 downto 0);
  signal valid_reg, valid_next : std_logic;
  signal k_reg,     k_next     : unsigned(2 downto 0);
  signal mac_out               : signed(15 downto 0);

begin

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

  -- data path
  p       <= y_reg * x_reg;
  mac_out <= p(30 downto 15) + c_reg(111 downto 96);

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
        c_next <= c_reg(95 downto 0) & "0000000000000000";  -- velicina od 112 bita 7*16, pomjeren za 16 ulijevo

        if k_reg = 0 then
          valid_next <= '1';
          state_next <= idle;
          res_next   <= mac_out;
        else
          k_next <= k_reg - 1;
        end if;

    end case;

  end process next_state_logic;

  y_o     <= std_logic_vector(res_reg);
  valid_o <= valid_reg;

end architecture arch;
