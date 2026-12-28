-----------------------------------------------------------------------------
--
-- unit name:     frequency_meter_board
--
-- description:
--
--   DE1-SoC top level for the board test of the three frequency meter
--   realizations, with an internal source of the measured signal.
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

--! @file frequency_meter_board.vhd
--! @brief DE1-SoC board test of the three frequency meter realizations

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Measures one generated signal with all three realizations
--! @details signal_source generates a square wave of a known period. It is
--! measured by the basic, area and speed realizations at the same time and
--! the results are compared with the test data and with each other.
--! @par Keys
--! - KEY3: reset.
--! - KEY2: next test vector (vector 0 after the last one).
--! - KEY1: next display page.
--! - KEY0: shift SW9-SW0 into the manual period and use it. A 24-bit period
--!   takes three presses, highest bits first; it should be at least 64.
--! @par Display pages (hexadecimal)
--! - 0, 2, 4: frequency measured by basic, area, speed.
--! - 1, 3, 5: period measured by basic, area, speed.
--! - 6: period of the generated signal.
--! - 7: HEX5 test vector number (F for the manual period), HEX4-HEX0
--!   expected frequency (0 for the manual period).
--! - 8: clocks from the edge of the signal to the result: speed on HEX5-HEX4,
--!   area on HEX3-HEX2, basic on HEX1-HEX0.
--! @par LEDs
--! - LEDR9: all results are correct. For a manual period the period is
--!   checked and the three frequencies are only compared with each other.
--! - LEDR8: the three realizations show different results.
--! - LEDR7: the last result was a timeout (no signal).
--! - LEDR6: manual period in use.
--! - LEDR5: measured signal.
--! - LEDR4: every realization has given a result since reset.
--! - LEDR3-LEDR0: display page.
--! @par Historical independent board verification and metastability
--! The review reports a successful test of vectors 0 to 10, with
--! matching expected period/frequency results from all three meters.
--! The board fit reports 2751 ALMs, 2203 registers, 0 DSPs,
--! worst setup slack +7.306 ns and worst hold slack +0.150 ns
--! across all timing models. Report Metastability (Slow 1100mV 85C)
--! reports worst-case design MTBF 1e+09 years, 14 synchronizer chains,
--! and a shortest chain of two registers. This reported estimate
--! is not a guaranteed hardware lifetime. See the design documentation
--! for test vectors, MTBF interpretation and archived board photographs.
--! These board measurements precede the latest standalone Quartus 24.1
--! reports. A new board compilation, raw MTBF report and hardware test
--! are still required to confirm the final package; the standalone
--! metastability estimates are not a substitute for the board report.
--! @par Limitation
--! The source uses the same clock as the meters, so this test does not
--! exercise the synchronizer with a truly asynchronous signal.

entity frequency_meter_board is
  port (
    clk_i   : in    std_logic;                     --! CLOCK_50 (50 MHz)
    key_n_i : in    std_logic_vector(3 downto 0);  --! KEY3-KEY0, active low
    sw_i    : in    std_logic_vector(9 downto 0);  --! SW9-SW0
    ledr_o  : out   std_logic_vector(9 downto 0);  --! LEDR9-LEDR0
    hex0_o  : out   std_logic_vector(6 downto 0);  --! HEX0, active low
    hex1_o  : out   std_logic_vector(6 downto 0);  --! HEX1, active low
    hex2_o  : out   std_logic_vector(6 downto 0);  --! HEX2, active low
    hex3_o  : out   std_logic_vector(6 downto 0);  --! HEX3, active low
    hex4_o  : out   std_logic_vector(6 downto 0);  --! HEX4, active low
    hex5_o  : out   std_logic_vector(6 downto 0)); --! HEX5, active low
end entity frequency_meter_board;

--! @brief Test vector selection, three meters and the display

