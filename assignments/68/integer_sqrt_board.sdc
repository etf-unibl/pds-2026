# -----------------------------------------------------------------------------
# Timing constraints for integer_sqrt_board (DE1-SoC, 5CSEMA5F31C6)
# -----------------------------------------------------------------------------

# Clock: CLOCK_50 of the DE1-SoC board, 50 MHz, period 20 ns. Without this
# constraint the Timing Analyzer assumes 1 GHz and reports false failures.
create_clock -name clk_i -period 20.000 [get_ports {clk_i}]

# Clock uncertainty (jitter, PLL and clock network) computed by Quartus.
derive_clock_uncertainty

# Inputs: the keys and switches are operated by a person, so they have no
# timing relation to the clock; every one of them goes into the two
# flip-flop synchronizers of board_sync. The paths from these ports are
# excluded from the analysis (false path); they are not unconstrained. The
# synchronizers are still analyzed for metastability (Report Metastability).
set_false_path -from [get_ports {key_n_i[*] sw_i[*]}]

# Outputs: the LEDs and the seven-segment displays are watched by a person,
# so there is no timing requirement on the moment when they change. The
# paths to these ports are excluded from the analysis (false path).
set_false_path -to [get_ports {ledr_o[*] hex0_o[*] hex1_o[*] hex2_o[*] hex3_o[*] hex4_o[*] hex5_o[*]}]
