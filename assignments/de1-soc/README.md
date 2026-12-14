# Zajedničko okruženje za ploču DE1-SoC (zadatak 4)

Folder sadrži dijelove testa na ploči DE1-SoC (Cyclone V 5CSEMA5F31C6) koji su isti za sve zadatke četvrtog zadatka. Priprema ih predmetni nastavnik i **ne mijenjaju se**; *top-level* entitet zadatka (`<core>_board`), njegov `.sdc` fajl i test podaci nalaze se u folderu zadatka `assignments/<N>/`.

| Fajl | Namjena |
| --- | --- |
| `operand_entry.vhd` | registar operanda koji se puni sa prekidača SW9-SW0, po deset bita (pomjeranjem ulijevo) |
| `page_select.vhd` | izbor stranice od 24 bita širokog podatka za prikaz na šest displeja |
| `hex_display.vhd`, `hex_digit.vhd` | prikaz 24-bitne vrijednosti kao šest heksadecimalnih cifara na HEX5-HEX0 |
| `latency_counter.vhd` | broj taktova od prihvatanja operacije (`start_i` i `ready_o`) do rezultata (`valid_o`) |
| `de1_soc_pins.tcl` | raspored pinova za portove entiteta `<core>_board` |
| `create_project.tcl` | pravljenje (i prevođenje) Quartus projekta |

## Portovi entiteta `<core>_board`

Raspored pinova u `de1_soc_pins.tcl` važi za *top-level* entitet sa sljedećim portovima (svi pinovi 3.3-V LVTTL):

```vhdl
entity <core>_board is
  port (
    clk_i   : in    std_logic;                    -- CLOCK_50 (50 MHz)
    key_n_i : in    std_logic_vector(3 downto 0); -- KEY3-KEY0, aktivni na '0'
    sw_i    : in    std_logic_vector(9 downto 0); -- SW9-SW0
    ledr_o  : out   std_logic_vector(9 downto 0); -- LEDR9-LEDR0
    hex0_o  : out   std_logic_vector(6 downto 0); -- HEX0, segmenti g-a, aktivni na '0'
    hex1_o  : out   std_logic_vector(6 downto 0);
    hex2_o  : out   std_logic_vector(6 downto 0);
    hex3_o  : out   std_logic_vector(6 downto 0);
    hex4_o  : out   std_logic_vector(6 downto 0);
    hex5_o  : out   std_logic_vector(6 downto 0)
  );
end entity <core>_board;
```

Tasteri i prekidači ulaze u entitet `board_sync` zadatka (KEY3 je `rst_n_i`, KEY2-KEY0 su `key_n_i`); moduli ovog foldera koriste njegove sinhronizovane izlaze. Svi moduli se instanciraju preko deklaracije komponente (`component`).

## Quartus projekat

Iz foldera zadatka `assignments/<N>/`:

```
quartus_sh -t ../de1-soc/create_project.tcl <top> [-sdc <fajl>] [-logic] [-compile]
```

- `<top>`: realizacija (npr. `nonrestoring_divider_speed`) ili *top-level* entitet za ploču (`<core>_board`);
- `-sdc`: vremenska ograničenja (podrazumijevano `<top>.sdc` iz foldera zadatka);
- `-logic`: *DSP Block Balancing = Logic Elements*;
- `-compile`: i kompletno prevođenje (sinteza, *fitter*, *assembler*, vremenska analiza).

Projekat se pravi u `assignments/<N>/quartus/<top>` (ili `<top>_logic`) i ne predaje se (folder `quartus/` je u `.gitignore`). Sadrži sve `.vhd` fajlove zadatka osim *testbench*-eva (`*_tb.vhd`), a za `<core>_board` i module ovog foldera i raspored pinova. Lanci registara na asinhronim ulazima tretiraju se kao sinhronizatori (*Synchronizer Identification = Forced If Asynchronous*), pa izvještaj *Report Metastability* daje njihov MTBF.
