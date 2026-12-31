-----------------------------------------------------------------------------
--
-- unit name:     INTEGER_SQRT_BASIC
--
-- description:
--
--   This file implements the basic realization of the integer square root
--   of a 32-bit unsigned number (digit-by-digit method), with all steps of
--   the loop in a single state of the ASMD chart.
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

--! @file integer_sqrt_basic.vhd
--! @brief integer square root, basic realization

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief integer square root of a 32-bit unsigned number (basic realization)
--! @details Computes root_o = floor(sqrt(x_i)) with the digit-by-digit
--! method, without the * operator. Handshake: start_i is accepted in a
--! clock period in which ready_o is '1', and x_i is sampled at the same
--! clock edge; valid_o is '1' for one clock period when root_o gets a new
--! result, and root_o keeps the result until the next one. Reset rst_i is
--! synchronous and active high.

entity integer_sqrt_basic is
  port (
    clk_i   : in    std_logic;                     --! clock (50 MHz)
    rst_i   : in    std_logic;                     --! synchronous reset, active high
    start_i : in    std_logic;                     --! start request
    x_i     : in    std_logic_vector(31 downto 0); --! input number
    ready_o : out   std_logic;                     --! '1' when start_i is accepted
    root_o  : out   std_logic_vector(15 downto 0); --! result floor(sqrt(x))
    valid_o : out   std_logic);                    --! '1' for one clock with a new result
end entity integer_sqrt_basic;

