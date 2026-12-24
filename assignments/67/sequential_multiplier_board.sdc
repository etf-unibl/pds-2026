# -----------------------------------------------------------------------------
# Timing constraints for sequential_multiplier_board (DE1-SoC, 5CSEMA5F31C6)
# -----------------------------------------------------------------------------

# Clock: CLOCK_50 of the board, 50 MHz, period 20 ns. All registers of the
# design (board_sync, harness modules and the three multipliers) use it.
create_clock -name clk_i -period 20.000 [get_ports {clk_i}]

# Clock uncertainty (jitter and clock network) computed by Quartus.
derive_clock_uncertainty

# Keys and switches: asynchronous inputs, they change at any time and have
# no timing relation to the clock. Every one of them enters a chain of two
# flip-flops in board_sync (KEY3 the asynchronous set of the reset
# synchronizer), so no setup or hold requirement can be given for them;
# metastability is handled by the synchronizers (Report Metastability).
set_false_path -from [get_ports {key_n_i[*] sw_i[*]}]

# LEDs and displays: they are read by a person, so the delay from the
# registers to the pins is not important (a few nanoseconds against the
# reaction time of the eye). No external register samples these outputs.
set_false_path -to [get_ports {ledr_o[*] hex0_o[*] hex1_o[*] hex2_o[*] hex3_o[*] hex4_o[*] hex5_o[*]}]

# With the clock constrained and all inputs and outputs declared as false
# paths, only the paths between registers are analyzed, and the report
# "Unconstrained Paths" is empty.
