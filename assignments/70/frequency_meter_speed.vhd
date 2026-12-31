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
--! @details The input signal is asynchronous to the 50 MHz reference clock
--! (period 20 ns). The circuit measures the number T of reference clocks
--! between successive rising edges of the synchronized input. The integer
--! frequency is F = floor(50 000 000 / T), in hertz. The specified minimum
--! period is 64 clocks, so the frequency fits in the 20-bit output.
--! The first rising edge starts measurement without publishing a result.
--! A timeout after 16 777 215 clocks without a new edge produces T = 0
--! and F = 0 and disarms the measurement. Each new result is accompanied
--! by valid_o = '1' for one clock. The outputs retain their most recent
--! values between results. A synchronous active-high reset clears the
--! outputs and discards any measurement or division in progress.

entity frequency_meter_speed is
  port (
    clk_i    : in    std_logic;                     --! 50 MHz clock
    rst_i    : in    std_logic;                     --! Synchronous active-high reset
    signal_i : in    std_logic;                     --! Asynchronous measured input
    period_o : out   std_logic_vector(23 downto 0); --! Period in clocks
    freq_o   : out   std_logic_vector(19 downto 0); --! Frequency in Hz
    valid_o  : out   std_logic);                    --! Result valid pulse
end entity frequency_meter_speed;

--! @brief Fully pipelined restoring divider with 26 arithmetic stages.
--! @details The measurement process supplies a registered request containing
--! the 24-bit period T and its validity flag. All three implementations
--! use the same measurement algorithm and the same restoring division.
--! For the 26-bit numerator N = 50 000 000, initialize R = 0 and Q = 0.
--! For bit positions i = 25 down to 0, shift the remainder left and
--! insert N(i). If the trial remainder is at least T, subtract T and
--! set Q(i); otherwise leave the remainder unchanged and clear Q(i).
--! The 25-bit remainder accommodates the extra bit introduced by the
--! shift. The output is Q(19 downto 0). A zero divisor denotes a timeout
--! and is handled explicitly so that the result is also zero.
--! @par Pipeline operation
--! The pipeline diagram shows an input register, 26 division stages and
--! an output register. At input acceptance, position zero stores T, an
--! initial zero remainder, a zero quotient and the validity flag V.
--! For generated stage i (0 to 25), the local division step processes
--! numerator bit 25 - i, and the registers at position i + 1 capture
--! the updated remainder and quotient. T and V advance in parallel so
--! that each partial result stays associated with its measured period.
--! An invalid pipeline entry is a bubble; arithmetic may still run, but
--! the entry cannot update the external result. The output register
--! publishes only entries with V = '1', in their original order.
--! Unlike the iterative realization, there is no IDLE/DIVIDE controller:
--! the stages work concurrently on different requests. A new operation
--! can be accepted each clock. The large number of intermediate registers
--! trades storage and logic resources for an initiation interval of one.
--! @image html 70_speed_pipeline.svg "Speed divider architecture" width=600
--!
--! @image html 70_period_measurement.svg "Period measurement control" width=600
--!
--! @par Latency and timing
--! An operation accepted at edge A enters position zero. It reaches
--! position 26 at A + 26 and the external output at A + 27 clocks
--! (540 ns at 50 MHz). The measurement edge is one clock before A.
--! The divider can accept a request each 20 ns clock; with consecutive
--! valid entries, valid_o may remain high over adjacent result cycles.
--! The external period-measurement rate is limited by the 64-clock
--! minimum period, so this theoretical divider rate is not the maximum
--! measured input frequency.
--! Each stage has a single-cycle 20 ns timing budget and no multicycle
--! exception. Compare/subtract logic, stage routing, and measurement
--! or control paths may limit Fmax; detailed timing reports are required
--! to identify the actual worst path.
--! @par Common timing constraints
--! The matching SDC defines sys_clk with a 20 ns period. The asynchronous
--! input path to sync_meta alone is exempted from synchronous timing;
--! the path between the synchronizer stages remains timed.
--! The standalone synchronous reset has assumed external arrival times
--! of 0.350 ns (min/hold) and 0.550 ns (max/setup), relative to sys_clk.
--! Output delays remain zero under the ideal standalone receiver model.
--! These are external interface budgets, not FPGA delay elements;
--! validate them against the actual interface before integration.
--! The synchronous reset remains timed, not a false path.
--! See the design documentation for independent timing and board MTBF
--! results and the distinction between original and corrected constraints.
--! @par Current critical paths and implementation results
--! Quartus Prime Lite 24.1 (Slow 1100mV 85C) reports a worst-setup
--! path period_o[23]~reg0 to period_o[23], Data Delay 8.628 ns,
--! slack +7.154 ns. The worst reported inter-register setup path is
--! t_pipe[8][9] to r_pipe[9][20]~DUPLICATE, Data Delay 7.924 ns,
--! setup slack +11.826 ns. The targeted arithmetic path r_pipe[12][0]
--! to q_pipe[13][13] has Data Delay 7.552 ns and slack +12.169 ns.
--! Both use the normal 20 ns relationship, with no multicycle exception.
--! Worst hold is +0.248 ns in Slow 85C; the Logic revision passes
--! all four models (minimum hold +0.132 ns). Both Fitter reports show
--! 998 ALMs, 1773 registers, no DSPs. Logic Slow 85C Fmax is 77.85 MHz.
--! A higher Fmax of another realization does not imply higher divider
--! throughput; this pipeline has an initiation interval of one clock.
--! @see frequency_meter_basic for the comparison and latency table.

