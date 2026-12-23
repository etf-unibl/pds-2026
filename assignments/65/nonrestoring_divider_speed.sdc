## Generated SDC file "nonrestoring_divider_speed.sdc"

## Copyright (C) 2016  Intel Corporation. All rights reserved.
## Your use of Intel Corporation's design tools, logic functions
## and other software and tools, and its AMPP partner logic
## functions, and any output files from any of the foregoing
## (including device programming or simulation files), and any
## associated documentation or information are expressly subject
## to the terms and conditions of the Intel Program License
## Subscription Agreement, the Intel Quartus Prime License Agreement,
## the Intel MegaCore Function License Agreement, or other
## applicable license agreement, including, without limitation,
## that your use is for the sole purpose of programming logic
## devices manufactured by Intel and sold by Intel or its
## authorized distributors.  Please refer to the applicable
## agreement for further details.


## VENDOR  "Altera"
## PROGRAM "Quartus Prime"
## VERSION "Version 16.1.0 Build 196 10/24/2016 SJ Lite Edition"

## DATE    "Sun Dec 21 00:24:01 2026"

##
## DEVICE  "5CSEMA5F31C6"
##


#**************************************************************
# Time Information
#**************************************************************

set_time_format -unit ns -decimal_places 3



#**************************************************************
# Create Clock
#**************************************************************

# 20ns clock period (50 MHz clock frequency)
create_clock -name clk -period 20 [get_ports {clk_i}]
# clk_virt is a virtual clock that is used to simulate the neighbors clock.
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

# Adds a safety margin because real clock edges aren't perfectly regular.
derive_clock_uncertainty

#**************************************************************
# Set Input Delay
#**************************************************************

# The inputs come from registers in the same FPGA (operand_entry, board_sync).
# 5 ns of the 20 ns period is reserved for that register and the wiring.
set_input_delay -clock clk_virt -max 5 [get_ports {rst_i start_i dividend_i[*] divisor_i[*]}]

# Fastest case: the neighbour's data can only change after the clock has reached its register.
set_input_delay -clock clk_virt -min 2 [get_ports {rst_i start_i dividend_i[*] divisor_i[*]}]

#**************************************************************
# Set Output Delay
#**************************************************************

# The outputs go to registers in the same FPGA (latency_counter, page_select).
# 8 ns of the 20 ns period is reserved for that register and the wiring and some additional logic.
set_output_delay -clock clk_virt -max 8 [get_ports {ready_o quotient_o[*] remainder_o[*] valid_o}]

# Fastest case: the neighbour is assumed to take no time, the cautious choice for hold.
set_output_delay -clock clk_virt -min 0 [get_ports {ready_o quotient_o[*] remainder_o[*] valid_o}]

#**************************************************************
# Set Clock Groups
#**************************************************************



#**************************************************************
# Set False Path
#**************************************************************



#**************************************************************
# Set Multicycle Path
#**************************************************************

# Not needed since every stage fits in 1 clock cycle.

#**************************************************************
# Set Maximum Delay
#**************************************************************



#**************************************************************
# Set Minimum Delay
#**************************************************************



#**************************************************************
# Set Input Transition
#**************************************************************
