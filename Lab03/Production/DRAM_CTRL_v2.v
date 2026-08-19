module DRAM_CTRL (
    input               clk,
    input               rst_n,
    
    // AXI4-Lite slave interface
    input [31:0]        aw_addr,
    input               aw_valid,
    output reg          aw_ready,
    input [63:0]        w_data,
    input               w_valid,
    output reg          w_ready,
    output wire [1:0]   b_resp,
    output wire         b_valid,
    input               b_ready,
    
    input [31:0]        ar_addr,
    input               ar_valid,
    output reg          ar_ready,
    output reg [63:0]   r_data,
    output wire [1:0]   r_resp,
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
reg [16:0] qi_in_data;

wire        qi_full;
wire        qi_full_d;
wire        qi_top_valid;
wire [16:0] qi_top;

// Queue W DATA
reg        qw_pop;
reg        qw_in_data_valid;
reg [63:0] qw_in_data;

wire        qw_full;
wire        qw_full_d;
wire        qw_top_valid;
wire [63:0] qw_top;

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
reg b_valid_buffer;
reg buf_ar_ready, ar_ready_d;
reg buf_aw_ready, aw_ready_d;
reg buf_w_ready, w_ready_d;

// bank controls
wire        read_stall, write_stall;
wire        instr_valid;
wire [16:0] instruction;

//
// Wires
//

wire [3:0] bank_cmd_ACT;
wire [3:0] bank_cmd_READ;
wire [3:0] bank_cmd_WRITE;
wire [3:0] bank_cmd_PRE;

wire cmd_ACT   = |(bank_cmd_ACT);
wire cmd_READ  = |(bank_cmd_READ);
wire cmd_WRITE = |(bank_cmd_WRITE);
wire cmd_PRE   = |(bank_cmd_PRE);

wire handshake_aw = (aw_valid && aw_ready);
wire handshake_w  = ( w_valid &&  w_ready);
wire handshake_b  = ( b_valid &&  b_ready);
wire handshake_ar = (ar_valid && ar_ready);
wire handshake_r  = ( r_valid &&  r_ready);

//
// CMD & Output
//

always @(*) begin
    dram_cmd_d = 4'b0111;
    if (cmd_ACT)   dram_cmd_d = 4'b0011;
    if (cmd_READ)  dram_cmd_d = 4'b0101;
    if (cmd_WRITE) dram_cmd_d = 4'b0100;
    if (cmd_PRE)   dram_cmd_d = 4'b0010;

    dram_ba_d = qi_top[15:14];
    
    dram_addr_d = 0;
    if (cmd_ACT)               dram_addr_d = qi_top[13:8];
    if (cmd_READ || cmd_WRITE) dram_addr_d = qi_top[7:0];

    dram_wdata = qw_top;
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
    ar_ready_d = 0;
    aw_ready_d = 0;
    w_ready_d  = 0;
    
    if (ar_valid && !qi_full_d) begin
        ar_ready_d = 1;
    end
    else if (aw_valid && w_valid && !qi_full_d && !qw_full_d) begin
        aw_ready_d = 1;
        w_ready_d  = 1;
    end

    //if (!handshake_ar && !handshake_aw && !handshake_w) begin
    //    if (ar_valid && (!qi_full || qi_pop)) begin
    //        ar_ready_d = 1;
    //    end
    //    else if (aw_valid && w_valid && (!qi_full || qi_pop) && (!qw_full || qw_pop)) begin
    //        aw_ready_d = 1;
    //        w_ready_d  = 1;
    //    end
    //end
    

    // ar_ready = 0;
    // aw_ready = 0;
    // w_ready = 0;
    // 
    // if (ar_valid && (!qi_full || qi_pop)) begin
    //     ar_ready = 1;
    // end
    // else if (aw_valid && w_valid && (!qi_full || qi_pop) && (!qw_full || qw_pop)) begin
    //     aw_ready = 1;
    //     w_ready = 1;
    // end

    r_data = qr_top;
end

assign b_resp  = 0;
assign b_valid = b_valid_buffer;

assign r_resp = 0;
assign r_valid = qr_top_valid;

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        b_valid_buffer <= 0;
        aw_ready       <= 0;
        ar_ready       <= 0;
        w_ready        <= 0;
    end
    else begin
        b_valid_buffer <= qw_pop;
        aw_ready       <= aw_ready_d;
        ar_ready       <= ar_ready_d;
        w_ready        <= w_ready_d;
    end
end

//
// Queue INST
//
always @(*) begin
    qi_pop = (cmd_READ || cmd_WRITE);
    qi_in_data_valid = (handshake_ar || handshake_aw);
    qi_in_data = 0;
    if (handshake_ar) qi_in_data = {1'b0, ar_addr[15:0]};
    if (handshake_aw) qi_in_data = {1'b1, aw_addr[15:0]};
end

Queue #(.DATA_WIDTH(17), .SIZE(16)) u_Queue_INST(
    .clk           (clk              ),
    .rst_n         (rst_n            ),
    .pop           (qi_pop           ),
    .in_data_valid (qi_in_data_valid ),
    .in_data       (qi_in_data       ),
    .full          (qi_full          ),
    .full_d        (qi_full_d        ),
    .top_valid     (qi_top_valid     ),
    .top           (qi_top           )
);

//
// Queue W DATA
//
always @(*) begin
    qw_in_data_valid = handshake_w;
    qw_in_data = handshake_w? w_data : 0;
end

Queue #(.DATA_WIDTH(64), .SIZE(8)) u_Queue_W_DATA(
    .clk           (clk              ),
    .rst_n         (rst_n            ),
    .pop           (qw_pop           ),
    .in_data_valid (qw_in_data_valid ),
    .in_data       (qw_in_data       ),
    .full          (qw_full          ),
    .full_d        (qw_full_d        ),
    .top_valid     (qw_top_valid     ),
    .top           (qw_top           )
);

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        qw_pop <= 0;
    end
    else begin
        qw_pop <= cmd_WRITE;
    end
end

//
// Queue R DATA
//
always @(*) begin
    qr_pop = handshake_r;
    qr_in_data_valid = dram_valid;
    qr_in_data = dram_valid? dram_rdata : 0;
end

Queue #(.DATA_WIDTH(64), .SIZE(4)) u_Queue_R_DATA(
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

assign read_stall  = qr_top_valid && !handshake_r;
assign write_stall = !qw_top_valid && !handshake_w;
assign instr_valid = qi_top_valid;
assign instruction = qi_top;

BANK_CTRL u_BANK_CTRL_0(
    .clk         (clk               ),
    .rst_n       (rst_n             ),
    .bank_index  (2'b00             ),
    .read_stall  (read_stall        ),
    .write_stall (write_stall       ),
    .instr_valid (instr_valid       ),
    .instruction (instruction       ),
    .cmd_ACT     (bank_cmd_ACT[0]   ),
    .cmd_READ    (bank_cmd_READ[0]  ),
    .cmd_WRITE   (bank_cmd_WRITE[0] ),
    .cmd_PRE     (bank_cmd_PRE[0]   )
);
BANK_CTRL u_BANK_CTRL_1(
    .clk         (clk               ),
    .rst_n       (rst_n             ),
    .bank_index  (2'b01             ),
    .read_stall  (read_stall        ),
    .write_stall (write_stall       ),
    .instr_valid (instr_valid       ),
    .instruction (instruction       ),
    .cmd_ACT     (bank_cmd_ACT[1]   ),
    .cmd_READ    (bank_cmd_READ[1]  ),
    .cmd_WRITE   (bank_cmd_WRITE[1] ),
    .cmd_PRE     (bank_cmd_PRE[1]   )
);
BANK_CTRL u_BANK_CTRL_2(
    .clk         (clk               ),
    .rst_n       (rst_n             ),
    .bank_index  (2'b10             ),
    .read_stall  (read_stall        ),
    .write_stall (write_stall       ),
    .instr_valid (instr_valid       ),
    .instruction (instruction       ),
    .cmd_ACT     (bank_cmd_ACT[2]   ),
    .cmd_READ    (bank_cmd_READ[2]  ),
    .cmd_WRITE   (bank_cmd_WRITE[2] ),
    .cmd_PRE     (bank_cmd_PRE[2]   )
);
BANK_CTRL u_BANK_CTRL_3(
    .clk         (clk               ),
    .rst_n       (rst_n             ),
    .bank_index  (2'b11             ),
    .read_stall  (read_stall        ),
    .write_stall (write_stall       ),
    .instr_valid (instr_valid       ),
    .instruction (instruction       ),
    .cmd_ACT     (bank_cmd_ACT[3]   ),
    .cmd_READ    (bank_cmd_READ[3]  ),
    .cmd_WRITE   (bank_cmd_WRITE[3] ),
    .cmd_PRE     (bank_cmd_PRE[3]   )
);


endmodule

module BANK_CTRL (
    input clk, rst_n,

    input  [1:0] bank_index,

    input        read_stall,
    input        write_stall,

    input        instr_valid,
    input [16:0] instruction, // {R/W, addr}

    output reg cmd_ACT  ,
    output reg cmd_READ ,
    output reg cmd_WRITE,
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
    cmd_WRITE = 0;
    cmd_PRE   = 0;

    if (instr_valid && instruction[15:14] == bank_index) begin
        case (bank_state)
            BS_P3: cmd_ACT = 1;
            BS_A3, BS_A4: begin
                if (instruction[13:8] == current_row) begin
                    if (instruction[16] == 0 && !read_stall)  cmd_READ = 1;
                    if (instruction[16] == 1 && !write_stall) cmd_WRITE = 1;
                end
            end
            BS_A5: begin
                if (instruction[13:8] == current_row) begin
                    if (instruction[16] == 0 && !read_stall)  cmd_READ = 1;
                    if (instruction[16] == 1 && !write_stall) cmd_WRITE = 1;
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

