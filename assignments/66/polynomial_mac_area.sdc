# Timing constraints of polynomial_mac_area
#
# polynomial_mac_area is a synchronous circuit with one clock. Its inputs and outputs are
# connected to registers of other circuits, which use the same clock.
# The longest path is the shared 32-bit adder with the multiplexers on its
# inputs. It is done in one clock cycle of 20 ns, so no multicycle path is
# needed. The multiplication takes more clock cycles, but every one of them is
# a simple step.

# Real clock on the port clk_i. The period is 20 ns, because the clock is 50 MHz.
create_clock -name clk -period 20 [get_ports {clk_i}]

# Virtual clock of the external flip-flops. They launch the input data and
# capture the output data. It has no port and the same period as clk.
create_clock -name clk_virt -period 20

# Uncertainty of the clock (jitter), calculated by the tool
derive_clock_uncertainty

# Inputs. The delay is the Tco of the external flip-flop plus the delay on the
# board: 2.000 ns for the longest path (setup) and 1.500 ns for the shortest
# path (hold). The values are higher than in the lesson 13 (0.550 ns and
# 0.350 ns). They are an assumption about the external circuit, a slower
# flip-flop and a longer trace on the board. They were chosen so that the
# hold check of the inputs has a positive slack in all four timing models when
# the project is compiled with the default settings.
# The reset is synchronous, so rst_i is a normal input, not a false path.
set_input_delay -clock clk_virt -max 2.000 [get_ports {rst_i}]
set_input_delay -clock clk_virt -min 1.500 [get_ports {rst_i}]
set_input_delay -clock clk_virt -max 2.000 [get_ports {start_i}]
set_input_delay -clock clk_virt -min 1.500 [get_ports {start_i}]
set_input_delay -clock clk_virt -max 2.000 [get_ports {x_i[*]}]
set_input_delay -clock clk_virt -min 1.500 [get_ports {x_i[*]}]
set_input_delay -clock clk_virt -max 2.000 [get_ports {c_i[*]}]
set_input_delay -clock clk_virt -min 1.500 [get_ports {c_i[*]}]

# Outputs. The delay is the setup (hold) time of the external flip-flop plus
# the delay on the board, 0.550 ns for the setup and 0.350 ns for the hold.
set_output_delay -clock clk_virt -max 0.550 [get_ports {ready_o}]
set_output_delay -clock clk_virt -min 0.350 [get_ports {ready_o}]
set_output_delay -clock clk_virt -max 0.550 [get_ports {y_o[*]}]
set_output_delay -clock clk_virt -min 0.350 [get_ports {y_o[*]}]
set_output_delay -clock clk_virt -max 0.550 [get_ports {valid_o}]
set_output_delay -clock clk_virt -min 0.350 [get_ports {valid_o}]