architecture arch of frequency_meter_speed is

  --! 26-bit constant numerator N, equal to the reference frequency in Hz.
  constant c_NUMERATOR : unsigned(25 downto 0) := to_unsigned(50000000, 26);
  --! Largest representable 24-bit period, 16 777 215 clocks.
  constant c_MAX_COUNT : unsigned(23 downto 0) := (others => '1');
  --! First synchronizer register; samples the asynchronous input.
  signal sync_meta : std_logic;
  --! Second synchronizer register; provides a synchronized input sample.
  signal sync_data : std_logic;
  --! Previous synchronized sample, used for rising-edge detection.
  signal sync_prev : std_logic;
  --! Indicates that a starting edge has been detected.
  signal armed : std_logic;
  --! 24-bit period counter; loaded with one after each detected edge.
  signal cnt : unsigned(23 downto 0);
  --! Registered one-cycle pulse indicating a new divider request.
  signal request_valid : std_logic;
  --! Measured period sent to the divider; zero denotes timeout.
  signal request_period : unsigned(23 downto 0);

  --! 24-bit period register at each of the 27 pipeline boundaries.

  type t_period_array is array (0 to 26) of unsigned(23 downto 0);

  --! 25-bit remainder register at each pipeline boundary.

  type t_remainder_array is array (0 to 26) of unsigned(24 downto 0);

  --! 26-bit quotient register at each pipeline boundary.

  type t_quotient_array is array (0 to 26) of unsigned(25 downto 0);

  --! Period T propagated with each independent pipeline operation.
  signal t_pipe : t_period_array;
  --! Partial remainder R at each stage boundary.
  signal r_pipe : t_remainder_array;
  --! Partial quotient Q at each stage boundary.
  signal q_pipe : t_quotient_array;
  --! Validity of each pipeline entry; zero identifies a bubble.
  signal v_pipe : std_logic_vector(0 to 26);

begin

  --! @brief Synchronizes the measured input and generates division requests.
  --! @details This process implements the common period-measurement diagram.
  --! On every rising clock edge, reset has priority. Otherwise, sync_meta
  --! samples signal_i and sync_data samples sync_meta. These two registers
  --! reduce the risk of metastability propagation. sync_prev stores the
  --! previous synchronized sample, so a rising edge is detected when
  --! sync_data = '1' and sync_prev = '0'.
  --! The default request_valid value is zero. The remaining branches
  --! correspond to the decisions in the measurement diagram:
  --! - On a detected rising edge, if armed = '1', the current counter value
  --!   is copied to request_period and request_valid is asserted.
  --! - Whether armed or not, a detected edge loads cnt with one and sets
  --!   armed. Loading one accounts for the first clock interval of the next
  --!   period. A rising edge has priority over the timeout comparison.
  --! - Without a rising edge, an armed counter increments unless its value
  --!   is c_MAX_COUNT. At that limit the process issues a single request
  --!   with period zero and clears armed, preventing repeated timeouts.
  --! - Without a rising edge while disarmed, the measurement remains idle.
  --! The request is registered; the divider can accept it on the following
  --! rising edge. Counting continues independently of the divider.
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
          if cnt = c_MAX_COUNT then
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

  --! @brief Loads the pipeline input register each clock.
  --! @details The synchronous reset clears T, R, Q and V at position zero.
  --! Otherwise, the measured period and request validity are copied to
  --! t_pipe(0) and v_pipe(0); the starting remainder and quotient are
  --! cleared. The stage accepts a new request on any rising edge, with
  --! no busy flag. If request_valid is zero, a bubble enters the pipeline.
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

  --! @brief Generates the 26 registered arithmetic stages.
  --! @details The generate index i ranges from zero to 25. Each instance
  --! executes the division step for numerator bit 25 - i, then stores
  --! results at pipeline position i + 1. Thus stage one processes bit 25
  --! and stage 26 processes bit zero. Every stage uses its own registers
  --! and operates concurrently with the others.

  stages : for i in 0 to 25 generate

    --! @brief Performs one restoring division step and forwards its context.
    --! @details Synchronous reset clears the destination remainder, quotient,
    --! period and valid flag. Otherwise shift the incoming remainder and
    --! insert c_numerator(25 - i). Copy the previous quotient to q; when
    --! T is nonzero and the trial remainder is at least T, subtract T and
    --! set q(25 - i). Otherwise clear that quotient bit. Store the updated
    --! R and Q, and copy T and V to the same next stage. A zero T yields
    --! zero quotient bits; an invalid V propagates a bubble. Only the
    --! output register uses validity to publish external results.
    step_reg : process(clk_i) is

      --! Trial remainder for the current division step.
      variable r : unsigned(24 downto 0);
      --! Working quotient including the bit calculated in this step.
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
          r(0) := c_numerator(25 - i);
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

  --! @brief Captures the final pipeline stage and qualifies the outputs.
  --! @details On reset, clear the external period, frequency and validity.
  --! Otherwise assign the final validity v_pipe(26) to valid_o. If that
  --! flag is high, copy the corresponding period and the low 20 bits of
  --! the final quotient to the outputs. When it is low, keep both previous
  --! output values. Period and quotient are captured together so each
  --! valid flag identifies the matching result in input order.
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
