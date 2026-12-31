-----------------------------------------------------------------------------
--
-- unit name:      nonrestoring_divider_board
--
-- description:
--
--   DE1-SoC board top-level entity connecting board_sync, the common
--   assignment-4 harness modules and all three nonrestoring divider
--   realizations (basic, area and speed) in parallel.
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

--! @file nonrestoring_divider_board.vhd
--! @brief DE1-SoC top-level wrapper for all three nonrestoring dividers

library ieee;
use ieee.std_logic_1164.all;

--! @brief DE1-SoC board wrapper for basic, area and speed nonrestoring dividers
--! @details Uses board_sync for asynchronous keys and switches, a 48-bit
--! operand_entry shift register ({dividend, divisor}), three latency_counter
--! instances, a 9-page page_select multiplexer and hex_display.
--!
--! KEY3 resets the design (via board_sync, synchronous release).
--! KEY0 shifts SW9-SW0 into operand_entry (5 presses: dividend[31:24] on
--! SW7-SW0 first, then four 10-bit chunks down to divisor[9:0]).
--! KEY1 starts all three dividers simultaneously when all ready_o are '1'.
--! KEY2 advances the 24-bit display page (wraps from page 8 back to page 0).

entity nonrestoring_divider_board is
  port (
    clk_i   : in    std_logic;                     --! 50 MHz clock (CLOCK_50)
    key_n_i : in    std_logic_vector(3 downto 0);  --! Keys KEY3-KEY0, active low
    sw_i    : in    std_logic_vector(9 downto 0);  --! Switches SW9-SW0
    ledr_o  : out   std_logic_vector(9 downto 0);  --! Red LEDs LEDR9-LEDR0
    hex0_o  : out   std_logic_vector(6 downto 0);  --! HEX0 display, active low
    hex1_o  : out   std_logic_vector(6 downto 0);  --! HEX1 display, active low
    hex2_o  : out   std_logic_vector(6 downto 0);  --! HEX2 display, active low
    hex3_o  : out   std_logic_vector(6 downto 0);  --! HEX3 display, active low
    hex4_o  : out   std_logic_vector(6 downto 0);  --! HEX4 display, active low
    hex5_o  : out   std_logic_vector(6 downto 0)); --! HEX5 display, active low
end entity nonrestoring_divider_board;

--! @brief Parallel instantiation, result capture and 9-page display mapping
--! @details Each divider latches its own operands when start_all_s is '1' and
--! produces valid_o as a registered pulse, so loading new switches with KEY0
--! during a calculation does not corrupt active operations. Captured results
--! are compared only after all three sticky done flags are set.
--! @par
--! Display pages (HEX5-HEX0, left to right):
--! - Page 0: basic quotient(31 downto 8)
--! - Page 1: basic quotient(7 downto 0) and remainder(15 downto 0)
--! - Page 2: area quotient(31 downto 8)
--! - Page 3: area quotient(7 downto 0) and remainder(15 downto 0)
--! - Page 4: speed quotient(31 downto 8)
--! - Page 5: speed quotient(7 downto 0) and remainder(15 downto 0)
--! - Page 6: dividend(31 downto 8)
--! - Page 7: dividend(7 downto 0) and divisor(15 downto 0)
--! - Page 8: latencies in hex (speed on HEX5-4, area on HEX3-2, basic on HEX1-0)
--! @par
--! LED mapping: LEDR9 = match, LEDR8 = mismatch, LEDR7..5 = done (speed, area,
--! basic), LEDR4 = all_ready, LEDR3..0 = current page index (0..8).

