#-----------------------------------------------------------------------------
# Vremenska ogranicenja za entitet state_space_iterator_basic
#
# Ciljni uredjaj: DE1-SoC (Cyclone V 5CSEMA5F31C6)
# Radna frekvencija: 50 MHz (perioda takta 20 ns)
#
# Obrazlozenje ogranicenja:
# 1. Osnovni takt (clk) na portu clk_i ima periodu 20.000 ns (50 MHz).
# 2. Virtuelni takt (clk_virt) iste periode sluzi kao referenca za spoljne
#    registre koji generisu sinhrone ulaze i prihvataju izlaze kola.
#    Pretpostavka je da su spoljni registri susjedi u istom FPGA-u, pa je
#    clk_virt dobio set_clock_latency -source 3.500 ns: izmjereno kasnjenje
#    unutrasnjeg stabla takta do registra je 3.591 ns (zaokruzeno naniza).
# 3. derive_clock_uncertainty automatski racuna nesigurnost takta (jitter).
# 4. Svi ulazi (ukljucujuci sinhroni reset rst_i, start_i, a_i i x_i) su
#    sinhroni sa clk_i, pa se ogranicavaju sa set_input_delay (ne koriste se
#    false_path ogranicenja). Pretpostavljene vrijednosti: -max 0.550 ns
#    predstavlja Tco spoljnog flip-flopa plus kasnjenje veze (najgori
#    slucaj, za setup analizu), a -min 0.400 ns najbrzi slucaj (za hold).
#    Vrijednost -min je izmjerena: najkrace kasnjenje podatka izmedju dva
#    susjedna registra u istom FPGA-u (Tco + trasa) iznosi 0.404 ns
#    (Slow 1100mV 85C), pa je zaokruzena naniza na 0.400 ns.
# 5. Izlazi dolaze iz registara (y_o i valid_o direktno, a ready_o kroz
#    kombinacioni dekoder stanja) i ogranicavaju se sa set_output_delay:
#    pretpostavljeno -max 0.550 ns obuhvata kasnjenje veze i Tsetup
#    prijemnog registra, a -min 0.350 ns je vrijednost iz kursnog primjera
#    (seq_mult.sdc), pri cemu hold ostaje pozitivan. Time su pokriveni svi
#    portovi bez unconstrained putanja.
# 6. Ovakva ogranicenja analiziraju entitet izolovano, pa dobijeni
#    vremenski rezultati (slack i Fmax) vrijede uz navedene pretpostavke.
#-----------------------------------------------------------------------------

# Osnovni takt sistema: 50 MHz (perioda 20 ns)
create_clock -name clk -period 20.000 [get_ports {clk_i}]

# Virtuelni takt spoljnih registara za analizu ulaznih i izlaznih kasnjenja
create_clock -name clk_virt -period 20.000
set_clock_latency -source 3.500 [get_clocks {clk_virt}]

# Automatsko racunanje nesigurnosti takta (jitter)
derive_clock_uncertainty

# Kasnjenja sinhronih ulaza u odnosu na virtuelni takt (setup i hold)
set_input_delay -clock clk_virt -max 0.550 [get_ports {rst_i}]
set_input_delay -clock clk_virt -min 0.400 [get_ports {rst_i}]
set_input_delay -clock clk_virt -max 0.550 [get_ports {start_i}]
set_input_delay -clock clk_virt -min 0.400 [get_ports {start_i}]
set_input_delay -clock clk_virt -max 0.550 [get_ports {a_i[*]}]
set_input_delay -clock clk_virt -min 0.400 [get_ports {a_i[*]}]
set_input_delay -clock clk_virt -max 0.550 [get_ports {x_i[*]}]
set_input_delay -clock clk_virt -min 0.400 [get_ports {x_i[*]}]

# Kasnjenja izlaza u odnosu na virtuelni takt (setup i hold)
set_output_delay -clock clk_virt -max 0.550 [get_ports {ready_o}]
set_output_delay -clock clk_virt -min 0.350 [get_ports {ready_o}]
set_output_delay -clock clk_virt -max 0.550 [get_ports {y_o[*]}]
set_output_delay -clock clk_virt -min 0.350 [get_ports {y_o[*]}]
set_output_delay -clock clk_virt -max 0.550 [get_ports {valid_o}]
set_output_delay -clock clk_virt -min 0.350 [get_ports {valid_o}]