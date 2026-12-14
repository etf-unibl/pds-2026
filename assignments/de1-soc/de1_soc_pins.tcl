# Pin assignments of the DE1-SoC board (Cyclone V 5CSEMA5F31C6) for the top-level
# entity <core>_board of assignment 4. Source: DE1_SoC_pin_assigments.csv on the main
# branch (video-tutorials/part-2/video-tutorial-07) and the DE1-SoC user manual.
# All pins use the 3.3-V LVTTL standard (outputs: 8 mA, slow slew rate). Keys and display
# segments are active low.
#
# Ports of <core>_board:
#   clk_i                  CLOCK_50 (50 MHz)
#   key_n_i(3 downto 0)    KEY3-KEY0
#   sw_i(9 downto 0)       SW9-SW0
#   ledr_o(9 downto 0)     LEDR9-LEDR0
#   hex0_o..hex5_o(6:0)    HEX0-HEX5, bit 0 = segment a, bit 6 = segment g

set_location_assignment PIN_AF14 -to clk_i
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to clk_i

set_location_assignment PIN_AA14 -to {key_n_i[0]}
set_location_assignment PIN_AA15 -to {key_n_i[1]}
set_location_assignment PIN_W15 -to {key_n_i[2]}
set_location_assignment PIN_Y16 -to {key_n_i[3]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {key_n_i[*]}

set_location_assignment PIN_AB12 -to {sw_i[0]}
set_location_assignment PIN_AC12 -to {sw_i[1]}
set_location_assignment PIN_AF9 -to {sw_i[2]}
set_location_assignment PIN_AF10 -to {sw_i[3]}
set_location_assignment PIN_AD11 -to {sw_i[4]}
set_location_assignment PIN_AD12 -to {sw_i[5]}
set_location_assignment PIN_AE11 -to {sw_i[6]}
set_location_assignment PIN_AC9 -to {sw_i[7]}
set_location_assignment PIN_AD10 -to {sw_i[8]}
set_location_assignment PIN_AE12 -to {sw_i[9]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {sw_i[*]}

set_location_assignment PIN_V16 -to {ledr_o[0]}
set_location_assignment PIN_W16 -to {ledr_o[1]}
set_location_assignment PIN_V17 -to {ledr_o[2]}
set_location_assignment PIN_V18 -to {ledr_o[3]}
set_location_assignment PIN_W17 -to {ledr_o[4]}
set_location_assignment PIN_W19 -to {ledr_o[5]}
set_location_assignment PIN_Y19 -to {ledr_o[6]}
set_location_assignment PIN_W20 -to {ledr_o[7]}
set_location_assignment PIN_W21 -to {ledr_o[8]}
set_location_assignment PIN_Y21 -to {ledr_o[9]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {ledr_o[*]}
set_instance_assignment -name CURRENT_STRENGTH_NEW 8MA -to {ledr_o[*]}
set_instance_assignment -name SLEW_RATE 1 -to {ledr_o[*]}

set_location_assignment PIN_AE26 -to {hex0_o[0]}
set_location_assignment PIN_AE27 -to {hex0_o[1]}
set_location_assignment PIN_AE28 -to {hex0_o[2]}
set_location_assignment PIN_AG27 -to {hex0_o[3]}
set_location_assignment PIN_AF28 -to {hex0_o[4]}
set_location_assignment PIN_AG28 -to {hex0_o[5]}
set_location_assignment PIN_AH28 -to {hex0_o[6]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {hex0_o[*]}
set_instance_assignment -name CURRENT_STRENGTH_NEW 8MA -to {hex0_o[*]}
set_instance_assignment -name SLEW_RATE 1 -to {hex0_o[*]}

set_location_assignment PIN_AJ29 -to {hex1_o[0]}
set_location_assignment PIN_AH29 -to {hex1_o[1]}
set_location_assignment PIN_AH30 -to {hex1_o[2]}
set_location_assignment PIN_AG30 -to {hex1_o[3]}
set_location_assignment PIN_AF29 -to {hex1_o[4]}
set_location_assignment PIN_AF30 -to {hex1_o[5]}
set_location_assignment PIN_AD27 -to {hex1_o[6]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {hex1_o[*]}
set_instance_assignment -name CURRENT_STRENGTH_NEW 8MA -to {hex1_o[*]}
set_instance_assignment -name SLEW_RATE 1 -to {hex1_o[*]}

set_location_assignment PIN_AB23 -to {hex2_o[0]}
set_location_assignment PIN_AE29 -to {hex2_o[1]}
set_location_assignment PIN_AD29 -to {hex2_o[2]}
set_location_assignment PIN_AC28 -to {hex2_o[3]}
set_location_assignment PIN_AD30 -to {hex2_o[4]}
set_location_assignment PIN_AC29 -to {hex2_o[5]}
set_location_assignment PIN_AC30 -to {hex2_o[6]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {hex2_o[*]}
set_instance_assignment -name CURRENT_STRENGTH_NEW 8MA -to {hex2_o[*]}
set_instance_assignment -name SLEW_RATE 1 -to {hex2_o[*]}

set_location_assignment PIN_AD26 -to {hex3_o[0]}
set_location_assignment PIN_AC27 -to {hex3_o[1]}
set_location_assignment PIN_AD25 -to {hex3_o[2]}
set_location_assignment PIN_AC25 -to {hex3_o[3]}
set_location_assignment PIN_AB28 -to {hex3_o[4]}
set_location_assignment PIN_AB25 -to {hex3_o[5]}
set_location_assignment PIN_AB22 -to {hex3_o[6]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {hex3_o[*]}
set_instance_assignment -name CURRENT_STRENGTH_NEW 8MA -to {hex3_o[*]}
set_instance_assignment -name SLEW_RATE 1 -to {hex3_o[*]}

set_location_assignment PIN_AA24 -to {hex4_o[0]}
set_location_assignment PIN_Y23 -to {hex4_o[1]}
set_location_assignment PIN_Y24 -to {hex4_o[2]}
set_location_assignment PIN_W22 -to {hex4_o[3]}
set_location_assignment PIN_W24 -to {hex4_o[4]}
set_location_assignment PIN_V23 -to {hex4_o[5]}
set_location_assignment PIN_W25 -to {hex4_o[6]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {hex4_o[*]}
set_instance_assignment -name CURRENT_STRENGTH_NEW 8MA -to {hex4_o[*]}
set_instance_assignment -name SLEW_RATE 1 -to {hex4_o[*]}

set_location_assignment PIN_V25 -to {hex5_o[0]}
set_location_assignment PIN_AA28 -to {hex5_o[1]}
set_location_assignment PIN_Y27 -to {hex5_o[2]}
set_location_assignment PIN_AB27 -to {hex5_o[3]}
set_location_assignment PIN_AB26 -to {hex5_o[4]}
set_location_assignment PIN_AA26 -to {hex5_o[5]}
set_location_assignment PIN_AA25 -to {hex5_o[6]}
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {hex5_o[*]}
set_instance_assignment -name CURRENT_STRENGTH_NEW 8MA -to {hex5_o[*]}
set_instance_assignment -name SLEW_RATE 1 -to {hex5_o[*]}
