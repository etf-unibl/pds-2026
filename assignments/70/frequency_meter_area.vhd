-----------------------------------------------------------------------------
--
-- unit name:     frequency_meter_area
--
-- description:
--
--   Measures periods and uses an iterative restoring divider.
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
--! @brief Measures periods and uses an iterative restoring divider.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Frequency meter with area division architecture.
--! @details Measures synchronized rising-edge intervals at 50 MHz.
--! A timeout produces a zero result; valid pulses mark new results.

entity frequency_meter_area is
  port (
    clk_i    : in    std_logic;                     --! 50 MHz clock
    rst_i    : in    std_logic;                     --! Synchronous active-high reset
    signal_i : in    std_logic;                     --! Asynchronous measured input
    period_o : out   std_logic_vector(23 downto 0); --! Period in clocks
    freq_o   : out   std_logic_vector(19 downto 0); --! Frequency in Hz
    valid_o  : out   std_logic);                    --! Result valid pulse
end entity frequency_meter_area;

--! @brief Period measurement and restoring binary division.
--! @details Measures periods and uses an iterative restoring divider.
--! @image html N_area_asmd.svg "Area divider architecture" width=600
--! @image html N_period_measurement.svg "Period measurement control" width=600

architecture arch of frequency_meter_area is

  constant NUMERATOR      : unsigned(25 downto 0) := to_unsigned(50000000, 26);
  constant MAX_COUNT      : unsigned(23 downto 0) := (others => '1');
  signal   sync_meta      : std_logic;
  signal   sync_data      : std_logic;
  signal   sync_prev      : std_logic;
  signal   armed          : std_logic;
  signal   cnt            : unsigned(23 downto 0);
  signal   request_valid  : std_logic;
  signal   request_period : unsigned(23 downto 0);

  type state_t is (idle, divide);

  signal state         : state_t;
  signal divisor_reg   : unsigned(23 downto 0);
  signal remainder_reg : unsigned(24 downto 0);
  signal quotient_reg  : unsigned(25 downto 0);
  signal bit_index     : natural range 0 to 25;

begin

  --! Synchronizes the input and measures intervals between rising edges.
  measure_period : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        sync_meta      <= '0';
        sync_data      <= '0';
        sync_prev      <= '0';
        armed          <= '0';
        cnt            <= (others => '0');
        request_valid  <= '0';
        request_period <= (others => '0');
      else
        sync_meta     <= signal_i;
        sync_data     <= sync_meta;
        sync_prev     <= sync_data;
        request_valid <= '0';
        if sync_data = '1' and sync_prev = '0' then
          if armed = '1' then
            request_period <= cnt;
            request_valid  <= '1';
          end if;
          cnt   <= to_unsigned(1, cnt'length);
          armed <= '1';
        elsif armed = '1' then
          if cnt = MAX_COUNT then
            request_period <= (others => '0');
            request_valid  <= '1';
            armed          <= '0';
          else
            cnt <= cnt + 1;
          end if;
        end if;
      end if;
    end if;

  end process measure_period;

  --! Reuses one compare/subtract datapath for all 26 division steps.
  control : process(clk_i) is

    variable r : unsigned(24 downto 0);
    variable q : unsigned(25 downto 0);

  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        state         <= idle;
        divisor_reg   <= (others => '0');
        remainder_reg <= (others => '0');
        quotient_reg  <= (others => '0');
        bit_index     <= 25;
        period_o      <= (others => '0');
        freq_o        <= (others => '0');
        valid_o       <= '0';
      else
        valid_o <= '0';

        case state is

          when idle =>

            if request_valid = '1' then
              divisor_reg   <= request_period;
              remainder_reg <= (others => '0');
              quotient_reg  <= (others => '0');
              bit_index     <= 25;
              state         <= divide;
            end if;

          when divide =>

            r    := shift_left(remainder_reg, 1);
            r(0) := numerator(bit_index);
            q    := quotient_reg;
            if divisor_reg /= 0 and r >= resize(divisor_reg, r'length) then
              r            := r - resize(divisor_reg, r'length);
              q(bit_index) := '1';
            else
              q(bit_index) := '0';
            end if;
            remainder_reg <= r;
            quotient_reg  <= q;
            if bit_index = 0 then
              period_o <= std_logic_vector(divisor_reg);
              freq_o   <= std_logic_vector(q(19 downto 0));
              valid_o  <= '1';
              state    <= idle;
            else
              bit_index <= bit_index - 1;
            end if;

        end case;

      end if;
    end if;

  end process control;

end architecture arch;
