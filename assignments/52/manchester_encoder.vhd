-----------------------------------------------------------------------------
--
-- unit name:     manchester_encoder
--
-- description:
--
--   Manchester encoder
--   Manchester encoder
--   Manchester encoder
--   Manchester encoder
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
--! @brief

library ieee;
use ieee.std_logic_1164.all;

entity manchester_encoder is
  port (
    clk_i : in    std_logic;
    rst_i : in    std_logic;
    v_i   : in    std_logic;
    d_i   : in    std_logic;
    y_o   : out   std_logic);
end entity manchester_encoder;

architecture arch of manchester_encoder is

  type t_state is (
    idle,
    bit0_first,
    bit0_second,
    bit1_first,
    bit1_second
  );

  signal state_reg      : t_state;
  signal state_reg_next : t_state;
-- declarations

begin

  manchester_register : process(clk_i, rst_i) is
  begin

    if rst_i = '1' then
      state_reg <= idle;
    elsif rising_edge(clk_i) then
      state_reg <= state_reg_next;
    end if;

  end process manchester_register;

  -- body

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
