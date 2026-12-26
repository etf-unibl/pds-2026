-----------------------------------------------------------------------------
--
-- unit name:     INTEGER_SQRT_SPEED
--
-- description:
--
--   This file implements the integer square root of a 32-bit unsigned
--   number (digit-by-digit method), optimized for speed as a 16-stage
--   pipeline that accepts a new operation in every clock period.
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

--! @file integer_sqrt_speed.vhd
--! @brief integer square root, pipelined realization optimized for speed

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief integer square root of a 32-bit unsigned number (pipelined)
--! @details Computes root_o = floor(sqrt(x_i)) with the digit-by-digit
--! method, without the * operator. Ports and handshake are the same as in
--! integer_sqrt_basic: start_i is accepted in a clock period in which
--! ready_o is '1' (here in every clock period outside reset), and x_i is
--! sampled at the same clock edge; valid_o is '1' for one clock period when
--! root_o gets a new result, and root_o keeps the result until the next one.
--! Results leave the pipeline in the order in which the operations were
--! accepted. Reset rst_i is synchronous and active high.

entity integer_sqrt_speed is
  port (
    clk_i   : in    std_logic;                     --! clock (50 MHz)
    rst_i   : in    std_logic;                     --! synchronous reset, active high
    start_i : in    std_logic;                     --! start request
    x_i     : in    std_logic_vector(31 downto 0); --! input number
    ready_o : out   std_logic;                     --! '1' when start_i is accepted
    root_o  : out   std_logic_vector(15 downto 0); --! result floor(sqrt(x))
    valid_o : out   std_logic);                    --! '1' for one clock with a new result

  -- The output registers out_reg and out_valid must not be packed into the
  -- I/O cells of root_o and valid_o: the clock reaches an I/O cell about
  -- 1 ns later than a register in the core, which gave a negative hold
  -- slack on the paths from rst_i (Quartus Prime Lite 24.1 and 25.1).
  attribute altera_attribute : string;
  attribute altera_attribute of root_o  : signal is "-name FAST_OUTPUT_REGISTER OFF";
  attribute altera_attribute of valid_o : signal is "-name FAST_OUTPUT_REGISTER OFF";
end entity integer_sqrt_speed;

--! @brief Pipeline with one loop step per stage
--! @details The loop of the pseudocode is unrolled into 16 identical stages,
--! one stage for each value of i, separated by pipeline registers. Stage
--! register k (k = 0 .. 15) holds the operation before the step with
--! i = 15 - k: the operand shifted left by 2k bits (the current pair of bits
--! is always bits 31 and 30), the partial remainder, the partial root and
--! a valid bit. Stage register 0 is the input register; the last step
--! writes the output register directly.
--! @verbatim
--!  x_i, start_i
--!     |
--!   [stage 0] -> step i=15 -> [stage 1] -> step i=14 -> ... -> [stage 15]
--!                                                                  |
--!                                     step i=0 -> [output register: root_o, valid_o]
--! @endverbatim
--! Every step is one 19-bit subtraction (the borrow bit is the comparison
--! rem >= trial) and a 2-to-1 multiplexer, so the longest path between two
--! registers is one step, independent of the number of iterations. The
--! operands travel with the partial results, so each stage works on its own
--! operation while the next operation enters stage 0 (docs/topics/14).
--!
--! Latency: 16 clock periods from the edge on which start_i is accepted to
--! the edge on which the result appears. Throughput: one operation per clock
--! period.
--!
--! ### Critical path and timing constraints
--!
--! Critical path (Report Timing, setup, clk_i to clk_i, Slow 1100mV 85C):
--! one loop step, from x_reg(5)(31) through the carry chain of the
--! subtractor of stage 5 (Add5) and the multiplexer of the root to
--! root_reg(6)(0). Data delay 4.423 ns, setup slack 15.313 ns. The longest
--! path between two registers is one loop step, as intended.
--!
--! Worst setup slack of all paths (5.371 ns, Slow 1100mV 0C Model): the
--! path from the input rst_i to the output ready_o = not rst_i (data delay
--! 10.629 ns), which has no register.
--!
--! Output registers: without a constraint, Quartus packs out_reg and
--! out_valid into the I/O cells of the pins root_o and valid_o. The clock
--! reaches an I/O cell about 1 ns later than a register in the core, and
--! with the synchronous reset rst_i on these registers the hold slack was
--! negative (-0.051 ns, rst_i -> out_reg, Quartus Prime Lite 24.1 and 25.1).
--! The attribute altera_attribute with FAST_OUTPUT_REGISTER OFF on root_o
--! and valid_o turns off the packing of these registers into the I/O cells.
--! The VHDL description of the circuit does not change. With the attribute
--! (Quartus Prime Lite 25.1) the worst hold slack is 0.065 ns (input path
--! x_i -> x_reg(0)), and the worst hold slack of a path from rst_i is
--! 0.254 ns.
--!
--! Timing constraints (integer_sqrt_speed.sdc): 50 MHz clock, input and
--! output delays relative to a virtual 50 MHz clock, rst_i constrained as a
--! synchronous input. The 20 ns period is met without set_multicycle_path,
--! because every path between two registers contains at most one loop step.
--!
--! @see integer_sqrt_basic for the comparison table of the three
--! realizations.
--!
--! @image html 68_pipeline_speed.png "Pipeline stages of the speed optimized realization" width=600

