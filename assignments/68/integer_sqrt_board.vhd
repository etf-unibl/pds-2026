-----------------------------------------------------------------------------
--
-- unit name:     INTEGER_SQRT_BOARD
--
-- description:
--
--   This file implements the top-level entity for testing the three
--   realizations of the integer square root circuit on the DE1-SoC board.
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

--! @file integer_sqrt_board.vhd
--! @brief top-level entity of the integer square root test on the DE1-SoC board

--! Use standard library

library ieee;
use ieee.std_logic_1164.all;

--! @brief board test of the three integer square root realizations
--! @details The 32-bit operand is entered with the switches SW9-SW0, ten
--! bits at a time, from the highest bits down (four loads; the first load
--! uses only SW1-SW0). All three realizations get the same operand and the
--! same start pulse, so their results and latencies can be compared.
--!
--! Keys:
--! - KEY3: reset (clears the operand and goes to page 0);
--! - KEY0: load SW9-SW0 into the operand register (shift left by 10 bits);
--! - KEY1: start of all three realizations;
--! - KEY2: next page of the displays.
--!
--! Pages of the displays HEX5-HEX0 (24 bits, six hexadecimal digits); the
--! number of the page is shown on LEDR3-LEDR0:
--!
--! | Page | HEX5-HEX0                                          |
--! | ---- | -------------------------------------------------- |
--! | 0    | 00 and the result of integer_sqrt_basic (16 bits)  |
--! | 1    | 00 and the result of integer_sqrt_area (16 bits)   |
--! | 2    | 00 and the result of integer_sqrt_speed (16 bits)  |
--! | 3    | latencies in clocks: basic, area, speed (8 bits each) |
--! | 4    | operand bits 23-0                                  |
--! | 5    | 0000 and operand bits 31-24                        |
--!
--! The latency of every realization is 16 clock periods, shown as 0x10 on
--! page 3 (101010 on the displays).

entity integer_sqrt_board is
  port (
    clk_i   : in    std_logic;                     --! CLOCK_50 (50 MHz)
    key_n_i : in    std_logic_vector(3 downto 0);  --! KEY3-KEY0, active low
    sw_i    : in    std_logic_vector(9 downto 0);  --! SW9-SW0
    ledr_o  : out   std_logic_vector(9 downto 0);  --! LEDR9-LEDR0
    hex0_o  : out   std_logic_vector(6 downto 0);  --! HEX0, segments g-a, active low
    hex1_o  : out   std_logic_vector(6 downto 0);  --! HEX1
    hex2_o  : out   std_logic_vector(6 downto 0);  --! HEX2
    hex3_o  : out   std_logic_vector(6 downto 0);  --! HEX3
    hex4_o  : out   std_logic_vector(6 downto 0);  --! HEX4
    hex5_o  : out   std_logic_vector(6 downto 0)); --! HEX5
end entity integer_sqrt_board;

--! @brief connection of the harness modules and the three realizations

architecture arch of integer_sqrt_board is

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
      g_WIDTH : positive);
    port (
      clk_i     : in    std_logic;
      rst_i     : in    std_logic;
      load_i    : in    std_logic;
      clear_i   : in    std_logic;
      sw_i      : in    std_logic_vector(9 downto 0);
      operand_o : out   std_logic_vector(g_WIDTH - 1 downto 0));
  end component operand_entry;

  component integer_sqrt_basic is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      x_i     : in    std_logic_vector(31 downto 0);
      ready_o : out   std_logic;
      root_o  : out   std_logic_vector(15 downto 0);
      valid_o : out   std_logic);
  end component integer_sqrt_basic;

  component integer_sqrt_area is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      x_i     : in    std_logic_vector(31 downto 0);
      ready_o : out   std_logic;
      root_o  : out   std_logic_vector(15 downto 0);
      valid_o : out   std_logic);
  end component integer_sqrt_area;

  component integer_sqrt_speed is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      x_i     : in    std_logic_vector(31 downto 0);
      ready_o : out   std_logic;
      root_o  : out   std_logic_vector(15 downto 0);
      valid_o : out   std_logic);
  end component integer_sqrt_speed;

  component latency_counter is
    generic (
      g_WIDTH : positive);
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
      g_WIDTH : positive);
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

  constant c_PAGES : positive := 6; --! number of pages of the displays

  signal rst_s     : std_logic;                     --! synchronized reset, active high
  signal key_s     : std_logic_vector(2 downto 0);  --! one pulse per key press
  signal sw_s      : std_logic_vector(9 downto 0);  --! synchronized switches
  signal operand_s : std_logic_vector(31 downto 0); --! operand from the switches

  signal ready_basic_s : std_logic;                     --! ready_o of integer_sqrt_basic
  signal valid_basic_s : std_logic;                     --! valid_o of integer_sqrt_basic
  signal root_basic_s  : std_logic_vector(15 downto 0); --! result of integer_sqrt_basic
  signal ready_area_s  : std_logic;                     --! ready_o of integer_sqrt_area
  signal valid_area_s  : std_logic;                     --! valid_o of integer_sqrt_area
  signal root_area_s   : std_logic_vector(15 downto 0); --! result of integer_sqrt_area
  signal ready_speed_s : std_logic;                     --! ready_o of integer_sqrt_speed
  signal valid_speed_s : std_logic;                     --! valid_o of integer_sqrt_speed
  signal root_speed_s  : std_logic_vector(15 downto 0); --! result of integer_sqrt_speed

  signal lat_basic_s : std_logic_vector(7 downto 0); --! latency of integer_sqrt_basic
  signal lat_area_s  : std_logic_vector(7 downto 0); --! latency of integer_sqrt_area
  signal lat_speed_s : std_logic_vector(7 downto 0); --! latency of integer_sqrt_speed

  signal value_s  : std_logic_vector(24 * c_PAGES - 1 downto 0); --! all pages
  signal digits_s : std_logic_vector(23 downto 0);               --! shown page
  signal page_s   : std_logic_vector(3 downto 0);                --! number of the shown page

