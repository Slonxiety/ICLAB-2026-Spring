module CLK_1_MODULE (
	input               clk, 
    input               rst_n,
    input               in_mode_valid,
    input       	    in_mode,
	
    input               in_valid,
    input       [1:0]   in_bank,
    input       [5:0]   in_src_row,

    output reg          out_valid,
    output reg  [63:0]  out_data,

	input out_idle,
	output reg handshake_sready,
	output reg [8:0] handshake_din,
	// You can use the the custom flag ports for your design
	input  flag_handshake_to_clk1,
	output flag_clk1_to_handshake,

	input fifo_empty,
	input [31:0] fifo_rdata,
	output fifo_rinc,
	// You can use the the custom flag ports for your design
	output flag_clk1_to_fifo,
	input flag_fifo_to_clk1

);

// Input
reg  mode;
wire mode_d = (in_mode_valid)? in_mode : mode;

wire       q_in_top_valid;
wire [8:0] q_in_top;

// Output
reg        out_buf_valid;
reg [31:0] out_buf;

//
// Input
//

wire handshake_hs_sync = (out_idle && handshake_sready);

always @(*) begin
    handshake_sready = q_in_top_valid;
    handshake_din    = q_in_top;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        mode <= 0;
    end
    else begin
        mode <= mode_d;
    end
end

Queue #(.DATA_WIDTH(9), .SIZE(4)) u_Queue(
    .clk           (clk                         ),
    .rst_n         (rst_n                       ),
    .pop           (handshake_hs_sync           ),
    .in_data_valid (in_valid                    ),
    .in_data       ({mode, in_bank, in_src_row} ),
    .full          (                            ),
    .full_d        (                            ),
    .top_valid     (q_in_top_valid              ),
    .top           (q_in_top                    )
);

//
// Output
//

assign fifo_rinc = !fifo_empty;

wire        sipo_out_valid;
wire [63:0] sipo_out_data;

SIPO u_SIPO(
    .clk       (clk                ),
    .rst_n     (rst_n              ),
    .in_valid  (flag_fifo_to_clk1  ),
    .in_data   (fifo_rdata         ),
    .out_valid (sipo_out_valid     ),
    .out_data  (sipo_out_data      )
);

always @(*) begin
    out_valid = sipo_out_valid;
    out_data  = sipo_out_data;
end

endmodule

module CLK_2_MODULE (
    clk,
    rst_n,
    
	//INPUT
	busy,
    in_valid,
    in_data,
	flag_handshake_to_clk2,
    flag_clk2_to_handshake,

	//OUTPUT
    out_fifo_full,
    out_valid,
    out_data,
    flag_fifo_to_clk2,
    flag_clk2_to_fifo,

	//AR
    ar_fifo_full,
    ar_out_valid,
    ar_out_data,
    ar_flag_fifo_to_wclk,
    ar_flag_wclk_to_fifo,

    //R
	r_fifo_empty,
    r_fifo_rdata,
    r_fifo_rinc,
    r_flag_fifo_to_rclk,
    r_flag_rclk_to_fifo,

	ar_addr, 
    ar_valid, 
    ar_ready,
    r_data,  
    // r_resp, 
    r_valid, 
    r_ready
);
input clk;
input rst_n;

output  busy;
input in_valid;
input [8:0] in_data;
input  flag_handshake_to_clk2;
output flag_clk2_to_handshake;

input out_fifo_full;
output reg out_valid;
output reg [31:0] out_data;
input  flag_fifo_to_clk2;
output flag_clk2_to_fifo;

//AR
input    	ar_fifo_full;
output reg  ar_out_valid;
output reg [31:0]    ar_out_data;
input    	ar_flag_fifo_to_wclk;
output    	ar_flag_wclk_to_fifo;

//R
input	r_fifo_empty;
input [31:0]   r_fifo_rdata;
output    r_fifo_rinc;
input    r_flag_fifo_to_rclk;
output    r_flag_rclk_to_fifo;

output   [31:0]  ar_addr;
output           ar_valid; 
output           ar_ready;
output reg  [63:0]  r_data;  
// input       [1:0]   r_resp; 
output reg       r_valid; 
output           r_ready;

// mode
reg mode;

// R counter queue
reg [2:0] q_r_count, q_r_count_d;

// Input
wire       q_in_pop;
wire       q_in_top_valid;
wire [8:0] q_in_top;

// Output
wire        piso_valid;
wire [63:0] piso_data;

wire       piso_ready;

// CALC Machine
wire       calc_in_valid;
wire [7:0] calc_in_data;

wire        calc_in_ready;
wire        calc_out_valid;
wire [63:0] calc_out_data;

wire        calc_ar_valid;
wire [15:0] calc_ar_addr;

wire calc_r_ready;

// GAUSS Machine
wire       gauss_in_valid;
wire [7:0] gauss_in_data;

wire        gauss_in_ready;
wire        gauss_out_valid;
wire [63:0] gauss_out_data;

wire        gauss_ar_valid;
wire [15:0] gauss_ar_addr;

wire gauss_r_ready;

wire gauss_mult_acc_mode;
wire gauss_mult_in_valid;
wire [63:0] gauss_mult_a_in;
wire [83:0] gauss_mult_b_in;
wire [83:0] gauss_mult_c_in;

// ALU
wire        alu_in_valid;
wire  [1:0] alu_in_op;
wire [63:0] alu_in_left;
wire [63:0] alu_in_right;

wire        alu_out_valid;
wire [63:0] alu_out;

wire        alu_mult_in_valid;
wire [63:0] alu_mult_a_in;
wire [83:0] alu_mult_b_in;

wire [83:0] alu_mult_out;

// Mult
wire        mult_acc_mode;
wire        mult_in_valid;
wire [63:0] mult_a_in;
wire [83:0] mult_b_in;
wire [83:0] mult_c_in;

wire [83:0] mult_out;

//
// Mode & Assign channels by mode
//

wire mode_d = (in_valid)? in_data[8] : mode;

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        mode <= 0;
    end
    else begin
        mode <= mode_d;
    end
end

// Input bank_row
assign q_in_pop = q_in_top_valid && ((mode)? gauss_in_ready : calc_in_ready);

assign calc_in_valid = (mode == 0)? q_in_top_valid : 0;
assign calc_in_data  = (mode == 0)? q_in_top : 0;

assign gauss_in_valid = (mode == 1)? q_in_top_valid : 0;
assign gauss_in_data  = (mode == 1)? q_in_top : 0;

// Output answer
assign piso_valid = (mode)? gauss_out_valid : calc_out_valid;
assign piso_data  = (mode)? gauss_out_data  : calc_out_data;

// Request ar
assign ar_valid = (mode)? gauss_ar_valid : calc_ar_valid;
assign ar_addr  = (mode)? gauss_ar_addr  : calc_ar_addr;

// Aye r
assign r_ready = (mode)? gauss_r_ready : calc_r_ready;

//
// Machines
//

wire out_ready = piso_ready;

