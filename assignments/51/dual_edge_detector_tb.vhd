-----------------------------------------------------------------------------
--
-- unit name:      dual_edge_detector_tb
--
-- description:
--
--   Samoprovjerljivi (self-checking) testbench za kolo dual_edge_detector.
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

--! @file dual_edge_detector_tb.vhd
--! @brief Samoprovjerljivi testbench za kolo dual_edge_detector

library ieee;
use ieee.std_logic_1164.all;

--! @brief Entitet testnog okruzenja za detektor obje ivice

entity dual_edge_detector_tb is
end entity dual_edge_detector_tb;

--! @brief Arhitektura testnog okruzenja za kolo dual_edge_detector
--! @details Automatski provjerava ispravnost izlaza `p_o` u odnosu na
--! nezavisni referentni model i pokriva sljedece testne slucajeve:
--! - pocetni asinhroni reset i ponasanje kada je `strobe_i = '0'` na prvoj ivici takta;
--! - detekcija rastucih i opadajucih ivica, stabilnih nivoa (ukljucujuci tri
--!   uzastopne jedinice) i brzih promjena na svakom taktu (sekvenca `01110010110`);
--! - slucaj kada je `strobe_i = '1'` na prvoj ivici takta nakon reseta (mora se
--!   detektovati kao rastuca ivica);
--! - djelovanje asinhronog reseta usred takta dok je izlaz `p_o = '1'`.
--!
--! @image html 51_waveform.png "Vremenski dijagram simulacije kola dual_edge_detector" width=100%

architecture arch of dual_edge_detector_tb is

  --! Period signala takta u simulaciji
  constant c_CLK_PERIOD : time := 20 ns;

  --! Testna sekvenca ulaza: 0, 1, 1, 1, 0, 0, 1, 0, 1, 1, 0
  constant c_SEQ : std_logic_vector(0 to 10) := "01110010110";

  --! Deklaracija komponente testiranog kola
  component dual_edge_detector is
    port (
      clk_i    : in    std_logic;
      rst_i    : in    std_logic;
      strobe_i : in    std_logic;
      p_o      : out   std_logic);
  end component dual_edge_detector;

  --! Signal takta za testirano kolo
  signal clk_s : std_logic;
  --! Signal asinhronog reseta za testirano kolo
  signal rst_s : std_logic;
  --! Pobudni ulazni signal strobe_i
  signal strobe_s : std_logic;
  --! Izlazni impuls testiranog kola
  signal p_s : std_logic;
  --! Zastavica za zaustavljanje generatora takta na kraju simulacije
  signal sim_done_s : boolean;

begin

  --! Instanca testiranog kola (DUT)
  dut : component dual_edge_detector
    port map (
      clk_i    => clk_s,
      rst_i    => rst_s,
      strobe_i => strobe_s,
      p_o      => p_s);

  --! Generator signala takta za potrebe simulacije
  clk_proc : process is
  begin

    while not sim_done_s loop

      clk_s <= '0';
      wait for c_CLK_PERIOD / 2;
      clk_s <= '1';
      wait for c_CLK_PERIOD / 2;

    end loop;

    wait;

  end process clk_proc;

  --! Proces generisanja stimulusa i automatske provjere izlaza
  stim_proc : process is

    variable prev_strobe_v : std_logic;
    variable expected_p_v  : std_logic;

  begin

    -- 1. Asinhroni reset i strobe_i = '0' na prvoj ivici takta nakon reseta
    rst_s         <= '1';
    strobe_s      <= '0';
    prev_strobe_v := '0';
    wait for c_CLK_PERIOD;

    assert (p_s = '0')
      report "Greska tokom reseta: p_o mora biti '0'"
      severity failure;

    wait until falling_edge(clk_s);
    rst_s <= '0';

    -- 2. Glavna testna sekvenca (rastuce/opadajuce ivice, stabilni nivoi, uzastopni prelazi)
    for idx in c_SEQ'range loop

      strobe_s <= c_SEQ(idx);
      wait until rising_edge(clk_s);
      wait for c_CLK_PERIOD / 10;

      -- Nezavisni referentni model
      if c_SEQ(idx) /= prev_strobe_v then
        expected_p_v := '1';
      else
        expected_p_v := '0';
      end if;

      prev_strobe_v := c_SEQ(idx);

      assert (p_s = expected_p_v)
        report "Mismatch u koraku " & integer'image(idx)
               & ": strobe_i=" & std_logic'image(c_SEQ(idx))
               & ", ocekivano p_o=" & std_logic'image(expected_p_v)
               & ", dobijeno p_o=" & std_logic'image(p_s)
        severity failure;

      wait until falling_edge(clk_s);

    end loop;

    -- 3. Provjera strobe_i = '1' na prvoj ivici takta nakon reseta
    rst_s    <= '1';
    strobe_s <= '1';
    wait for c_CLK_PERIOD / 4;

    assert (p_s = '0')
      report "Greska tokom drugog reseta: p_o mora biti '0'"
      severity failure;

    wait until falling_edge(clk_s);
    rst_s <= '0';
    wait until rising_edge(clk_s);
    wait for c_CLK_PERIOD / 10;

    assert (p_s = '1')
      report "Greska: '1' na prvoj ivici takta nakon reseta mora dati p_o = '1'"
      severity failure;

    -- 4. Provjera asinhronog reseta dok je p_o = '1' (mora odmah oboriti izlaz)
    wait for c_CLK_PERIOD / 4;
    rst_s <= '1';
    wait for c_CLK_PERIOD / 10;

    assert (p_s = '0')
      report "Greska: asinhroni reset nije momentalno oborio izlaz p_o na '0'"
      severity failure;

    wait for c_CLK_PERIOD;
    report "Simulacija je uspjesno zavrsena."
      severity note;
    sim_done_s <= true;
    wait;

  end process stim_proc;

end architecture arch;
