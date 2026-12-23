if {![info exists CLK_PERIOD]} {
    set CLK_PERIOD 4.0
}

set HALF_PERIOD  [expr {$CLK_PERIOD / 2.0}]
set IO_DELAY_MAX [expr {$CLK_PERIOD * 0.5}]

# Primary clock definition (250 MHz baseline at 4.0 ns)
create_clock -name clk -period $CLK_PERIOD -waveform [list 0 $HALF_PERIOD] [get_ports clk]


set_clock_uncertainty -setup 0.35 [get_clocks clk]
set_clock_uncertainty -hold  0.05 [get_clocks clk]
set_clock_transition  0.10 [get_clocks clk]

# Input and output delays (excluding clock port itself)
set_input_delay  -max $IO_DELAY_MAX -clock [get_clocks clk] \
    [remove_from_collection [all_inputs] [get_ports clk]]
set_output_delay -max $IO_DELAY_MAX -clock [get_clocks clk] [all_outputs]

set_max_area 0