--! @brief FSMD with one state for all steps of the loop
--! @details The pseudocode is mapped to the ASMD chart directly. In state
--! idle the circuit waits for start_i; on start the operand is stored in
--! x_reg, rem_reg and root_reg are cleared and the loop counter i_reg is set
--! to 15. In state op one iteration of the loop is executed in every clock
--! period:
--! @verbatim
--!   rem   := 4 * rem + x(2i+1 downto 2i)
--!   trial := 4 * root + 1
--!   if rem >= trial: rem := rem - trial;  root := 2 * root + 1
--!   else:            root := 2 * root
--! @endverbatim
--! After the iteration with i = 0 the result is written into the output
--! register and valid_o is '1' in the next clock period, in state idle.
--!
--! The data path follows the pseudocode literally: the pair of bits is
--! selected from x_reg by the loop index (multiplexer), and the comparison
--! rem >= trial and the subtraction rem - trial are separate functional
--! units.
--!
--! Widths: root has 16 bits. Before iteration i, root has 15 - i valid bits
--! and the invariant rem <= 2 * root gives rem < 2^16, so 4 * rem + 3 and
--! the remainder after the subtraction fit into 18 bits (rem_reg).
--!
--! Latency: 16 clock periods from the edge on which start_i is accepted to
--! the edge on which the result appears; a new operation can be accepted
--! every 17 clock periods.
--!
--! ### Critical path and timing constraints
--!
--! Critical path (Report Timing, setup, clk_i to clk_i, Slow 1100mV 85C):
--! from the loop index i_reg[0] through the multiplexer that selects
--! x(2i+1 downto 2i) (Mux1), the comparator rem_shift_s >= trial_s
--! (LessThan0) and the multiplexer of the remainder, to rem_reg[0] (a
--! duplicated register rem_reg[0]~DUPLICATE, made by the Fitter). Data delay
--! 5.675 ns, setup slack 14.036 ns. The multiplexer is
--! controlled by the loop index, so the selected pair of bits is known only
--! after the multiplexer, and only then the comparator can start.
--!
--! Worst setup slack of all paths (2.962 ns, Slow 1100mV 0C Model): the
--! path from the input rst_i to the output ready_o (data delay 13.038 ns).
--! ready_o is '1' in state idle when rst_i = '0', so this path has no
--! register: it goes from an input pin through one logic cell to an output
--! pin, and it is timed with the input and the output delay (2 ns each).
--!
--! Timing constraints (integer_sqrt_basic.sdc): 50 MHz clock on clk_i; input
--! and output delays relative to a virtual 50 MHz clock (max 2 ns, min 1 ns
--! for inputs and 0 ns for outputs), because the ports are connected to
--! registers with the same clock; rst_i is synchronous, so it is constrained
--! like the other inputs. No multicycle or false path is needed, because one
--! loop step is executed in every clock period. Every constraint is explained
--! in a comment in the SDC file.
--!
--! ### Comparison of the realizations
--!
--! Results of the full compilation for 5CSEMA5F31C6 (DE1-SoC), 50 MHz clock,
--! with the SDC file of each realization (Quartus Prime Lite 25.1). Fmax and
--! the delay of the longest path are for the Slow 1100mV 85C Model and the
--! clock clk_i (paths between registers of the design). The worst setup and
--! hold slack are the worst values over all four timing models
--! (Multicorner Timing Analysis Summary) and all paths, including the input
--! and output paths that are timed against the virtual clock.
--!
--! | Property                                   | basic          | area           | speed          |
--! |--------------------------------------------|----------------|----------------|----------------|
--! | ALMs (default settings)                    | 51             | 43             | 240            |
--! | Registers (default settings)               | 93             | 92             | 668            |
--! | DSP blocks (default settings)              | 0              | 0              | 0              |
--! | ALMs (DSP Block Balancing = Logic Elements)| 51             | 43             | 240            |
--! | Registers (DSP Block Balancing = LE)       | 93             | 92             | 668            |
--! | DSP blocks (DSP Block Balancing = LE)      | 0              | 0              | 0              |
--! | Fmax (clk_i)                               | 167.67 MHz     | 237.47 MHz     | 213.36 MHz     |
--! | Delay of the longest path                  | 5.675 ns       | 3.604 ns       | 4.423 ns       |
--! | Latency                                    | 16 clk, 320 ns | 16 clk, 320 ns | 16 clk, 320 ns |
--! | Throughput                                 | 1 / 17 clk, 2.94 M/s | 1 / 17 clk, 2.94 M/s | 1 / clk, 50 M/s |
--! | Worst setup slack (all models)             | 2.962 ns       | 2.852 ns       | 5.371 ns       |
--! | Worst hold slack (all models)              | 0.067 ns       | 0.172 ns       | 0.065 ns       |
--!
--! Latency is counted from the clock edge on which start_i is accepted to the
--! clock edge on which root_o and valid_o change. Throughput is the number of
--! operations per second with start_i always '1' (basic and area accept a new
--! operation in the clock period after valid_o, speed in every clock period).
--!
--! Comment: the circuit has no multiplication, so no DSP block is used and
--! the DSP Block Balancing setting does not change the results.
--!
--! integer_sqrt_area uses 8 ALMs (16 %) and 1 register less than
--! integer_sqrt_basic, with the same latency and throughput: the shift
--! register removes the 16-to-1 multiplexer and the shared subtractor
--! removes the comparator. It is also faster (237 MHz instead of 168 MHz),
--! because the multiplexer and the comparator were on the critical path of
--! integer_sqrt_basic.
--!
--! integer_sqrt_speed is 17 times faster in throughput (one operation per
--! clock instead of one per 17 clocks) at the cost of about 4.7 times more
--! ALMs and 7 times more registers: every stage has its own copy of the
--! loop step and its own operand, remainder and root registers.
--!
--! All three realizations meet the 50 MHz requirement with positive setup
--! and hold slack for all paths in all four timing models. In all three the
--! worst setup slack is on the path from the input rst_i to the output
--! ready_o, which has no register (see the critical paths of the
--! realizations), and not on a path between registers.
--!
--! @image html 68_asmd_basic.png "ASMD chart of the basic realization" width=600

