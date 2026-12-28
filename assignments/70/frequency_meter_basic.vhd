-----------------------------------------------------------------------------
--
-- unit name:     frequency_meter_basic
--
-- description:
--
--   Measures periods and uses an unrolled restoring divider.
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
--! @brief Measures periods and uses an unrolled restoring divider.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Frequency meter with basic division architecture.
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

entity frequency_meter_basic is
  port (
    clk_i    : in    std_logic;                     --! 50 MHz clock
    rst_i    : in    std_logic;                     --! Synchronous active-high reset
    signal_i : in    std_logic;                     --! Asynchronous measured input
    period_o : out   std_logic_vector(23 downto 0); --! Period in clocks
    freq_o   : out   std_logic_vector(19 downto 0); --! Frequency in Hz
    valid_o  : out   std_logic);                    --! Result valid pulse
end entity frequency_meter_basic;

--! @brief Unrolled combinational divider and two-state ASMD controller.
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
--! @par ASMD operation
--! In IDLE the controller waits for request_valid = '1'. On acceptance,
--! T is stored in divisor_reg, delay_count is loaded with 31, and the
--! state changes to DIVIDE. The complete 26-step loop is implemented
--! as a single combinational datapath in divide_comb, not as 26 clocked
--! iterations. While in DIVIDE, the controller decrements delay_count
--! on each clock until it reaches zero. It then captures the quotient
--! and divisor, pulses valid_o and returns to IDLE. Thus the count
--! branch in the ASMD diagram controls waiting, not individual bits.
--! No additional request is accepted while DIVIDE is active. Under the
--! specified minimum period of 64 clocks this is sufficient.
--! @image html 70_basic_asmd.svg "Basic divider architecture" width=600
--!
--! @image html 70_period_measurement.svg "Period measurement control" width=600
--!
--! @par Latency and timing
--! The registered request is accepted at edge A. The result is captured
--! at A + 32 clocks (640 ns at 50 MHz); the next request can be accepted
--! at A + 33 clocks. The measurement edge is one clock before A.
--! The SDC constrains the reference clock to 20 ns and gives only the
--! divisor_reg-to-freq_reg datapath 32 setup cycles and 31 hold cycles.
--! The controller holds the divisor stable until result capture.
--! All other internal paths retain the normal clock constraint.
--! The long combinational divider is a candidate for the longest
--! physical path; the worst setup slack may instead occur on a
--! single-cycle path. Actual endpoints need the detailed timing report.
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
--! @par Current implementation results (Quartus Prime Lite 24.1)
--! The Slow 1100mV 85C analysis reports the worst-setup output path
--! period_o[2]~reg0 to period_o[2]: Data Delay 8.315 ns, slack +7.456 ns.
--! The longest reported divider path divisor_reg[17] to freq_reg[0]
--! has Data Delay 124.531 ns, 101 logic levels, slack +514.836 ns and
--! a 640 ns setup relationship. Worst hold is +0.376 ns in this model.
--! The Logic revision passes all four operating models (minimum setup
--! +7.456 ns, minimum hold +0.173 ns). Fmax is 79.72 MHz in Slow 85C.
--! @par Comparison of realizations
--! The six Fitter reports show identical resource counts for Default
--! and Logic Elements revisions; the table shows these counts and
--! the verified multicorner Logic results. See docs/design-documentation.md
--! for separate Default model results, source reports and remaining checks.
--!
--! | Design | ALMs | Regs | DSPs | Fmax MHz (Logic) | Setup ns (all) | Hold ns (all) |
--! | --- | ---: | ---: | ---: | ---: | ---: | ---: |
--! | Basic | 1548 | 140 | 0 | 79.72 | 7.456 | 0.173 |
--! | Area | 104 | 194 | 0 | 94.72 | 9.443 | 0.064 |
--! | Speed | 998 | 1773 | 0 | 77.85 | 7.154 | 0.132 |
--!
--! | Design | Latency (clocks) | Interval (clocks) | Throughput (Mop/s) |
--! | --- | ---: | ---: | ---: |
--! | Basic | 32 | 33 | 1.515 |
--! | Area | 26 | 27 | 1.852 |
--! | Speed | 27 | 1 | 50 |
--!
--! Latency is counted from registered request acceptance. These are
--! architectural divider limits, derived from RTL, not physical input rates.
--! The revised testbench checks exact measurement-to-result latency.
--! Its new assertions still require a simulator run.

