-----------------------------------------------------------------------------
--
-- unit name:      state_space_iterator_board
--
-- description:
--
--   DE1-SoC top level realizacija za testiranje funkcionalnosti
--   sve tri realizacije.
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

--! @file state_space_iterator_board.vhd
--! @brief DE1-SoC demonstration of the three iterator realizations.
--! @details The same 96-bit operand is submitted to all cores together.
--! KEY3 resets; KEY0 shifts in ten switch bits; KEY1 advances the display
--! page; KEY2 starts a transaction when all cores and counters are idle.
--! Each core has two pages: 00:x2 and latency:x1 (hexadecimal).

library ieee;
use ieee.std_logic_1164.all;

--! @section mtbf_analysis Metastability Analysis
--!
--! The metastability analysis was performed using the Quartus Prime
--! Timing Analyzer on the Cyclone V 5CSEMA5F31C6 FPGA operating
--! at a clock frequency of 50 MHz.
--!
--! A total of 14 synchronization chains were identified, including
--! ten switch inputs, three push-button inputs and the reset input.
--! All identified chains were included in the MTBF calculation.
--!
--! @subsection mtbf_results MTBF Results
--!
--! | Parameter | Value |
--! |-----------|-------|
--! | Worst-case design MTBF | 1e9 years |
--! | Typical design MTBF | 1e9 years |
--! | Synchronizer chains | 14 |
--! | Shortest chain | 2 registers |
--! | Longest detected chain | 3 registers |
--! | Worst-case settling time | 34.618 ns |
--! | Chains without calculated MTBF | 0 |
--! | Clock frequency | 50 MHz |
--! | Data toggle rate | 6.25 MHz |
--!
--! @subsection critical_chain Critical Synchronizer Chain
--!
--! The reset synchronization chain has the minimum available
--! settling time of 34.618 ns. It consists of rst_sync1_reg
--! and rst_sync2_reg, with reported output slacks of
--! 18.417 ns and 16.201 ns, respectively.
--!
--! The estimated worst-case and typical MTBF of every detected
--! synchronization chain exceed one billion years.
--! The design-level MTBF reaches the reporting limit.
--!
--! These results indicate that the synchronization architecture
--! provides a very low estimated probability of metastability
--! failures under the assumed operating conditions and toggle rate.
--! Metastability is not completely eliminated.
--!
--! @image html 69_review_mtbf_summary.png "MTBF Summary" width=900
--! @image html 69_review_mtbf_synchronizers.png "Synchronizer Summary" width=900
--! @image html 69_review_mtbf_chain.png "Critical Synchronizer Chain" width=900

entity state_space_iterator_board is
  port (
    clk_i   : in    std_logic;
    key_n_i : in    std_logic_vector(3 downto 0);
    sw_i    : in    std_logic_vector(9 downto 0);
    ledr_o  : out   std_logic_vector(9 downto 0);
    hex0_o  :
      out   std_logic_vector(6 downto 0);
    hex1_o  :
      out   std_logic_vector(6 downto 0);
    hex2_o  :
      out   std_logic_vector(6 downto 0);
    hex3_o  :
      out   std_logic_vector(6 downto 0);
    hex4_o  :
      out   std_logic_vector(6 downto 0);
    hex5_o  :
      out   std_logic_vector(6 downto 0));
end entity state_space_iterator_board;

architecture arch of state_space_iterator_board is

  component state_space_iterator_basic is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      a_i     : in    std_logic_vector(63 downto 0);
      x_i     : in    std_logic_vector(31 downto 0);
      ready_o : out   std_logic;
      y_o     : out   std_logic_vector(31 downto 0);
      valid_o : out   std_logic);
  end component state_space_iterator_basic;

  component state_space_iterator_area is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      a_i     : in    std_logic_vector(63 downto 0);
      x_i     : in    std_logic_vector(31 downto 0);
      ready_o : out   std_logic;
      y_o     : out   std_logic_vector(31 downto 0);
      valid_o : out   std_logic);
  end component state_space_iterator_area;

  component state_space_iterator_speed is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      a_i     : in    std_logic_vector(63 downto 0);
      x_i     : in    std_logic_vector(31 downto 0);
      ready_o : out   std_logic;
      y_o     : out   std_logic_vector(31 downto 0);
      valid_o : out   std_logic);
  end component state_space_iterator_speed;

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

  component hex_display is
    port (
      value_i : in    std_logic_vector(23 downto 0);
      hex0_o  :
            out   std_logic_vector(6 downto 0);
      hex1_o  :
            out   std_logic_vector(6 downto 0);
      hex2_o  :
            out   std_logic_vector(6 downto 0);
      hex3_o  :
            out   std_logic_vector(6 downto 0);
      hex4_o  :
            out   std_logic_vector(6 downto 0);
      hex5_o  :
            out   std_logic_vector(6 downto 0));
  end component hex_display;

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

  type t_results is array (0 to 2) of std_logic_vector(31 downto 0);

  type t_cycles is array (0 to 2) of std_logic_vector(7 downto 0);

  signal clk_s       : std_logic;
  signal rst_s       : std_logic;
  signal start_s     : std_logic;
  signal ready_all_s : std_logic;
  signal busy_reg    : std_logic;
  signal ready_s     : std_logic_vector(0 to 2);
  signal valid_s     : std_logic_vector(0 to 2);
  signal done_reg    : std_logic_vector(0 to 2);
  signal sw_s        : std_logic_vector(9 downto 0);
  signal keys_s      : std_logic_vector(2 downto 0);
  signal operands_s  : std_logic_vector(95 downto 0);
  signal a_s         : std_logic_vector(63 downto 0);
  signal x_s         : std_logic_vector(31 downto 0);
  signal y_s         : t_results;
  signal cycles_s    : t_cycles;
  signal pages_s     : std_logic_vector(143 downto 0);
  signal page_s      : std_logic_vector(3 downto 0);
  signal digits_s    : std_logic_vector(23 downto 0);

