module Handshake_syn #(parameter WIDTH=8) (
    sclk,
    dclk,
    rst_n,
    sready,
    din,
    dbusy,
    sidle,
    dvalid,
    dout,

    flag_handshake_to_clk1,
    flag_clk1_to_handshake,

    flag_handshake_to_clk2,
    flag_clk2_to_handshake
);

input sclk, dclk;
input rst_n;
input sready;
input [WIDTH-1:0] din;
input dbusy;
output sidle;
output reg dvalid;
output reg [WIDTH-1:0] dout;

// You can change the input / output of the custom flag ports
output reg flag_handshake_to_clk1;
input flag_clk1_to_handshake;

output flag_handshake_to_clk2;
input flag_clk2_to_handshake;

// Remember:
//   Don't modify the signal name
reg sreq;
wire dreq;
reg dack;
wire sack;

// Data
reg sbusy, sbusy_d;

reg  [WIDTH-1:0] data;
wire [WIDTH-1:0] data_d;

//
// Cross Clock Domain
//

NDFF_syn u_NDFF_syn_req ( .D(sreq), .Q(dreq), .clk(dclk), .rst_n(rst_n));
NDFF_syn u_NDFF_syn_ack ( .D(dack), .Q(sack), .clk(sclk), .rst_n(rst_n));

//
// Source Clock Domain
//

assign sidle = (sreq == sack) && sbusy;
wire handshake_in = (!sbusy && sready);

wire   sreq_d = handshake_in? ~sreq : sreq;
assign data_d = handshake_in? din : data;

assign sbusy_d = !sidle && sready;

always @(posedge sclk, negedge rst_n) begin
    if (!rst_n) begin
        sreq <= 0;
        data <= 0;

        sbusy <= 0;
    end
    else begin
        sreq <= sreq_d;
        data <= data_d;

        sbusy <= sbusy_d;
    end
end

//
// Destination Clock Domain
//

wire             dvalid_d = (dreq != dack) && !dbusy;
wire [WIDTH-1:0] dout_d   = dvalid_d? data : 0;

wire  dack_d = dvalid_d? ~dack : dack;

always @(posedge dclk, negedge rst_n) begin
    if (!rst_n) begin
        dack <= 0;

        dvalid <= 0;
        dout   <= 0;
    end
    else begin
        dack <= dack_d;

        dvalid <= dvalid_d;
        dout   <= dout_d;
    end
end

endmodule