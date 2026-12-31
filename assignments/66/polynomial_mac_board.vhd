-----------------------------------------------------------------------------
--
-- unit name:     polynomial_mac_board
--
-- description:
--
--   This file implements the top-level entity for testing the three
--   realizations of the polynomial MAC circuit on the DE1-SoC board.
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

--! @file polynomial_mac_board.vhd
--! @brief top-level entity of the polynomial MAC test on the DE1-SoC board

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;

--! @brief board test of the three polynomial MAC realizations
--! @details The 144-bit operand holds x (bits 143-128) and the coefficients
--! c7 to c0 (bits 127-0, 16 bits each, c7 in the highest bits). It is entered
--! with the switches SW9-SW0, ten bits at a time, from the highest bits down
--! (15 loads; the first load uses only SW3-SW0). All three realizations get
--! the same operand and the same start pulse, so their results and latencies
--! can be compared.
--!
--! Keys:
--! - KEY3: reset (clears the operand and goes to page 0);
--! - KEY0: load SW9-SW0 into the operand register (shift left by 10 bits);
--! - KEY1: start of all three realizations, ignored while any of them is busy;
--! - KEY2: next page of the displays.
--!
--! LEDs:
--! - LEDR3-LEDR0: number of the shown page;
--! - LEDR8-LEDR4: not used, always off;
--! - LEDR9: on when the results of all three realizations are equal.
--!
--! Pages of the displays HEX5-HEX0 (24 bits, six hexadecimal digits):
--!
--! | Page | HEX5-HEX0                                             |
--! | ---- | ----------------------------------------------------- |
--! | 0    | 00 and the result of polynomial_mac_basic (16 bits)   |
--! | 1    | 00 and the result of polynomial_mac_area (16 bits)    |
--! | 2    | 00 and the result of polynomial_mac_speed (16 bits)   |
--! | 3    | latencies in clocks: speed, area, basic (8 bits each) |
--! | 4    | operand bits 23-0: c1 (low byte) and c0               |
--! | 5    | operand bits 47-24: c2 and c1 (high byte)             |
--! | 6    | operand bits 71-48: c4 (low byte) and c3              |
--! | 7    | operand bits 95-72: c5 and c4 (high byte)             |
--! | 8    | operand bits 119-96: c7 (low byte) and c6             |
--! | 9    | operand bits 143-120: x and c7 (high byte)            |
--!
--! The latencies on page 3 are hexadecimal numbers.
--!
--! Test data (SW9-SW0 before every press of KEY0, 15 presses for a vector):
--!
--! | Press | Vector 1   | Vector 2   |
--! | ----- | ---------- | ---------- |
--! | 1     | 0000000100 | 0000000100 |
--! | 2     | 0000000000 | 0000000000 |
--! | 3     | 0001000000 | 0001111111 |
--! | 4     | 0000000000 | 1111111101 |
--! | 5     | 0000000000 | 1111111111 |
--! | 6     | 0000000000 | 1111000000 |
--! | 7-15  | 0000000000 | 0000000000 |
--!
--! - Vector 1: x = 4000, c7 = 4000, the others are 0; the result is 0080.
--! - Vector 2: x = 4000, c7 = c6 = 7FFF, the others are 0; the result is FEFF
--!   (the sum overflows and wraps to a negative number).
--!
--! Both vectors give 077707 on page 3: 7 clocks for speed, 119 for area and
--! 7 for basic.
--! @image html 66_review_board_8.png "Vector 2, result of polynomial_mac_basic" width=600
--! @image html 66_review_board_11.png "Vector 2, latencies" width=600

entity polynomial_mac_board is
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
end entity polynomial_mac_board;

--! @brief connection of the harness modules and the three realizations

