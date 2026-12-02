-----------------------------------------------------------------------------
--
-- unit name:      dual_edge_detector
--
-- description:
--
--   Ovaj fajl implementira detektor obje ivice pomocu Murove masine sa
--   cetiri stanja i baferovanim izlazom bez kasnjenja (look-ahead). Detektuje
--   rastucu ('0' -> '1') i padajucu ('1' -> '0') ivicu ulaznog signala strobe_i.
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

--! @file dual_edge_detector.vhd
--! @brief Detektor obje ivice: Murova masina sa 4 stanja i look-ahead baferom

library ieee;
use ieee.std_logic_1164.all;

--! @brief Entitet detektora obje ivice
--! @details Detektuje rastucu i padajucu ivicu signala strobe_i i nakon svake
--! ivice generise impuls duzine jednog takta na izlazu p_o.

entity dual_edge_detector is
  port (
    clk_i    : in    std_logic;  --! Takt
    rst_i    : in    std_logic;  --! Asinhroni reset, aktivan na '1'
    strobe_i : in    std_logic;  --! Ulazni signal koji se posmatra
    p_o      : out   std_logic); --! Izlazni impuls ('1' tacno jedan takt nakon ivice)
end entity dual_edge_detector;

--! @brief Arhitektura: Murova masina sa baferovanim izlazom bez kasnjenja
--! @details Realizuje Murovu masinu sa cetiri stanja (zero, edge_rise, one,
--! edge_fall) i registrovanim look-ahead izlazom, cime se izbjegavaju glicevi
--! na izlazu bez dodatnog kasnjenja od jednog takta.
--!
--! Manje od 4 stanja nije moguce. Dva stanja se mogu spojiti samo ako imaju
--! isti izlaz i ako za svaku vrijednost ulaza vode u stanja koja se ponasaju
--! isto. To ne vazi ni za jedan par stanja:
--!   - zero/one (izlaz '0') i edge_rise/edge_fall (izlaz '1') imaju razlicite
--!     izlaze, pa se nikada ne mogu spojiti.
--!   - zero i one: oba imaju izlaz '0', ali za strobe_i = '1' zero prelazi u
--!     edge_rise (izlaz '1'), a one ostaje u stanju one (izlaz '0').
--!   - edge_rise i edge_fall: oba imaju izlaz '1', ali za strobe_i = '1'
--!     edge_rise prelazi u one (izlaz '0'), a edge_fall u edge_rise (izlaz '1').
--! Posto nikoja dva stanja nisu ekvivalentna, masina sa 3 stanja bi morala da
--! spoji dva neekvivalentna stanja i davala bi pogresan niz izlaza.
--! Zato je 4 minimalan broj stanja.
--!
--! @image html 51_fsm.png "Dijagram stanja Murove masine za detektor obje ivice" width=600
--! @image html 51_waveform.png "Vremenski dijagram simulacije kola" width=800
--! Na vremenskom dijagramu su prikazani ulazni signali clk_i, rst_i i
--! strobe_i, kao i izlazni signal p_o. Vidi se da izlaz p_o postaje '1'
--! u trajanju od jednog takta nakon svake rastuce i opadajuce ivice
--! signala strobe_i, dok se pri aktivaciji reseta momentalno vraca na '0'.

architecture arch of dual_edge_detector is

  --! Stanja masine: zero (ulaz '0'), edge_rise, one (ulaz '1'), edge_fall

  type t_state is (zero, edge_rise, one, edge_fall);

  --! Trenutno stanje
  signal state_reg : t_state;
  --! Naredno stanje
  signal state_next : t_state;
  --! Registrovani look-ahead izlaz
  signal p_buf_reg : std_logic;
  --! Sljedeca vrijednost look-ahead izlaza
  signal p_buf_next : std_logic;

begin

  --! @brief Registar stanja i look-ahead izlazni bafer.
  --! @details Na rastucu ivicu takta upisuje naredno stanje i izlaz, a
  --! asinhroni reset ih postavlja u pocetno stanje zero i na '0'
  state_reg_proc : process(clk_i, rst_i) is
  begin

    if rst_i = '1' then
      state_reg <= zero;
      p_buf_reg <= '0';
    elsif rising_edge(clk_i) then
      state_reg <= state_next;
      p_buf_reg <= p_buf_next;
    end if;

  end process state_reg_proc;

  --! Kombinaciona logika za odredjivanje sljedeceg stanja masine

  next_state_proc : process(state_reg, strobe_i) is
  begin

    state_next <= state_reg;

    case state_reg is

      when zero =>

        if strobe_i = '1' then
          state_next <= edge_rise;
        end if;

      when edge_rise =>

        if strobe_i = '1' then
          state_next <= one;
        else
          state_next <= edge_fall;
        end if;

      when one =>

        if strobe_i = '0' then
          state_next <= edge_fall;
        end if;

      when edge_fall =>

        if strobe_i = '0' then
          state_next <= zero;
        else
          state_next <= edge_rise;
        end if;

    end case;

  end process next_state_proc;

  --! Look-ahead izlazna logika
  p_buf_next <= '1' when state_next = edge_rise or state_next = edge_fall else
                '0';

  --! Dodjela izlaza
  p_o <= p_buf_reg;

end architecture arch;
