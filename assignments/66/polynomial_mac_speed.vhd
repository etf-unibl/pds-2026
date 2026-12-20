-----------------------------------------------------------------------------
--
-- unit name:     polynomial_mac_speed
--
-- description:
--
--   This file implements the evaluation of a polynomial of the seventh
--   degree with the Horner scheme. The speed realization is a pipeline with
--   seven stages. It accepts a new operation in every clock cycle.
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

--! @file polynomial_mac_speed.vhd
--! @brief Polynomial evaluator with a MAC unit, speed realization

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Entity of the polynomial evaluator, speed realization
--! @details The circuit calculates y = c7*x^7 + c6*x^6 + ... + c1*x + c0
--! with the Horner scheme. All numbers are 16-bit signed, in the Q1.15 format.
--! The coefficient c7 is in the bits 127 downto 112 of c_i and c0 is in the
--! bits 15 downto 0. The circuit is a pipeline, so ready_o is always '1' and
--! a new operation can be started in every clock cycle. The output valid_o is
--! '1' for one clock cycle when y_o has a new result. The result appears
--! 8 clock cycles after the clock cycle in which start_i is accepted.

entity polynomial_mac_speed is
  port (
    clk_i   : in    std_logic;                      --! input clock signal
    rst_i   : in    std_logic;                      --! synchronous reset, active high
    start_i : in    std_logic;                      --! start of the calculation
    x_i     : in    std_logic_vector(15 downto 0);  --! variable x
    c_i     : in    std_logic_vector(127 downto 0); --! coefficients c7 to c0
    ready_o : out   std_logic;                      --! '1' when start_i is accepted
    y_o     : out   std_logic_vector(15 downto 0);  --! value of the polynomial
    valid_o : out   std_logic);                     --! '1' when y_o has a new result
end entity polynomial_mac_speed;

--! @brief Architecture of the speed realization
--! @details The architecture is a pipeline with 7 stages. The first register
--! stage stores the inputs. Every stage is one step of the Horner scheme: it
--! multiplies y by x, takes the bits 30 downto 15 of the product and adds
--! one coefficient. There are registers between the stages, so up to 8
--! operations can be in the pipeline at the same time, one in every register
--! stage.
--! Every operation carries its x, its unused coefficients and a valid bit
--! through the registers. The valid bit is '0' when the register stage does
--! not hold an operation. The last register y7_reg changes only when
--! valid6_reg is '1', so y_o keeps the last result until the next one.
--! The circuit can give one result in every clock cycle.
--! @image html 66_phase_speed.png "Phase diagram of the speed realization" width=1000

architecture arch of polynomial_mac_speed is

  --! valid bit, register stage 0
  signal valid0_reg : std_logic;
  --! x, register stage 0
  signal x0_reg : signed(15 downto 0);
  --! y, register stage 0
  signal y0_reg : signed(15 downto 0);
  --! unused coefficients, register stage 0
  signal c0_reg : signed(111 downto 0);
  --! valid bit, register stage 1
  signal valid1_reg : std_logic;
  --! x, register stage 1
  signal x1_reg : signed(15 downto 0);
  --! y, register stage 1
  signal y1_reg : signed(15 downto 0);
  --! unused coefficients, register stage 1
  signal c1_reg : signed(95 downto 0);
  --! new y, calculated in stage 1
  signal y1_next : signed(15 downto 0);
  --! product y*x, stage 1
  signal p1 : signed(31 downto 0);
  --! valid bit, register stage 2
  signal valid2_reg : std_logic;
  --! x, register stage 2
  signal x2_reg : signed(15 downto 0);
  --! y, register stage 2
  signal y2_reg : signed(15 downto 0);
  --! unused coefficients, register stage 2
  signal c2_reg : signed(79 downto 0);
  --! new y, calculated in stage 2
  signal y2_next : signed(15 downto 0);
  --! product y*x, stage 2
  signal p2 : signed(31 downto 0);
  --! valid bit, register stage 3
  signal valid3_reg : std_logic;
  --! x, register stage 3
  signal x3_reg : signed(15 downto 0);
  --! y, register stage 3
  signal y3_reg : signed(15 downto 0);
  --! unused coefficients, register stage 3
  signal c3_reg : signed(63 downto 0);
  --! new y, calculated in stage 3
  signal y3_next : signed(15 downto 0);
  --! product y*x, stage 3
  signal p3 : signed(31 downto 0);
  --! valid bit, register stage 4
  signal valid4_reg : std_logic;
  --! x, register stage 4
  signal x4_reg : signed(15 downto 0);
  --! y, register stage 4
  signal y4_reg : signed(15 downto 0);
  --! unused coefficients, register stage 4
  signal c4_reg : signed(47 downto 0);
  --! new y, calculated in stage 4
  signal y4_next : signed(15 downto 0);
  --! product y*x, stage 4
  signal p4 : signed(31 downto 0);
  --! valid bit, register stage 5
  signal valid5_reg : std_logic;
  --! x, register stage 5
  signal x5_reg : signed(15 downto 0);
  --! y, register stage 5
  signal y5_reg : signed(15 downto 0);
  --! unused coefficients, register stage 5
  signal c5_reg : signed(31 downto 0);
  --! new y, calculated in stage 5
  signal y5_next : signed(15 downto 0);
  --! product y*x, stage 5
  signal p5 : signed(31 downto 0);
  --! valid bit, register stage 6
  signal valid6_reg : std_logic;
  --! x, register stage 6
  signal x6_reg : signed(15 downto 0);
  --! y, register stage 6
  signal y6_reg : signed(15 downto 0);
  --! unused coefficients, register stage 6
  signal c6_reg : signed(15 downto 0);
  --! new y, calculated in stage 6
  signal y6_next : signed(15 downto 0);
  --! product y*x, stage 6
  signal p6 : signed(31 downto 0);
  --! valid bit, register stage 7
  signal valid7_reg : std_logic;
  --! y, register stage 7
  signal y7_reg : signed(15 downto 0);
  --! new y, calculated in stage 7
  signal y7_next : signed(15 downto 0);
  --! product y*x, stage 7
  signal p7 : signed(31 downto 0);

