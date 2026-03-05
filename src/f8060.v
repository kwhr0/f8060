// f8060
// Copyright 2026 © Yasuo Kuwahara

// MIT License

// not implemented: interrupt,DMA
// not implemented: DAD,DAI,DAE,SIO,HALT,IEN,DINT,DLY

module f8060 #(parameter NIBL = 0)
	(clk, reset, iord, iowr, port, data_in, data_out, sa, sb, f);
input clk, reset, sa, sb;
input [7:0] data_in;
output iord, iowr, port;
output [7:0] data_out;
output [2:0] f;

reg [7:0] ac, e;
reg [2:0] f;
reg cy = 0, ov = 0;

// STATE

localparam F = 0;
localparam I = 1;
localparam E = 2;

reg [2:0] s = 0;
always @(posedge clk)
	if (reset) s <= 0;
	else s <= { s[1] | ~second & s[0], second & s[0], s[2] | ~|s };

// DECODE

reg [7:0] ir;
always @(posedge clk)
	if (s[F]) ir <= dout;
wire [7:0] i = s[I] | s[E] ? ir : dout;
wire j = i[7:4] == 4'b1001;
wire incdec = i[7:5] == 3'b101 & i[3];
wire st = i[7:3] == 5'b11001;
wire xpa = i[7:3] == 5'b00110;
wire shift = i[7:2] == 6'b000111;
wire xppc = i[7:2] == 6'b001111;
wire xae = i == 8'h01;
wire csa = i == 8'h06;
wire cas = i == 8'h07;
wire second = &i[7:6] & i[2:0] != 3'b100 | j | xppc | incdec;
wire _inout = i[7:2] == 6'b001000; // extend
wire _in = _inout & i[0];
wire _out = _inout & ~i[0];

// REGISTER

reg [7:0] rl[0:3], ru[0:3];
integer c;
initial for (c = 0; c <= 3; c = c + 1) begin
	ru[c] = 0;
	rl[c] = 0;
end
wire [1:0] rnum = s[F] & (xpa | xppc) | s[I] & ~xppc ? i[1:0] : 0;
wire [1:0] wnum = j ? 0 : rnum;
wire cond_ok = ~(i[3] ? i[2] ^ |ac : i[2] & ac[7]);
wire ld_rin = ~s[I] | (|i[6:5] ? i[2:0] >= 5 : cond_ok) | xppc;
wire xpal = s[F] & xpa & ~i[2];
wire xpah = s[F] & xpa &  i[2];
always @(posedge clk)
	if (~reset | |s) begin
		if (ld_rin | xpal) rl[wnum] <= xpal ? ac : rin[7:0];
		if (ld_rin | xpah) ru[wnum] <= xpah ? ac : rin[15:8];
	end
wire [7:0] reg_l = rl[rnum], reg_u = ru[rnum];
wire [7:0] ofs = dout == 'h80 ? e : dout;
wire preinc = ~(s[F] & ~i[7] | s[I]);
wire [11:0] adr_add_b = s[I] ? { {4{ ofs[7] }}, ofs } : 0;
wire [11:0] adr_add_y = { reg_u[3:0], reg_l } + adr_add_b + preinc;
wire [15:0] rin = (s[F] | s[I]) & xppc ? wadr : { reg_u[7:4], adr_add_y };

// MEMORY

reg [15:0] wadr;
reg [7:0] dout;
wire post = s[I] & i[2] & |i[1:0] & ~ofs[7];
wire [15:0] radr = post ? { reg_u, reg_l } : { reg_u[7:4], adr_add_y };
wire [15:0] memw_lut = 16'h01f0;
wire write = s[E] & i[7] & i[3] & memw_lut[{ i[6:4], i[2:0] == 3'b100 }];
reg [7:0] ram2[0:'h7ff];
generate
if (NIBL) begin
	reg [7:0] ram4[0:'hfff];
	initial $readmemh("nibl.mem", ram4);
	always @(posedge clk) begin
		wadr <= radr;
		if (write)
			if (wadr <= 'hfff) ram4[wadr[11:0]] <= alu_y;
			else if (wadr <= 'h17ff) ram2[wadr[10:0]] <= alu_y;
		dout <= radr <= 'hfff ? ram4[radr[11:0]] :
			radr <= 'h17ff ? ram2[radr[10:0]] : 8'hff;
	end
end
else begin
	initial $readmemh("ram.mem", ram2);
	always @(posedge clk) begin
		wadr <= radr;
		if (write)
			if (wadr <= 'h7ff) ram2[wadr[10:0]] <= alu_y;
		dout <= radr <= 'h7ff ? ram2[radr[10:0]] : 8'hff;
	end
end
endgenerate
assign data_out = ac;
assign iowr = s[E] & _out;
assign iord = s[E] & _in;
assign port = i[1];

// DATA

wire [7:0] b = i[7] ? dout : e;
wire [7:0] logic_y = i[5] ? ac ^ b : i[4] ? i[3] ? ac | b : ac & b : b;
wire inc = incdec & ~i[4], dec = incdec & i[4];
wire [7:0] add_a = ac & {8{ ~inc }} | {8{ dec }};
wire [7:0] add_b = (b ^ {8{ &i[6:3] }}) & {8{ ~st }};
wire [8:0] add_y = add_a + add_b + (cy & ~st & ~dec | inc);
wire [7:0] s_y = i[3] ? { i[0] ? cy : ac[0] & i[1], ac[7:1] } :
	{ cy, ov, sb, sa, 1'b0, f };
wire [7:0] wadr_y = i[2] ? wadr[15:8] : wadr[7:0];
wire [7:0] alu_y = |i[7:6] | xae ?
	i[5] & (~i[6] | i[4]) | st ? add_y[7:0] : logic_y :
	i[5] ? wadr_y : s_y;

wire update_ac = xae | csa | shift | xpa | incdec | _in |
	i[6] & (~i[3] | |i[5:4]) & (i[7] | ~|i[2:0]);
wire ov_d = (add_y[7] & ~ac[7] & ~add_b[7]) | (~add_y[7] & ac[7] & add_b[7]);
always @(posedge clk) if (s[E]) begin
	if (update_ac) ac <= _in ? data_in : alu_y;
	if (i == 8'h1f | &i[6:4] & (i[7] | ~|i[2:0]))
		cy <= i[5] ? add_y[8] : ac[0];
	if (i[7:1] == 7'b0000001) cy <= i[0];
	if (&i[7:4]) ov <= ov_d;
	if (cas) begin
		cy <= ac[7];
		ov <= ac[6];
		f <= ac[2:0];
	end
	if (xae) e <= ac;
end


wire [15:0] r0 = { ru[0], rl[0] };
wire [15:0] r1 = { ru[1], rl[1] };
wire [15:0] r2 = { ru[2], rl[2] };
wire [15:0] r3 = { ru[3], rl[3] };
wire [7:0] sch = write ? "S" : " ";
wire [7:0] cch = cy ? "C" : "-";
wire [7:0] vch = ov ? "V" : "-";
initial $monitor("%x %x %x %x %x %x %x %x %c%c %c %x %x  %x",
	s, dout, r0, r1, r2, r3, ac, e, cch, vch, sch, wadr, alu_y, _in);
endmodule