begin

  clk_s <= clk_i;

  --! Synchronize raw active-low keys and asynchronous switches.
  sync_inst : component board_sync
    port map (
      clk_i   => clk_i,
      rst_n_i => key_n_i(3),
      key_n_i => key_n_i(2 downto 0),
      sw_i    => sw_i,
      rst_o   => rst_s,
      key_o   => keys_s,
      sw_o    => sw_s);

  --! Existing operand shift register; ten presses load 100 bits, and
  --! the four leading padding bits are discarded. A precedes x.
  entry_inst : component operand_entry
    generic map (
      g_WIDTH => 96)
    port map (
      clk_i     => clk_i,
      rst_i     => rst_s,
      load_i    => keys_s(0),
      clear_i   => '0',
      sw_i      => sw_s,
      operand_o => operands_s);

  a_s <= operands_s(95 downto 32);
  x_s <= operands_s(31 downto 0);

  --! Start all three cores together only when no previous operation is
  --! pending. The board uses single requests so each latency counter
  --! measures one transaction; the testbench verifies full throughput.
  ready_all_s <= ready_s(0) and ready_s(1) and ready_s(2) and not busy_reg;
  start_s     <= keys_s(2) and ready_all_s and not rst_s;

  dut_basic : component state_space_iterator_basic
    port map (
      clk_i   => clk_s,
      rst_i   => rst_s,
      start_i => start_s,
      a_i     => a_s,
      x_i     => x_s,
      ready_o => ready_s(0),
      y_o     => y_s(0),
      valid_o => valid_s(0));

  dut_area : component state_space_iterator_area
    port map (
      clk_i   => clk_s,
      rst_i   => rst_s,
      start_i => start_s,
      a_i     => a_s,
      x_i     => x_s,
      ready_o => ready_s(1),
      y_o     => y_s(1),
      valid_o => valid_s(1));

  dut_speed : component state_space_iterator_speed
    port map (
      clk_i   => clk_s,
      rst_i   => rst_s,
      start_i => start_s,
      a_i     => a_s,
      x_i     => x_s,
      ready_o => ready_s(2),
      y_o     => y_s(2),
      valid_o => valid_s(2));

  --! Sticky completion flags preserve short valid pulses for human viewing.
  --! Reset has priority; a new accepted start clears all completion flags.
  status_proc : process(clk_i) is

    variable completed : std_logic_vector(0 to 2);

  begin

    if rising_edge(clk_i) then
      if rst_s = '1' then
        done_reg <= (others => '0');
        busy_reg <= '0';
      elsif start_s = '1' then
        done_reg <= (others => '0');
        busy_reg <= '1';
      else
        completed := done_reg or valid_s;
        done_reg  <= completed;
        if completed = "111" then
          busy_reg <= '0';
        end if;
      end if;
    end if;

  end process status_proc;

  --! One shared-environment latency counter per realization. Page 2*d
  --! displays x2, page 2*d+1 displays x1 and latency in the top byte.

  core_pages_gen : for d in 0 to 2 generate

    latency_inst : component latency_counter
      generic map (
        g_WIDTH => 8)
      port map (
        clk_i    => clk_i,
        rst_i    => rst_s,
        start_i  => start_s,
        ready_i  => ready_s(d),
        valid_i  => valid_s(d),
        cycles_o => cycles_s(d));

    pages_s(48 * d + 23 downto 48 * d)      <= x"00" & y_s(d)(15 downto 0);
    pages_s(48 * d + 47 downto 48 * d + 24) <= cycles_s(d) & y_s(d)(31 downto 16);
  end generate core_pages_gen;

  --! The supplied page selector wraps after six pages. The supplied
  --! display decoder drives the active-low HEX0-HEX5 segments.
  page_inst : component page_select
    generic map (
      g_WIDTH => 144)
    port map (
      clk_i    => clk_i,
      rst_i    => rst_s,
      next_i   => keys_s(1),
      value_i  => pages_s,
      page_o   => page_s,
      digits_o => digits_s);

  display_inst : component hex_display
    port map (
      value_i => digits_s,
      hex0_o  => hex0_o,
      hex1_o  => hex1_o,
      hex2_o  => hex2_o,
      hex3_o  => hex3_o,
      hex4_o  => hex4_o,
      hex5_o  => hex5_o);

  ledr_o(3 downto 0) <= page_s;
  ledr_o(4)          <= done_reg(0);
  ledr_o(5)          <= done_reg(1);
  ledr_o(6)          <= done_reg(2);
  ledr_o(7)          <= ready_all_s;
  ledr_o(8)          <= busy_reg;
  ledr_o(9)          <= '1' when done_reg = "111" and
                                 y_s(0) = y_s(1) and y_s(1) = y_s(2) else
                        '0';

end architecture arch;
