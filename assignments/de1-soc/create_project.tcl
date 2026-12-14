# Creates a Quartus project for the DE1-SoC board (Cyclone V 5CSEMA5F31C6) from the files of an
# assignment-4 task. Run it from the task folder assignments/<N>:
#
#   quartus_sh -t ../de1-soc/create_project.tcl <top> [-sdc <file>] [-logic] [-compile]
#
#   <top>      top-level entity: a variant (e.g. nonrestoring_divider_speed) or the board top
#              level (<core>_board)
#   -sdc       timing constraints (default: <top>.sdc in the task folder, if it exists)
#   -logic     DSP Block Balancing = Logic Elements (multipliers in logic instead of DSP blocks)
#   -compile   also run the full compilation (synthesis, fitter, assembler, timing analysis)
#
# The project is created in assignments/<N>/quartus/<top> (or <top>_logic) and is not committed.
# It contains every .vhd file of the task folder except the testbenches (*_tb.vhd); for a board
# top level (<core>_board) also the modules of this folder and the pin assignments
# (de1_soc_pins.tcl).

package require ::quartus::project
package require ::quartus::flow

set usage "usage: quartus_sh -t ../de1-soc/create_project.tcl <top> \[-sdc <file>\] \[-logic\] \[-compile\]"
if {[llength $quartus(args)] < 1} {
  puts $usage
  exit 1
}

set top [lindex $quartus(args) 0]
set sdc "$top.sdc"
set logic 0
set compile 0
for {set i 1} {$i < [llength $quartus(args)]} {incr i} {
  set a [lindex $quartus(args) $i]
  switch -- $a {
    -sdc {
      incr i
      set sdc [lindex $quartus(args) $i]
    }
    -logic { set logic 1 }
    -compile { set compile 1 }
    default {
      puts "unknown option: $a"
      puts $usage
      exit 1
    }
  }
}

set task_dir [pwd]
set harness_dir [file dirname [file normalize [info script]]]
set name $top
if {$logic} { append name "_logic" }
set project_dir [file join $task_dir quartus $name]
file mkdir $project_dir
cd $project_dir

project_new $name -overwrite

set_global_assignment -name FAMILY "Cyclone V"
set_global_assignment -name DEVICE 5CSEMA5F31C6
set_global_assignment -name TOP_LEVEL_ENTITY $top
set_global_assignment -name VHDL_INPUT_VERSION VHDL_2008
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files
# Chains of registers fed by an asynchronous signal (an input port with no timing relation to the
# clock) are treated as synchronizers, so the Timing Analyzer reports their MTBF (Report Metastability)
set_global_assignment -name SYNCHRONIZER_IDENTIFICATION "FORCED IF ASYNCHRONOUS"
if {$logic} {
  set_global_assignment -name DSP_BLOCK_BALANCING "LOGIC ELEMENTS"
}

set files 0
foreach f [lsort [glob -nocomplain -directory $task_dir *.vhd]] {
  if {![string match "*_tb.vhd" $f]} {
    set_global_assignment -name VHDL_FILE $f
    incr files
  }
}
if {$files == 0} {
  puts "no .vhd files in $task_dir"
  project_close
  exit 1
}

if {[string match "*_board" $top]} {
  foreach f [lsort [glob -nocomplain -directory $harness_dir *.vhd]] {
    set_global_assignment -name VHDL_FILE $f
  }
  source [file join $harness_dir de1_soc_pins.tcl]
}

set sdc_path [file join $task_dir $sdc]
if {[file exists $sdc_path]} {
  set_global_assignment -name SDC_FILE $sdc_path
} else {
  puts "Warning: $sdc_path does not exist; the project has no timing constraints"
}

export_assignments
puts "Project $name created in $project_dir"

if {$compile} {
  if {[catch {execute_flow -compile} result]} {
    puts "Compilation failed: $result"
    project_close
    exit 1
  }
  puts "Compilation finished: reports in [file join $project_dir output_files]"
}

project_close
