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

entity frequency_meter_area is
  port (
    clk_i    : in    std_logic;                     --! 50 MHz clock
    rst_i    : in    std_logic;                     --! Synchronous active-high reset
    signal_i : in    std_logic;                     --! Asynchronous measured input
    period_o : out   std_logic_vector(23 downto 0); --! Period in clocks
    freq_o   : out   std_logic_vector(19 downto 0); --! Frequency in Hz
    valid_o  : out   std_logic);                    --! Result valid pulse
end entity frequency_meter_area;

--! @brief Resource-shared iterative divider and two-state ASMD controller.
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
--! IDLE waits until request_valid = '1'. The accepted period is loaded
--! into divisor_reg and the remainder and quotient registers are cleared.
--! The bit index is initialized to 25 and the controller enters DIVIDE.
--! Each pass through DIVIDE executes one restoring division step: form
--! r = 2R + N(i), compare against T, conditionally subtract T, and set
--! or clear q(i). The updated values are saved in the corresponding
--! registers. If i is nonzero, decrement the bit index and repeat DIVIDE
--! on the next clock; if i is zero, publish the period and final quotient
--! and return to IDLE. The output uses the calculated variable q rather
--! than the old quotient register to include the last bit immediately.
--! One arithmetic datapath is reused in all 26 iterations, reducing
--! combinational area at the cost of accepting requests less frequently.
--! @image html 70_area_asmd.svg "Area divider architecture" width=600
--!
--! @image html 70_period_measurement.svg "Period measurement control" width=600
--!
--! @par Latency and timing
--! From request acceptance at edge A, the result appears at A + 26 clocks
--! (520 ns at 50 MHz). The next operation can be accepted at A + 27.
--! The measurement edge is one clock earlier than A. No requests arrive
--! while the divider is busy under the specified minimum period.
--! Each iteration must meet the 20 ns clock constraint; there is no
--! multicycle exception. The shift, comparison, conditional subtraction
--! and register feedback form candidate timing paths. Exact limiting
--! endpoints and routing delay require the post-fit timing report.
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
--! path freq_o[16]~reg0 to freq_o[16] with Data Delay 6.315 ns and
--! slack +9.443 ns. The targeted divider report confirms divisor_reg[14]
--! to freq_o[3]~reg0: five logic levels, Data Delay 6.396 ns,
--! setup slack +13.006 ns, relationship 20 ns.
--! The worst hold path rst_i to bit_index[1] has slack +0.064 ns
--! under the stated external reset budget. It is positive in all four
--! Logic revision models. Both Fitter reports show 104 ALMs,
--! 194 registers and no DSPs; reported Slow 85C Fmax is 94.72 MHz.
--! The earlier -0.071 ns hold violation belongs to the original SDC.
--! @see frequency_meter_basic for the comparison and latency table.

architecture arch of frequency_meter_area is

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
  --! Latched period T, reused in each division step.
  signal divisor_reg : unsigned(23 downto 0);
  --! 25-bit partial remainder R.
  signal remainder_reg : unsigned(24 downto 0);
  --! 26-bit partial quotient Q.
  signal quotient_reg : unsigned(25 downto 0);
  --! Current numerator and quotient bit index, from 25 to zero.
  signal bit_index : natural range 0 to 25;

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

  --! @brief Implements the iterative divider control and datapath.
  --! @details Reset has priority and initializes the IDLE state, registers,
  --! bit index, result outputs and validity. Otherwise valid_o defaults
  --! to zero. IDLE accepts a valid request, loads the period, clears
  --! the partial remainder and quotient, initializes bit_index to 25,
  --! and enters DIVIDE.
  --! In DIVIDE, r is formed from the previous remainder and the current
  --! numerator bit. q starts from the saved quotient. The T /= 0 test
  --! prevents subtraction for timeout requests. If r is at least T,
  --! subtract T and set q(bit_index); otherwise clear that bit.
  --! The updated remainder and quotient are stored on every edge.
  --! If bit_index = 0, capture the period and q(19 downto 0) and assert
  --! valid_o. The variable q includes the final bit without waiting
  --! another cycle. Return to IDLE; otherwise decrement bit_index.
  --! These branches correspond directly to the area ASMD decisions.
  --! All iterations reuse one arithmetic datapath; outputs hold their
  --! last completed result between valid pulses.
  control : process(clk_i) is

    --! Trial remainder for the current division step.
    variable r : unsigned(24 downto 0);
    --! Working quotient including the bit calculated in this step.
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
            r(0) := c_numerator(bit_index);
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