begin

  sync_inst : component board_sync
    port map (
      clk_i   => clk_i,
      rst_n_i => key_n_i(3),
      key_n_i => key_n_i(2 downto 0),
      sw_i    => sw_i,
      rst_o   => rst_s,
      key_o   => key_s,
      sw_o    => sw_s);

  operand_inst : component operand_entry
    generic map (
      g_WIDTH => 32)
    port map (
      clk_i     => clk_i,
      rst_i     => rst_s,
      load_i    => key_s(0),
      clear_i   => '0',
      sw_i      => sw_s,
      operand_o => operand_s);

  basic_inst : component integer_sqrt_basic
    port map (
      clk_i   => clk_i,
      rst_i   => rst_s,
      start_i => key_s(1),
      x_i     => operand_s,
      ready_o => ready_basic_s,
      root_o  => root_basic_s,
      valid_o => valid_basic_s);

  area_inst : component integer_sqrt_area
    port map (
      clk_i   => clk_i,
      rst_i   => rst_s,
      start_i => key_s(1),
      x_i     => operand_s,
      ready_o => ready_area_s,
      root_o  => root_area_s,
      valid_o => valid_area_s);

  speed_inst : component integer_sqrt_speed
    port map (
      clk_i   => clk_i,
      rst_i   => rst_s,
      start_i => key_s(1),
      x_i     => operand_s,
      ready_o => ready_speed_s,
      root_o  => root_speed_s,
      valid_o => valid_speed_s);

  latency_basic_inst : component latency_counter
    generic map (
      g_WIDTH => 8)
    port map (
      clk_i    => clk_i,
      rst_i    => rst_s,
      start_i  => key_s(1),
      ready_i  => ready_basic_s,
      valid_i  => valid_basic_s,
      cycles_o => lat_basic_s);

  latency_area_inst : component latency_counter
    generic map (
      g_WIDTH => 8)
    port map (
      clk_i    => clk_i,
      rst_i    => rst_s,
      start_i  => key_s(1),
      ready_i  => ready_area_s,
      valid_i  => valid_area_s,
      cycles_o => lat_area_s);

  latency_speed_inst : component latency_counter
    generic map (
      g_WIDTH => 8)
    port map (
      clk_i    => clk_i,
      rst_i    => rst_s,
      start_i  => key_s(1),
      ready_i  => ready_speed_s,
      valid_i  => valid_speed_s,
      cycles_o => lat_speed_s);

  -- Page p is value_s(24p + 23 downto 24p), see the table in the description.
  value_s <= x"0000" & operand_s(31 downto 24) &
             operand_s(23 downto 0) &
             lat_basic_s & lat_area_s & lat_speed_s &
             x"00" & root_speed_s &
             x"00" & root_area_s &
             x"00" & root_basic_s;

  page_inst : component page_select
    generic map (
      g_WIDTH => 24 * c_PAGES)
    port map (
      clk_i    => clk_i,
      rst_i    => rst_s,
      next_i   => key_s(2),
      value_i  => value_s,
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

  ledr_o <= "000000" & page_s;

end architecture arch;
