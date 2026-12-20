## Timing constraints of board_sync
## DEVICE  "5CSEMA5F31C6"
##


#**************************************************************
# Time Information
#**************************************************************

set_time_format -unit ns -decimal_places 3



#**************************************************************
# Create Clock
#**************************************************************

# Real clock on the port clk_i: 50 MHz, period 20 ns
create_clock -name clk -period 20 [get_ports {clk_i}]

# Virtual clock of the external devices that drive the inputs and read the
# outputs. It has no port and the same period as the real clock, so it is the
# reference for the input and output delays
create_clock -name clk_virt -period 20


#**************************************************************
# Create Generated Clock
#**************************************************************

# Not used: the design has a single clock and no clock divider or PLL



#**************************************************************
# Set Clock Latency
#**************************************************************

# Not used: the default clock network delay calculated by Quartus is accurate



#**************************************************************
# Set Clock Uncertainty
#**************************************************************

# Automatic clock uncertainty (jitter) calculated by Quartus
derive_clock_uncertainty

#**************************************************************
# Set Input Delay
#**************************************************************

# Not used: the reset key, the keys and the switches are operated by a person, so
# they have no timing relation to the clock. They are asynchronous inputs, so
# they get no input delay and are handled in Set False Path below

#**************************************************************
# Set Output Delay
#**************************************************************

# Time needed by the external flip-flop (including its setup time) and the
# board wiring, relative to the virtual clock. The outputs rst_o, key_o and
# sw_o are synchronous to clk_i
set_output_delay -clock clk_virt -max 0.550 [get_ports {rst_o}]
set_output_delay -clock clk_virt -min 0.350 [get_ports {rst_o}]
set_output_delay -clock clk_virt -max 0.550 [get_ports {key_o[*]}]
set_output_delay -clock clk_virt -min 0.350 [get_ports {key_o[*]}]
set_output_delay -clock clk_virt -max 0.550 [get_ports {sw_o[*]}]
set_output_delay -clock clk_virt -min 0.350 [get_ports {sw_o[*]}]

#**************************************************************
# Set Clock Groups
#**************************************************************

# Not used: clk and clk_virt are related (same period), and there is no second
# real clock domain in this realization



#**************************************************************
# Set False Path
#**************************************************************

# The asynchronous inputs (reset key, keys and switches) have no timing relation
# to the clock, so the timing from them is not analyzed. The chains of two
# flip-flops after them are the synchronizers, and the Timing Analyzer reports
# their MTBF (Report Metastability)
set_false_path -from [get_ports {rst_n_i}]
set_false_path -from [get_ports {key_n_i[*]}]
set_false_path -from [get_ports {sw_i[*]}]

#**************************************************************
# Set Multicycle Path
#**************************************************************

# Not used: every path between registers is one clock period long



#**************************************************************
# Set Maximum Delay
#**************************************************************

# Not used: all paths are limited by the clock period



#**************************************************************
# Set Minimum Delay
#**************************************************************

# Not used: hold times are checked against the input and output delays above



#**************************************************************
# Set Input Transition
#**************************************************************

# Not used: the default input transition is accepted


