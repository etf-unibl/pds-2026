## Timing constraints of sequential_multiplier_basic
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



#**************************************************************
# Set Clock Latency
#**************************************************************



#**************************************************************
# Set Clock Uncertainty
#**************************************************************

# Automatic clock uncertainty (jitter) calculated by Quartus
derive_clock_uncertainty

#**************************************************************
# Set Input Delay
#**************************************************************

# Delay of the external flip-flop (Tco) and of the board wiring, relative to
# the virtual clock. The maximum value is used for the setup check and the
# minimum value for the hold check.
# rst_i is a synchronous reset, so it is an ordinary data input that must be
# constrained. It is not a false path, unlike an asynchronous reset.
set_input_delay -clock clk_virt -max 0.550 [get_ports {rst_i}]
set_input_delay -clock clk_virt -min 0.350 [get_ports {rst_i}]
set_input_delay -clock clk_virt -max 0.550 [get_ports {start_i}]
set_input_delay -clock clk_virt -min 0.350 [get_ports {start_i}]
set_input_delay -clock clk_virt -max 0.550 [get_ports {a_i[*]}]
set_input_delay -clock clk_virt -min 0.350 [get_ports {a_i[*]}]
set_input_delay -clock clk_virt -max 0.550 [get_ports {b_i[*]}]
set_input_delay -clock clk_virt -min 0.350 [get_ports {b_i[*]}]

#**************************************************************
# Set Output Delay
#**************************************************************

# Time needed by the external flip-flop (including its setup time) and the
# board wiring, relative to the virtual clock
set_output_delay -clock clk_virt -max 0.550 [get_ports {ready_o}]
set_output_delay -clock clk_virt -min 0.350 [get_ports {ready_o}]
set_output_delay -clock clk_virt -max 0.550 [get_ports {valid_o}]
set_output_delay -clock clk_virt -min 0.350 [get_ports {valid_o}]
set_output_delay -clock clk_virt -max 0.550 [get_ports {c_o[*]}]
set_output_delay -clock clk_virt -min 0.350 [get_ports {c_o[*]}]

#**************************************************************
# Set Clock Groups
#**************************************************************



#**************************************************************
# Set False Path
#**************************************************************

# No false paths: the only reset (rst_i) is synchronous and is constrained
# above as a normal input

#**************************************************************
# Set Multicycle Path
#**************************************************************



#**************************************************************
# Set Maximum Delay
#**************************************************************



#**************************************************************
# Set Minimum Delay
#**************************************************************



#**************************************************************
# Set Input Transition
#**************************************************************


