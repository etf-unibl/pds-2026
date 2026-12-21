# 50 MHz reference clock; all internal paths are timed at 20 ns.
create_clock -name sys_clk -period 20.000 [get_ports {clk_i}]
# The measured signal has no fixed phase relationship to sys_clk.
# Only the first synchronizer stage is exempt from synchronous timing.
set_false_path -from [get_ports {signal_i}] -to [get_registers {*sync_meta*}]
# Standalone synchronous reset and outputs: zero external delay assumed.
# Replace with actual interface budgets when integrating the board design.
set_input_delay -clock sys_clk -max 0.000 [get_ports {rst_i}]
set_input_delay -clock sys_clk -min 0.000 [get_ports {rst_i}]
set_output_delay -clock sys_clk -max 0.000 [get_ports {period_o[*] freq_o[*] valid_o}]
set_output_delay -clock sys_clk -min 0.000 [get_ports {period_o[*] freq_o[*] valid_o}]
# The divisor is held stable for 32 cycles; only the quotient capture
# register samples the combinational divider at the end of that interval.
set_multicycle_path -setup -end 32 -from [get_registers {*divisor_reg*}] -to [get_registers {*freq_reg*}]
set_multicycle_path -hold -end 31 -from [get_registers {*divisor_reg*}] -to [get_registers {*freq_reg*}]