architecture arch of nonrestoring_divider_board is

  constant c_OPERAND_WIDTH : positive := 48;
  constant c_PAGES_WIDTH   : positive := 9 * 24;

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

  component nonrestoring_divider_basic is
    port (
      clk_i       : in    std_logic;
      rst_i       : in    std_logic;
      start_i     : in    std_logic;
      dividend_i  : in    std_logic_vector(31 downto 0);
      divisor_i   : in    std_logic_vector(15 downto 0);
      ready_o     : out   std_logic;
      quotient_o  : out   std_logic_vector(31 downto 0);
      remainder_o : out   std_logic_vector(15 downto 0);
      valid_o     : out   std_logic);
  end component nonrestoring_divider_basic;

  component nonrestoring_divider_area is
    port (
      clk_i       : in    std_logic;
      rst_i       : in    std_logic;
      start_i     : in    std_logic;
      dividend_i  : in    std_logic_vector(31 downto 0);
      divisor_i   : in    std_logic_vector(15 downto 0);
      ready_o     : out   std_logic;
      quotient_o  : out   std_logic_vector(31 downto 0);
      remainder_o : out   std_logic_vector(15 downto 0);
      valid_o     : out   std_logic);
  end component nonrestoring_divider_area;

  component nonrestoring_divider_speed is
    port (
      clk_i       : in    std_logic;
      rst_i       : in    std_logic;
      start_i     : in    std_logic;
      dividend_i  : in    std_logic_vector(31 downto 0);
      divisor_i   : in    std_logic_vector(15 downto 0);
      ready_o     : out   std_logic;
      quotient_o  : out   std_logic_vector(31 downto 0);
      remainder_o : out   std_logic_vector(15 downto 0);
      valid_o     : out   std_logic);
  end component nonrestoring_divider_speed;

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
      hex0_o  : out   std_logic_vector(6 downto 0);
      hex1_o  : out   std_logic_vector(6 downto 0);
      hex2_o  : out   std_logic_vector(6 downto 0);
      hex3_o  : out   std_logic_vector(6 downto 0);
      hex4_o  : out   std_logic_vector(6 downto 0);
      hex5_o  : out   std_logic_vector(6 downto 0));
  end component hex_display;

  -- Synchronized board inputs
  signal rst_s : std_logic;
  signal key_s : std_logic_vector(2 downto 0);
  signal sw_s  : std_logic_vector(9 downto 0);

  -- Entered operands ({dividend, divisor})
  signal operand_s  : std_logic_vector(c_OPERAND_WIDTH - 1 downto 0);
  signal dividend_s : std_logic_vector(31 downto 0);
  signal divisor_s  : std_logic_vector(15 downto 0);

  -- Shared launch handshake
  signal all_ready_s : std_logic;
  signal start_all_s : std_logic;

  -- Divider outputs
  signal ready_basic_s : std_logic;
  signal ready_area_s  : std_logic;
  signal ready_speed_s : std_logic;
  signal valid_basic_s : std_logic;
  signal valid_area_s  : std_logic;
  signal valid_speed_s : std_logic;
  signal q_basic_s     : std_logic_vector(31 downto 0);
  signal q_area_s      : std_logic_vector(31 downto 0);
  signal q_speed_s     : std_logic_vector(31 downto 0);
  signal r_basic_s     : std_logic_vector(15 downto 0);
  signal r_area_s      : std_logic_vector(15 downto 0);
  signal r_speed_s     : std_logic_vector(15 downto 0);

  -- Captured results and sticky completion flags
  signal q_basic_reg    : std_logic_vector(31 downto 0);
  signal q_area_reg     : std_logic_vector(31 downto 0);
  signal q_speed_reg    : std_logic_vector(31 downto 0);
  signal r_basic_reg    : std_logic_vector(15 downto 0);
  signal r_area_reg     : std_logic_vector(15 downto 0);
  signal r_speed_reg    : std_logic_vector(15 downto 0);
  signal done_basic_reg : std_logic;
  signal done_area_reg  : std_logic;
  signal done_speed_reg : std_logic;

  -- Cross-check status
  signal all_done_s   : std_logic;
  signal results_eq_s : std_logic;
  signal match_s      : std_logic;
  signal mismatch_s   : std_logic;

  -- Measured latencies (clock cycles)
  signal lat_basic_s : std_logic_vector(7 downto 0);
  signal lat_area_s  : std_logic_vector(7 downto 0);
  signal lat_speed_s : std_logic_vector(7 downto 0);

  -- Display pagination
  signal pages_s  : std_logic_vector(c_PAGES_WIDTH - 1 downto 0);
  signal page_s   : std_logic_vector(3 downto 0);
  signal digits_s : std_logic_vector(23 downto 0);

