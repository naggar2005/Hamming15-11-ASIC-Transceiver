#-----------------------------------------------------------------------------
# File        : syn/cons/cons.tcl
# Description : Design constraints for Hamming (15,11) Packet Transceiver
#               Follows Lecture 04 (Synthesis) Slide 84 conventions.
#               Override CLK_PERIOD before sourcing to sweep operating frequency.
#-----------------------------------------------------------------------------

if {![info exists CLK_PERIOD]} {
    set CLK_PERIOD 4.0
}

set HALF_PERIOD  [expr {$CLK_PERIOD / 2.0}]
set IO_DELAY_MAX [expr {$CLK_PERIOD * 0.5}]

# Primary clock definition (250 MHz baseline at 4.0 ns)
create_clock -name clk -period $CLK_PERIOD -waveform [list 0 $HALF_PERIOD] [get_ports clk]

# Clock non-idealities (Lecture 04 Slides 62, 84)
set_clock_uncertainty 0.35 [get_clocks clk]
set_clock_transition  0.10 [get_clocks clk]

# Input and output delays (excluding clock port itself)
set_input_delay  -max $IO_DELAY_MAX -clock [get_clocks clk] \
    [remove_from_collection [all_inputs] [get_ports clk]]
set_output_delay -max $IO_DELAY_MAX -clock [get_clocks clk] [all_outputs]

# Optimize for minimum cell area after meeting timing (Lecture 04 Slide 60, 84)
set_max_area 0
