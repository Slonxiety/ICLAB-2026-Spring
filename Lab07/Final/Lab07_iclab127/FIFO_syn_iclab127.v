module FIFO_syn #(parameter WIDTH=32, parameter WORDS=64) (
    wclk,//clk2
    rclk,//clk1
    rst_n,
    winc,
    wdata,
    wfull,
    rinc,
    rdata,
    rempty,

    flag_fifo_to_clkw,
    flag_clkw_to_fifo,

    flag_fifo_to_clkr,
	flag_clkr_to_fifo
);

input wclk, rclk;
input rst_n;
input winc;
input [WIDTH-1:0] wdata;
output reg wfull;
input rinc;
output reg [WIDTH-1:0] rdata;
output reg rempty;

// You can change the input / output of the custom flag ports
output  flag_fifo_to_clkw;
input flag_clkw_to_fifo;

output flag_fifo_to_clkr; // represent rvalid
input flag_clkr_to_fifo;

wire [WIDTH-1:0] rdata_q;

// Remember: 
//   wptr and rptr should be gray coded
//   Don't modify the signal name
reg [$clog2(WORDS):0] wptr, wptr_d;
reg [$clog2(WORDS):0] rptr, rptr_d;

wire [$clog2(WORDS):0] w_rptr;
wire [$clog2(WORDS):0] r_wptr;

// Write clock domain
reg [$clog2(WORDS):0] wptr_bin;
wire wfull_d;

// Read clock domain
reg [$clog2(WORDS):0] rptr_bin;
wire rempty_d;

reg ren, rvalid;

integer i;

//
// Cross clock domain
//

NDFF_BUS_syn #(.WIDTH($clog2(WORDS) + 1)) u_NDFF_BUS_syn_wptr ( .D(wptr), .Q(r_wptr), .clk(rclk), .rst_n(rst_n) );
NDFF_BUS_syn #(.WIDTH($clog2(WORDS) + 1)) u_NDFF_BUS_syn_rptr ( .D(rptr), .Q(w_rptr), .clk(wclk), .rst_n(rst_n) );

//
// Write clock domain
//

wire handshake_w = (winc && !wfull);

always @(*) begin
    wptr_bin[$clog2(WORDS)] = wptr[$clog2(WORDS)];
    for (i = $clog2(WORDS) - 1; i >= 0; i = i - 1) wptr_bin[i] = wptr_bin[i + 1] ^ wptr[i];

    wptr_d = wptr;
    if (handshake_w) begin
        wptr_d = (wptr_bin + 1'b1) ^ ((wptr_bin + 1'b1) >> 1);
    end
end

// binary: {!MSB, Rest}, gray code = binary xor (binary >> 1) -> thus {~2MSB, Rest}
assign wfull_d = (wptr_d == {~w_rptr[$clog2(WORDS):$clog2(WORDS)-1], w_rptr[$clog2(WORDS)-2:0]});

always @(posedge wclk, negedge rst_n) begin
    if (!rst_n) begin
        wptr  <= 0;
        wfull <= 0;
    end
    else begin
        wptr  <= wptr_d;
        wfull <= wfull_d;
    end
end

//
// Read clock domain
//

wire handshake_r = (rinc && !rempty);

always @(*) begin
    rptr_bin[$clog2(WORDS)] = rptr[$clog2(WORDS)];
    for (i = $clog2(WORDS) - 1; i >= 0; i = i - 1) rptr_bin[i] = rptr_bin[i + 1] ^ rptr[i];

    rptr_d = rptr;
    if (handshake_r) begin
        rptr_d = (rptr_bin + 1'b1) ^ ((rptr_bin + 1'b1) >> 1);
    end
end

assign rempty_d = (rptr_d == r_wptr);


always @(posedge rclk, negedge rst_n) begin
    if (!rst_n) begin
        rptr   <= 0;
        rempty <= 1;
    end
    else begin
        rptr   <= rptr_d;
        rempty <= rempty_d;
    end
end

assign flag_fifo_to_clkr = rvalid;

// rdata
//  Add one more register stage to rdata
always @(posedge rclk, negedge rst_n) begin
    if (!rst_n) begin
        ren    <= 0;
        rvalid <= 0;

        rdata <= 0;
    end
    else begin
        ren    <= handshake_r;
        rvalid <= ren;

		if (ren) begin
			rdata <= rdata_q;
		end
        //else begin
        //    rdata <= 0;
        //end
    end
end


