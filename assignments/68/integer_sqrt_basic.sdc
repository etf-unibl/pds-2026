# -----------------------------------------------------------------------------
# Timing constraints for integer_sqrt_basic (DE1-SoC, 5CSEMA5F31C6)
# -----------------------------------------------------------------------------

# Clock: the design runs with the 50 MHz clock of the DE1-SoC board
# (CLOCK_50), period 20 ns. Without this constraint the Timing Analyzer
# assumes 1 GHz and reports false failures.
create_clock -name clk_i -period 20.000 [get_ports {clk_i}]

# Virtual clock: the clock of the registers outside this entity that drive
# its inputs and sample its outputs (on the board: board_sync and the output
# registers of the top-level). It has no port in this design, it is the same
# 50 MHz clock, and the input and output delays below are given relative to
# it. Using a separate virtual clock keeps the I/O constraints independent of
# the clock pin delay inside this design.
create_clock -name clk_virt -period 20.000

# Clock uncertainty (jitter, PLL and clock network) computed by Quartus.
derive_clock_uncertainty

# Input delays: the inputs come from registers clocked by the same clock.
# -max 2.0 ns: Tco of the source register plus routing delay outside this
#              entity (worst case), leaves 18 ns for the paths inside.
# -min 1.0 ns: the shortest possible delay of the source, used for the hold
#              check of the input registers. On the board the inputs are
#              driven by registers inside the same FPGA, with the same
#              50 MHz clock (board_sync and the operand registers of the
#              top-level): their clock-to-output delay plus the shortest
#              on-chip route is at least 1 ns, even before the clock
#              network delay of the source register (about 4 ns), which the
#              virtual clock does not include. A smaller value (0.5 ns was
#              tried first) is more pessimistic than any real source; it
#              gave a hold violation of -0.022 ns on x_i -> x_reg in the
#              build of integer_sqrt_area. The same value is used for all
#              three realizations, because they have the same ports and the
#              same environment on the board.
# rst_i is a synchronous reset (sampled on the clock edge), so it is a normal
# synchronous input and is constrained like the data inputs.
set_input_delay -clock clk_virt -max 2.000 [get_ports {rst_i start_i x_i[*]}]
set_input_delay -clock clk_virt -min 1.000 [get_ports {rst_i start_i x_i[*]}]

# Output delays: the outputs are sampled by registers clocked by the same
# clock.
# -max 2.0 ns: routing delay to the destination register plus its Tsetup.
# -min 0.0 ns: the destination register needs no extra hold margin.
set_output_delay -clock clk_virt -max 2.000 [get_ports {ready_o valid_o root_o[*]}]
set_output_delay -clock clk_virt -min 0.000 [get_ports {ready_o valid_o root_o[*]}]