architecture arch of frequency_meter_board is

  --! Synchronizer of keys and switches, reset generator.
  component board_sync is
    port (
      clk_i   : in    std_logic;
      rst_n_i : in    std_logic;
      key_n_i : in    std_logic_vector(2 downto 0);
      sw_i    : in    std_logic_vector(9 downto 0);
      rst_o   : out   std_logic;
      key_o   : out   std_logic_vector(2 downto 0);
      sw_o    : out   std_logic_vector(9 downto 0));
  end component board_sync;

  --! Register filled from the switches, ten bits at a time (common harness).
  component operand_entry is
    generic (
      g_WIDTH : positive := 128);
    port (
      clk_i     : in    std_logic;
      rst_i     : in    std_logic;
      load_i    : in    std_logic;
      clear_i   : in    std_logic;
      sw_i      : in    std_logic_vector(9 downto 0);
      operand_o : out   std_logic_vector(g_WIDTH - 1 downto 0));
  end component operand_entry;

  --! Source of the measured signal.
  component signal_source is
    port (
      clk_i    : in    std_logic;
      rst_i    : in    std_logic;
      period_i : in    std_logic_vector(23 downto 0);
      signal_o : out   std_logic;
      start_o  : out   std_logic);
  end component signal_source;

  --! Tested realization: basic.
  component frequency_meter_basic is
    port (
      clk_i    : in    std_logic;
      rst_i    : in    std_logic;
      signal_i : in    std_logic;
      period_o : out   std_logic_vector(23 downto 0);
      freq_o   : out   std_logic_vector(19 downto 0);
      valid_o  : out   std_logic);
  end component frequency_meter_basic;

  --! Tested realization: area.
  component frequency_meter_area is
    port (
      clk_i    : in    std_logic;
      rst_i    : in    std_logic;
      signal_i : in    std_logic;
      period_o : out   std_logic_vector(23 downto 0);
      freq_o   : out   std_logic_vector(19 downto 0);
      valid_o  : out   std_logic);
  end component frequency_meter_area;

  --! Tested realization: speed.
  component frequency_meter_speed is
    port (
      clk_i    : in    std_logic;
      rst_i    : in    std_logic;
      signal_i : in    std_logic;
      period_o : out   std_logic_vector(23 downto 0);
      freq_o   : out   std_logic_vector(19 downto 0);
      valid_o  : out   std_logic);
  end component frequency_meter_speed;

  --! Counter of clocks from a start to a result (common harness).
  component latency_counter is
    generic (
      g_WIDTH : positive := 8);
    port (
      clk_i    : in    std_logic;
      rst_i    : in    std_logic;
      start_i  : in    std_logic;
      ready_i  : in    std_logic;
      valid_i  : in    std_logic;
      cycles_o : out   std_logic_vector(g_WIDTH - 1 downto 0));
  end component latency_counter;

  --! Selection of the shown page (common harness).
  component page_select is
    generic (
      g_WIDTH : positive := 128);
    port (
      clk_i    : in    std_logic;
      rst_i    : in    std_logic;
      next_i   : in    std_logic;
      value_i  : in    std_logic_vector(g_WIDTH - 1 downto 0);
      page_o   : out   std_logic_vector(3 downto 0);
      digits_o : out   std_logic_vector(23 downto 0));
  end component page_select;

  --! Six hexadecimal digits on HEX5-HEX0 (common harness).
  component hex_display is
    port (
      value_i : in    std_logic_vector(23 downto 0);
      hex0_o  : out   std_logic_vector(6 downto 0);
      hex1_o  : out   std_logic_vector(6 downto 0);
      hex2_o  : out   std_logic_vector(6 downto 0);
      hex3_o  : out   std_logic_vector(6 downto 0);
      hex4_o  : out   std_logic_vector(6 downto 0);
      hex5_o  : out   std_logic_vector(6 downto 0));
  end component hex_display;

  --! Number of the last test vector.
  constant c_LAST : natural := 10;

  --! Test data, one natural number per test vector.

  type t_test_data is array (0 to c_LAST) of natural;

  --! Generated periods in clocks; zero switches the signal off.
  constant c_PERIODS : t_test_data :=
  (
    50000,
    64,
    65,
    100,
    1000,
    4096,
    12345,
    333333,
    1000000,
    16777215,
    0
  );
  --! Expected frequencies in hertz, floor(50 000 000 / period).
  constant c_FREQS : t_test_data :=
  (
    1000,
    781250,
    769230,
    500000,
    50000,
    12207,
    4050,
    150,
    50,
    2,
    0
  );

  --! Synchronized reset, active high.
  signal rst : std_logic;
  --! Key press pulses, KEY2-KEY0.
  signal key : std_logic_vector(2 downto 0);
  --! Synchronized switches.
  signal sw : std_logic_vector(9 downto 0);
  --! Selected test vector.
  signal index_reg : natural range 0 to c_LAST;
  --! Manual period in use instead of the test vector.
  signal manual_reg : std_logic;
  --! Period entered on the switches.
  signal manual_period : std_logic_vector(23 downto 0);
  --! Period given to the source.
  signal set_period : std_logic_vector(23 downto 0);
  --! Expected frequency of the test vector.
  signal set_freq : std_logic_vector(19 downto 0);
  --! Test vector number for the display.
  signal set_index : std_logic_vector(3 downto 0);
  --! Measured signal.
  signal meas_signal : std_logic;
  --! First clock of each period of the measured signal.
  signal period_start : std_logic;

  --! Period measured by the basic realization.
  signal period_basic : std_logic_vector(23 downto 0);
  --! Period measured by the area realization.
  signal period_area : std_logic_vector(23 downto 0);
  --! Period measured by the speed realization.
  signal period_speed : std_logic_vector(23 downto 0);
  --! Frequency measured by the basic realization.
  signal freq_basic : std_logic_vector(19 downto 0);
  --! Frequency measured by the area realization.
  signal freq_area : std_logic_vector(19 downto 0);
  --! Frequency measured by the speed realization.
  signal freq_speed : std_logic_vector(19 downto 0);
  --! New result of the basic realization.
  signal valid_basic : std_logic;
  --! New result of the area realization.
  signal valid_area : std_logic;
  --! New result of the speed realization.
  signal valid_speed : std_logic;
  --! Running latency count of the basic realization.
  signal latency_basic : std_logic_vector(7 downto 0);
  --! Running latency count of the area realization.
  signal latency_area : std_logic_vector(7 downto 0);
  --! Running latency count of the speed realization.
  signal latency_speed : std_logic_vector(7 downto 0);

  --! Running or last count of the latency counters: speed, area, basic.
  signal latency : std_logic_vector(23 downto 0);
  --! Finished counts, updated one clock after each result.
  signal latency_reg : std_logic_vector(23 downto 0);
  --! Results of speed, area and basic delayed by one clock.
  signal valid_reg : std_logic_vector(2 downto 0);

  --! A result has been seen from speed, area and basic since reset.
  signal seen_reg : std_logic_vector(2 downto 0);
  --! Every realization has given a result since reset.
  signal all_seen : std_logic;
  --! The last result was a timeout.
  signal timeout_reg : std_logic;
  --! All three realizations show the same result.
  signal same : std_logic;
  --! The results are equal to the test data.
  signal correct : std_logic;
  --! Registered LED indication of correct results.
  signal match_reg : std_logic;
  --! Registered LED indication of different results.
  signal mismatch_reg : std_logic;

  --! Nine display pages, page 0 in the lowest bits.
  signal pages : std_logic_vector(9 * 24 - 1 downto 0);
  --! Number of the shown page.
  signal page : std_logic_vector(3 downto 0);
  --! Shown digits.
  signal digits : std_logic_vector(23 downto 0);

