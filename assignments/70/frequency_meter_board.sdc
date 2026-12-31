# Timing constraints of the board test frequency_meter_board (DE1-SoC, 5CSEMA5F31C6).

# CLOCK_50: 50 MHz, the only clock of the design.
create_clock -name sys_clk -period 20.000 [get_ports {clk_i}]

# Clock jitter is included in all setup and hold checks.
derive_clock_uncertainty

# Keys and switches are asynchronous. Only the paths from the pins to the first registers of
# board_sync are cut; the paths between the synchronizer registers remain timed.
set_false_path -from [get_ports {key_n_i[*] sw_i[*]}]

# LEDs and displays are watched by a person and have no receiving register.
set_false_path -to [get_ports {ledr_o[*] hex0_o[*] hex1_o[*] hex2_o[*] hex3_o[*] hex4_o[*] hex5_o[*]}]

# Basic realization: divisor_reg is loaded at edge A and stays stable until freq_reg takes the
# quotient at edge A + 32 (delay_count counts from 31 to 0), so the unrolled divider has 32 clocks.
# Hold is checked at the launch edge (32 - 1 = 31). The area and speed realizations have no exception.
set_multicycle_path -setup -end 32 -from [get_registers {*basic_inst|divisor_reg[*]}] -to [get_registers {*basic_inst|freq_reg[*]}]
set_multicycle_path -hold -end 31 -from [get_registers {*basic_inst|divisor_reg[*]}] -to [get_registers {*basic_inst|freq_reg[*]}]