M_CALC_Machine u_M_CALC_Machine(
    .clk            (clk            ),
    .rst_n          (rst_n          ),
    .calc_in_valid  (calc_in_valid  ),
    .calc_in_data   (calc_in_data   ),
    .calc_in_ready  (calc_in_ready  ),
    .calc_out_valid (calc_out_valid ),
    .calc_out_data  (calc_out_data  ),
    .out_ready      (out_ready      ),
    .calc_ar_valid  (calc_ar_valid  ),
    .calc_ar_addr   (calc_ar_addr   ),
    .ar_ready       (ar_ready       ),
    .r_valid        (r_valid        ),
    .r_data         (r_data         ),
    .calc_r_ready   (calc_r_ready   ),
    .alu_in_valid   (alu_in_valid   ),
    .alu_in_op      (alu_in_op      ),
    .alu_in_left    (alu_in_left    ),
    .alu_in_right   (alu_in_right   ),
    .alu_out_valid  (alu_out_valid  ),
    .alu_out        (alu_out        ),
    .alu_in_ready   (1'b1           )
);

GAUSS_Machine u_GAUSS_Machine(
    .clk                 (clk                 ),
    .rst_n               (rst_n               ),
    .gauss_in_valid      (gauss_in_valid      ),
    .gauss_in_data       (gauss_in_data       ),
    .gauss_in_ready      (gauss_in_ready      ),
    .gauss_out_valid     (gauss_out_valid     ),
    .gauss_out_data      (gauss_out_data      ),
    .out_ready           (out_ready           ),
    .gauss_ar_valid      (gauss_ar_valid      ),
    .gauss_ar_addr       (gauss_ar_addr       ),
    .ar_ready            (ar_ready            ),
    .r_valid             (r_valid             ),
    .r_data              (r_data              ),
    .gauss_r_ready       (gauss_r_ready       ),
    .gauss_mult_acc_mode (gauss_mult_acc_mode ),
    .gauss_mult_in_valid (gauss_mult_in_valid ),
    .gauss_mult_a_in     (gauss_mult_a_in     ),
    .gauss_mult_b_in     (gauss_mult_b_in     ),
    .gauss_mult_c_in     (gauss_mult_c_in     ),
    .mult_out            (mult_out            )
);


//
// ALU units
//

assign mult_acc_mode = (mode == 0)? 1'b0              : gauss_mult_acc_mode;
assign mult_in_valid = (mode == 0)? alu_mult_in_valid : gauss_mult_in_valid;
assign mult_a_in     = (mode == 0)? alu_mult_a_in     : gauss_mult_a_in;
assign mult_b_in     = (mode == 0)? alu_mult_b_in     : gauss_mult_b_in;
assign mult_c_in     = (mode == 0)? 84'b0             : gauss_mult_c_in;

ALU_mult u_ALU_mult(
    .clk       (clk               ),
    .rst_n     (rst_n             ),
    .acc_mode  (mult_acc_mode     ),
    .in_valid  (mult_in_valid     ),
    .a_in      (mult_a_in         ),
    .b_in      (mult_b_in         ),
    .c_in      (mult_c_in         ),
    .out       (mult_out          )
);


ALU u_ALU(
    .clk        (clk               ),
    .rst_n      (rst_n             ),
    .in_valid   (alu_in_valid      ),
    .in_op      (alu_in_op         ),
    .in_left    (alu_in_left       ),
    .in_right   (alu_in_right      ),
    .out_valid  (alu_out_valid     ),
    .out        (alu_out           ),
    .mult_valid (alu_mult_in_valid ),
    .mult_a_in  (alu_mult_a_in     ),
    .mult_b_in  (alu_mult_b_in     ),
    .mult_out   (mult_out          )
);

//
// Handshake sync <-> Queue <-> (?)
//
Queue #(.DATA_WIDTH(9), .SIZE(4)) u_Queue_in(
    .clk           (clk            ),
    .rst_n         (rst_n          ),
    .pop           (q_in_pop       ),
    .in_data_valid (in_valid       ),
    .in_data       (in_data        ),
    .full          (busy           ),
    .full_d        (               ),
    .top_valid     (q_in_top_valid ),
    .top           (q_in_top       )
);

//
// AXI <-> FIFO
//

always @(*) begin
    ar_out_valid = ar_valid &&!ar_fifo_full;
    ar_out_data  = ar_addr;
end
assign ar_ready = !ar_fifo_full;

//   
// FIFO -> SIPO -> R Counter Queue <->
//   ^----------------^
//
assign r_fifo_rinc = (q_r_count < 3) && !r_fifo_empty;

wire handshake_fifo_r = (!r_fifo_empty && r_fifo_rinc);
wire handshake_axi_r  = (r_valid && r_ready);

wire        sipo_out_valid;
wire [63:0] sipo_out_data;

wire        q_r_top_valid;
wire [63:0] q_r_top;

SIPO u_SIPO(
    .clk       (clk                 ),
    .rst_n     (rst_n               ),
    .in_valid  (r_flag_fifo_to_rclk ),
    .in_data   (r_fifo_rdata        ),
    .out_valid (sipo_out_valid      ),
    .out_data  (sipo_out_data       )
);

Queue #(.DATA_WIDTH(64), .SIZE(4)) u_Queue_r(
    .clk           (clk             ),
    .rst_n         (rst_n           ),
    .pop           (handshake_axi_r ),
    .in_data_valid (sipo_out_valid  ),
    .in_data       (sipo_out_data   ),
    .full          (                ),
    .full_d        (                ),
    .top_valid     (q_r_top_valid   ),
    .top           (q_r_top         )
);

always @(*) begin
    q_r_count_d = q_r_count + handshake_fifo_r - 2 * handshake_axi_r;

    r_valid = q_r_top_valid;
    r_data  = q_r_top;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        q_r_count <= 0;
    end
    else begin
        q_r_count <= q_r_count_d;
    end
end

//
// (?) -> PISO <-> FIFO
//
wire        piso_out_valid;
wire [31:0] piso_out_data;

PISO u_PISO(
    .clk       (clk            ),
    .rst_n     (rst_n          ),
    .in_valid  (piso_valid     ),
    .in_data   (piso_data      ),
    .in_ready  (piso_ready     ),
    .out_valid (piso_out_valid ),
    .out_data  (piso_out_data  ),
    .out_ready (!out_fifo_full )
);

always @(*) begin
    out_valid = piso_out_valid && !out_fifo_full;
    out_data  = piso_out_data;
end


endmodule

module CLK_3_MODULE (
    clk,
    rst_n,
    
    r_fifo_full,
    r_out_valid,
    r_out_data,

	ar_fifo_empty,
    ar_fifo_rdata,
    ar_fifo_rinc,

    ar_flag_fifo_to_rclk,
    ar_flag_rclk_to_fifo,

	r_flag_fifo_to_wclk,
    r_flag_wclk_to_fifo,

	ar_addr, 
    ar_valid, 
    ar_ready,
    r_data,  
    // r_resp, 
    r_valid, 
    r_ready,

	dram_cmd,  // {CS_n, RAS_n, CAS_n, WE_n}
    dram_ba,
    dram_addr,
    dram_wdata,
    dram_rdata,
    dram_valid
);
input 			clk;
input 			rst_n;

input  		ar_fifo_empty;
output reg		ar_fifo_rinc;
input [31:0] 	ar_fifo_rdata;

input 			r_fifo_full;
output reg 		r_out_valid;
output reg [31:0] r_out_data;
// You can use the the custom flag ports for your design
input  			ar_flag_fifo_to_rclk,r_flag_fifo_to_wclk;
output 			ar_flag_rclk_to_fifo,r_flag_wclk_to_fifo;


output [31:0] ar_addr;
output reg    ar_valid;
output        ar_ready;
output [63:0] r_data;
output        r_valid;
output reg    r_ready;

output reg  [3:0]  dram_cmd;  // {CS_n, RAS_n, CAS_n, WE_n}
output reg  [1:0]  dram_ba;
output reg  [10:0] dram_addr;
output reg  [63:0] dram_wdata;
input [63:0] dram_rdata;
input        dram_valid;

// AR Queue
reg  [2:0] q_ar_count, q_ar_count_d;

wire        q_ar_top_valid;
wire [15:0] q_ar_top;

//
// FIFO <-> AR Counter Queue <-> AXI
//

wire handshake_fifo_ar = (!ar_fifo_empty && ar_fifo_rinc);
wire handshake_axi_ar  = (ar_valid && ar_ready);

always @(*) begin
    q_ar_count_d = q_ar_count + handshake_fifo_ar - handshake_axi_ar;

    ar_fifo_rinc = (q_ar_count < 3) && !ar_fifo_empty;
    ar_valid = q_ar_top_valid;
end