begin

  board_sync_inst : component board_sync
    port map (
      clk_i   => clk_i,
      rst_n_i => key_n_i(3),
      key_n_i => key_n_i(2 downto 0),
      sw_i    => sw_i,
      rst_o   => rst,
      key_o   => key,
      sw_o    => sw);

  operand_entry_inst : component operand_entry
    generic map (
      g_WIDTH => 24)
    port map (
      clk_i     => clk_i,
      rst_i     => rst,
      load_i    => key(0),
      clear_i   => '0',
      sw_i      => sw,
      operand_o => manual_period);

  --! @brief Selects the test vector (KEY2) or the manual period (KEY0)
  select_vector : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst = '1' then
        index_reg  <= 0;
        manual_reg <= '0';
      elsif key(0) = '1' then
        manual_reg <= '1';
      elsif key(2) = '1' then
        manual_reg <= '0';
        if index_reg = c_LAST then
          index_reg <= 0;
        else
          index_reg <= index_reg + 1;
        end if;
      end if;
    end if;

  end process select_vector;

  set_period <= manual_period when manual_reg = '1' else
                std_logic_vector(to_unsigned(c_PERIODS(index_reg), 24));
  set_freq   <= (others => '0') when manual_reg = '1' else
                std_logic_vector(to_unsigned(c_FREQS(index_reg), 20));
  set_index  <= x"F" when manual_reg = '1' else
                std_logic_vector(to_unsigned(index_reg, 4));

  signal_source_inst : component signal_source
    port map (
      clk_i    => clk_i,
      rst_i    => rst,
      period_i => set_period,
      signal_o => meas_signal,
      start_o  => period_start);

  basic_inst : component frequency_meter_basic
    port map (
      clk_i    => clk_i,
      rst_i    => rst,
      signal_i => meas_signal,
      period_o => period_basic,
      freq_o   => freq_basic,
      valid_o  => valid_basic);

  latency_basic_inst : component latency_counter
    generic map (
      g_WIDTH => 8)
    port map (
      clk_i    => clk_i,
      rst_i    => rst,
      start_i  => period_start,
      ready_i  => '1',
      valid_i  => valid_basic,
      cycles_o => latency_basic);

  area_inst : component frequency_meter_area
    port map (
      clk_i    => clk_i,
      rst_i    => rst,
      signal_i => meas_signal,
      period_o => period_area,
      freq_o   => freq_area,
      valid_o  => valid_area);

  latency_area_inst : component latency_counter
    generic map (
      g_WIDTH => 8)
    port map (
      clk_i    => clk_i,
      rst_i    => rst,
      start_i  => period_start,
      ready_i  => '1',
      valid_i  => valid_area,
      cycles_o => latency_area);

  speed_inst : component frequency_meter_speed
    port map (
      clk_i    => clk_i,
      rst_i    => rst,
      signal_i => meas_signal,
      period_o => period_speed,
      freq_o   => freq_speed,
      valid_o  => valid_speed);

  latency_speed_inst : component latency_counter
    generic map (
      g_WIDTH => 8)
    port map (
      clk_i    => clk_i,
      rst_i    => rst,
      start_i  => period_start,
      ready_i  => '1',
      valid_i  => valid_speed,
      cycles_o => latency_speed);

  all_seen <= seen_reg(0) and seen_reg(1) and seen_reg(2);

  same <= '1' when period_basic = period_area and
                   period_basic = period_speed and
                   freq_basic = freq_area and
                   freq_basic = freq_speed else
          '0';

  correct <= '1' when period_basic = set_period and
                      (freq_basic = set_freq or manual_reg = '1') else
             '0';

  latency <= latency_speed & latency_area & latency_basic;

  --! @brief Keeps the finished latency counts for the display
  --! @details latency_counter starts again with every period, so its output
  --! is copied only when it has stopped after a result.
  hold_latency : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst = '1' then
        valid_reg   <= (others => '0');
        latency_reg <= (others => '0');
      else
        valid_reg <= valid_speed & valid_area & valid_basic;

        for d in 0 to 2 loop

          if valid_reg(d) = '1' then
            latency_reg(8 * d + 7 downto 8 * d) <= latency(8 * d + 7 downto 8 * d);
          end if;

        end loop;

      end if;
    end if;

  end process hold_latency;

  --! @brief Registers the LED indications
  check_results : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst = '1' then
        seen_reg     <= (others => '0');
        timeout_reg  <= '0';
        match_reg    <= '0';
        mismatch_reg <= '0';
      else
        seen_reg <= seen_reg or (valid_speed & valid_area & valid_basic);
        if valid_basic = '1' then
          if unsigned(period_basic) = 0 then
            timeout_reg <= '1';
          else
            timeout_reg <= '0';
          end if;
        end if;
        match_reg    <= all_seen and same and correct;
        mismatch_reg <= all_seen and not same;
      end if;
    end if;

  end process check_results;

  pages <= latency_reg &
           set_index & set_freq &
           set_period &
           period_speed &
           x"0" & freq_speed &
           period_area &
           x"0" & freq_area &
           period_basic &
           x"0" & freq_basic;

  page_select_inst : component page_select
    generic map (
      g_WIDTH => 9 * 24)
    port map (
      clk_i    => clk_i,
      rst_i    => rst,
      next_i   => key(1),
      value_i  => pages,
      page_o   => page,
      digits_o => digits);

  hex_display_inst : component hex_display
    port map (
      value_i => digits,
      hex0_o  => hex0_o,
      hex1_o  => hex1_o,
      hex2_o  => hex2_o,
      hex3_o  => hex3_o,
      hex4_o  => hex4_o,
      hex5_o  => hex5_o);

  ledr_o <= match_reg & mismatch_reg & timeout_reg & manual_reg &
            meas_signal & all_seen & page;

end architecture arch;
