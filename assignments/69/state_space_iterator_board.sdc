# CLOCK_50: every internal register-to-register path is timed at 50 MHz.
create_clock -name clk -period 20.000 [get_ports {clk_i}]
derive_clock_uncertainty

# Raw keys/switches are asynchronous to CLOCK_50 and enter only board_sync.
# Exclude the asynchronous input paths, NOT the paths between synchronizer stages.
# KEY3 also asynchronously asserts the two reset synchronizer registers.
set_false_path -from [get_ports {key_n_i[*]}]
set_false_path -from [get_ports {sw_i[*]}]

# LEDs and seven-segment displays are human-observed asynchronous sinks,
# not receivers with a synchronous setup/hold specification.
set_false_path -to [get_ports {ledr_o[*]}]
set_false_path -to [get_ports {hex0_o[*] hex1_o[*] hex2_o[*] hex3_o[*] hex4_o[*] hex5_o[*]}]
