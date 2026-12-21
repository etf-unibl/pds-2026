-----------------------------------------------------------------------------
--
-- unit name:     frequency_meter_speed
--
-- description:
--
--   Measures periods and uses a 26-stage pipelined divider.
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
--! @brief Measures periods and uses a 26-stage pipelined divider.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Frequency meter with speed division architecture.
--! @details Measures synchronized rising-edge intervals at 50 MHz.
--! A timeout produces a zero result; valid pulses mark new results.

entity frequency_meter_speed is
  port (
    clk_i    : in    std_logic;                     --! 50 MHz clock
    rst_i    : in    std_logic;                     --! Synchronous active-high reset
    signal_i : in    std_logic;                     --! Asynchronous measured input
    period_o : out   std_logic_vector(23 downto 0); --! Period in clocks
    freq_o   : out   std_logic_vector(19 downto 0); --! Frequency in Hz
    valid_o  : out   std_logic);                    --! Result valid pulse
end entity frequency_meter_speed;

--! @brief Period measurement and restoring binary division.
--! @details Measures periods and uses a 26-stage pipelined divider.
--! @image html N_speed_pipeline.svg "Speed divider architecture" width=600
--! @image html N_period_measurement.svg "Period measurement control" width=600

architecture arch of frequency_meter_speed is

  constant NUMERATOR      : unsigned(25 downto 0) := to_unsigned(50000000, 26);
  constant MAX_COUNT      : unsigned(23 downto 0) := (others => '1');
  signal   sync_meta      : std_logic;
  signal   sync_data      : std_logic;
  signal   sync_prev      : std_logic;
  signal   armed          : std_logic;
  signal   cnt            : unsigned(23 downto 0);
  signal   request_valid  : std_logic;
  signal   request_period : unsigned(23 downto 0);

  type period_array_t is array (0 to 26) of unsigned(23 downto 0);

  type remainder_array_t is array (0 to 26) of unsigned(24 downto 0);

  type quotient_array_t is array (0 to 26) of unsigned(25 downto 0);

  signal t_pipe : period_array_t;
  signal r_pipe : remainder_array_t;
  signal q_pipe : quotient_array_t;
  signal v_pipe : std_logic_vector(0 to 26);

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

  --! Loads one new division request on every clock cycle.
  input_stage : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        t_pipe(0) <= (others => '0');
        r_pipe(0) <= (others => '0');
        q_pipe(0) <= (others => '0');
        v_pipe(0) <= '0';
      else
        t_pipe(0) <= request_period;
        r_pipe(0) <= (others => '0');
        q_pipe(0) <= (others => '0');
        v_pipe(0) <= request_valid;
      end if;
    end if;

  end process input_stage;

  --! Each stage performs one restoring division step.

  stages : for i in 0 to 25 generate

    step_reg : process(clk_i) is

      variable r : unsigned(24 downto 0);
      variable q : unsigned(25 downto 0);

    begin

      if rising_edge(clk_i) then
        if rst_i = '1' then
          t_pipe(i + 1) <= (others => '0');
          r_pipe(i + 1) <= (others => '0');
          q_pipe(i + 1) <= (others => '0');
          v_pipe(i + 1) <= '0';
        else
          r    := shift_left(r_pipe(i), 1);
          r(0) := numerator(25 - i);
          q    := q_pipe(i);
          if t_pipe(i) /= 0 and r >= resize(t_pipe(i), r'length) then
            r         := r - resize(t_pipe(i), r'length);
            q(25 - i) := '1';
          else
            q(25 - i) := '0';
          end if;
          t_pipe(i + 1) <= t_pipe(i);
          r_pipe(i + 1) <= r;
          q_pipe(i + 1) <= q;
          v_pipe(i + 1) <= v_pipe(i);
        end if;
      end if;

    end process step_reg;

  end generate stages;

  --! Publishes results in order and holds the last valid output.
  output_reg : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        period_o <= (others => '0');
        freq_o   <= (others => '0');
        valid_o  <= '0';
      else
        valid_o <= v_pipe(26);
        if v_pipe(26) = '1' then
          period_o <= std_logic_vector(t_pipe(26));
          freq_o   <= std_logic_vector(q_pipe(26)(19 downto 0));
        end if;
      end if;
    end if;

  end process output_reg;

end architecture arch;