assign ar_addr  = {16'b0, q_ar_top};

Queue #(.DATA_WIDTH(16), .SIZE(4)) u_Queue(
    .clk           (clk                  ),
    .rst_n         (rst_n                ),
    .pop           (handshake_axi_ar     ),
    .in_data_valid (ar_flag_fifo_to_rclk ),
    .in_data       (ar_fifo_rdata[15:0]  ),
    .full          (                     ),
    .full_d        (                     ),
    .top_valid     (q_ar_top_valid       ),
    .top           (q_ar_top             )
);

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        q_ar_count <= 0;
    end
    else begin
        q_ar_count <= q_ar_count_d;
    end
end

//
// Data pipe
//

parameter K = 3;

wire [31:0] addrs [K:0];
wire valids [K:0];
wire readys [K:0];

wire handshakes [K:0];

assign valids[0] = ar_valid;
assign addrs[0] = ar_addr;

assign ar_ready = readys[0];

wire        dc_ar_valid = valids[K];
wire [31:0] dc_ar_addr  = addrs[K];
wire        dc_ar_ready;

assign readys[K] = dc_ar_ready;

genvar gi;
generate
    for (gi = 0; gi < K + 1; gi = gi + 1) begin : ASSIGNS
        assign handshakes[gi] = valids[gi] && readys[gi];
    end

    for (gi = 0; gi < K; gi = gi + 1) begin : STUBIDS
        wire full;
        Queue #(.DATA_WIDTH(32), .SIZE(2)) u_Queue_2(
            .clk           (clk                ),
            .rst_n         (rst_n              ),
            .pop           (handshakes[gi+1]   ),
            .in_data_valid (handshakes[gi]     ),
            .in_data       (addrs[gi]        ),
            .full          (full               ),
            .full_d        (                   ),
            .top_valid     (valids[gi+1]       ),
            .top           (addrs[gi+1]        )
        );
        assign readys[gi] = !full;
    end
endgenerate

//
// DRAM CTRL
//

wire [3:0]  dc_dram_cmd;  
wire [1:0]  dc_dram_ba;
wire [10:0] dc_dram_addr;
wire [63:0] dc_dram_wdata;

DRAM_CTRL u_DRAM_CTRL(
    .clk        (clk           ),
    .rst_n      (rst_n         ),
    .ar_addr    (dc_ar_addr       ), // (inputs)
    .ar_valid   (dc_ar_valid      ), //
    .ar_ready   (dc_ar_ready      ),
    .r_data     (r_data        ),
    .r_valid    (r_valid       ),
    .r_ready    (r_ready       ), //
    .dram_cmd   (dc_dram_cmd   ),
    .dram_ba    (dc_dram_ba    ),
    .dram_addr  (dc_dram_addr  ),
    .dram_wdata (dc_dram_wdata ),
    .dram_rdata (dram_rdata    ), //
    .dram_valid (dram_valid    )  //
);

always @(*) begin
    dram_cmd   = dc_dram_cmd;
    dram_ba    = dc_dram_ba;
    dram_addr  = dc_dram_addr;
    dram_wdata = dc_dram_wdata;
end

//
// R Queue <-> PISO <-> FIFO
//

wire piso_r_ready;

wire        piso_out_valid;
wire [31:0] piso_out_data;

PISO u_PISO(
    .clk       (clk            ),
    .rst_n     (rst_n          ),
    .in_valid  (r_valid        ),
    .in_data   (r_data         ),
    .in_ready  (piso_r_ready   ),
    .out_valid (piso_out_valid ),
    .out_data  (piso_out_data  ),
    .out_ready (!r_fifo_full   )
);
always @(*) begin
    r_ready = piso_r_ready;
    r_out_valid = piso_out_valid && !r_fifo_full;
    r_out_data  = piso_out_data;
end

endmodule

//===============================================================
//   SERIAL_TO_PARALLEL
//===============================================================

module SIPO #(parameter WIDTH = 32,
              parameter SIZE  = 2) (
    input clk, rst_n,

    input             in_valid,
    input [WIDTH-1:0] in_data,

    output reg                  out_valid,
    output reg [SIZE*WIDTH-1:0] out_data
);

// 1) out_valid pull with in_valid
// 2) S1, S2, S3, ... -> P = {S1, S2, S3, ...}

integer i;

reg [$clog2(SIZE)-1:0] counter, counter_d;

reg [WIDTH-1:0] data_pipe   [SIZE-2:0];
reg [WIDTH-1:0] data_pipe_d [SIZE-2:0];


wire pop = in_valid && (counter == SIZE - 1);

always @(*) begin
    counter_d = counter;
    if (in_valid) counter_d = counter + 1;
    if (pop)      counter_d = 0;
end

always @(*) begin
    for (i = 0; i < SIZE - 1; i = i + 1) data_pipe_d[i] = data_pipe[i];
    if (in_valid) begin
        for (i = 0; i < SIZE - 2; i = i + 1) data_pipe_d[i] = data_pipe[i + 1];
        data_pipe_d[SIZE-2] = in_data;
    end
    if (pop) begin
        for (i = 0; i < SIZE - 1; i = i + 1) data_pipe_d[i] = 0;
    end
end

always @(*) begin
    out_valid = 0;
    out_data  = 0;
    if (pop) begin
        out_valid = 1;
        for (i = 0; i < SIZE - 1; i = i + 1) begin
            out_data[(i + 1)*WIDTH +: WIDTH] = data_pipe[i];
        end
        out_data[0 +: WIDTH] = in_data;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        counter <= 0;

        for (i = 0; i < SIZE - 1; i = i + 1) data_pipe[i] <= 0;
    end
    else begin
        counter <= counter_d;

        for (i = 0; i < SIZE - 1; i = i + 1) data_pipe[i] <= data_pipe_d[i];
    end
end

endmodule


module PISO #(parameter WIDTH = 32,
              parameter SIZE  = 2) (
    input clk, rst_n,

    input                  in_valid,
    input [SIZE*WIDTH-1:0] in_data,

    output                 in_ready,

    output reg             out_valid,
    output reg [WIDTH-1:0] out_data,

    input                  out_ready
);

// 1) out_valid pull one cycle after in_valid
// 2) P = {S1, S2, S3, ...} -> S1, S2, S3, ...

integer i;

reg [$clog2(SIZE+1)-1:0] counter, counter_d;

reg [WIDTH-1:0] data_pipe   [SIZE-1:0];
reg [WIDTH-1:0] data_pipe_d [SIZE-1:0];


wire handshake_in  = (in_valid && in_ready);
wire handshake_out = (out_valid && out_ready);

always @(*) begin
    counter_d = counter;
    if (handshake_out) counter_d = counter - 1;
    if (handshake_in)  counter_d = SIZE;
end

always @(*) begin
    for (i = 0; i < SIZE; i = i + 1) data_pipe_d[i] = data_pipe[i];
    if (handshake_out) begin
        for (i = 0; i < SIZE - 1; i = i + 1) data_pipe_d[i + 1] = data_pipe[i];
        data_pipe_d[0] = 0;
    end
    if (handshake_in) begin
        for (i = 0; i < SIZE; i = i + 1) data_pipe_d[i] = in_data[i*WIDTH +: WIDTH];
    end
end


assign in_ready = (counter == 0) || (counter == 1 && handshake_out);

always @(*) begin
    out_valid = 0;
    out_data  = 0;
    if (counter != 0) begin
        out_valid = 1;
        out_data  = data_pipe[SIZE-1];
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        counter <= 0;

        for (i = 0; i < SIZE; i = i + 1) data_pipe[i] <= 0;
    end
    else begin
        counter <= counter_d;

        for (i = 0; i < SIZE; i = i + 1) data_pipe[i] <= data_pipe_d[i];
    end
end

endmodule

//===============================================================
//   DRAM_CTRL & BANK_CTRL
//===============================================================