architecture arch of integer_sqrt_basic is

  type t_state is (idle, op); --! idle: waiting for start, op: one loop step per clock

  signal state_reg   : t_state;               --! current state
  signal state_next  : t_state;               --! next state
  signal x_reg       : unsigned(31 downto 0); --! operand
  signal x_next      : unsigned(31 downto 0); --! next value of the operand register
  signal i_reg       : unsigned(3 downto 0);  --! loop index i
  signal i_next      : unsigned(3 downto 0);  --! next value of the loop index
  signal rem_reg     : unsigned(17 downto 0); --! partial remainder
  signal rem_next    : unsigned(17 downto 0); --! next value of the remainder
  signal root_reg    : unsigned(15 downto 0); --! partial root
  signal root_next   : unsigned(15 downto 0); --! next value of the partial root
  signal out_reg     : unsigned(15 downto 0); --! output register (result)
  signal out_next    : unsigned(15 downto 0); --! next value of the output register
  signal valid_reg   : std_logic;             --! output register for valid_o
  signal valid_next  : std_logic;             --! next value of valid_reg
  signal pair_s      : unsigned(1 downto 0);  --! x(2i+1 downto 2i)
  signal rem_shift_s : unsigned(17 downto 0); --! 4 * rem + x(2i+1 downto 2i)
  signal trial_s     : unsigned(17 downto 0); --! 4 * root + 1
  signal ge_s        : std_logic;             --! rem_shift_s >= trial_s
  signal diff_s      : unsigned(17 downto 0); --! rem_shift_s - trial_s
  signal root_step_s : unsigned(15 downto 0); --! root after the current step

begin

  --! Control registers with synchronous reset
  control_registers : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        state_reg <= idle;
        out_reg   <= (others => '0');
        valid_reg <= '0';
      else
        state_reg <= state_next;
        out_reg   <= out_next;
        valid_reg <= valid_next;
      end if;
    end if;

  end process control_registers;

  --! Data registers (no reset needed, they are loaded on start)
  data_registers : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      x_reg    <= x_next;
      i_reg    <= i_next;
      rem_reg  <= rem_next;
      root_reg <= root_next;
    end if;

  end process data_registers;

  --! Functional units: one loop step, written as in the pseudocode
  pair_s      <= x_reg(2 * to_integer(i_reg) + 1) & x_reg(2 * to_integer(i_reg));
  rem_shift_s <= rem_reg(15 downto 0) & pair_s;
  trial_s     <= root_reg & "01";
  ge_s        <= '1' when rem_shift_s >= trial_s else
                 '0';
  diff_s      <= rem_shift_s - trial_s;
  root_step_s <= root_reg(14 downto 0) & ge_s;

  --! Next-state logic and routing multiplexers (ASMD chart)
  next_state_logic : process(state_reg, x_reg, i_reg, rem_reg, root_reg, out_reg,
                             start_i, x_i, ge_s, diff_s, rem_shift_s, root_step_s) is
  begin

    state_next <= state_reg;
    x_next     <= x_reg;
    i_next     <= i_reg;
    rem_next   <= rem_reg;
    root_next  <= root_reg;
    out_next   <= out_reg;
    valid_next <= '0';

    case state_reg is

      when idle =>

        if start_i = '1' then
          x_next     <= unsigned(x_i);
          i_next     <= (others => '1');
          rem_next   <= (others => '0');
          root_next  <= (others => '0');
          state_next <= op;
        end if;

      when op =>

        if ge_s = '1' then
          rem_next <= diff_s;
        else
          rem_next <= rem_shift_s;
        end if;

        root_next <= root_step_s;
        i_next    <= i_reg - 1;

        if i_reg = 0 then
          out_next   <= root_step_s;
          valid_next <= '1';
          state_next <= idle;
        end if;

    end case;

  end process next_state_logic;

  ready_o <= '1' when state_reg = idle and rst_i = '0' else
             '0';
  root_o  <= std_logic_vector(out_reg);
  valid_o <= valid_reg;

end architecture arch;