DUAL_64X32X1BM1 u_dual_sram (
    // Write side
    .CKA (wclk),
    .WEAN(!handshake_w),
    //.CSA (1'b1),
    .CSA (1'b1),
    .OEA (1'b1),

    .A0(wptr_bin[0]),
    .A1(wptr_bin[1]),
    .A2(wptr_bin[2]),
    .A3(wptr_bin[3]),
    .A4(wptr_bin[4]),
    .A5(wptr_bin[5]),

    .DIA0 (wdata[ 0]),
    .DIA1 (wdata[ 1]),
    .DIA2 (wdata[ 2]),
    .DIA3 (wdata[ 3]),
    .DIA4 (wdata[ 4]),
    .DIA5 (wdata[ 5]),
    .DIA6 (wdata[ 6]),
    .DIA7 (wdata[ 7]),
    .DIA8 (wdata[ 8]),
    .DIA9 (wdata[ 9]),
    .DIA10(wdata[10]),
    .DIA11(wdata[11]),
    .DIA12(wdata[12]),
    .DIA13(wdata[13]),
    .DIA14(wdata[14]),
    .DIA15(wdata[15]),
    .DIA16(wdata[16]),
    .DIA17(wdata[17]),
    .DIA18(wdata[18]),
    .DIA19(wdata[19]),
    .DIA20(wdata[20]),
    .DIA21(wdata[21]),
    .DIA22(wdata[22]),
    .DIA23(wdata[23]),
    .DIA24(wdata[24]),
    .DIA25(wdata[25]),
    .DIA26(wdata[26]),
    .DIA27(wdata[27]),
    .DIA28(wdata[28]),
    .DIA29(wdata[29]),
    .DIA30(wdata[30]),
    .DIA31(wdata[31]),

    .DOA0 (),
    .DOA1 (),
    .DOA2 (),
    .DOA3 (),
    .DOA4 (),
    .DOA5 (),
    .DOA6 (),
    .DOA7 (),
    .DOA8 (),
    .DOA9 (),
    .DOA10(),
    .DOA11(),
    .DOA12(),
    .DOA13(),
    .DOA14(),
    .DOA15(),
    .DOA16(),
    .DOA17(),
    .DOA18(),
    .DOA19(),
    .DOA20(),
    .DOA21(),
    .DOA22(),
    .DOA23(),
    .DOA24(),
    .DOA25(),
    .DOA26(),
    .DOA27(),
    .DOA28(),
    .DOA29(),
    .DOA30(),
    .DOA31(),

    // Read side
    .CKB (rclk),
    .WEBN(1'b1),
    //.CSB (1'b1),
    .CSB (handshake_r),
    .OEB (1'b1),

    .B0(rptr_bin[0]),
    .B1(rptr_bin[1]),
    .B2(rptr_bin[2]),
    .B3(rptr_bin[3]),
    .B4(rptr_bin[4]),
    .B5(rptr_bin[5]),
    
    .DIB0 (1'b0),
    .DIB1 (1'b0),
    .DIB2 (1'b0),
    .DIB3 (1'b0),
    .DIB4 (1'b0),
    .DIB5 (1'b0),
    .DIB6 (1'b0),
    .DIB7 (1'b0),
    .DIB8 (1'b0),
    .DIB9 (1'b0),
    .DIB10(1'b0),
    .DIB11(1'b0),
    .DIB12(1'b0),
    .DIB13(1'b0),
    .DIB14(1'b0),
    .DIB15(1'b0),
    .DIB16(1'b0),
    .DIB17(1'b0),
    .DIB18(1'b0),
    .DIB19(1'b0),
    .DIB20(1'b0),
    .DIB21(1'b0),
    .DIB22(1'b0),
    .DIB23(1'b0),
    .DIB24(1'b0),
    .DIB25(1'b0),
    .DIB26(1'b0),
    .DIB27(1'b0),
    .DIB28(1'b0),
    .DIB29(1'b0),
    .DIB30(1'b0),
    .DIB31(1'b0),

    .DOB0 (rdata_q[ 0]),
    .DOB1 (rdata_q[ 1]),
    .DOB2 (rdata_q[ 2]),
    .DOB3 (rdata_q[ 3]),
    .DOB4 (rdata_q[ 4]),
    .DOB5 (rdata_q[ 5]),
    .DOB6 (rdata_q[ 6]),
    .DOB7 (rdata_q[ 7]),
    .DOB8 (rdata_q[ 8]),
    .DOB9 (rdata_q[ 9]),
    .DOB10(rdata_q[10]),
    .DOB11(rdata_q[11]),
    .DOB12(rdata_q[12]),
    .DOB13(rdata_q[13]),
    .DOB14(rdata_q[14]),
    .DOB15(rdata_q[15]),
    .DOB16(rdata_q[16]),
    .DOB17(rdata_q[17]),
    .DOB18(rdata_q[18]),
    .DOB19(rdata_q[19]),
    .DOB20(rdata_q[20]),
    .DOB21(rdata_q[21]),
    .DOB22(rdata_q[22]),
    .DOB23(rdata_q[23]),
    .DOB24(rdata_q[24]),
    .DOB25(rdata_q[25]),
    .DOB26(rdata_q[26]),
    .DOB27(rdata_q[27]),
    .DOB28(rdata_q[28]),
    .DOB29(rdata_q[29]),
    .DOB30(rdata_q[30]),
    .DOB31(rdata_q[31])
);

endmodule