module DRAM_CTRL (
    input               clk,
    input               rst_n,
    
    input [31:0]        ar_addr,
    input               ar_valid,
    output reg          ar_ready,
    output reg [63:0]   r_data,
    output wire         r_valid,
    input               r_ready,

    // DRAM master interface
    output reg  [3:0]   dram_cmd,  // {CS_n, RAS_n, CAS_n, WE_n}
    output reg  [1:0]   dram_ba,
    output reg  [10:0]  dram_addr,
    output reg  [63:0]  dram_wdata,
    input [63:0]        dram_rdata,
    input               dram_valid
);

// Queue INST
reg        qi_pop;
reg        qi_in_data_valid;
reg [15:0] qi_in_data;

wire        qi_full;
wire        qi_full_d;
wire        qi_top_valid;
wire [15:0] qi_top;

// Queue R DATA
reg        qr_pop;
reg        qr_in_data_valid;
reg [63:0] qr_in_data;

wire        qr_full;
wire        qr_full_d;
wire        qr_top_valid;
wire [63:0] qr_top;

// Output buffer
reg   [3:0] dram_cmd_d;
reg   [1:0] dram_ba_d;
reg  [10:0] dram_addr_d;

// AXI buffer
reg buf_ar_ready, ar_ready_d;
reg buf_aw_ready, aw_ready_d;

// bank controls
wire        read_stall;
wire        instr_valid;
wire [16:0] instruction;

//
// Wires
//

wire [3:0] bank_cmd_ACT;
wire [3:0] bank_cmd_READ;
wire [3:0] bank_cmd_PRE;

wire cmd_ACT   = |(bank_cmd_ACT);
wire cmd_READ  = |(bank_cmd_READ);
wire cmd_PRE   = |(bank_cmd_PRE);

wire handshake_ar = (ar_valid && ar_ready);
wire handshake_r  = ( r_valid &&  r_ready);

//
// CMD & Output
//

always @(*) begin
    dram_cmd_d = 4'b0111;
    if (cmd_ACT)   dram_cmd_d = 4'b0011;
    if (cmd_READ)  dram_cmd_d = 4'b0101;
    if (cmd_PRE)   dram_cmd_d = 4'b0010;

    dram_ba_d = qi_top[15:14];
    
    dram_addr_d = 0;
    if (cmd_ACT)  dram_addr_d = qi_top[13:8];
    if (cmd_READ) dram_addr_d = qi_top[7:0];

    dram_wdata = 0;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        dram_cmd  <= 0;
        dram_ba   <= 0;
        dram_addr <= 0;
    end
    else begin
        dram_cmd  <= dram_cmd_d;
        dram_ba   <= dram_ba_d;
        dram_addr <= dram_addr_d;
    end
end

//
// AXI
//
always @(*) begin
    ar_ready_d = !qi_full_d;
    r_data = qr_top;
end

assign r_valid = qr_top_valid;

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        ar_ready       <= 0;
    end
    else begin
        ar_ready       <= ar_ready_d;
    end
end

//
// Queue INST
//
always @(*) begin
    qi_pop = cmd_READ;
    qi_in_data_valid = handshake_ar;
    qi_in_data = handshake_ar? ar_addr[15:0] : 0;
end

Queue #(.DATA_WIDTH(16), .SIZE(6)) u_Queue_INST(
    .clk           (clk              ),
    .rst_n         (rst_n            ),
    .pop           (cmd_READ         ),
    .in_data_valid (qi_in_data_valid ),
    .in_data       (qi_in_data       ),
    .full          (qi_full          ),
    .full_d        (qi_full_d        ),
    .top_valid     (qi_top_valid     ),
    .top           (qi_top           )
);

//
// Queue R DATA
//
always @(*) begin
    qr_pop = handshake_r;
    qr_in_data_valid = dram_valid;
    qr_in_data = dram_valid? dram_rdata : 0;
end

Queue #(.DATA_WIDTH(64), .SIZE(6)) u_Queue_R_DATA(
    .clk           (clk              ),
    .rst_n         (rst_n            ),
    .pop           (qr_pop           ),
    .in_data_valid (qr_in_data_valid ),
    .in_data       (qr_in_data       ),
    .full          (qr_full          ),
    .full_d        (qr_full_d        ),
    .top_valid     (qr_top_valid     ),
    .top           (qr_top           )
);

//
// BANK Controls
//

assign read_stall  = qr_top_valid;
assign instr_valid = qi_top_valid;
assign instruction = qi_top;