begin

  -- Synchronize asynchronous keys and switches; KEY3 drives active-low reset
  board_sync_inst : component board_sync
    port map (
      clk_i   => clk_i,
      rst_n_i => key_n_i(3),
      key_n_i => key_n_i(2 downto 0),
      sw_i    => sw_i,
      rst_o   => rst_s,
      key_o   => key_s,
      sw_o    => sw_s);

  -- Shift register holding {dividend(31:0), divisor(15:0)}, cleared by reset
  operand_entry_inst : component operand_entry
    generic map (
      g_WIDTH => c_OPERAND_WIDTH)
    port map (
      clk_i     => clk_i,
      rst_i     => rst_s,
      load_i    => key_s(0),
      clear_i   => '0',
      sw_i      => sw_s,
      operand_o => operand_s);

  dividend_s <= operand_s(47 downto 16);
  divisor_s  <= operand_s(15 downto 0);

  -- Accept a new start pulse (KEY1) only when all three dividers are ready
  all_ready_s <= ready_basic_s and ready_area_s and ready_speed_s;
  start_all_s <= key_s(1) and all_ready_s;

  div_basic_inst : component nonrestoring_divider_basic
    port map (
      clk_i       => clk_i,
      rst_i       => rst_s,
      start_i     => start_all_s,
      dividend_i  => dividend_s,
      divisor_i   => divisor_s,
      ready_o     => ready_basic_s,
      quotient_o  => q_basic_s,
      remainder_o => r_basic_s,
      valid_o     => valid_basic_s);

  div_area_inst : component nonrestoring_divider_area
    port map (
      clk_i       => clk_i,
      rst_i       => rst_s,
      start_i     => start_all_s,
      dividend_i  => dividend_s,
      divisor_i   => divisor_s,
      ready_o     => ready_area_s,
      quotient_o  => q_area_s,
      remainder_o => r_area_s,
      valid_o     => valid_area_s);

  div_speed_inst : component nonrestoring_divider_speed
    port map (
      clk_i       => clk_i,
      rst_i       => rst_s,
      start_i     => start_all_s,
      dividend_i  => dividend_s,
      divisor_i   => divisor_s,
      ready_o     => ready_speed_s,
      quotient_o  => q_speed_s,
      remainder_o => r_speed_s,
      valid_o     => valid_speed_s);

  lat_basic_inst : component latency_counter
    generic map (
      g_WIDTH => 8)
    port map (
      clk_i    => clk_i,
      rst_i    => rst_s,
      start_i  => start_all_s,
      ready_i  => ready_basic_s,
      valid_i  => valid_basic_s,
      cycles_o => lat_basic_s);

  lat_area_inst : component latency_counter
    generic map (
      g_WIDTH => 8)
    port map (
      clk_i    => clk_i,
      rst_i    => rst_s,
      start_i  => start_all_s,
      ready_i  => ready_area_s,
      valid_i  => valid_area_s,
      cycles_o => lat_area_s);

  lat_speed_inst : component latency_counter
    generic map (
      g_WIDTH => 8)
    port map (
      clk_i    => clk_i,
      rst_i    => rst_s,
      start_i  => start_all_s,
      ready_i  => ready_speed_s,
      valid_i  => valid_speed_s,
      cycles_o => lat_speed_s);

  --! @brief Capture each divider's result on valid_o and track done flags
  --! @details Priority is rst_s > start_all_s > valid_*_s. Because valid_o is
  --! registered in all three dividers, any valid_o high on the start_all_s
  --! edge belongs to the previous operation and must not mark the new one done.
  capture_proc : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_s = '1' then
        q_basic_reg    <= (others => '0');
        r_basic_reg    <= (others => '0');
        done_basic_reg <= '0';
        q_area_reg     <= (others => '0');
        r_area_reg     <= (others => '0');
        done_area_reg  <= '0';
        q_speed_reg    <= (others => '0');
        r_speed_reg    <= (others => '0');
        done_speed_reg <= '0';
      elsif start_all_s = '1' then
        done_basic_reg <= '0';
        done_area_reg  <= '0';
        done_speed_reg <= '0';
      else
        if valid_basic_s = '1' then
          q_basic_reg    <= q_basic_s;
          r_basic_reg    <= r_basic_s;
          done_basic_reg <= '1';
        end if;
        if valid_area_s = '1' then
          q_area_reg    <= q_area_s;
          r_area_reg    <= r_area_s;
          done_area_reg <= '1';
        end if;
        if valid_speed_s = '1' then
          q_speed_reg    <= q_speed_s;
          r_speed_reg    <= r_speed_s;
          done_speed_reg <= '1';
        end if;
      end if;
    end if;

  end process capture_proc;

  -- Compare captured results only after all three sticky done flags are set
  all_done_s <= done_basic_reg and done_area_reg and done_speed_reg;

  results_eq_s <= '1' when (q_basic_reg = q_area_reg) and
                           (q_basic_reg = q_speed_reg) and
                           (r_basic_reg = r_area_reg) and
                           (r_basic_reg = r_speed_reg) else
                  '0';

  match_s    <= all_done_s and results_eq_s;
  mismatch_s <= all_done_s and (not results_eq_s);

  -- Concatenate from page 8 (MSB) down to page 0 (LSB)
  pages_s <= (lat_speed_s & lat_area_s & lat_basic_s) &
             (dividend_s(7 downto 0) & divisor_s) &
             dividend_s(31 downto 8) &
             (q_speed_reg(7 downto 0) & r_speed_reg) &
             q_speed_reg(31 downto 8) &
             (q_area_reg(7 downto 0) & r_area_reg) &
             q_area_reg(31 downto 8) &
             (q_basic_reg(7 downto 0) & r_basic_reg) &
             q_basic_reg(31 downto 8);

  page_select_inst : component page_select
    generic map (
      g_WIDTH => c_PAGES_WIDTH)
    port map (
      clk_i    => clk_i,
      rst_i    => rst_s,
      next_i   => key_s(2),
      value_i  => pages_s,
      page_o   => page_s,
      digits_o => digits_s);

  hex_display_inst : component hex_display
    port map (
      value_i => digits_s,
      hex0_o  => hex0_o,
      hex1_o  => hex1_o,
      hex2_o  => hex2_o,
      hex3_o  => hex3_o,
      hex4_o  => hex4_o,
      hex5_o  => hex5_o);

  ledr_o(9)          <= match_s;
  ledr_o(8)          <= mismatch_s;
  ledr_o(7)          <= done_speed_reg;
  ledr_o(6)          <= done_area_reg;
  ledr_o(5)          <= done_basic_reg;
  ledr_o(4)          <= all_ready_s;
  ledr_o(3 downto 0) <= page_s;

end architecture arch;