architecture arch of integer_sqrt_speed is

  constant c_STAGES : natural := 16; --! number of loop steps (stages)

  type t_x_array is array (0 to c_STAGES - 1) of unsigned(31 downto 0); --! operands

  type t_rem_array is array (0 to c_STAGES - 1) of unsigned(17 downto 0); --! remainders

  type t_root_array is array (0 to c_STAGES - 1) of unsigned(15 downto 0); --! partial roots

  signal x_reg       : t_x_array;                           --! operand in each stage
  signal rem_reg     : t_rem_array;                         --! remainder in each stage
  signal root_reg    : t_root_array;                        --! partial root in each stage
  signal valid_reg   : std_logic_vector(0 to c_STAGES - 1); --! valid bit of each stage
  signal rem_step_s  : t_rem_array;                         --! remainder after the step
  signal root_step_s : t_root_array;                        --! partial root after the step
  signal out_reg     : unsigned(15 downto 0);               --! output register (result)
  signal out_valid   : std_logic;                           --! output register for valid_o

begin

  --! One loop step for every stage: rem := 4 * rem + pair, trial := 4 * root + 1,
  --! one subtractor whose borrow bit is the comparison rem >= trial

  steps : for k in 0 to c_STAGES - 1 generate

    signal rem_shift_s : unsigned(17 downto 0); --! 4 * rem + x(31 downto 30)
    signal trial_s     : unsigned(17 downto 0); --! 4 * root + 1
    signal diff_s      : unsigned(18 downto 0); --! subtractor, bit 18 is the borrow

  begin

    rem_shift_s    <= rem_reg(k)(15 downto 0) & x_reg(k)(31 downto 30);
    trial_s        <= root_reg(k) & "01";
    diff_s         <= ('0' & rem_shift_s) - ('0' & trial_s);
    rem_step_s(k)  <= diff_s(17 downto 0) when diff_s(18) = '0' else
                      rem_shift_s;
    root_step_s(k) <= root_reg(k)(14 downto 0) & not diff_s(18);

  end generate steps;

  --! Valid bits with synchronous reset
  valid_registers : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        valid_reg <= (others => '0');
        out_valid <= '0';
      else
        valid_reg <= start_i & valid_reg(0 to c_STAGES - 2);
        out_valid <= valid_reg(c_STAGES - 1);
      end if;
    end if;

  end process valid_registers;

  --! Pipeline data registers (no reset, the valid bits mark the operations)
  data_registers : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      x_reg(0)    <= unsigned(x_i);
      rem_reg(0)  <= (others => '0');
      root_reg(0) <= (others => '0');

      for k in 1 to c_STAGES - 1 loop

        x_reg(k)    <= x_reg(k - 1)(29 downto 0) & "00";
        rem_reg(k)  <= rem_step_s(k - 1);
        root_reg(k) <= root_step_s(k - 1);

      end loop;

    end if;

  end process data_registers;

  --! Output register: loaded only with a valid result, keeps it otherwise
  output_register : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        out_reg <= (others => '0');
      elsif valid_reg(c_STAGES - 1) = '1' then
        out_reg <= root_step_s(c_STAGES - 1);
      end if;
    end if;

  end process output_register;

  ready_o <= not rst_i;
  root_o  <= std_logic_vector(out_reg);
  valid_o <= out_valid;

end architecture arch;
