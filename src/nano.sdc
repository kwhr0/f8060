create_clock -name I_clk -period 37.037 [get_ports {I_clk}] -add
create_generated_clock -name clk -source [get_ports {I_clk}] -master_clock I_clk -divide_by 27 -multiply_by 39 [get_nets {clk}]
set_clock_groups -asynchronous
	-group [get_clocks {I_clk}] 
	-group [get_clocks {clk}]