BANK_CTRL u_BANK_CTRL_0(
    .clk         (clk               ),
    .rst_n       (rst_n             ),
    .bank_index  (2'b00             ),
    .read_stall  (read_stall        ),
    .instr_valid (instr_valid       ),
    .instruction (instruction       ),
    .cmd_ACT     (bank_cmd_ACT[0]   ),
    .cmd_READ    (bank_cmd_READ[0]  ),
    .cmd_PRE     (bank_cmd_PRE[0]   )
);
BANK_CTRL u_BANK_CTRL_1(
    .clk         (clk               ),
    .rst_n       (rst_n             ),
    .bank_index  (2'b01             ),
    .read_stall  (read_stall        ),
    .instr_valid (instr_valid       ),
    .instruction (instruction       ),
    .cmd_ACT     (bank_cmd_ACT[1]   ),
    .cmd_READ    (bank_cmd_READ[1]  ),
    .cmd_PRE     (bank_cmd_PRE[1]   )
);
BANK_CTRL u_BANK_CTRL_2(
    .clk         (clk               ),
    .rst_n       (rst_n             ),
    .bank_index  (2'b10             ),
    .read_stall  (read_stall        ),
    .instr_valid (instr_valid       ),
    .instruction (instruction       ),
    .cmd_ACT     (bank_cmd_ACT[2]   ),
    .cmd_READ    (bank_cmd_READ[2]  ),
    .cmd_PRE     (bank_cmd_PRE[2]   )
);
BANK_CTRL u_BANK_CTRL_3(
    .clk         (clk               ),
    .rst_n       (rst_n             ),
    .bank_index  (2'b11             ),
    .read_stall  (read_stall        ),
    .instr_valid (instr_valid       ),
    .instruction (instruction       ),
    .cmd_ACT     (bank_cmd_ACT[3]   ),
    .cmd_READ    (bank_cmd_READ[3]  ),
    .cmd_PRE     (bank_cmd_PRE[3]   )
);

endmodule

module BANK_CTRL (
    input clk, rst_n,

    input  [1:0] bank_index,

    input        read_stall,

    input        instr_valid,
    input [16:0] instruction, // {R/W, addr}

    output reg cmd_ACT  ,
    output reg cmd_READ ,
    output reg cmd_PRE
);

parameter BS_P3 = 4'd0; // Fully precharged
parameter BS_A0 = 4'd1;
parameter BS_A1 = 4'd2;
parameter BS_A2 = 4'd3;
parameter BS_A3 = 4'd4; // Allow R & W from here
parameter BS_A4 = 4'd5; 
parameter BS_A5 = 4'd6; // Fully ACT
parameter BS_P0 = 4'd7;
parameter BS_P1 = 4'd8;
parameter BS_P2 = 4'd9;

reg [3:0] bank_state, bank_state_d;
reg [5:0] current_row, current_row_d;

always @(*) begin
    cmd_ACT   = 0;
    cmd_READ  = 0;
    cmd_PRE   = 0;

    if (instr_valid && instruction[15:14] == bank_index) begin
        case (bank_state)
            BS_P3: cmd_ACT = 1;
            BS_A3, BS_A4: begin
                if (instruction[13:8] == current_row) begin
                    if (!read_stall) cmd_READ = 1;
                end
            end
            BS_A5: begin
                if (instruction[13:8] == current_row) begin
                    if (!read_stall) cmd_READ = 1;
                end
                else begin
                    cmd_PRE = 1;
                end
            end
        endcase
    end
end

always @(*) begin
    current_row_d = current_row;
    if (cmd_ACT) current_row_d = instruction[13:8];
end

always @(*) begin
    bank_state_d = bank_state;
    case (bank_state)
        BS_A0: bank_state_d = BS_A1;
        BS_A1: bank_state_d = BS_A2;
        BS_A2: bank_state_d = BS_A3;
        BS_A3: bank_state_d = BS_A4;
        BS_A4: bank_state_d = BS_A5;
        BS_A5: if (cmd_PRE) bank_state_d = BS_P0;
        BS_P0: bank_state_d = BS_P1;
        BS_P1: bank_state_d = BS_P2;
        BS_P2: bank_state_d = BS_P3;
        BS_P3: if (cmd_ACT) bank_state_d = BS_A0;
    endcase
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        bank_state  <= BS_P3;
        current_row <= 0;
    end
    else begin
        bank_state  <= bank_state_d;
        current_row <= current_row_d;
    end
end

endmodule

//===============================================================
//   CALC Machine
//===============================================================


module M_CALC_Machine(
    input clk, rst_n,

    // Main
    input       calc_in_valid,
    input [7:0] calc_in_data,

    output      calc_in_ready,

    output        calc_out_valid,
    output [63:0] calc_out_data,

    input         out_ready,

    // To AXI
    output        calc_ar_valid,
    output [15:0] calc_ar_addr,

    input         ar_ready,

    input        r_valid,
    input [63:0] r_data,

    output       calc_r_ready,

    // To ALU
    output        alu_in_valid,
    output [1:0]  alu_in_op,
    output [63:0] alu_in_left,
    output [63:0] alu_in_right,

    input         alu_in_ready,

    input        alu_out_valid,
    input [63:0] alu_out
);

wire       s_calc_in_valid [3:0];
wire [7:0] s_calc_in_data  [3:0];
wire       s_calc_in_ready [3:0];

wire        s_calc_out_valid [3:0];
wire [63:0] s_calc_out_data  [3:0];
wire        s_out_ready      [3:0];

// To AXI
wire        s_calc_ar_valid [3:0];
wire [15:0] s_calc_ar_addr  [3:0];
wire        s_ar_ready      [3:0];

wire        s_r_valid       [3:0];
wire [63:0] s_r_data        [3:0];
wire        s_calc_r_ready  [3:0];

// To ALU
wire        s_alu_in_valid  [3:0];
wire [1:0]  s_alu_in_op     [3:0];
wire [63:0] s_alu_in_left   [3:0];
wire [63:0] s_alu_in_right  [3:0];
wire        s_alu_in_ready  [3:0];

wire        s_alu_out_valid [3:0];
wire [63:0] s_alu_out       [3:0];

// States
reg       active, active_d;
reg [1:0] in_counter, in_counter_d;
reg [1:0] out_counter, out_counter_d;

// Arbitrator
reg [1:0] ar_select;
wire [1:0] r_select;

reg [1:0] alu_in_select;
wire [1:0] alu_out_select;

//
// handshakes
//

wire handshake_in  = calc_in_valid && calc_in_ready;
wire handshake_out = calc_out_valid && out_ready;
wire handshake_ar  = calc_ar_valid && ar_ready;
wire handshake_r   = r_valid && calc_r_ready;
wire handshake_alu = alu_in_valid && alu_in_ready;

//
// In / Out states
//

always @(*) begin
    in_counter_d  = handshake_in?  (in_counter + 1) : in_counter;
    out_counter_d = handshake_out? (out_counter + 1) : out_counter;

    active_d = active;
    if (handshake_in)                      active_d = 1;
    if (handshake_out && out_counter == 3) active_d = 0;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        in_counter  <= 0;
        out_counter <= 0;

        active <= 0;
    end
    else begin
        in_counter  <= in_counter_d;
        out_counter <= out_counter_d;

        active <= active_d;
    end
end

//
// AXI
//

always @(*) begin
    ar_select = 0;
    if (s_calc_ar_valid[0])      ar_select = 0;
    else if (s_calc_ar_valid[1]) ar_select = 1;
    else if (s_calc_ar_valid[2]) ar_select = 2;
    else if (s_calc_ar_valid[3]) ar_select = 3;
end

Queue #(.DATA_WIDTH(2), .SIZE(4)) u_ar_Queue(
    .clk           (clk           ),
    .rst_n         (rst_n         ),
    .pop           (handshake_r   ),
    .in_data_valid (handshake_ar  ),
    .in_data       (ar_select     ),
    .full          (              ),
    .full_d        (              ),
    .top_valid     (              ),
    .top           (r_select      )
);

//
// ALU
//

always @(*) begin
    alu_in_select = 0;
    if (s_alu_in_valid[0])      alu_in_select = 0;
    else if (s_alu_in_valid[1]) alu_in_select = 1;
    else if (s_alu_in_valid[2]) alu_in_select = 2;
    else if (s_alu_in_valid[3]) alu_in_select = 3;
end

Queue #(.DATA_WIDTH(2), .SIZE(4)) u_alu_Queue(
    .clk           (clk            ),
    .rst_n         (rst_n          ),
    .pop           (alu_out_valid  ),
    .in_data_valid (handshake_alu  ),
    .in_data       (alu_in_select  ),
    .full          (               ),
    .full_d        (               ),
    .top_valid     (               ),
    .top           (alu_out_select )
);

//
// In / Out
//

assign calc_in_ready = s_calc_in_ready[in_counter];

assign calc_out_valid = s_calc_out_valid[out_counter];
assign calc_out_data  = s_calc_out_data[out_counter];

assign calc_ar_valid = s_calc_ar_valid[ar_select];
assign calc_ar_addr  = s_calc_ar_addr[ar_select];

assign calc_r_ready = s_calc_r_ready[r_select];

assign alu_in_valid = s_alu_in_valid[alu_in_select];
assign alu_in_op    = s_alu_in_op[alu_in_select];
assign alu_in_left  = s_alu_in_left[alu_in_select];
assign alu_in_right = s_alu_in_right[alu_in_select];

genvar gi;
generate
    for (gi = 0; gi < 4; gi = gi + 1) begin : S_CALCs

        assign s_calc_in_valid[gi] = (in_counter == gi)? calc_in_valid : 0;
        assign s_calc_in_data[gi]  = (in_counter == gi)? calc_in_data : 0;

        assign s_out_ready[gi] = (out_counter == gi)? out_ready : 0;

        assign s_ar_ready[gi] = (ar_select == gi)? ar_ready : 0;

        assign s_r_valid[gi] = (active && r_select == gi)? r_valid : 0;
        assign s_r_data[gi] = (active && r_select == gi)? r_data : 0;

        assign s_alu_in_ready[gi] = (alu_in_select == gi)? alu_in_ready : 0;

        assign s_alu_out_valid[gi] = (alu_out_select == gi)? alu_out_valid : 0;
        assign s_alu_out[gi]       = (alu_out_select == gi)? alu_out : 0;

        CALC_Machine u_CALC_Machine(
            .clk            (clk                  ),
            .rst_n          (rst_n                ),
            .calc_in_valid  (s_calc_in_valid[gi]  ),
            .calc_in_data   (s_calc_in_data[gi]   ),
            .calc_in_ready  (s_calc_in_ready[gi]  ),
            .calc_out_valid (s_calc_out_valid[gi] ),
            .calc_out_data  (s_calc_out_data[gi]  ),
            .out_ready      (s_out_ready[gi]      ),
            .calc_ar_valid  (s_calc_ar_valid[gi]  ),
            .calc_ar_addr   (s_calc_ar_addr[gi]   ),
            .ar_ready       (s_ar_ready[gi]       ),
            .r_valid        (s_r_valid[gi]        ),
            .r_data         (s_r_data[gi]         ),
            .calc_r_ready   (s_calc_r_ready[gi]   ),
            .alu_in_valid   (s_alu_in_valid[gi]   ),
            .alu_in_op      (s_alu_in_op[gi]      ),
            .alu_in_left    (s_alu_in_left[gi]    ),
            .alu_in_right   (s_alu_in_right[gi]   ),
            .alu_in_ready   (s_alu_in_ready[gi]   ),
            .alu_out_valid  (s_alu_out_valid[gi]  ),
            .alu_out        (s_alu_out[gi]        )
        );
    end
endgenerate

endmodule


module CALC_Machine(
    input clk, rst_n,

    // Main
    input       calc_in_valid,
    input [7:0] calc_in_data,

    output      calc_in_ready,

    output reg        calc_out_valid,
    output reg [63:0] calc_out_data,

    input             out_ready,

    // To AXI
    output reg        calc_ar_valid,
    output reg [15:0] calc_ar_addr,

    input             ar_ready,

    input        r_valid,
    input [63:0] r_data,

    output       calc_r_ready,

    // To ALU
    output reg        alu_in_valid,
    output reg [1:0]  alu_in_op,
    output reg [63:0] alu_in_left,
    output reg [63:0] alu_in_right,

    input             alu_in_ready,

    input        alu_out_valid,
    input [63:0] alu_out
);

parameter S_IDLE      = 2'd0;
parameter S_AWAIT_AXI = 2'd1;
parameter S_AWAIT_ALU = 2'd2;
parameter S_OUTPUT    = 2'd3;

// AR / ALU result buffer
reg        buffer_valid;
reg [63:0] buffer;

reg buffer_used;

// State
reg [1:0] state, state_d; 

// Stack
reg         st_top_valid;
reg  [67:0] st_top;

reg        st_push;
reg        st_pop;
reg [67:0] st_in_data;

//
// Main
//

assign calc_in_ready = (state == S_IDLE);
assign calc_r_ready  = 1;

wire handshake_in  = (calc_in_valid && calc_in_ready);
wire handshake_out = (calc_out_valid && out_ready);

wire handshake_ar  = (calc_ar_valid && ar_ready);
wire handshake_r   = (r_valid && calc_r_ready);

wire handshake_alu = (alu_in_valid && alu_in_ready);

//
// AR / ALU result buffer
//

wire        buffer_valid_d = (r_valid || alu_out_valid) || (buffer_valid && !buffer_used);
wire [63:0] buffer_d = r_valid? r_data : (alu_out_valid? alu_out : (buffer_used? 0 : buffer));

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        buffer_valid <= 0;
        buffer       <= 0;
    end
    else begin
        buffer_valid <= buffer_valid_d;
        buffer       <= buffer_d;
    end
end

//
// Recieve number or op_node
//

reg        is_number;
reg [63:0] number;

reg        is_op_node;
reg [63:0] op_node;

always @(*) begin
    is_number  = 0;
    number     = 0;

    is_op_node = 0;
    op_node    = 0;

    case (state)
        S_AWAIT_AXI: begin
            if (buffer_valid) begin 
                if (buffer[63] == 0) begin // 0 value x x
                    is_number = 1;
                    number    = {{33{buffer[62]}}, buffer[62:32]};
                end
                else begin // 1 x op L R
                    is_op_node = 1;
                    op_node    = buffer[33:0];
                end
            end
        end
        S_AWAIT_ALU: begin
            if (buffer_valid) begin
                is_number = 1;
                number    = buffer;
            end
        end
    endcase
end

//
// State, AXI & Stack & ALU
//

always @(*) begin
    state_d = state;

    calc_ar_valid = 0;
    calc_ar_addr  = 0;

    st_push    = 0;
    st_pop     = 0;
    st_in_data = 0;

    alu_in_valid = 0;
    alu_in_op    = 0;
    alu_in_left  = 0;
    alu_in_right = 0;

    buffer_used = 0;

    case (state)
        S_IDLE: begin
            if (handshake_in) begin
                calc_ar_valid = 1;
                calc_ar_addr  = {calc_in_data, 8'b0};

                if (handshake_ar) begin
                    state_d = S_AWAIT_AXI;
                end
            end
        end
        S_AWAIT_AXI, S_AWAIT_ALU: begin
            if (is_number) begin
                case (st_top[67:66])
                    2'b00: begin
                        state_d = S_OUTPUT;
                        st_push = 1;
                        st_in_data = {2'b00, 2'b00, number};
                        buffer_used = 1;
                    end
                    2'b10: begin
                        calc_ar_valid = 1;
                        calc_ar_addr  = st_top[15:0];

                        if (handshake_ar) begin
                            state_d = S_AWAIT_AXI;

                            st_pop  = 1;
                            st_push = 1;
                            st_in_data = {2'b11, st_top[65:64], number};
                            buffer_used = 1;
                        end
                    end
                    2'b11: begin
                        alu_in_valid = 1;
                        alu_in_op    = st_top[65:64];
                        alu_in_left  = st_top[63:0];
                        alu_in_right = number;

                        if (handshake_alu) begin
                            state_d = S_AWAIT_ALU;

                            st_pop = 1;
                            buffer_used = 1;
                        end
                    end
                endcase
            end
            if (is_op_node) begin
                calc_ar_valid = 1;
                calc_ar_addr  = op_node[31:16];

                if (handshake_ar) begin
                    state_d = S_AWAIT_AXI;
                    
                    st_push = 1;
                    st_in_data = {2'b10, op_node[33:32], 48'b0, op_node[15:0]};
                    buffer_used = 1;
                end
            end
        end
        S_OUTPUT: begin
            if (handshake_out) begin
                state_d = S_IDLE;
                st_pop = 1;
            end
        end
    endcase    
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        state    <= S_IDLE;
    end
    else begin
        state    <= state_d;
    end
end

//
// Output
//

always @(*) begin
    calc_out_valid = 0;
    calc_out_data  = 0;

    if (state == S_OUTPUT) begin
        calc_out_valid = 1;
        calc_out_data  = st_top[63:0];
    end
end

//
// STACK
//

wire reset = (state != S_IDLE && state_d == S_IDLE);

Stack #(.WIDTH(68), .SIZE(9)) u_Stack(
    .clk       (clk          ),
    .rst_n     (rst_n        ),
    .reset     (reset        ),
    .push      (st_push      ),
    .pop       (st_pop       ),
    .in_data   (st_in_data   ),
    .top_valid (st_top_valid ),
    .top       (st_top       )
);

endmodule

//===============================================================
//   GAUSS Machine
//===============================================================

module GAUSS_Machine(
    input clk, rst_n,

    // Main
    input       gauss_in_valid,
    input [7:0] gauss_in_data,

    output      gauss_in_ready,

    output reg        gauss_out_valid,
    output reg [63:0] gauss_out_data,

    input             out_ready,

    // To AXI
    output reg        gauss_ar_valid,
    output reg [15:0] gauss_ar_addr,

    input             ar_ready,
    
    input        r_valid,
    input [63:0] r_data,

    output       gauss_r_ready,

    // To mult
    output reg gauss_mult_acc_mode,
    output reg gauss_mult_in_valid,
    output reg [63:0] gauss_mult_a_in,
    output reg [83:0] gauss_mult_b_in,
    output reg [83:0] gauss_mult_c_in,

    input [83:0] mult_out
);

parameter S_IDLE    = 4'd0;
parameter S_READ_1  = 4'd1;
parameter S_PAUSE_1 = 4'd2;
parameter S_M_N_SQ  = 4'd3;
parameter S_M_S_S   = 4'd4;
parameter S_PAUSE_2 = 4'd5;
parameter S_OUT_C   = 4'd6;
parameter S_WAIT_SC = 4'd7;
parameter S_CALC_C  = 4'd8;
parameter S_READ_2  = 4'd9;

// q_in
wire q_in_pop;

wire       q_in_top_valid;
wire [7:0] q_in_top;


// Sum
reg        [10:0] count, count_d;
reg signed [41:0] sum, sum_d;

// State
reg [3:0] state, state_d;

reg [15:0] ar_counter, ar_counter_d;
reg [15:0] r_counter, r_counter_d;

// SQRT
wire        sqrt_in_valid = (state == S_OUT_C);
wire [83:0] sqrt_in_data  = sqrt_in_valid? mult_out : 0;

wire        sqrt_out_valid;
wire [41:0] sqrt_out_data;

// Data pipe
reg  [1:0] data_flag   [1:0];
reg  [1:0] data_flag_d [1:0];
reg [63:0] data_pipe   [1:0];
reg [63:0] data_pipe_d [1:0];

// Output q
wire        q_out_top_valid;
wire [63:0] q_out_top;

//
// Handshake
//

wire handshake_ar = (gauss_ar_valid && ar_ready);
wire handshake_r  = (r_valid && gauss_r_ready);

//
// State & Counter
//
wire reset = (state != S_IDLE && state_d == S_IDLE);

always @(*) begin
    state_d = state;
    case (state)
        S_IDLE:   if (gauss_in_valid) state_d = S_READ_1;
        S_READ_1: if (r_counter == 1023 && handshake_r) state_d = S_PAUSE_1;
        
        S_PAUSE_1, S_M_N_SQ, S_M_S_S, S_PAUSE_2, S_OUT_C: state_d = state + 1;
        S_WAIT_SC: if (sqrt_out_valid) state_d = S_READ_2;  

        S_READ_2: if (r_counter == 2047 && handshake_r) state_d = S_IDLE;
    endcase
end

always @(*) begin
    ar_counter_d = ar_counter;
    if (handshake_ar) ar_counter_d = ar_counter + 1;
    if (reset)        ar_counter_d = 0;
    
    r_counter_d = r_counter;
    if (handshake_r) r_counter_d = r_counter + 1;
    if (reset)       r_counter_d = 0;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        state <= 0;

        ar_counter <= 0;
        r_counter  <= 0;
    end
    else begin
        state <= state_d;

        ar_counter <= ar_counter_d;
        r_counter  <= r_counter_d;
    end
end

//
// ar channel
//

always @(*) begin
    gauss_ar_valid = 0;
    gauss_ar_addr  = 0;
    if (state != S_IDLE) begin
        if (ar_counter < 1024) begin
            gauss_ar_valid = 1;
            gauss_ar_addr  = {gauss_in_data, ar_counter[7:0]};
        end
        else if (ar_counter < 2048) begin
            gauss_ar_valid = 1;
            gauss_ar_addr  = {q_in_top, ar_counter[7:0]};
        end
    end
end

// r channel
assign gauss_r_ready = (state == S_READ_1 || state == S_READ_2) && (!q_out_top_valid);

//
// Input
//

assign gauss_in_ready = 
        (ar_counter == 'h0ff || ar_counter == 'h1ff || ar_counter == 'h2ff || ar_counter == 'h3ff) && handshake_ar;

assign q_in_pop = 
        (ar_counter == 'h4ff || ar_counter == 'h5ff || ar_counter == 'h6ff || ar_counter == 'h7ff) && handshake_ar;

wire handshake_in = (gauss_in_valid && gauss_in_ready);

Queue #(.DATA_WIDTH(8), .SIZE(4)) u_Queue_in(
    .clk           (clk            ),
    .rst_n         (rst_n          ),
    .pop           (q_in_pop       ),
    .in_data_valid (handshake_in   ),
    .in_data       (gauss_in_data  ),
    .full          (               ),
    .full_d        (               ),
    .top_valid     (q_in_top_valid ),
    .top           (q_in_top       )
);

//
// Count & Sum
//

always @(*) begin
    count_d = count;
    sum_d   = sum;
    if (state == S_READ_1 && handshake_r && r_data[63] == 0) begin
        count_d = count + 1;
        sum_d   = sum + r_data[62:32];
    end
    if (reset) begin
        count_d = 0;
        sum_d   = 0;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        count <= 0;
        sum   <= 0;
    end
    else begin
        count <= count_d;
        sum   <= sum_d;
    end
end


//
// ALU mult
//

always @(*) begin
    gauss_mult_acc_mode = 1;
    gauss_mult_in_valid = 0;
    gauss_mult_a_in = 0;
    gauss_mult_b_in = 0;
    gauss_mult_c_in = 0;
    case (state)
        S_IDLE: begin
            gauss_mult_acc_mode = 0;
        end
        S_READ_1: begin
            if (handshake_r && r_data[63] == 0) begin
                gauss_mult_in_valid = 1;
                gauss_mult_a_in = r_data[62:32];
                gauss_mult_b_in = r_data[62:32];
            end
        end
        S_M_N_SQ: begin
            gauss_mult_in_valid = 1;
            gauss_mult_a_in = count;
            gauss_mult_b_in = mult_out;
            gauss_mult_acc_mode = 0;
        end
        S_M_S_S: begin
            gauss_mult_in_valid = 1;
            gauss_mult_a_in = sum;
            gauss_mult_b_in = -sum;
        end
        S_READ_2: begin
            gauss_mult_acc_mode = 0;
            if (handshake_r && r_data[63] == 0) begin
                gauss_mult_in_valid = 1;
                gauss_mult_a_in = count;
                gauss_mult_b_in = r_data[62:32];
                gauss_mult_c_in = -sum;
            end
        end
    endcase
end

//
// Data pipe
//

wire s2_in = handshake_r && (r_counter >= 1024) && (r_data[63] == 0);
wire last = (r_counter == 2047) && handshake_r;

wire [83:0] abs_mult_out = mult_out[83]? (-mult_out) : mult_out;
wire in_range = (abs_mult_out <= sqrt_out_data);

always @(*) begin
    data_flag_d[0] = {s2_in, last};
    data_flag_d[1] = data_flag[0];

    data_pipe_d[0] = r_data;
    data_pipe_d[1] = data_pipe[0];
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        data_flag[0] <= 0;
        data_flag[1] <= 0;
        data_pipe[0] <= 0;
        data_pipe[1] <= 0;
    end
    else begin
        data_flag[0] <= data_flag_d[0];
        data_flag[1] <= data_flag_d[1];
        data_pipe[0] <= data_pipe_d[0];
        data_pipe[1] <= data_pipe_d[1];
    end
end

//
// Output
//

wire out_data_valid = (data_flag[1][1] && in_range) || data_flag[1][0];

always @(*) begin
    gauss_out_valid = 0;
    gauss_out_data  = 0;
    if (q_out_top_valid) begin
        gauss_out_valid = 1;
        gauss_out_data  = q_out_top;
    end
    else if (out_data_valid) begin
        gauss_out_valid = 1;
        gauss_out_data  = data_pipe[1];
    end
end

wire handshake_out = (gauss_out_valid && out_ready);

wire q_out_valid = out_data_valid && (q_out_top_valid || !handshake_out);
wire q_out_pop   = q_out_top_valid && handshake_out;

Queue #(.DATA_WIDTH(64), .SIZE(4)) u_Queue_out(
    .clk           (clk             ),
    .rst_n         (rst_n           ),
    .pop           (q_out_pop       ),
    .in_data_valid (q_out_valid     ),
    .in_data       (data_pipe[1]    ),
    .full          (                ),
    .full_d        (                ),
    .top_valid     (q_out_top_valid ),
    .top           (q_out_top       )
);

//
// SQRT
//

SQRT u_SQRT(
    .clk       (clk            ),
    .rst_n     (rst_n          ),
    .in_valid  (sqrt_in_valid  ),
    .in_data   (sqrt_in_data   ),
    .out_valid (sqrt_out_valid ),
    .out_data  (sqrt_out_data  )
);

endmodule

//===============================================================
//   ALU
//===============================================================

module ALU_mult (
    input clk, rst_n,

    input        acc_mode,
    input        in_valid,
    input [63:0] a_in,
    input [83:0] b_in,
    input [83:0] c_in,

    output reg [83:0] out
);

reg [63:0] a;
reg [83:0] b, c;

wire signed [83:0] out_d = (a * b + c);

wire signed [63:0] a_d = in_valid? a_in : 0;
wire signed [83:0] b_d = in_valid? b_in : 0;
wire signed [83:0] c_d = acc_mode? out_d : (in_valid? c_in : 0);



always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        a <= 0;
        b <= 0;
        c <= 0;

        out <= 0;
    end
    else begin
        a <= a_d;
        b <= b_d;
        c <= c_d;

        out <= out_d;
    end
end

endmodule

module SQRT #(parameter WIDTH = 42) (
    input clk, rst_n,

    input               in_valid,
    input [2*WIDTH-1:0] in_data,

    output reg             out_valid,
    output     [WIDTH-1:0] out_data
);

