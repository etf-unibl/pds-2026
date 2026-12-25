-----------------------------------------------------------------------------
--
-- unit name:     signal_source
--
-- description:
--
--   Programmable square wave generator used as the measured signal in the
--   board test of the frequency meter.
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

--! @file signal_source.vhd
--! @brief Programmable square wave generator for the board test

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Square wave with a period given in clock cycles
--! @details signal_o is high for floor(period_i / 2) clocks and low for the
--! rest of the period. A new period_i is taken over only at the end of the
--! current period, so every generated period is either the old or the new
--! one. A value below 2 switches the signal off (constant '0'), which makes
--! the frequency meter report a timeout.

entity signal_source is
  port (
    clk_i    : in    std_logic;                     --! 50 MHz clock
    rst_i    : in    std_logic;                     --! Reset, active high
    period_i : in    std_logic_vector(23 downto 0); --! Period in clocks
    signal_o : out   std_logic;                     --! Generated square wave
    start_o  : out   std_logic);                    --! Pulse in the first clock of a period
end entity signal_source;

--! @brief Down counter with a registered output

architecture arch of signal_source is

  --! Clocks left in the current period; zero ends the period.
  signal left_reg : unsigned(23 downto 0);
  --! Value of left_reg at which the signal goes low.
  signal low_reg : unsigned(23 downto 0);

begin

  --! @brief Generates the square wave
  --! @details At the end of a period the counter is loaded with period_i - 1
  --! and the output goes high, unless the source is switched off.
  generate_wave : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        left_reg <= (others => '0');
        low_reg  <= (others => '0');
        signal_o <= '0';
        start_o  <= '0';
      else
        start_o <= '0';
        if left_reg = 0 then
          if unsigned(period_i) >= 2 then
            left_reg <= unsigned(period_i) - 1;
            low_reg  <= unsigned(period_i) - shift_right(unsigned(period_i), 1);
            signal_o <= '1';
            start_o  <= '1';
          else
            signal_o <= '0';
          end if;
        else
          left_reg <= left_reg - 1;
          if left_reg = low_reg then
            signal_o <= '0';
          end if;
        end if;
      end if;
    end if;

  end process generate_wave;

end architecture arch;