architecture arch of frequency_meter_basic is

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

  --! Control states: wait for a request (idle) or execute division (divide).

  type t_state is (idle, divide);

  --! Current control state.
  signal state : t_state;
  --! Latched 24-bit divisor T, held stable during DIVIDE.
  signal divisor_reg : unsigned(23 downto 0);
  --! Countdown from 31 controlling the 32-cycle capture delay.
  signal delay_count : natural range 0 to 31;
  --! Full 26-bit quotient from the unrolled combinational divider.
  signal quotient_comb : unsigned(25 downto 0);
  --! Registered 20-bit frequency result, held until the next result.
  signal freq_reg : unsigned(19 downto 0);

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

  --! Maps the registered unsigned frequency to the external output.
  freq_o <= std_logic_vector(freq_reg);

  --! @brief Computes the quotient using 26 unrolled restoring division steps.
  --! @details This is a combinational process sensitive to divisor_reg.
  --! Variables r and q are initialized on each evaluation. For a nonzero
  --! divisor, the loop shifts r and inserts the next numerator bit, then
  --! conditionally subtracts T and sets the corresponding quotient bit.
  --! A failed comparison leaves the quotient bit zero because q was
  --! cleared at the start. All loop iterations execute without waits;
  --! synthesis implements a chain of combinational steps. If T is zero,
  --! the loop is skipped and the quotient remains zero. quotient_comb
  --! is continuously available to the controller; it is not an output
  --! validity indicator.
  divide_comb : process(divisor_reg) is

    --! Trial remainder for the current division step.
    variable r : unsigned(24 downto 0);
    --! Working quotient including the bit calculated in this step.
    variable q : unsigned(25 downto 0);

  begin

    r := (others => '0');
    q := (others => '0');

    if divisor_reg /= 0 then

      for i in 25 downto 0 loop

        r    := shift_left(r, 1);
        r(0) := c_numerator(i);
        if r >= resize(divisor_reg, r'length) then
          r    := r - resize(divisor_reg, r'length);
          q(i) := '1';
        end if;

      end loop;

    end if;

    quotient_comb <= q;

  end process divide_comb;

  --! @brief Implements the IDLE/DIVIDE control states in the basic ASMD.
  --! @details Synchronous reset clears state, divisor, count, outputs and
  --! validity. In normal operation valid_o defaults to zero. In IDLE a
  --! valid request loads divisor_reg, sets delay_count to 31 and enters
  --! DIVIDE. In DIVIDE the counter decrements until zero; the next edge
  --! copies divisor_reg to period_o and the low 20 quotient bits to
  --! freq_reg, asserts valid_o and returns to IDLE. The output registers
  --! are otherwise unchanged. The fixed 32-clock hold interval justifies
  --! the narrowly scoped multicycle constraint for the divider datapath.
  control : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        state       <= idle;
        divisor_reg <= (others => '0');
        delay_count <= 0;
        period_o    <= (others => '0');
        freq_reg    <= (others => '0');
        valid_o     <= '0';
      else
        valid_o <= '0';

        case state is

          when idle =>

            if request_valid = '1' then
              divisor_reg <= request_period;
              delay_count <= 31;
              state       <= divide;
            end if;

          when divide =>

            if delay_count = 0 then
              period_o <= std_logic_vector(divisor_reg);
              freq_reg <= quotient_comb(19 downto 0);
              valid_o  <= '1';
              state    <= idle;
            else
              delay_count <= delay_count - 1;
            end if;

        end case;

      end if;
    end if;

  end process control;

end architecture arch;