begin

  --! @brief Register process
  --! @details All registers change on the rising edge of the clock. Every
  --! register stage takes its values from the previous stage. The reset is
  --! synchronous and it sets all registers to 0.
  pipeline_registers : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        valid0_reg <= '0';
        x0_reg     <= (others => '0');
        y0_reg     <= (others => '0');
        c0_reg     <= (others => '0');
        valid1_reg <= '0';
        x1_reg     <= (others => '0');
        y1_reg     <= (others => '0');
        c1_reg     <= (others => '0');
        valid2_reg <= '0';
        x2_reg     <= (others => '0');
        y2_reg     <= (others => '0');
        c2_reg     <= (others => '0');
        valid3_reg <= '0';
        x3_reg     <= (others => '0');
        y3_reg     <= (others => '0');
        c3_reg     <= (others => '0');
        valid4_reg <= '0';
        x4_reg     <= (others => '0');
        y4_reg     <= (others => '0');
        c4_reg     <= (others => '0');
        valid5_reg <= '0';
        x5_reg     <= (others => '0');
        y5_reg     <= (others => '0');
        c5_reg     <= (others => '0');
        valid6_reg <= '0';
        x6_reg     <= (others => '0');
        y6_reg     <= (others => '0');
        c6_reg     <= (others => '0');
        valid7_reg <= '0';
        y7_reg     <= (others => '0');
      else
        -- register stage 0, inputs
        valid0_reg <= start_i;
        x0_reg     <= signed(x_i);
        y0_reg     <= signed(c_i(127 downto 112));
        c0_reg     <= signed(c_i(111 downto 0));
        -- register stage 1
        valid1_reg <= valid0_reg;
        x1_reg     <= x0_reg;
        y1_reg     <= y1_next;
        c1_reg     <= c0_reg(95 downto 0);
        -- register stage 2
        valid2_reg <= valid1_reg;
        x2_reg     <= x1_reg;
        y2_reg     <= y2_next;
        c2_reg     <= c1_reg(79 downto 0);
        -- register stage 3
        valid3_reg <= valid2_reg;
        x3_reg     <= x2_reg;
        y3_reg     <= y3_next;
        c3_reg     <= c2_reg(63 downto 0);
        -- register stage 4
        valid4_reg <= valid3_reg;
        x4_reg     <= x3_reg;
        y4_reg     <= y4_next;
        c4_reg     <= c3_reg(47 downto 0);
        -- register stage 5
        valid5_reg <= valid4_reg;
        x5_reg     <= x4_reg;
        y5_reg     <= y5_next;
        c5_reg     <= c4_reg(31 downto 0);
        -- register stage 6
        valid6_reg <= valid5_reg;
        x6_reg     <= x5_reg;
        y6_reg     <= y6_next;
        c6_reg     <= c5_reg(15 downto 0);
        -- register stage 7
        valid7_reg <= valid6_reg;
        if valid6_reg = '1' then
          y7_reg <= y7_next;
        end if;
      end if;
    end if;

  end process pipeline_registers;

  -- Stages 1 to 7 of the Horner scheme. In every stage the bits 30 downto 15
  -- of the product y*x are added to one coefficient. The sum is 16 bits wide,
  -- so the overflow is ignored.

  p1      <= y0_reg * x0_reg;
  y1_next <= p1(30 downto 15) + c0_reg(111 downto 96);

  p2      <= y1_reg * x1_reg;
  y2_next <= p2(30 downto 15) + c1_reg(95 downto 80);

  p3      <= y2_reg * x2_reg;
  y3_next <= p3(30 downto 15) + c2_reg(79 downto 64);

  p4      <= y3_reg * x3_reg;
  y4_next <= p4(30 downto 15) + c3_reg(63 downto 48);

  p5      <= y4_reg * x4_reg;
  y5_next <= p5(30 downto 15) + c4_reg(47 downto 32);

  p6      <= y5_reg * x5_reg;
  y6_next <= p6(30 downto 15) + c5_reg(31 downto 16);

  p7      <= y6_reg * x6_reg;
  y7_next <= p7(30 downto 15) + c6_reg(15 downto 0);

  ready_o <= '1';
  y_o     <= std_logic_vector(y7_reg);
  valid_o <= valid7_reg;

end architecture arch;