reg [$clog2(WIDTH)-1:0] counter, counter_d;

reg [3*WIDTH-1:0] data, data_d;
reg   [WIDTH-1:0] answer, answer_d;

wire [3*WIDTH:0] sub = data - (answer << (2*WIDTH)) - (1 << (2*WIDTH-2));  

assign out_valid = (counter == 0);
assign out_data  = out_valid? answer : 0;

always @(*) begin
    data_d   = data;
    answer_d = answer;
    if (in_valid) begin
        data_d   = in_data;
        answer_d = 0;
    end
    else if (counter > 0) begin
        if (sub[3*WIDTH] == 1) begin
            data_d   = (data << 2);
            answer_d = (answer << 1);
        end
        else begin
            data_d   = (sub << 2);
            answer_d = (answer << 1) + 1;
        end
    end

    counter_d = counter;
    if (in_valid)         counter_d = WIDTH;
    else if (counter > 0) counter_d = counter - 1;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        data    <= 0;
        answer  <= 0;
        counter <= 0;
    end
    else begin
        data    <= data_d;
        answer  <= answer_d;
        counter <= counter_d;
    end
end

endmodule

module ALU (
    input clk, rst_n,

    input        in_valid,
    input  [1:0] in_op,
    input [63:0] in_left,
    input [63:0] in_right,

    output        out_valid,
    output [63:0] out,


    output reg        mult_valid,
    output reg [63:0] mult_a_in,
    output reg [83:0] mult_b_in,

    input      [83:0] mult_out
);

