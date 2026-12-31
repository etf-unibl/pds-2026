-----------------------------------------------------------------------------
--
-- unit name:     SEQUENTIAL_MULTIPLIER_BOARD
--
-- description:
--
--   This file implements the top-level entity for the test of the three
--   multiplier realizations on the DE1-SoC board.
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
--! @brief Top-level entity for the test of the multipliers on the DE1-SoC board

library ieee;
use ieee.std_logic_1164.all;

--! @brief Test of sequential_multiplier_basic, _area and _speed on the DE1-SoC board
--! @details All three realizations are in the design. They get the same
--! operands and the same start pulse, and the switches SW1-SW0 select the
--! realization whose result is shown.
--!
--! Controls:
--! - KEY3: reset (through board_sync).
--! - KEY0: shifts SW9-SW0 into the 32-bit operand register (operand_entry);
--!   a = operand(31 downto 16), b = operand(15 downto 0). Four presses are
--!   needed for a new pair of operands (only SW1-SW0 of the first press are
--!   used).
--! - KEY1: start, one start_i pulse for all three realizations.
--! - KEY2: next page of the displays (page_select).
--! - SW1-SW0 (after the operands are entered): shown realization,
--!   "00" basic, "01" area, "10" speed ("11" also shows basic).
--!
--! Pages of the displays HEX5-HEX0:
--! - page 0: "A0" and the four digits of a;
--! - page 1: "b0" and the four digits of b;
--! - page 2: c(23 downto 0) of the selected realization;
--! - page 3: "C000" and c(31 downto 24) of the selected realization.
--!
--! LEDs:
--! - LEDR1-LEDR0: number of the shown page;
--! - LEDR6-LEDR2: latency of the selected realization in clock cycles
--!   (latency_counter, from the accepting edge to the edge after which
--!   valid_o = '1');
--! - LEDR7: ready_o of the selected realization;
--! - LEDR8: the selected realization gave a result after the last start;
--! - LEDR9: the products of the three realizations are equal.
--!
--! Test data (enter the four switch settings with KEY0, from the first to
--! the fourth, then press KEY1; SW9 is the leftmost bit). The expected
--! latency is 16 clock cycles (LEDR6-LEDR2 = "10000") for basic and area and
--! 15 clock cycles ("01111") for speed, and LEDR9 must be on.
--!
--! | a    | b    | expected c | 1st SW9-SW0 | 2nd SW9-SW0 | 3rd SW9-SW0 | 4th SW9-SW0 |
--! |------|------|------------|-------------|-------------|-------------|-------------|
--! | 0000 | 0000 | 00000000   | 0000000000  | 0000000000  | 0000000000  | 0000000000  |
--! | 0001 | 0001 | 00000001   | 0000000000  | 0000000000  | 0001000000  | 0000000001  |
--! | FFFF | 0001 | 0000FFFF   | 0000000011  | 1111111111  | 1111000000  | 0000000001  |
--! | FFFF | FFFF | FFFE0001   | 0000000011  | 1111111111  | 1111111111  | 1111111111  |
--! | 1234 | 5678 | 06260060   | 0000000000  | 0100100011  | 0100010101  | 1001111000  |
--! | 8000 | 8000 | 40000000   | 0000000010  | 0000000000  | 0000100000  | 0000000000  |
--! | AAAA | 5555 | 38E31C72   | 0000000010  | 1010101010  | 1010010101  | 0101010101  |
--! | 00FF | FF00 | 00FE0100   | 0000000000  | 0000001111  | 1111111111  | 1100000000  |
--!
--! After the entry, pages 0 and 1 must show the entered a and b, before the
--! start is pressed.

