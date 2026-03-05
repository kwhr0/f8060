//`define PLLCLK

module top(I_clk, scl, sda);
input I_clk;
output scl, sda;

`ifdef PLLCLK
localparam SYSCLK = 39000000;
pll pll(.clkin(I_clk), .clkout(clk), .lock(lock));
reg [17:0] lockcnt = 0;
assign rst_n = lockcnt[17]; // >2mS
always @(posedge clk)
	if (~lock) lockcnt <= 0;
	else if (~rst_n) lockcnt <= lockcnt + 1'b1;
`else
localparam SYSCLK = 1080000;
wire rst_n = 1'b1;
CLKDIV clkdiv(.RESETN(rst_n), .CALIB(1'b0), .HCLKIN(I_clk), .CLKOUT(clk1));
defparam clkdiv.DIV_MODE = "5";
defparam clkdiv.GSREN = "false";
CLKDIV clkdiv2(.RESETN(rst_n), .CALIB(1'b0), .HCLKIN(clk1), .CLKOUT(clk));
defparam clkdiv2.DIV_MODE = "5";
defparam clkdiv2.GSREN = "false";
`endif

wire [2:0] f;
wire [7:0] nibl_out, term_out;
reg getc_valid = 0, putc_valid = 0;
reg [7:0] getc_data, putc_data;

f8060 #(.NIBL(1)) scmp_nibl(.clk(clk), .reset(~rst_n),
	.sa(putc_valid), .sb(~getc_valid), .f(),
	.iord(nibl_rd), .iowr(nibl_wr), .port(),
	.data_in(getc_data), .data_out(nibl_out));

f8060 scmp_term(.clk(clk), .reset(~rst_n),
	.sa(getc_valid), .sb(putc_valid), .f(f),
	.iord(term_rd), .iowr(term_wr), .port(port),
	.data_in(port ? { 7'b0, i2c_busy } : putc_data),
	.data_out(term_out));

i2c #(.CLK(SYSCLK)) i2c(.clk(clk), .data({ f[0], term_out }),
	.wr(term_wr & ~port), .scl(scl), .sda(sda), .busy(i2c_busy));

always @(posedge clk) begin
	if (term_wr & port) begin
		getc_data <= term_out;
		getc_valid <= 1;
	end
	else if (nibl_rd) begin
		getc_valid <= 0;
	end
	if (nibl_wr) begin
		putc_data <= nibl_out;
		putc_valid <= 1;
	end
	else if (term_rd & ~port) begin
		putc_valid <= 0;
	end
end

endmodule