architecture arch of polynomial_mac_board is

  signal rst         : std_logic;                      --! synchronized reset, active high
  signal key         : std_logic_vector(2 downto 0);   --! one pulse per key press (KEY2-KEY0)
  signal sw          : std_logic_vector(9 downto 0);   --! synchronized switches
  signal operand     : std_logic_vector(143 downto 0); --! operand from the switches: x, c7, ..., c0
  signal start       : std_logic;                      --! start pulse of all three realizations
  signal ready_basic : std_logic;                      --! ready_o of polynomial_mac_basic
  signal ready_area  : std_logic;                      --! ready_o of polynomial_mac_area
  signal ready_speed : std_logic;                      --! ready_o of polynomial_mac_speed
  signal valid_basic : std_logic;                      --! valid_o of polynomial_mac_basic
  signal valid_area  : std_logic;                      --! valid_o of polynomial_mac_area
  signal valid_speed : std_logic;                      --! valid_o of polynomial_mac_speed
  signal y_basic     : std_logic_vector(15 downto 0);  --! result of polynomial_mac_basic
  signal y_area      : std_logic_vector(15 downto 0);  --! result of polynomial_mac_area
  signal y_speed     : std_logic_vector(15 downto 0);  --! result of polynomial_mac_speed
  signal lat_basic   : std_logic_vector(7 downto 0);   --! latency of polynomial_mac_basic
  signal lat_area    : std_logic_vector(7 downto 0);   --! latency of polynomial_mac_area
  signal lat_speed   : std_logic_vector(7 downto 0);   --! latency of polynomial_mac_speed
  signal pages       : std_logic_vector(239 downto 0); --! all pages, 10 pages of 24 bits
  signal page        : std_logic_vector(3 downto 0);   --! number of the shown page
  signal digits      : std_logic_vector(23 downto 0);  --! shown page

  --! Synchronization of the keys and switches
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

  --! Basic realization
  component polynomial_mac_basic is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      x_i     : in    std_logic_vector(15 downto 0);
      c_i     : in    std_logic_vector(127 downto 0);
      ready_o : out   std_logic;
      y_o     : out   std_logic_vector(15 downto 0);
      valid_o : out   std_logic);
  end component polynomial_mac_basic;

  --! Area-optimized realization
  component polynomial_mac_area is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      x_i     : in    std_logic_vector(15 downto 0);
      c_i     : in    std_logic_vector(127 downto 0);
      ready_o : out   std_logic;
      y_o     : out   std_logic_vector(15 downto 0);
      valid_o : out   std_logic);
  end component polynomial_mac_area;

  --! Speed-optimized realization
  component polynomial_mac_speed is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      x_i     : in    std_logic_vector(15 downto 0);
      c_i     : in    std_logic_vector(127 downto 0);
      ready_o : out   std_logic;
      y_o     : out   std_logic_vector(15 downto 0);
      valid_o : out   std_logic);
  end component polynomial_mac_speed;

  --! Operand register, loaded from the switches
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

  --! Latency measurement of one realization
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

  --! Selection of the page for the displays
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

  --! Decoder for the six 7-segment displays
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

  basic_inst : component polynomial_mac_basic
    port map (
      clk_i   => clk_i,
      rst_i   => rst,
      start_i => start,
      x_i     => operand(143 downto 128),
      c_i     => operand(127 downto 0),
      ready_o => ready_basic,
      y_o     => y_basic,
      valid_o => valid_basic);

  area_inst : component polynomial_mac_area
    port map (
      clk_i   => clk_i,
      rst_i   => rst,
      start_i => start,
      x_i     => operand(143 downto 128),
      c_i     => operand(127 downto 0),
      ready_o => ready_area,
      y_o     => y_area,
      valid_o => valid_area);

  speed_inst : component polynomial_mac_speed
    port map (
      clk_i   => clk_i,
      rst_i   => rst,
      start_i => start,
      x_i     => operand(143 downto 128),
      c_i     => operand(127 downto 0),
      ready_o => ready_speed,
      y_o     => y_speed,
      valid_o => valid_speed);

  operand_entry_inst : component operand_entry
    generic map (
      g_WIDTH => 144)
    port map (
      clk_i     => clk_i,
      rst_i     => rst,
      load_i    => key(0),
      clear_i   => '0',
      sw_i      => sw,
      operand_o => operand);

  latency_counter_basic_inst : component latency_counter
    generic map (
      g_WIDTH => 8)
    port map (
      clk_i    => clk_i,
      rst_i    => rst,
      start_i  => start,
      ready_i  => ready_basic,
      valid_i  => valid_basic,
      cycles_o => lat_basic);

  latency_counter_area_inst : component latency_counter
    generic map (
      g_WIDTH => 8)
    port map (
      clk_i    => clk_i,
      rst_i    => rst,
      start_i  => start,
      ready_i  => ready_area,
      valid_i  => valid_area,
      cycles_o => lat_area);

  latency_counter_speed_inst : component latency_counter
    generic map (
      g_WIDTH => 8)
    port map (
      clk_i    => clk_i,
      rst_i    => rst,
      start_i  => start,
      ready_i  => ready_speed,
      valid_i  => valid_speed,
      cycles_o => lat_speed);

  page_select_inst : component page_select
    generic map (
      g_WIDTH => 240)
    port map (
      clk_i    => clk_i,
      rst_i    => rst,
      next_i   => key(2),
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

  -- Start only when all three realizations are ready, so that they always
  -- accept the same operation in the same clock period.
  start <= key(1) and ready_basic and ready_area and ready_speed;

  -- Page p is pages(24p + 23 downto 24p), see the table in the description.
  pages <= operand & lat_speed & lat_area & lat_basic &
           x"00" & y_speed & x"00" & y_area & x"00" & y_basic;

  -- Page number, unused LEDs and comparison of the three results
  ledr_o(3 downto 0) <= page;
  ledr_o(8 downto 4) <= (others => '0');
  ledr_o(9)          <= '1' when y_basic = y_area and y_area = y_speed else
                        '0';

end architecture arch;