entity sequential_multiplier_board is
  port (
    clk_i   : in    std_logic;                     --! CLOCK_50 (50 MHz)
    key_n_i : in    std_logic_vector(3 downto 0);  --! KEY3-KEY0, active low
    sw_i    : in    std_logic_vector(9 downto 0);  --! SW9-SW0
    ledr_o  : out   std_logic_vector(9 downto 0);  --! LEDR9-LEDR0
    hex0_o  : out   std_logic_vector(6 downto 0);  --! HEX0, segments g-a, active low
    hex1_o  : out   std_logic_vector(6 downto 0);  --! HEX1, segments g-a, active low
    hex2_o  : out   std_logic_vector(6 downto 0);  --! HEX2, segments g-a, active low
    hex3_o  : out   std_logic_vector(6 downto 0);  --! HEX3, segments g-a, active low
    hex4_o  : out   std_logic_vector(6 downto 0);  --! HEX4, segments g-a, active low
    hex5_o  : out   std_logic_vector(6 downto 0)); --! HEX5, segments g-a, active low
end entity sequential_multiplier_board;

--! @brief Synchronizer, operand entry, three multipliers and the display
--! @details The board inputs pass through board_sync. The operand register,
--! the page selection, the display and the latency counters are the modules
--! of the common harness assignments/de1-soc. The three realizations work
--! in parallel; multiplexers controlled by SW1-SW0 select the shown product,
--! latency, ready_o and result flag.

architecture arch of sequential_multiplier_board is

  --! Synchronizer of the board inputs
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

  --! Operand register filled from the switches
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

  --! Page selection for the displays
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

  --! Six-digit hexadecimal display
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

  --! Latency counter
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

  --! Basic realization
  component sequential_multiplier_basic is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      a_i     : in    std_logic_vector(15 downto 0);
      b_i     : in    std_logic_vector(15 downto 0);
      ready_o : out   std_logic;
      c_o     : out   std_logic_vector(31 downto 0);
      valid_o : out   std_logic);
  end component sequential_multiplier_basic;

  --! Area-optimized realization
  component sequential_multiplier_area is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      a_i     : in    std_logic_vector(15 downto 0);
      b_i     : in    std_logic_vector(15 downto 0);
      ready_o : out   std_logic;
      c_o     : out   std_logic_vector(31 downto 0);
      valid_o : out   std_logic);
  end component sequential_multiplier_area;

  --! Speed-optimized (pipelined) realization
  component sequential_multiplier_speed is
    port (
      clk_i   : in    std_logic;
      rst_i   : in    std_logic;
      start_i : in    std_logic;
      a_i     : in    std_logic_vector(15 downto 0);
      b_i     : in    std_logic_vector(15 downto 0);
      ready_o : out   std_logic;
      c_o     : out   std_logic_vector(31 downto 0);
      valid_o : out   std_logic);
  end component sequential_multiplier_speed;

  --! Products of the three realizations

  type t_products is array (0 to 2) of std_logic_vector(31 downto 0);

  --! Latencies of the three realizations

  type t_latencies is array (0 to 2) of std_logic_vector(7 downto 0);

  signal rst_s     : std_logic;                     --! synchronized reset, active high
  signal key_s     : std_logic_vector(2 downto 0);  --! one-clock key pulses (KEY2-KEY0)
  signal sw_s      : std_logic_vector(9 downto 0);  --! synchronized switches
  signal operand_s : std_logic_vector(31 downto 0); --! entered operands a & b
  signal ready_s   : std_logic_vector(0 to 2);      --! ready_o of the realizations
  signal valid_s   : std_logic_vector(0 to 2);      --! valid_o of the realizations
  signal c_s       : t_products;                    --! c_o of the realizations
  signal cycles_s  : t_latencies;                   --! latencies of the realizations
  signal got_reg   : std_logic_vector(0 to 2);      --! result after the last start
  signal sel_s     : natural range 0 to 2;          --! selected realization
  signal c_sel_s   : std_logic_vector(31 downto 0); --! product of the selected realization
  signal equal_s   : std_logic;                     --! the three products are equal
  signal value_s   : std_logic_vector(95 downto 0); --! four pages of the displays
  signal page_s    : std_logic_vector(3 downto 0);  --! number of the shown page
  signal digits_s  : std_logic_vector(23 downto 0); --! shown page

