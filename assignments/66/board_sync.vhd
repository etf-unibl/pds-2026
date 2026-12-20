-----------------------------------------------------------------------------
--
-- unit name:     board_sync
--
-- description:
--
--   This file implements the synchronization of the inputs from the DE1-SoC
--   board: the reset, the keys and the switches.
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

--! @file board_sync.vhd
--! @brief Synchronizer of the inputs from the DE1-SoC board

library ieee;
use ieee.std_logic_1164.all;

--! @brief Entity of the synchronizer of the board inputs
--! @details The keys and the switches are not synchronous with the clock, so
--! they must be synchronized before they are used in the circuit. The reset key
--! KEY3 and the keys KEY2 to KEY0 are active low. The output rst_o is active
--! high. The output key_o has a pulse of one clock cycle for every key press.
--! The keys on the board have a hardware debounce circuit, so there is no
--! debounce in this entity.

entity board_sync is
  port (
    clk_i   : in    std_logic;                     --! input clock signal
    rst_n_i : in    std_logic;                     --! reset key KEY3, active low
    key_n_i : in    std_logic_vector(2 downto 0);  --! keys KEY2 to KEY0, active low
    sw_i    : in    std_logic_vector(9 downto 0);  --! switches SW9 to SW0
    rst_o   : out   std_logic;                     --! synchronized reset, active high
    key_o   : out   std_logic_vector(2 downto 0);  --! one clock cycle pulse for every key press
    sw_o    : out   std_logic_vector(9 downto 0)); --! synchronized switches
end entity board_sync;

--! @brief Architecture of the synchronizer of the board inputs
--! @details Every input goes through two flip-flops. The first flip-flop can
--! become metastable, and it has a whole clock cycle to settle before the
--! second flip-flop stores its value.
--! The reset is asserted asynchronously, so the circuit goes to the reset state
--! at once when KEY3 is pressed. It is released synchronously, two clock cycles
--! after KEY3 is released, so all flip-flops leave the reset at the same time.
--! For the keys there is a third flip-flop which holds the previous value.
--! A key is pressed when the previous value is '1' and the new value is '0'.
--! That is the only clock cycle in which key_o is '1'.
--! Metastability report: it was made in a small Quartus project that has only
--! board_sync as the top-level entity and its own .sdc file. The inputs
--! rst_n_i, key_n_i and sw_i are false paths there, because they are
--! asynchronous. The assignment Synchronizer Identification is set to Forced
--! If Asynchronous for rst_meta_reg, key_meta_reg and sw_meta_reg, because
--! without it the tool finds the chains but does not calculate the MTBF.
--! The tool found 14 synchronizer chains (1 for the reset, 3 for the keys and
--! 10 for the switches), and the shortest chain has 2 registers. The worst-case
--! and the typical MTBF are both 1e+09 years, which is the highest value the
--! tool shows. The worst-case available settling time is 28.512 ns, so the
--! probability of a failure caused by metastability is negligible. If the
--! settling time were 100 ps longer, the worst-case MTBF would be 79.4 times
--! higher.
--! @image html 66_mtbf.png "Report Metastability Summary" width=600

architecture arch of board_sync is

  --! first flip-flop of the reset synchronizer
  signal rst_meta_reg : std_logic;
  --! second flip-flop of the reset synchronizer
  signal rst_sync_reg : std_logic;
  --! first flip-flop of the keys synchronizer
  signal key_meta_reg : std_logic_vector(2 downto 0);
  --! second flip-flop of the keys synchronizer
  signal key_sync_reg : std_logic_vector(2 downto 0);
  --! previous value of the synchronized keys
  signal key_prev_reg : std_logic_vector(2 downto 0);
  --! first flip-flop of the switches synchronizer
  signal sw_meta_reg : std_logic_vector(9 downto 0);
  --! second flip-flop of the switches synchronizer
  signal sw_sync_reg : std_logic_vector(9 downto 0);

begin

  --! @brief Reset synchronizer
  --! @details The reset is asserted asynchronously and released synchronously.
  reset_sync : process(clk_i, rst_n_i) is
  begin

    if rst_n_i = '0' then
      rst_meta_reg <= '1';
      rst_sync_reg <= '1';
    elsif rising_edge(clk_i) then
      rst_meta_reg <= '0';
      rst_sync_reg <= rst_meta_reg;
    end if;

  end process reset_sync;

  --! @brief Synchronizer of the keys and the switches
  --! @details Two flip-flops for every input and one more for the keys.
  input_sync : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      key_meta_reg <= key_n_i;
      key_sync_reg <= key_meta_reg;
      key_prev_reg <= key_sync_reg;
      sw_meta_reg  <= sw_i;
      sw_sync_reg  <= sw_meta_reg;
    end if;

  end process input_sync;

  rst_o <= rst_sync_reg;
  -- the key is pressed when the previous value is '1' and the new value is '0'
  key_o <= key_prev_reg and not key_sync_reg;
  sw_o  <= sw_sync_reg;

end architecture arch;