reg [1:0] valid_pipe;

reg         [1:0] op, op_d;
reg signed [63:0] left, left_d;
reg signed [63:0] right, right_d;
reg signed [63:0] result, result_d;

reg [1:0] mult_valids;

//
// Out
//

assign out_valid = valid_pipe[1];
assign out       = mult_valids[1]? mult_out : result;

//
// Counter
//

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        valid_pipe <= 0;
    end
    else begin
        valid_pipe <= {valid_pipe[0], in_valid};
    end
end

//
// Input
//

always @(*) begin
    op_d    = in_valid? in_op : 0;
    left_d  = in_valid? in_left : 0;
    right_d = in_valid? in_right : 0;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        op     <= 0;
        left   <= 0;
        right  <= 0;
    end
    else begin
        op     <= op_d;
        left   <= left_d;
        right  <= right_d;
    end
end

//
// ALU
//

always @(*) begin
    result_d = 0;
    case (op)
        2'b00: result_d = left + right;
        2'b01: result_d = left - right;
        2'b11: result_d = left >>> right[5:0];
    endcase
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        result <= 0;
    end
    else begin
        result <= result_d;
    end
end

//
// Mult
//

always @(*) begin
    mult_valid = 0;
    mult_a_in  = 0;
    mult_b_in  = 0;
    if (op_d == 2'b10) begin
        mult_valid = 1;
        mult_a_in  = left_d;
        mult_b_in  = right_d;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        mult_valids <= 0;
    end
    else begin
        mult_valids <= {mult_valids[0], mult_valid};
    end
end

endmodule

//===============================================================
//   Stack & Queue
//===============================================================

module Stack #(parameter WIDTH = 68,
               parameter SIZE  = 9) (
    input clk, rst_n,

    input             reset,
    input             push,
    input             pop,
    input [WIDTH-1:0] in_data,

    output             top_valid,
    output [WIDTH-1:0] top
);