begin

  --! Synchronization of the keys and the switches
  sync_inst : component board_sync
    port map (
      clk_i   => clk_i,
      rst_n_i => key_n_i(3),
      key_n_i => key_n_i(2 downto 0),
      sw_i    => sw_i,
      rst_o   => rst_s,
      key_o   => key_s,
      sw_o    => sw_s);

  --! Operand register: a = operand(31 downto 16), b = operand(15 downto 0)
  entry_inst : component operand_entry
    generic map (
      g_WIDTH => 32)

    port map (
      clk_i     => clk_i,
      rst_i     => rst_s,
      load_i    => key_s(0),
      clear_i   => '0',
      sw_i      => sw_s,
      operand_o => operand_s);

  --! Basic realization
  basic_inst : component sequential_multiplier_basic
    port map (
      clk_i   => clk_i,
      rst_i   => rst_s,
      start_i => key_s(1),
      a_i     => operand_s(31 downto 16),
      b_i     => operand_s(15 downto 0),
      ready_o => ready_s(0),
      c_o     => c_s(0),
      valid_o => valid_s(0));

  --! Area-optimized realization
  area_inst : component sequential_multiplier_area
    port map (
      clk_i   => clk_i,
      rst_i   => rst_s,
      start_i => key_s(1),
      a_i     => operand_s(31 downto 16),
      b_i     => operand_s(15 downto 0),
      ready_o => ready_s(1),
      c_o     => c_s(1),
      valid_o => valid_s(1));

  --! Speed-optimized realization
  speed_inst : component sequential_multiplier_speed
    port map (
      clk_i   => clk_i,
      rst_i   => rst_s,
      start_i => key_s(1),
      a_i     => operand_s(31 downto 16),
      b_i     => operand_s(15 downto 0),
      ready_o => ready_s(2),
      c_o     => c_s(2),
      valid_o => valid_s(2));

  --! One latency counter for every realization

  latency : for k in 0 to 2 generate

    --! Latency counter of the realization k
    latency_inst : component latency_counter
      generic map (
        g_WIDTH => 8)

      port map (
        clk_i    => clk_i,
        rst_i    => rst_s,
        start_i  => key_s(1),
        ready_i  => ready_s(k),
        valid_i  => valid_s(k),
        cycles_o => cycles_s(k));

  end generate latency;

  --! Result flags: cleared by reset and start, set by valid_o
  result_flags : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_s = '1' then
        got_reg <= (others => '0');
      else

        for k in 0 to 2 loop

          if valid_s(k) = '1' then
            got_reg(k) <= '1';
          elsif key_s(1) = '1' then
            got_reg(k) <= '0';
          end if;

        end loop;

      end if;
    end if;

  end process result_flags;

  -- Selected realization: "00" basic, "01" area, "10" speed, "11" basic
  sel_s <= 1 when sw_s(1 downto 0) = "01" else
           2 when sw_s(1 downto 0) = "10" else
           0;

  c_sel_s <= c_s(sel_s);
  equal_s <= '1' when c_s(0) = c_s(1) and c_s(1) = c_s(2) else
             '0';

  -- Pages: 3 = "C000" & c(31..24), 2 = c(23..0), 1 = "b0" & b, 0 = "A0" & a
  value_s <= x"C000" & c_sel_s(31 downto 24) &
             c_sel_s(23 downto 0) &
             x"B0" & operand_s(15 downto 0) &
             x"A0" & operand_s(31 downto 16);

  --! Page selection with KEY2
  page_inst : component page_select
    generic map (
      g_WIDTH => 96)

    port map (
      clk_i    => clk_i,
      rst_i    => rst_s,
      next_i   => key_s(2),
      value_i  => value_s,
      page_o   => page_s,
      digits_o => digits_s);

  --! Six-digit display of the shown page
  display_inst : component hex_display
    port map (
      value_i => digits_s,
      hex0_o  => hex0_o,
      hex1_o  => hex1_o,
      hex2_o  => hex2_o,
      hex3_o  => hex3_o,
      hex4_o  => hex4_o,
      hex5_o  => hex5_o);

  ledr_o(1 downto 0) <= page_s(1 downto 0);
  ledr_o(6 downto 2) <= cycles_s(sel_s)(4 downto 0);
  ledr_o(7)          <= ready_s(sel_s);
  ledr_o(8)          <= got_reg(sel_s);
  ledr_o(9)          <= equal_s;

end architecture arch;
