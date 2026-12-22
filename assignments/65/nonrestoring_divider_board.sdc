# Timing constraints for nonrestoring_divider_board on DE1-SoC (5CSEMA5F31C6)

set_time_format -unit ns -decimal_places 3

# 50 MHz on-board clock (CLOCK_50, PIN_AF14)
create_clock -name clk -period 20.000 [get_ports {clk_i}]

# Account for clock jitter on all internal clk -> clk setup and hold checks
derive_clock_uncertainty

# Asynchronous mechanical inputs (KEY3-KEY0 and SW9-SW0) fed into board_sync.
# Cuts only pin -> first-stage FF (and async set on rst_reg1/rst_reg2);
# synchronizer chains (reg1 -> reg2) and synchronous logic remain timed by clk
# so Timing Analyzer can report MTBF in Report Metastability.
set_false_path -from [get_ports {key_n_i[*] sw_i[*]}]

# Visual outputs (LEDs and seven-segment displays) with no receiving register
# or external clock; internal logic driving them remains timed by clk.
set_false_path -to [get_ports {ledr_o[*] hex0_o[*] hex1_o[*] hex2_o[*] hex3_o[*] hex4_o[*] hex5_o[*]}]