// Data:
// In calc
// {00, 00, value}
// {10, op, right}
// {11, op, value}

integer i;

reg             valid   [SIZE-1:0];
reg             valid_d [SIZE-1:0];
reg [WIDTH-1:0] data    [SIZE-1:0];
reg [WIDTH-1:0] data_d  [SIZE-1:0];

assign top_valid = valid[0];
assign top       = top_valid? data[0] : 0;

always @(*) begin
    for (i = 0; i < SIZE; i = i + 1)  begin
        valid_d[i] = valid[i];
        data_d[i]  = data[i];
    end

    if (reset) begin
        for (i = 0; i < SIZE; i = i + 1)  begin
            valid_d[i] = 0;
            data_d[i]  = 0;
        end
    end

    if (push && !pop) begin
        for (i = 0; i < SIZE - 1; i = i + 1)  begin
            valid_d[i + 1] = valid[i];
            data_d[i + 1]  = data[i];
        end
        valid_d[0] = 1;
        data_d[0]  = in_data;
    end
    
    if (pop && !push) begin
        for (i = 0; i < SIZE - 1; i = i + 1)  begin
            valid_d[i] = valid[i + 1];
            data_d[i]  = data[i + 1];
        end
        valid_d[SIZE-1] = 0;
        data_d[SIZE-1]  = 0;
    end

    if (push && pop) begin
        valid_d[0] = 1;
        data_d[0]  = in_data;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < SIZE; i = i + 1) valid[i] <= 0;
        for (i = 0; i < SIZE; i = i + 1) data[i]  <= 0;
    end
    else begin
        for (i = 0; i < SIZE; i = i + 1) valid[i] <= valid_d[i];
        for (i = 0; i < SIZE; i = i + 1) data[i]  <= data_d[i];
    end
end

endmodule


module Queue #(parameter DATA_WIDTH = 16,
               parameter SIZE       = 8) (
    input clk, rst_n,

    input                   pop,
    input                   in_data_valid,
    input  [DATA_WIDTH-1:0] in_data,

    output                  full,
    output                  full_d,
    output                  top_valid,
    output [DATA_WIDTH-1:0] top
);

integer i;

reg       [SIZE-1:0] valid, valid_d;
reg [DATA_WIDTH-1:0] data   [SIZE-1:0];
reg [DATA_WIDTH-1:0] data_d [SIZE-1:0];

reg [SIZE-2:0] entry;

assign top_valid = valid[0];
assign top       = data[0];
assign full      = valid[SIZE-1];
assign full_d    = valid_d[SIZE-1];

always @(*) begin
    for (i = 0; i < SIZE-1; i = i + 1) begin
        entry[i] = valid[i] && !valid[i + 1];
    end
end

always @(*) begin
    for (i = 0; i < SIZE; i = i + 1) begin
        data_d[i]  = data[i];
        valid_d[i] = valid[i];
    end

    if (pop) begin
        valid_d[SIZE-1] = 0;
        data_d[SIZE-1]  = 0;
        for (i = 0; i < SIZE-1; i = i + 1) begin
            valid_d[i] = valid[i + 1];
            data_d[i]  = data[i + 1];
        end
    end
    
    if (pop && in_data_valid) begin
        if (valid[SIZE-1]) begin
            valid_d[SIZE-1] = 1;
            data_d[SIZE-1]  = in_data;
        end
        for (i = 0; i < SIZE-1; i = i + 1) begin
            if (entry[i]) begin
                valid_d[i] = 1;
                data_d[i]  = in_data;
            end
        end
    end

    if (!pop && in_data_valid) begin
        for (i = 0; i < SIZE-1; i = i + 1) begin
            if (entry[i]) begin
                valid_d[i + 1] = 1;
                data_d[i + 1]  = in_data;
            end
        end
        if (!valid[0]) begin
            valid_d[0] = 1;
            data_d[0]  = in_data;
        end
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < SIZE; i = i + 1) valid[i] <= 0;
        for (i = 0; i < SIZE; i = i + 1) data[i]  <= 0;
    end
    else begin
        for (i = 0; i < SIZE; i = i + 1) valid[i] <= valid_d[i];
        for (i = 0; i < SIZE; i = i + 1) data[i]  <= data_d[i];
    end
end

endmodule