-----------------------------------------------------------------------------
--
-- unit name:     PAGE_SELECT
--
-- description:
--
--   Selects a 24-bit page of a wide value for the six displays
--   (common harness of assignment 4).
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
--! @brief Page selection of a wide value for the displays (DE1-SoC harness)

--! Use standard library

library ieee;
--! Use logic elements
use ieee.std_logic_1164.all;
--! Use numeric types
use ieee.numeric_std.all;

--! @brief Selects a 24-bit page of a wide value for the six displays
--! @details Page p shows value_i(24p + 23 downto 24p) (the highest page is
--! padded with zeros). Every next_i pulse moves to the next page, after the
--! last page back to page 0. page_o is the number of the shown page.

entity page_select is
  generic (
    g_WIDTH : positive := 128);                              --! Width of the value in bits
  port (
    clk_i    : in    std_logic;                              --! Clock
    rst_i    : in    std_logic;                              --! Reset, active high (page 0)
    next_i   : in    std_logic;                              --! Next page (one-clock pulse)
    value_i  : in    std_logic_vector(g_WIDTH - 1 downto 0); --! Value
    page_o   : out   std_logic_vector(3 downto 0);           --! Number of the shown page
    digits_o : out   std_logic_vector(23 downto 0));         --! Shown page
end entity page_select;

--! @brief Page counter and multiplexer

architecture arch of page_select is

  constant c_PAGES : positive := (g_WIDTH + 23) / 24;

  signal padded   : std_logic_vector(24 * c_PAGES - 1 downto 0);
  signal page_reg : natural range 0 to c_PAGES - 1;

begin

  padded <= std_logic_vector(resize(unsigned(value_i), 24 * c_PAGES));

  page_counter : process(clk_i) is
  begin

    if rising_edge(clk_i) then
      if rst_i = '1' then
        page_reg <= 0;
      elsif next_i = '1' then
        if page_reg = c_PAGES - 1 then
          page_reg <= 0;
        else
          page_reg <= page_reg + 1;
        end if;
      end if;
    end if;

  end process page_counter;

  page_mux : process(padded, page_reg) is
  begin

    digits_o <= padded(23 downto 0);

    for p in 1 to c_PAGES - 1 loop

      if page_reg = p then
        digits_o <= padded(24 * p + 23 downto 24 * p);
      end if;

    end loop;

  end process page_mux;

  page_o <= std_logic_vector(to_unsigned(page_reg, 4));

end architecture arch;
