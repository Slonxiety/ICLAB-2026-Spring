//############################################################################
//++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
//   (C) Copyright Laboratory System Integration and Silicon Implementation
//   All Right Reserved
//++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
//
//   ICLAB 2026 Spring Midterm Project: Dual-Core CPU 
//   Author                           : Ying-Yu Wang
//
//++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
//
//   File Name   : DCCPU.v
//   Module Name : DCCPU.v
//   Release version : V1.0
//
//++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
//############################################################################

module DCCPU(
// Input
    clk,
    rst_n,
// Output
    stall_1,
    stall_2,
//===== AXI-4 Instruction1 DRAM =====
    arid_m_inf_inst_1,
    araddr_m_inf_inst_1,
    arlen_m_inf_inst_1,
    arsize_m_inf_inst_1,
    arburst_m_inf_inst_1,
    arvalid_m_inf_inst_1,
    arready_m_inf_inst_1,

    rid_m_inf_inst_1,
    rdata_m_inf_inst_1,
    rresp_m_inf_inst_1,
    rlast_m_inf_inst_1,
    rvalid_m_inf_inst_1,
    rready_m_inf_inst_1,

    awid_m_inf_inst_1,
    awaddr_m_inf_inst_1,
    awsize_m_inf_inst_1,
    awburst_m_inf_inst_1,
    awlen_m_inf_inst_1,
    awvalid_m_inf_inst_1,
    awready_m_inf_inst_1,
                
    wdata_m_inf_inst_1,
    wlast_m_inf_inst_1,
    wvalid_m_inf_inst_1,
    wready_m_inf_inst_1,

    bid_m_inf_inst_1,
    bresp_m_inf_inst_1,
    bvalid_m_inf_inst_1,
    bready_m_inf_inst_1,
//===== AXI-4 Instruction2 DRAM =====
    arid_m_inf_inst_2,
    araddr_m_inf_inst_2,
    arlen_m_inf_inst_2,
    arsize_m_inf_inst_2,
    arburst_m_inf_inst_2,
    arvalid_m_inf_inst_2,
    arready_m_inf_inst_2,

    rid_m_inf_inst_2,
    rdata_m_inf_inst_2,
    rresp_m_inf_inst_2,
    rlast_m_inf_inst_2,
    rvalid_m_inf_inst_2,
    rready_m_inf_inst_2,

    awid_m_inf_inst_2,
    awaddr_m_inf_inst_2,
    awsize_m_inf_inst_2,
    awburst_m_inf_inst_2,
    awlen_m_inf_inst_2,
    awvalid_m_inf_inst_2,
    awready_m_inf_inst_2,
                
    wdata_m_inf_inst_2,
    wlast_m_inf_inst_2,
    wvalid_m_inf_inst_2,
    wready_m_inf_inst_2,

    bid_m_inf_inst_2,
    bresp_m_inf_inst_2,
    bvalid_m_inf_inst_2,
    bready_m_inf_inst_2,  
//===== AXI-4 Data DRAM =====
    arid_m_inf_data,
    araddr_m_inf_data,
    arlen_m_inf_data,
    arsize_m_inf_data,
    arburst_m_inf_data,
    arvalid_m_inf_data,
    arready_m_inf_data,

    rid_m_inf_data,
    rdata_m_inf_data,
    rresp_m_inf_data,
    rlast_m_inf_data,
    rvalid_m_inf_data,
    rready_m_inf_data,

    awid_m_inf_data,
    awaddr_m_inf_data,
    awsize_m_inf_data,
    awburst_m_inf_data,
    awlen_m_inf_data,
    awvalid_m_inf_data,
    awready_m_inf_data,
                
    wdata_m_inf_data,
    wlast_m_inf_data,
    wvalid_m_inf_data,
    wready_m_inf_data,

    bid_m_inf_data,
    bresp_m_inf_data,
    bvalid_m_inf_data,
    bready_m_inf_data
);
// Input port
input wire clk, rst_n;
// Output port
output reg  stall_1, stall_2;

parameter ID_WIDTH=4, ADDR_WIDTH=32, DATA_WIDTH=16, BURST_LEN=7;

// AXI Interface wire connecttion for pseudo-DRAM read/write
/* Hint:
  your AXI-4 interface could be designed as convertor in submodule(which used reg for output signal),
  therefore I declared output of AXI as wire in CPU
*/

//########################################### Instruction1 DRAM
// axi write addr channel 
// src master
output wire [ID_WIDTH-1:0]   awid_m_inf_inst_1; 
output wire [ADDR_WIDTH-1:0] awaddr_m_inf_inst_1;
output wire [2:0]            awsize_m_inf_inst_1; 
output wire [1:0]            awburst_m_inf_inst_1; 
output wire [BURST_LEN-1:0]  awlen_m_inf_inst_1;
output wire                  awvalid_m_inf_inst_1;
// src slave
input wire                   awready_m_inf_inst_1;
// -------------------------

// axi write data channel 
// src master
output wire [DATA_WIDTH-1:0] wdata_m_inf_inst_1;
output wire                  wlast_m_inf_inst_1;
output wire                  wvalid_m_inf_inst_1;
// src slave
input wire                   wready_m_inf_inst_1;

// axi write resp channel 
// src slave
input wire  [ID_WIDTH-1:0] bid_m_inf_inst_1; 
input wire  [1:0]          bresp_m_inf_inst_1; 
input wire                 bvalid_m_inf_inst_1;
// src master 
output wire                bready_m_inf_inst_1;
// ------------------------

// axi read addr channel 
// src master
output wire [ID_WIDTH-1:0]   arid_m_inf_inst_1; 
output wire [ADDR_WIDTH-1:0] araddr_m_inf_inst_1;
output wire [BURST_LEN-1:0]  arlen_m_inf_inst_1;
output wire [2:0]            arsize_m_inf_inst_1; 
output wire [1:0]            arburst_m_inf_inst_1; 
output wire                  arvalid_m_inf_inst_1;
// src slave
input wire                   arready_m_inf_inst_1;
// ------------------------

// axi read data channel 
// slave
input wire [ID_WIDTH-1:0]   rid_m_inf_inst_1; 
input wire [DATA_WIDTH-1:0] rdata_m_inf_inst_1;
input wire [1:0]            rresp_m_inf_inst_1; 
input wire                  rlast_m_inf_inst_1;
input wire                  rvalid_m_inf_inst_1;
// master
output wire                 rready_m_inf_inst_1;
// -----------------------------

//########################################### Instruction2 DRAM
// axi write addr channel 
// src master
output wire [ID_WIDTH-1:0]   awid_m_inf_inst_2; 
output wire [ADDR_WIDTH-1:0] awaddr_m_inf_inst_2;
output wire [2:0]            awsize_m_inf_inst_2; 
output wire [1:0]            awburst_m_inf_inst_2; 
output wire [BURST_LEN-1:0]  awlen_m_inf_inst_2;
output wire                  awvalid_m_inf_inst_2;
// src slave
input wire                   awready_m_inf_inst_2;
// -------------------------

// axi write data channel 
// src master
output wire [DATA_WIDTH-1:0] wdata_m_inf_inst_2;
output wire                  wlast_m_inf_inst_2;
output wire                  wvalid_m_inf_inst_2;
// src slave
input wire                   wready_m_inf_inst_2;

// axi write resp channel 
// src slave
input wire  [ID_WIDTH-1:0] bid_m_inf_inst_2; 
input wire  [1:0]          bresp_m_inf_inst_2; 
input wire                 bvalid_m_inf_inst_2;
// src master 
output wire                bready_m_inf_inst_2;
// ------------------------

// axi read addr channel 
// src master
output wire [ID_WIDTH-1:0]   arid_m_inf_inst_2; 
output wire [ADDR_WIDTH-1:0] araddr_m_inf_inst_2;
output wire [BURST_LEN-1:0]  arlen_m_inf_inst_2;
output wire [2:0]            arsize_m_inf_inst_2; 
output wire [1:0]            arburst_m_inf_inst_2; 
output wire                  arvalid_m_inf_inst_2;
// src slave
input wire                   arready_m_inf_inst_2;
// ------------------------

// axi read data channel 
// slave
input wire [ID_WIDTH-1:0]   rid_m_inf_inst_2; 
input wire [DATA_WIDTH-1:0] rdata_m_inf_inst_2;
input wire [1:0]            rresp_m_inf_inst_2; 
input wire                  rlast_m_inf_inst_2;
input wire                  rvalid_m_inf_inst_2;
// master
output wire                 rready_m_inf_inst_2;
// -----------------------------

//########################################### Data DRAM 
// axi write addr channel 
// src master
output wire [ID_WIDTH-1:0]   awid_m_inf_data; 
output wire [ADDR_WIDTH-1:0] awaddr_m_inf_data;
output wire [2:0]            awsize_m_inf_data; 
output wire [1:0]            awburst_m_inf_data; 
output wire [BURST_LEN-1:0]  awlen_m_inf_data;
output wire                  awvalid_m_inf_data;
// src slave
input wire                   awready_m_inf_data;
// -------------------------

// axi write data channel 
// src master
output wire [DATA_WIDTH-1:0] wdata_m_inf_data;
output wire                  wlast_m_inf_data;
output wire                  wvalid_m_inf_data;
// src slave
input wire                   wready_m_inf_data;

// axi write resp channel 
// src slave
input wire  [ID_WIDTH-1:0] bid_m_inf_data; 
input wire  [1:0]          bresp_m_inf_data; 
input wire                 bvalid_m_inf_data;
// src master 
output wire                bready_m_inf_data;
// ------------------------

// axi read addr channel 
// src master
output wire [ID_WIDTH-1:0]   arid_m_inf_data; 
output wire [ADDR_WIDTH-1:0] araddr_m_inf_data;
output wire [BURST_LEN-1:0]  arlen_m_inf_data;
output wire [2:0]            arsize_m_inf_data; 
output wire [1:0]            arburst_m_inf_data; 
output wire                  arvalid_m_inf_data;
// src slave
input wire                   arready_m_inf_data;
// ------------------------

// axi read data channel 
// slave
input wire [ID_WIDTH-1:0]   rid_m_inf_data; 
input wire [DATA_WIDTH-1:0] rdata_m_inf_data;
input wire [1:0]            rresp_m_inf_data; 
input wire                  rlast_m_inf_data;
input wire                  rvalid_m_inf_data;
// master
output wire                 rready_m_inf_data;
// -----------------------------
//
//
// 
/* Register in each core:
  There are sixteen registers in your CPU. You should not change the name of those registers.
  TA will check the value in each register when your core is not busy.
  If you change the name of registers below, you must get the fail in this lab.
*/
reg [15:0] core_1_r0, core_1_r1, core_1_r2, core_1_r3;
reg [15:0] core_1_r4, core_1_r5, core_1_r6, core_1_r7;
reg [15:0] core_2_r0, core_2_r1, core_2_r2, core_2_r3;
reg [15:0] core_2_r4, core_2_r5, core_2_r6, core_2_r7;
// -----------------------------

//###########################################
//
// Wrtie down your design below
//
//##################################################

parameter C_ADDR_W = 9;
parameter C_DATA_W = 5;

// Submodule signals
// ---------------- Main <-> IA_1 ----------------
reg         ia1_valid;
reg  [11:0] ia1_addr;

wire                  ia1_ready;
wire [DATA_WIDTH-1:0] ia1_inst;

// ---------------- Main <-> IA_2 ----------------
reg         ia2_valid;
reg  [11:0] ia2_addr;

wire                  ia2_ready;
wire [DATA_WIDTH-1:0] ia2_inst;

// ----------------- Main <-> DA -----------------
reg         da_valid;
reg         da_op;
reg  [11:0] da_addr;
reg  [15:0] da_data;
wire        da_ready;
wire [15:0] da_ret_data;
wire        da_axi_busy;

// ---------------- SRAM <-> IA 1 ----------------
wire                           ia1_sram_valid;
wire                           ia1_sram_op;
wire            [C_ADDR_W-3:0] ia1_sram_addr;
wire [DATA_WIDTH+C_DATA_W-1:0] ia1_sram_data;

wire                           ia1_sram_ready;

wire                           ia1_sram_ret_valid;
wire [DATA_WIDTH+C_DATA_W-1:0] ia1_sram_ret_data;

// ---------------- SRAM <-> IA 2 ----------------
wire                           ia2_sram_valid;
wire                           ia2_sram_op;
wire            [C_ADDR_W-3:0] ia2_sram_addr;
wire [DATA_WIDTH+C_DATA_W-1:0] ia2_sram_data;

wire                           ia2_sram_ready;

wire                           ia2_sram_ret_valid;
wire [DATA_WIDTH+C_DATA_W-1:0] ia2_sram_ret_data;

// ----------------- SRAM <-> DA -----------------
wire                           da_sram_seize;
wire                           da_sram_valid;
wire                           da_sram_op;
wire            [C_ADDR_W-2:0] da_sram_addr;
wire [DATA_WIDTH+C_DATA_W-1:0] da_sram_data;

wire                           da_sram_ready;

wire                           da_sram_ret_valid;
wire [DATA_WIDTH+C_DATA_W-1:0] da_sram_ret_data;

// -------------------- SRAM --------------------
wire                           WEB;
wire            [C_ADDR_W-1:0] A;
wire [DATA_WIDTH+C_DATA_W-1:0] DI;
wire [DATA_WIDTH+C_DATA_W-1:0] DO;


// Main module signals
//-----------------------------------------------

parameter S_WAIT_INST = 2'd0;
parameter S_LW_QUEUE  = 2'd1;
parameter S_COMPLETE  = 2'd2;
parameter S_AWAIT_DA  = 2'd3;

// Registers
reg [15:0] core_1_reg_d [7:0];
reg [15:0] core_2_reg_d [7:0];

// IC & PC
reg [12:0] pc1, pc1_d;
reg [12:0] pc2, pc2_d;

reg [5:0] ic, ic_d;

// Cores states & output
reg [2:0] core_state, core_state_d;

reg [1:0] c1_state, c1_state_d;
reg [1:0] c2_state, c2_state_d;

reg core_stall;

// Core stage 1 (IF + ID)
reg        s1_valid;
reg        s1_core;
reg [15:0] s1_inst;

reg [15:0] s1_queue, s1_queue_d;

wire [15:0] s1_rs, s1_rt;

// Core stage 2 (ALU)
reg               s2_valid, s2_valid_d;
reg               s2_core,  s2_core_d;
reg         [3:0] s2_op,    s2_op_d; // 0-7: r type, 8-15: other
reg signed [15:0] s2_r1,    s2_r1_d;
reg signed [15:0] s2_r2,    s2_r2_d;
reg signed  [6:0] s2_imm,   s2_imm_d;
reg         [2:0] s2_rd,    s2_rd_d;
reg         [2:0] s2_rl,    s2_rl_d;

reg signed [15:0] alu_out;

wire s2_beq_inst;
wire s2_jump_inst;
wire s2_equal;

// Core stage 3 (WB)
reg        s3_valid, s3_valid_d;
reg        s3_core , s3_core_d ;
reg  [1:0] s3_op   , s3_op_d   ; // 0: write, 1: mult_write, 2: lw, 3: sw
reg  [2:0] s3_r1   , s3_r1_d   ;
reg  [2:0] s3_r2   , s3_r2_d   ;
reg [15:0] s3_upp  , s3_upp_d  ;
reg [15:0] s3_low  , s3_low_d  ;

// Output
reg stall_1_d;
reg stall_2_d;

//
// Submodule interactions
//
wire handshake_ia_1 = (ia1_valid && ia1_ready);
wire handshake_ia_2 = (ia2_valid && ia2_ready);

wire handshake_da = (da_valid && da_ready);
wire da_stall = (da_valid && !da_ready);

always @(*) begin
    ia1_valid = (c1_state == S_WAIT_INST) && !pc1[12] && !(s2_valid && s2_core == 0);
    ia2_valid = (c2_state == S_WAIT_INST) && !pc2[12] && !(s2_valid && s2_core == 1);
    ia1_addr = pc1;
    ia2_addr = pc2;

    da_valid = 0;
    da_op    = 0;
    da_addr  = 0;
    da_data  = 0;
    if (s3_valid) begin
        if (s3_op == 2) begin // lw
            da_valid = 1;
            da_op    = 0;
            da_addr  = s3_low;
        end
        if (s3_op == 3) begin // sw
            da_valid = 1;
            da_op    = 1;
            da_addr  = s3_low;
            da_data  = s3_upp;
        end
    end
end

//
// Registers
//

always @(*) begin
    core_1_reg_d[0] = core_1_r0;
    core_1_reg_d[1] = core_1_r1;
    core_1_reg_d[2] = core_1_r2;
    core_1_reg_d[3] = core_1_r3;
    core_1_reg_d[4] = core_1_r4;
    core_1_reg_d[5] = core_1_r5;
    core_1_reg_d[6] = core_1_r6;
    core_1_reg_d[7] = core_1_r7;
    
    core_2_reg_d[0] = core_2_r0;
    core_2_reg_d[1] = core_2_r1;
    core_2_reg_d[2] = core_2_r2;
    core_2_reg_d[3] = core_2_r3;
    core_2_reg_d[4] = core_2_r4;
    core_2_reg_d[5] = core_2_r5;
    core_2_reg_d[6] = core_2_r6;
    core_2_reg_d[7] = core_2_r7;

    if (s3_valid) begin
        case (s3_op)
            2'b00: begin // write
                if (s3_core == 0) core_1_reg_d[s3_r2] = s3_low;
                else              core_2_reg_d[s3_r2] = s3_low;
            end
            2'b01: begin // mult_write
                if (s3_core == 0) begin
                    core_1_reg_d[s3_r1] = s3_upp;
                    core_1_reg_d[s3_r2] = s3_low;
                end
                else begin
                    core_2_reg_d[s3_r1] = s3_upp;
                    core_2_reg_d[s3_r2] = s3_low;
                end
            end
            2'b10: begin // lw
                if (handshake_da) begin
                    if (s3_core == 0) core_1_reg_d[s3_r2] = da_ret_data;
                    else              core_2_reg_d[s3_r2] = da_ret_data;
                end
            end
        endcase
    end
end
always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        core_1_r0 <= 0;
        core_1_r1 <= 0;
        core_1_r2 <= 0;
        core_1_r3 <= 0;
        core_1_r4 <= 0;
        core_1_r5 <= 0;
        core_1_r6 <= 0;
        core_1_r7 <= 0;
        
        core_2_r0 <= 0;
        core_2_r1 <= 0;
        core_2_r2 <= 0;
        core_2_r3 <= 0;
        core_2_r4 <= 0;
        core_2_r5 <= 0;
        core_2_r6 <= 0;
        core_2_r7 <= 0;
    end
    else begin
        core_1_r0 <= core_1_reg_d[0];
        core_1_r1 <= core_1_reg_d[1];
        core_1_r2 <= core_1_reg_d[2];
        core_1_r3 <= core_1_reg_d[3];
        core_1_r4 <= core_1_reg_d[4];
        core_1_r5 <= core_1_reg_d[5];
        core_1_r6 <= core_1_reg_d[6];
        core_1_r7 <= core_1_reg_d[7];
        
        core_2_r0 <= core_2_reg_d[0];
        core_2_r1 <= core_2_reg_d[1];
        core_2_r2 <= core_2_reg_d[2];
        core_2_r3 <= core_2_reg_d[3];
        core_2_r4 <= core_2_reg_d[4];
        core_2_r5 <= core_2_reg_d[5];
        core_2_r6 <= core_2_reg_d[6];
        core_2_r7 <= core_2_reg_d[7];
    end
end

//
// IC & PC
//

always @(*) begin
    ic_d  = ic;
    pc1_d = pc1;
    pc2_d = pc2;

    if (s1_valid) begin
        if (s1_core == 0) begin
            pc1_d = pc1 + 1;
        end
        else begin
            pc2_d = pc2 + 1;
        end
    end
    if (s2_valid) begin
        if (s2_jump_inst) begin
            if (s2_core == 0) pc1_d = s2_r1;
            else              pc2_d = s2_r1;
        end
        if (s2_beq_inst && s2_equal) begin
            if (s2_core == 0) pc1_d = alu_out;
            else              pc2_d = alu_out;
        end
    end

end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        ic  <= 0;
        pc1 <= 0;
        pc2 <= 0;
    end
    else begin
        ic  <= ic_d;
        pc1 <= pc1_d;
        pc2 <= pc2_d;
    end
end
//
// Core state
//
reg [1:0] c1_next_state, c2_next_state;

always @(*) begin
    c1_next_state = c1_state;
    case (c1_state)
        S_WAIT_INST: begin
            if (handshake_ia_1) begin
                if (ia1_inst[15:13] == 3'b100 && c2_state == S_WAIT_INST) begin
                    c1_next_state = S_LW_QUEUE;
                end
                else if (ia1_inst[15:13] == 3'b100 || ia1_inst[15:13] == 3'b101) begin
                    c1_next_state = S_AWAIT_DA;
                end
                else begin
                    c1_next_state = S_COMPLETE;
                end
            end
        end
        S_LW_QUEUE: begin
            if (c2_state != S_WAIT_INST)
                c1_next_state = S_AWAIT_DA;
        end
        S_AWAIT_DA: begin
            if (s3_valid && !da_stall && s3_core == 0)
                c1_next_state = S_COMPLETE;
        end
    endcase

    c2_next_state = c2_state;
    case (c2_state)
        S_WAIT_INST: begin
            if (handshake_ia_2) begin
                if (ia2_inst[15:13] == 3'b100 && c1_state == S_WAIT_INST) begin
                    c2_next_state = S_LW_QUEUE;
                end
                else if (ia2_inst[15:13] == 3'b100 || ia2_inst[15:13] == 3'b101) begin
                    c2_next_state = S_AWAIT_DA;
                end
                else begin
                    c2_next_state = S_COMPLETE;
                end
            end
        end
        S_LW_QUEUE: begin
            if (c1_state != S_WAIT_INST)
                c2_next_state = S_AWAIT_DA;
        end
        S_AWAIT_DA: begin
            if (s3_valid && !da_stall && s3_core == 1)
                c2_next_state = S_COMPLETE;
        end
    endcase

    c1_state_d = c1_next_state;
    c2_state_d = c2_next_state;
    if (c1_next_state == S_COMPLETE && c2_next_state == S_COMPLETE) begin
        c1_state_d = S_WAIT_INST;
        c2_state_d = S_WAIT_INST;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        c1_state <= 0;
        c2_state <= 0;
    end
    else begin
        c1_state <= c1_state_d;
        c2_state <= c2_state_d;
    end
end


//
// Core stage 1
//

always @(*) begin
    s1_valid = 0;
    s1_core  = 0;
    s1_inst  = 0;
    s1_queue_d = s1_queue;

    if (handshake_ia_1) begin
        if (ia1_inst[15:13] == 3'b100 && c2_state == S_WAIT_INST) begin
            s1_queue_d = ia1_inst;
        end
        else begin
            s1_valid = 1;
            s1_core  = 0;
            s1_inst  = ia1_inst;
        end
    end
    else if (handshake_ia_2) begin
        if (ia2_inst[15:13] == 3'b100 && c1_state == S_WAIT_INST) begin
            s1_queue_d = ia2_inst;
        end
        else begin
            s1_valid = 1;
            s1_core  = 1;
            s1_inst  = ia2_inst;
        end
    end
    else if (c1_state == S_LW_QUEUE && c2_state != S_WAIT_INST) begin
        s1_valid = 1;
        s1_core  = 0;
        s1_inst  = s1_queue;
    end
    else if (c1_state != S_WAIT_INST && c2_state == S_LW_QUEUE) begin
        s1_valid = 1;
        s1_core  = 1;
        s1_inst  = s1_queue;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        s1_queue <= 0;
    end
    else begin
        s1_queue <= s1_queue_d;
    end
end

// Assign to stage 2

assign s1_rs = (s1_core == 0)? core_1_reg_d[s1_inst[12:10]] : core_2_reg_d[s1_inst[12:10]];
assign s1_rt = (s1_core == 0)? core_1_reg_d[s1_inst[ 9: 7]] : core_2_reg_d[s1_inst[ 9: 7]];

always @(*) begin
    s2_valid_d = 0;
    s2_core_d  = 0;
    s2_op_d    = 0;
    s2_r1_d    = 0;
    s2_r2_d    = 0;
    s2_imm_d   = 0;
    s2_rd_d    = 0;
    s2_rl_d    = 0;
    if (s2_valid && da_stall && !(s2_beq_inst || s2_jump_inst)) begin
        s2_valid_d = s2_valid;
        s2_core_d  = s2_core ;
        s2_op_d    = s2_op   ;
        s2_r1_d    = s2_r1   ;
        s2_r2_d    = s2_r2   ;
        s2_imm_d   = s2_imm  ;
        s2_rd_d    = s2_rd   ;
        s2_rl_d    = s2_rl   ;
    end
    else if (s1_valid) begin
        s2_valid_d = 1;
        s2_core_d  = s1_core;
        case (s1_inst[15:13])
            3'b000: begin // R type
                s2_op_d = {1'b0, s1_inst[3:1]};
                s2_r1_d = s1_rs;
                s2_r2_d = s1_rt;
                s2_rd_d = s1_inst[6:4];
            end
            3'b001: begin // Mult
                s2_op_d  = {1'b1, s1_inst[15:13]};
                s2_r1_d  = s1_rs;
                s2_r2_d  = s1_rt;
                s2_rd_d  = s1_inst[6:4];
                s2_rl_d  = s1_inst[3:1];
            end
            3'b111: begin // Jump
                s2_op_d  = {1'b1, s1_inst[15:13]};
                s2_r1_d  = s1_inst[12:1];
            end
            default: begin // I type
                s2_op_d  = {1'b1, s1_inst[15:13]};
                s2_r1_d  = s1_rs;
                s2_r2_d  = s1_rt;
                s2_imm_d = s1_inst[6:0];
                s2_rd_d  = s1_inst[9:7];
            end
        endcase
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        s2_valid <= 0;
        s2_core  <= 0;
        s2_op    <= 0;
        s2_r1    <= 0;
        s2_r2    <= 0;
        s2_imm   <= 0;
        s2_rl    <= 0;
        s2_rd    <= 0;
    end
    else begin
        s2_valid <= s2_valid_d;
        s2_core  <= s2_core_d ;
        s2_op    <= s2_op_d   ;
        s2_r1    <= s2_r1_d   ;
        s2_r2    <= s2_r2_d   ;
        s2_imm   <= s2_imm_d  ;
        s2_rl    <= s2_rl_d   ;
        s2_rd    <= s2_rd_d   ;
    end
end

//
// Core stage 2
//

assign s2_beq_inst  = s2_valid && (s2_op == 4'b1110);
assign s2_jump_inst = s2_valid && (s2_op == 4'b1111);
assign s2_equal    = (s2_r1 == s2_r2);

wire signed [15:0] alu_left  = (!s2_beq_inst)? s2_r1 : (s2_core? pc2 : pc1);
wire signed [15:0] alu_right = s2_op[3]? s2_imm : s2_r2;

always @(*) begin
    alu_out = 0;
    case (s2_op)
        // ADD, ADDI, LW, SW, BEQ (pc + imm)
        4'b0000, 4'b1010, 4'b1100, 4'b1101, 4'b1110: alu_out = alu_left + alu_right;
        // SUB, SUBI
        4'b0001, 4'b1011: alu_out = alu_left - alu_right;
        4'b0010: alu_out = alu_left & alu_right;
        4'b0011: alu_out = alu_left | alu_right;

        4'b0100: alu_out = ~(alu_left & alu_right);
        4'b0101: alu_out = ~(alu_left | alu_right);
        4'b0110: alu_out =  (alu_left ^ alu_right);
        4'b0111: alu_out =  (alu_left < alu_right);
    endcase
end

wire signed [31:0] s2_mult_out = s2_r1 * s2_r2;

// Assign to stage 3
always @(*) begin
    s3_valid_d = 0;
    s3_core_d  = 0;
    s3_op_d    = 0;
    s3_r1_d    = 0;
    s3_r2_d    = 0;
    s3_upp_d   = 0;
    s3_low_d   = 0;
    if (da_stall) begin
        s3_valid_d = s3_valid;
        s3_core_d  = s3_core ;
        s3_op_d    = s3_op   ;
        s3_r1_d    = s3_r1   ;
        s3_r2_d    = s3_r2   ;
        s3_upp_d   = s3_upp  ;
        s3_low_d   = s3_low  ;
    end
    else if (s2_valid && s2_op != 4'b1110 && s2_op != 4'b1111) begin // Except beq & jump
        s3_valid_d = 1;
        s3_core_d  = s2_core;

        case (s2_op)
            4'b1001: begin // Mult [s3_r1] <= s3_upp, [s3_r2] <= s3_low
                s3_op_d  = 1;
                s3_r1_d  = s2_rd;
                s3_r2_d  = s2_rl;
                s3_upp_d = s2_mult_out[31:16];
                s3_low_d = s2_mult_out[15: 0];
            end
            4'b1100: begin // LW: D[addr] => rt, r2 = rt, addr = lower
                s3_op_d  = 2;
                s3_r2_d  = s2_rd;
                s3_low_d = alu_out;
            end
            4'b1101: begin // SW: D[addr] <= data, data = upper = rt, addr = lower
                s3_op_d  = 3;
                s3_upp_d = s2_r2;
                s3_low_d = alu_out;
            end
            default: begin // Else [s3_r2] <= s3_low
                s3_op_d  = 0;
                s3_r2_d  = s2_rd;
                s3_low_d = alu_out;
            end
        endcase
    end
end
always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        s3_valid <= 0;
        s3_core  <= 0;
        s3_op    <= 0;
        s3_r1    <= 0;
        s3_r2    <= 0;
        s3_upp   <= 0;
        s3_low   <= 0;
    end
    else begin
        s3_valid <= s3_valid_d;
        s3_core  <= s3_core_d ;
        s3_op    <= s3_op_d   ;
        s3_r1    <= s3_r1_d   ;
        s3_r2    <= s3_r2_d   ;
        s3_upp   <= s3_upp_d  ;
        s3_low   <= s3_low_d  ;
    end
end


//
// Output
//

always @(*) begin
    stall_1_d = 1;
    stall_2_d = 1;
    if (s3_valid && !da_stall) begin
        if (s3_core == 0) stall_1_d = 0;
        else              stall_2_d = 0;
    end
    if (s2_beq_inst || s2_jump_inst) begin
        if (s2_core == 0) stall_1_d = 0;
        else              stall_2_d = 0;
    end
end


always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        stall_1 <= 1;
        stall_2 <= 1;
    end
    else begin
        stall_1 <= stall_1_d;
        stall_2 <= stall_2_d;
    end
end

// ===============================================================
//  					Submodules
// ===============================================================

Instruction_Access u_Instruction_Access_1(
    .clk                (clk                  ),
    .rst_n              (rst_n                ),
    .ia_valid           (ia1_valid            ),
    .ia_addr            (ia1_addr             ),
    .ia_ready           (ia1_ready            ),
    .ia_inst            (ia1_inst             ),
    .ia_sram_valid      (ia1_sram_valid       ),
    .ia_sram_op         (ia1_sram_op          ),
    .ia_sram_addr       (ia1_sram_addr        ),
    .ia_sram_data       (ia1_sram_data        ),
    .ia_sram_ready      (ia1_sram_ready       ),
    .ia_sram_ret_valid  (ia1_sram_ret_valid   ),
    .ia_sram_ret_data   (ia1_sram_ret_data    ),
    .awid_m_inf_inst    (awid_m_inf_inst_1    ),
    .awaddr_m_inf_inst  (awaddr_m_inf_inst_1  ),
    .awsize_m_inf_inst  (awsize_m_inf_inst_1  ),
    .awburst_m_inf_inst (awburst_m_inf_inst_1 ),
    .awlen_m_inf_inst   (awlen_m_inf_inst_1   ),
    .awvalid_m_inf_inst (awvalid_m_inf_inst_1 ),
    .awready_m_inf_inst (awready_m_inf_inst_1 ),
    .wdata_m_inf_inst   (wdata_m_inf_inst_1   ),
    .wlast_m_inf_inst   (wlast_m_inf_inst_1   ),
    .wvalid_m_inf_inst  (wvalid_m_inf_inst_1  ),
    .wready_m_inf_inst  (wready_m_inf_inst_1  ),
    .bid_m_inf_inst     (bid_m_inf_inst_1     ),
    .bresp_m_inf_inst   (bresp_m_inf_inst_1   ),
    .bvalid_m_inf_inst  (bvalid_m_inf_inst_1  ),
    .bready_m_inf_inst  (bready_m_inf_inst_1  ),
    .arid_m_inf_inst    (arid_m_inf_inst_1    ),
    .araddr_m_inf_inst  (araddr_m_inf_inst_1  ),
    .arlen_m_inf_inst   (arlen_m_inf_inst_1   ),
    .arsize_m_inf_inst  (arsize_m_inf_inst_1  ),
    .arburst_m_inf_inst (arburst_m_inf_inst_1 ),
    .arvalid_m_inf_inst (arvalid_m_inf_inst_1 ),
    .arready_m_inf_inst (arready_m_inf_inst_1 ),
    .rid_m_inf_inst     (rid_m_inf_inst_1     ),
    .rdata_m_inf_inst   (rdata_m_inf_inst_1   ),
    .rresp_m_inf_inst   (rresp_m_inf_inst_1   ),
    .rlast_m_inf_inst   (rlast_m_inf_inst_1   ),
    .rvalid_m_inf_inst  (rvalid_m_inf_inst_1  ),
    .rready_m_inf_inst  (rready_m_inf_inst_1  )
);

Instruction_Access u_Instruction_Access_2(
    .clk                (clk                  ),
    .rst_n              (rst_n                ),
    .ia_valid           (ia2_valid            ),
    .ia_addr            (ia2_addr             ),
    .ia_ready           (ia2_ready            ),
    .ia_inst            (ia2_inst             ),
    .ia_sram_valid      (ia2_sram_valid       ),
    .ia_sram_op         (ia2_sram_op          ),
    .ia_sram_addr       (ia2_sram_addr        ),
    .ia_sram_data       (ia2_sram_data        ),
    .ia_sram_ready      (ia2_sram_ready       ),
    .ia_sram_ret_valid  (ia2_sram_ret_valid   ),
    .ia_sram_ret_data   (ia2_sram_ret_data    ),
    .awid_m_inf_inst    (awid_m_inf_inst_2    ),
    .awaddr_m_inf_inst  (awaddr_m_inf_inst_2  ),
    .awsize_m_inf_inst  (awsize_m_inf_inst_2  ),
    .awburst_m_inf_inst (awburst_m_inf_inst_2 ),
    .awlen_m_inf_inst   (awlen_m_inf_inst_2   ),
    .awvalid_m_inf_inst (awvalid_m_inf_inst_2 ),
    .awready_m_inf_inst (awready_m_inf_inst_2 ),
    .wdata_m_inf_inst   (wdata_m_inf_inst_2   ),
    .wlast_m_inf_inst   (wlast_m_inf_inst_2   ),
    .wvalid_m_inf_inst  (wvalid_m_inf_inst_2  ),
    .wready_m_inf_inst  (wready_m_inf_inst_2  ),
    .bid_m_inf_inst     (bid_m_inf_inst_2     ),
    .bresp_m_inf_inst   (bresp_m_inf_inst_2   ),
    .bvalid_m_inf_inst  (bvalid_m_inf_inst_2  ),
    .bready_m_inf_inst  (bready_m_inf_inst_2  ),
    .arid_m_inf_inst    (arid_m_inf_inst_2    ),
    .araddr_m_inf_inst  (araddr_m_inf_inst_2  ),
    .arlen_m_inf_inst   (arlen_m_inf_inst_2   ),
    .arsize_m_inf_inst  (arsize_m_inf_inst_2  ),
    .arburst_m_inf_inst (arburst_m_inf_inst_2 ),
    .arvalid_m_inf_inst (arvalid_m_inf_inst_2 ),
    .arready_m_inf_inst (arready_m_inf_inst_2 ),
    .rid_m_inf_inst     (rid_m_inf_inst_2     ),
    .rdata_m_inf_inst   (rdata_m_inf_inst_2   ),
    .rresp_m_inf_inst   (rresp_m_inf_inst_2   ),
    .rlast_m_inf_inst   (rlast_m_inf_inst_2   ),
    .rvalid_m_inf_inst  (rvalid_m_inf_inst_2  ),
    .rready_m_inf_inst  (rready_m_inf_inst_2  )
);

Data_Access u_Data_Access(
    .clk                (clk                ),
    .rst_n              (rst_n              ),
    .da_valid           (da_valid           ),
    .da_op              (da_op              ),
    .da_addr            (da_addr            ),
    .da_data            (da_data            ),
    .da_ready           (da_ready           ),
    .da_ret_data        (da_ret_data        ),
    .da_axi_busy        (da_axi_busy        ),
    .da_sram_seize      (da_sram_seize      ),
    .da_sram_valid      (da_sram_valid      ),
    .da_sram_op         (da_sram_op         ),
    .da_sram_addr       (da_sram_addr       ),
    .da_sram_data       (da_sram_data       ),
    .da_sram_ready      (da_sram_ready      ),
    .da_sram_ret_valid  (da_sram_ret_valid  ),
    .da_sram_ret_data   (da_sram_ret_data   ),
    .awid_m_inf_data    (awid_m_inf_data    ),
    .awaddr_m_inf_data  (awaddr_m_inf_data  ),
    .awsize_m_inf_data  (awsize_m_inf_data  ),
    .awburst_m_inf_data (awburst_m_inf_data ),
    .awlen_m_inf_data   (awlen_m_inf_data   ),
    .awvalid_m_inf_data (awvalid_m_inf_data ),
    .awready_m_inf_data (awready_m_inf_data ),
    .wdata_m_inf_data   (wdata_m_inf_data   ),
    .wlast_m_inf_data   (wlast_m_inf_data   ),
    .wvalid_m_inf_data  (wvalid_m_inf_data  ),
    .wready_m_inf_data  (wready_m_inf_data  ),
    .bid_m_inf_data     (bid_m_inf_data     ),
    .bresp_m_inf_data   (bresp_m_inf_data   ),
    .bvalid_m_inf_data  (bvalid_m_inf_data  ),
    .bready_m_inf_data  (bready_m_inf_data  ),
    .arid_m_inf_data    (arid_m_inf_data    ),
    .araddr_m_inf_data  (araddr_m_inf_data  ),
    .arlen_m_inf_data   (arlen_m_inf_data   ),
    .arsize_m_inf_data  (arsize_m_inf_data  ),
    .arburst_m_inf_data (arburst_m_inf_data ),
    .arvalid_m_inf_data (arvalid_m_inf_data ),
    .arready_m_inf_data (arready_m_inf_data ),
    .rid_m_inf_data     (rid_m_inf_data     ),
    .rdata_m_inf_data   (rdata_m_inf_data   ),
    .rresp_m_inf_data   (rresp_m_inf_data   ),
    .rlast_m_inf_data   (rlast_m_inf_data   ),
    .rvalid_m_inf_data  (rvalid_m_inf_data  ),
    .rready_m_inf_data  (rready_m_inf_data  )
);

Arbitrator u_Arbitrator(
    .clk                (clk                ),
    .rst_n              (rst_n              ),
    .ia1_sram_valid     (ia1_sram_valid     ),
    .ia1_sram_op        (ia1_sram_op        ),
    .ia1_sram_addr      (ia1_sram_addr      ),
    .ia1_sram_data      (ia1_sram_data      ),
    .ia1_sram_ready     (ia1_sram_ready     ),
    .ia1_sram_ret_valid (ia1_sram_ret_valid ),
    .ia1_sram_ret_data  (ia1_sram_ret_data  ),
    .ia2_sram_valid     (ia2_sram_valid     ),
    .ia2_sram_op        (ia2_sram_op        ),
    .ia2_sram_addr      (ia2_sram_addr      ),
    .ia2_sram_data      (ia2_sram_data      ),
    .ia2_sram_ready     (ia2_sram_ready     ),
    .ia2_sram_ret_valid (ia2_sram_ret_valid ),
    .ia2_sram_ret_data  (ia2_sram_ret_data  ),
    .da_sram_seize      (da_sram_seize      ),
    .da_sram_valid      (da_sram_valid      ),
    .da_sram_op         (da_sram_op         ),
    .da_sram_addr       (da_sram_addr       ),
    .da_sram_data       (da_sram_data       ),
    .da_sram_ready      (da_sram_ready      ),
    .da_sram_ret_valid  (da_sram_ret_valid  ),
    .da_sram_ret_data   (da_sram_ret_data   ),
    .WEB                (WEB                ),
    .A                  (A                  ),
    .DI                 (DI                 ),
    .DO                 (DO                 )
);

SRAM_512X21 u_SRAM_512X21 (
    .A0(A[0]), .A1(A[1]), .A2(A[2]), .A3(A[3]), .A4(A[4]), .A5(A[5]), .A6(A[6]), .A7(A[7]), .A8(A[8]),

    .DO0  (DO[  0]), .DO1  (DO[  1]), .DO2  (DO[  2]), .DO3  (DO[  3]), .DO4  (DO[  4]), .DO5  (DO[  5]), .DO6  (DO[  6]), 
    .DO7  (DO[  7]), .DO8  (DO[  8]), .DO9  (DO[  9]), .DO10 (DO[ 10]), .DO11 (DO[ 11]), .DO12 (DO[ 12]), .DO13 (DO[ 13]), 
    .DO14 (DO[ 14]), .DO15 (DO[ 15]), .DO16 (DO[ 16]), .DO17 (DO[ 17]), .DO18 (DO[ 18]), .DO19 (DO[ 19]), .DO20 (DO[ 20]),

    .DI0  (DI[  0]), .DI1  (DI[  1]), .DI2  (DI[  2]), .DI3  (DI[  3]), .DI4  (DI[  4]), .DI5  (DI[  5]), .DI6  (DI[  6]), 
    .DI7  (DI[  7]), .DI8  (DI[  8]), .DI9  (DI[  9]), .DI10 (DI[ 10]), .DI11 (DI[ 11]), .DI12 (DI[ 12]), .DI13 (DI[ 13]), 
    .DI14 (DI[ 14]), .DI15 (DI[ 15]), .DI16 (DI[ 16]), .DI17 (DI[ 17]), .DI18 (DI[ 18]), .DI19 (DI[ 19]), .DI20 (DI[ 20]),

    .CK(clk), .WEB(WEB), .OE(1'b1), .CS(1'b1)   
);

endmodule


module Instruction_Access #(parameter ID_WIDTH   = 4,
                            parameter ADDR_WIDTH = 32,
                            parameter DATA_WIDTH = 16,
                            parameter BURST_LEN  = 7,
                            parameter POSTFIX_W  = 1,
                            
                            parameter C_ADDR_W  = 7,
                            parameter C_DATA_W  = 5) (
    input clk, rst_n,

    // ---------------- Main ----------------
    input        ia_valid,
    input [11:0] ia_addr,

    output                  ia_ready,
    output [DATA_WIDTH-1:0] ia_inst,
    
    // ---------------- SRAM ----------------
    output reg                           ia_sram_valid,
    output reg                           ia_sram_op,
    output reg            [C_ADDR_W-1:0] ia_sram_addr,
    output reg [DATA_WIDTH+C_DATA_W-1:0] ia_sram_data,

    input                               ia_sram_ready,

    input                           ia_sram_ret_valid,
    input [DATA_WIDTH+C_DATA_W-1:0] ia_sram_ret_data,

    // ------------ AXI Channels ------------
    // Write Address
    output [ID_WIDTH-1:0]   awid_m_inf_inst, 
    output [ADDR_WIDTH-1:0] awaddr_m_inf_inst,
    output [2:0]            awsize_m_inf_inst, 
    output [1:0]            awburst_m_inf_inst, 
    output [BURST_LEN-1:0]  awlen_m_inf_inst,
    output                  awvalid_m_inf_inst,
    
    input                   awready_m_inf_inst,

    // Write Data
    output [DATA_WIDTH-1:0] wdata_m_inf_inst,
    output                  wlast_m_inf_inst,
    output                  wvalid_m_inf_inst,
    
    input                   wready_m_inf_inst,

    // Write Resp
    input [ID_WIDTH-1:0] bid_m_inf_inst, 
    input [1:0]          bresp_m_inf_inst, 
    input                bvalid_m_inf_inst,
    
    output               bready_m_inf_inst,
    
    // --------------------------------------
    // Read Address
    output reg [ID_WIDTH-1:0]   arid_m_inf_inst, 
    output reg [ADDR_WIDTH-1:0] araddr_m_inf_inst,
    output reg [BURST_LEN-1:0]  arlen_m_inf_inst,
    output reg [2:0]            arsize_m_inf_inst, 
    output reg [1:0]            arburst_m_inf_inst, 
    output reg                  arvalid_m_inf_inst,
    
    input                       arready_m_inf_inst,

    // Read Data
    input     [ID_WIDTH-1:0]   rid_m_inf_inst, 
    input     [DATA_WIDTH-1:0] rdata_m_inf_inst,
    input     [1:0]            rresp_m_inf_inst, 
    input                      rlast_m_inf_inst,
    input                      rvalid_m_inf_inst,
    
    output reg                 rready_m_inf_inst
);

//
// Parameters
//

// ADDR_WIDTH = PREFIX_W + (C_WIDTH + C_ADDR) + POSTFIX_W
parameter PREFIX_W  = ADDR_WIDTH - (C_ADDR_W + C_DATA_W) - POSTFIX_W;

parameter INIT_BURST   = (1 << C_ADDR_W) - 1;
parameter SINGLE_BURST = 31;
parameter MAX_ADDR     = (1 << (C_ADDR_W + C_DATA_W)) - 1;

// Cache states
parameter CS_INIT    = 3'd0;
parameter CS_IDLE    = 3'd1;
parameter CS_READ_1  = 3'd2;
parameter CS_READ_2  = 3'd3;
parameter CS_READ_3C = 3'd4; // sram consecutive
parameter CS_READ_3B = 3'd5; // sram break
parameter CS_MISS    = 3'd6;

// Bus states
parameter BS_IDLE    = 2'd0;
parameter BS_R_VALID = 2'd1;
parameter BS_R_READY = 2'd2;

//
// Declaration
//

reg [2:0] cache_state, cache_state_d;
reg [1:0] bus_state, bus_state_d;

reg                         data_valid, data_valid_d;
reg [C_ADDR_W+C_DATA_W-1:0] addr, addr_d;
reg        [DATA_WIDTH-1:0] data, data_d;

//
// Wires
//
wire tag_miss  = ia_valid && (addr[C_ADDR_W-1:0] != ia_addr[C_ADDR_W-1:0]);
wire addr_miss = ia_valid && 
        (ia_addr[C_ADDR_W+C_DATA_W-1:C_ADDR_W] != ia_sram_ret_data[DATA_WIDTH+C_DATA_W-1:DATA_WIDTH]);

//
// Handshakes
//

wire handshake_dram_ar = (arvalid_m_inf_inst && arready_m_inf_inst);
wire handshake_dram_r  = (rvalid_m_inf_inst  && rready_m_inf_inst);
wire handshake_sram    = (ia_sram_valid && ia_sram_ready);

//
// Main
//

assign ia_ready = (cache_state == CS_READ_3B || cache_state == CS_READ_3C)
         && !tag_miss && !addr_miss && ia_valid;
assign ia_inst  = ia_ready? ia_sram_ret_data[DATA_WIDTH-1:0] : 0;

//
// SRAM
//

always @(*) begin
    ia_sram_valid = 0;
    ia_sram_op    = 0;
    ia_sram_addr  = 0;
    ia_sram_data  = 0;
    if (data_valid) begin
        ia_sram_valid = 1;
        ia_sram_op    = 1;
        ia_sram_addr  = addr[C_ADDR_W-1:0];
        ia_sram_data  = {addr[C_ADDR_W+C_DATA_W-1:C_ADDR_W], data};
    end
    else if (cache_state == CS_IDLE && !data_valid) begin
        ia_sram_valid = 1;
        ia_sram_addr  = ia_addr[C_ADDR_W-1:0];
    end
    else if (cache_state == CS_READ_2) begin
        ia_sram_valid = 1;
        ia_sram_addr  = addr[C_ADDR_W-1:0] + 1;
    end
end

//
// Write channels (Unused for instruction)
//
assign awid_m_inf_inst    = 0;
assign awaddr_m_inf_inst  = 0;
assign awsize_m_inf_inst  = 0;
assign awburst_m_inf_inst = 0;
assign awlen_m_inf_inst   = 0;
assign awvalid_m_inf_inst = 0;

assign wdata_m_inf_inst   = 0;
assign wlast_m_inf_inst   = 0;
assign wvalid_m_inf_inst  = 0;

assign bready_m_inf_inst  = 0;

//
// Read channels
//

reg                  arvalid_m_inf_inst_d;
reg [ID_WIDTH-1:0]   arid_m_inf_inst_d   ;
reg [ADDR_WIDTH-1:0] araddr_m_inf_inst_d ;
reg [BURST_LEN-1:0]  arlen_m_inf_inst_d  ;
reg [2:0]            arsize_m_inf_inst_d ;
reg [1:0]            arburst_m_inf_inst_d;

reg rready_m_inf_inst_d;

always @(*) begin
    arid_m_inf_inst_d    = 0;

    arvalid_m_inf_inst_d = arvalid_m_inf_inst;
    araddr_m_inf_inst_d  = araddr_m_inf_inst ;
    arlen_m_inf_inst_d   = arlen_m_inf_inst  ;
    arsize_m_inf_inst_d  = arsize_m_inf_inst ;
    arburst_m_inf_inst_d = arburst_m_inf_inst;
    if (bus_state == BS_IDLE) begin
        if (cache_state == CS_INIT) begin
            arvalid_m_inf_inst_d = 1;
            araddr_m_inf_inst_d  = 0;
            arlen_m_inf_inst_d   = 127;
        end
        if (cache_state == CS_MISS) begin
            arvalid_m_inf_inst_d = 1;
            araddr_m_inf_inst_d  = {{PREFIX_W{1'b0}}, addr, {POSTFIX_W{1'b0}}};
            if (MAX_ADDR - addr < SINGLE_BURST) 
                arlen_m_inf_inst_d = (MAX_ADDR - addr);
            else
                arlen_m_inf_inst_d = SINGLE_BURST;
        end
        arsize_m_inf_inst_d  = 3'b001;
        arburst_m_inf_inst_d = 2'b01;
    end
    if (handshake_dram_ar) begin
        arvalid_m_inf_inst_d = 0;
        araddr_m_inf_inst_d  = 0;
        arlen_m_inf_inst_d   = 0;
        arsize_m_inf_inst_d  = 0;
        arburst_m_inf_inst_d = 0;
    end

    rready_m_inf_inst_d = !data_valid_d;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        arvalid_m_inf_inst <= 0;
        arid_m_inf_inst    <= 0;
        araddr_m_inf_inst  <= 0;
        arlen_m_inf_inst   <= 0;
        arsize_m_inf_inst  <= 0;
        arburst_m_inf_inst <= 0;

        rready_m_inf_inst  <= 0;
    end
    else begin
        arvalid_m_inf_inst <= arvalid_m_inf_inst_d ;
        arid_m_inf_inst    <= arid_m_inf_inst_d    ;
        araddr_m_inf_inst  <= araddr_m_inf_inst_d  ;
        arlen_m_inf_inst   <= arlen_m_inf_inst_d   ;
        arsize_m_inf_inst  <= arsize_m_inf_inst_d  ;
        arburst_m_inf_inst <= arburst_m_inf_inst_d ;

        rready_m_inf_inst  <= rready_m_inf_inst_d;
    end
end

//
// Cache state & Bus state
//

always @(*) begin
    cache_state_d = cache_state;
    case (cache_state)
        CS_INIT, CS_MISS: begin
            if (handshake_dram_r && rlast_m_inf_inst)
                cache_state_d = CS_IDLE;
        end
        CS_IDLE: begin
            if (!data_valid && handshake_sram)
                cache_state_d = CS_READ_1;
        end
        CS_READ_1: cache_state_d = CS_READ_2;
        CS_READ_2: begin
            if (handshake_sram) cache_state_d = CS_READ_3C;
            else                cache_state_d = CS_READ_3B;
        end
        CS_READ_3C: begin
            if (!ia_valid || tag_miss) cache_state_d = CS_IDLE;
            else if (addr_miss)        cache_state_d = CS_MISS;
            else                       cache_state_d = CS_READ_2;
        end
        CS_READ_3B: begin
            if (addr_miss) cache_state_d = CS_MISS;
            else           cache_state_d = CS_IDLE;
        end
    endcase
end

always @(*) begin
    bus_state_d = bus_state;
    case (bus_state)
        BS_IDLE: begin
            if (cache_state == CS_INIT || cache_state == CS_MISS) begin
                bus_state_d = BS_R_VALID;
            end
        end
        BS_R_VALID: begin
            if (handshake_dram_ar)
                bus_state_d = BS_R_READY;
        end
        BS_R_READY: begin
            if (handshake_dram_r && rlast_m_inf_inst)
                bus_state_d = BS_IDLE;
        end 
    endcase
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        bus_state   <= BS_IDLE;
        cache_state <= CS_INIT;
    end
    else begin
        bus_state   <= bus_state_d;
        cache_state <= cache_state_d;
    end
end

//
// Address & Data
//
always @(*) begin
    data_valid_d = data_valid;
    data_d       = data;
    if (handshake_sram) begin
        data_valid_d = 0;
        data_d       = 0;
    end 
    if (handshake_dram_r) begin
        data_valid_d = 1;
        data_d       = rdata_m_inf_inst;
    end

    addr_d = addr;
    if (cache_state_d == CS_READ_1) begin
        addr_d = ia_addr;
    end
    if (cache_state == CS_READ_3C && cache_state_d == CS_READ_2) begin
        addr_d = addr + 1;
    end
    if (data_valid && handshake_sram) begin
        addr_d = addr + 1;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        data_valid <= 0;
        data       <= 0;
        addr       <= 0;
    end
    else begin
        data_valid <= data_valid_d;
        data       <= data_d;
        addr       <= addr_d;
    end
end

endmodule


module Data_Access #(parameter ID_WIDTH   = 4,
                     parameter ADDR_WIDTH = 32,
                     parameter DATA_WIDTH = 16,
                     parameter BURST_LEN  = 7,
                     parameter POSTFIX_W  = 1,

                     parameter C_ADDR_W   = 8,
                     parameter C_DATA_W   = 5) (
    input clk, rst_n,

    // ---------------- Main ----------------
    input             da_valid,
    input             da_op,
    input      [11:0] da_addr,
    input      [15:0] da_data,

    output reg        da_ready,
    output reg [15:0] da_ret_data,

    output reg        da_axi_busy,
    
    // ---------------- SRAM ----------------
    output reg                           da_sram_seize,

    output reg                           da_sram_valid,
    output reg                           da_sram_op,
    output reg            [C_ADDR_W-1:0] da_sram_addr,
    output reg [DATA_WIDTH+C_DATA_W-1:0] da_sram_data,

    input                                da_sram_ready,

    input                           da_sram_ret_valid,
    input [DATA_WIDTH+C_DATA_W-1:0] da_sram_ret_data,

    // ------------ AXI Channels ------------
    // Write Address
    output reg [ID_WIDTH-1:0]   awid_m_inf_data, 
    output reg [ADDR_WIDTH-1:0] awaddr_m_inf_data,
    output reg [2:0]            awsize_m_inf_data, 
    output reg [1:0]            awburst_m_inf_data, 
    output reg [BURST_LEN-1:0]  awlen_m_inf_data,
    output reg                  awvalid_m_inf_data,
    
    input                   awready_m_inf_data,

    // Write Data
    output reg [DATA_WIDTH-1:0] wdata_m_inf_data,
    output reg                  wlast_m_inf_data,
    output reg                  wvalid_m_inf_data,
    
    input                       wready_m_inf_data,

    // Write Resp
    input [ID_WIDTH-1:0] bid_m_inf_data, 
    input [1:0]          bresp_m_inf_data, 
    input                bvalid_m_inf_data,
    
    output reg           bready_m_inf_data,
    
    // --------------------------------------
    // Read Address
    output reg [ID_WIDTH-1:0]   arid_m_inf_data, 
    output reg [ADDR_WIDTH-1:0] araddr_m_inf_data,
    output reg [BURST_LEN-1:0]  arlen_m_inf_data,
    output reg [2:0]            arsize_m_inf_data, 
    output reg [1:0]            arburst_m_inf_data, 
    output reg                  arvalid_m_inf_data,
    
    input                       arready_m_inf_data,

    // Read Data
    input     [ID_WIDTH-1:0]   rid_m_inf_data, 
    input     [DATA_WIDTH-1:0] rdata_m_inf_data,
    input     [1:0]            rresp_m_inf_data, 
    input                      rlast_m_inf_data,
    input                      rvalid_m_inf_data,
    
    output reg                 rready_m_inf_data
);

parameter W_BLOCK      = 4;
parameter SINGLE_BURST = (1 << W_BLOCK) - 1;

// CACHE State
parameter CS_IDLE     = 3'd0;
parameter CS_LOOKUP_1 = 3'd1;
parameter CS_LOOKUP_2 = 3'd2;
parameter CS_R_MISS   = 3'd3;
parameter CS_W_MISS   = 3'd4;
parameter CS_W_HIT_S1 = 3'd5;
parameter CS_W_HIT_S2 = 3'd6;

// OP State
parameter OPS_IDLE      = 3'd0;
parameter OPS_LOOKUP1   = 3'd1;
parameter OPS_LOOKUP2   = 3'd2;
parameter OPS_W_SRAM_S  = 3'd3;
parameter OPS_W_DRAM_S  = 3'd4;
parameter OPS_R_DRAM_BI = 3'd5;
parameter OPS_M_SRAM_B  = 3'd6;
parameter OPS_R_DRAM_B  = 3'd7;

// BUS State
parameter BS_IDLE     = 3'd0; 
parameter BS_R_VALID  = 3'd1;
parameter BS_R_READY  = 3'd2;
parameter BS_WA_VALID = 3'd3;
parameter BS_WD_VALID = 3'd4;
parameter BS_W_READY  = 3'd5;

// ===============================================================
//  					Signal Declaration 
// ===============================================================

// states
reg [2:0] cache_state, cache_state_d;
reg [2:0] op_state, op_state_d;
reg [2:0] bus_state, bus_state_d;

reg op_complete;

// sets
reg [7:0] s1_valids, s1_valids_d;
reg [7:0] s2_valids, s2_valids_d;

// block control
reg [4:0] counter, counter_d;

// data buffer
reg                           data_valid, data_valid_d;
reg [C_DATA_W+DATA_WIDTH-1:0] data, data_d;

//
// Wires
//

wire [4:0] tag      = da_addr[11:7];
wire [2:0] index_s1 = da_addr[6:4];
wire [2:0] index_s2 = da_addr[6:4] ^ da_addr[9:7];
wire [3:0] offset   = da_addr[3:0];

wire s1_block_valid = s1_valids[index_s1];
wire s2_block_valid = s2_valids[index_s2];

wire [4:0] sram_tag = da_sram_ret_data[C_DATA_W+DATA_WIDTH-1:DATA_WIDTH];

//
// Handshakes
//

wire handshake_dram_aw = (awvalid_m_inf_data && awready_m_inf_data);
wire handshake_dram_w  = (wvalid_m_inf_data && wready_m_inf_data);
wire handshake_dram_b  = (bready_m_inf_data && bvalid_m_inf_data);

wire handshake_dram_ar = (arvalid_m_inf_data && arready_m_inf_data);
wire handshake_dram_r  = (rready_m_inf_data && rvalid_m_inf_data);

wire handshake_sram = (da_sram_valid && da_sram_ready);

//
// Cache state, Op state, Bus state
//
always @(*) begin
    cache_state_d = cache_state;
    case (cache_state)
        CS_IDLE: begin
            if (da_valid && op_state == OPS_IDLE) begin
                if (s1_block_valid)  cache_state_d = CS_LOOKUP_1;
                else if (da_op == 0) cache_state_d = CS_R_MISS;
                else                 cache_state_d = CS_W_MISS;
            end
        end
        CS_LOOKUP_1: begin
            if (da_sram_ret_valid) begin
                if (sram_tag == tag) begin
                    if (da_op == 0) cache_state_d = CS_IDLE;
                    else            cache_state_d = CS_W_HIT_S1;
                end
                else begin
                    if (s2_block_valid)  cache_state_d = CS_LOOKUP_2;
                    else if (da_op == 0) cache_state_d = CS_R_MISS;
                    else                 cache_state_d = CS_W_MISS;
                end
            end
        end
        CS_LOOKUP_2: begin
            if (sram_tag == tag) begin
                if (da_op == 0) cache_state_d = CS_IDLE;
                else            cache_state_d = CS_W_HIT_S2;
            end
            else begin
                if (da_op == 0) cache_state_d = CS_R_MISS;
                else            cache_state_d = CS_W_MISS;
            end
        end
        CS_R_MISS, CS_W_MISS, CS_W_HIT_S1, CS_W_HIT_S2: begin
            if (op_complete) cache_state_d = CS_IDLE;
        end
    endcase
end

always @(*) begin
    op_state_d  = op_state;
    op_complete = 0;
    case (op_state)
        OPS_IDLE: begin
            if (cache_state == CS_IDLE && da_valid) begin
                if (s1_block_valid) op_state_d = OPS_LOOKUP1;
            end
            if (cache_state == CS_R_MISS) begin
                op_state_d = OPS_R_DRAM_BI;
            end
            if (cache_state == CS_W_HIT_S1 || cache_state == CS_W_HIT_S2)  
                op_state_d = OPS_W_SRAM_S;
            if (cache_state == CS_W_MISS) 
                op_state_d = OPS_W_DRAM_S;
        end
        OPS_LOOKUP1: begin
            if (handshake_sram) begin
                if (s2_block_valid) op_state_d = OPS_LOOKUP2;
                else                op_state_d = OPS_IDLE;
            end
        end
        OPS_LOOKUP2: begin
            if (handshake_sram) op_state_d = OPS_IDLE;
        end
        OPS_W_SRAM_S: begin
            if (handshake_sram) op_state_d = OPS_W_DRAM_S;
        end
        OPS_W_DRAM_S: begin
            if (handshake_dram_b) begin  // handshake_dram_w
                op_state_d = OPS_IDLE;
                op_complete = 1;
            end
        end
        OPS_R_DRAM_BI: begin
            if (s1_block_valid) op_state_d = OPS_M_SRAM_B;
            else                op_state_d = OPS_R_DRAM_B;
        end
        OPS_M_SRAM_B: begin
            if (counter == 31) op_state_d = OPS_R_DRAM_B;
        end
        OPS_R_DRAM_B: begin
            if (counter == 30 && handshake_sram) begin
                op_state_d = OPS_IDLE;
                op_complete = 1;
            end
        end
    endcase
end

always @(*) begin
    bus_state_d = bus_state;
    case (bus_state)
        BS_IDLE: begin
            if (op_state == OPS_R_DRAM_BI) bus_state_d = BS_R_VALID;
            if (op_state == OPS_W_DRAM_S)  bus_state_d = BS_WA_VALID;
        end

        BS_R_VALID: if (handshake_dram_ar)                     bus_state_d = BS_R_READY;
        BS_R_READY: if (handshake_dram_r && rlast_m_inf_data)  bus_state_d = BS_IDLE;
        
        BS_WA_VALID: if (handshake_dram_aw)                    bus_state_d = BS_WD_VALID;
        BS_WD_VALID: if (handshake_dram_w && wlast_m_inf_data) bus_state_d = BS_W_READY;
        BS_W_READY : if (handshake_dram_b)                     bus_state_d = BS_IDLE;
    endcase
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        cache_state <= CS_IDLE;
        op_state    <= OPS_IDLE;
        bus_state   <= BS_IDLE;
    end
    else begin
        cache_state <= cache_state_d;
        op_state    <= op_state_d;
        bus_state   <= bus_state_d;
    end
end

//
// Set valids
//
always @(*) begin
    s1_valids_d = s1_valids;
    if (op_state == OPS_R_DRAM_B) begin
        s1_valids_d[index_s1] = 1;
    end

    s2_valids_d = s2_valids;
    if (op_state == OPS_M_SRAM_B && da_sram_op == 1) begin
        s2_valids_d[index_s1 ^ data[18:16]] = 1;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        s1_valids <= 0;
        s2_valids <= 0;
    end
    else begin
        s1_valids <= s1_valids_d;
        s2_valids <= s2_valids_d;
    end
end

//
// Main
//

always @(*) begin
    da_ready    = 0;
    da_ret_data = 0;
    case (cache_state)
        CS_LOOKUP_1, CS_LOOKUP_2: begin
            if (da_op == 0 && da_sram_ret_valid && sram_tag == tag) begin
                da_ready    = 1;
                da_ret_data = da_sram_ret_data[15:0];
            end
        end
        CS_W_MISS, CS_W_HIT_S1, CS_W_HIT_S2: begin
            if (op_complete) begin
                da_ready = 1;
            end
        end
    endcase

    da_axi_busy = !(bus_state == BS_IDLE);
end

//
// SRAM
//

always @(*) begin
    da_sram_seize = 0;
    da_sram_valid = 0;
    da_sram_op    = 0;
    da_sram_addr  = 0;
    da_sram_data  = 0;
    case (op_state)
        OPS_LOOKUP1: begin
            da_sram_seize = 1;
            da_sram_valid = 1;
            da_sram_op    = 0;
            da_sram_addr  = {1'b0, index_s1, offset};
        end
        OPS_LOOKUP2: begin
            da_sram_seize = 1;
            da_sram_valid = 1;
            da_sram_op    = 0;
            da_sram_addr  = {1'b1, index_s2, offset};
        end
        OPS_W_SRAM_S: begin
            if (cache_state == CS_W_HIT_S1) begin
                da_sram_seize = 1;
                da_sram_valid = 1;
                da_sram_op    = 1;
                da_sram_addr  = {1'b0, index_s1, offset};
                da_sram_data  = {tag, da_data};
            end
            if (cache_state == CS_W_HIT_S2) begin
                da_sram_seize = 1;
                da_sram_valid = 1;
                da_sram_op    = 1;
                da_sram_addr  = {1'b1, index_s2, offset};
                da_sram_data  = {tag, da_data};
            end
        end
        OPS_M_SRAM_B: begin
            da_sram_seize = 1;

            if (counter[2] == 0) begin
                da_sram_valid = 1;
                da_sram_op    = 0;
                da_sram_addr  = {1'b0, index_s1, counter[4:3], counter[1:0]};
            end
            else begin
                da_sram_valid     = 1;
                da_sram_op        = 1;
                da_sram_addr[7]   = 1;
                da_sram_addr[6:4] = index_s1 ^ data[18:16];
                da_sram_addr[3:0] = {counter[4:3], counter[1:0]};
                da_sram_data      = data;
            end
        end
        OPS_R_DRAM_B: begin
            if (data_valid) begin
                da_sram_valid = 1;
                da_sram_op    = 1;
                da_sram_addr  = {1'b0, index_s1, counter[4:1]};
                da_sram_data  = {tag, data[15:0]};
            end
        end
    endcase
end

//
// Block control & Data buffer
//
always @(*) begin
    counter_d = counter;
    if (op_state == OPS_M_SRAM_B) begin
        counter_d = counter + 1;
    end
    if (op_state == OPS_R_DRAM_B && handshake_sram) begin
        counter_d = counter + 2;
    end
end

always @(*) begin
    data_valid_d = data_valid;
    data_d       = data;
    if (op_state == OPS_M_SRAM_B) begin
        data_valid_d = (counter != 31);
        data_d       = da_sram_ret_valid? da_sram_ret_data : 0;
    end
    if (op_state == OPS_R_DRAM_B) begin
        if (handshake_sram) begin
            data_valid_d = 0;
            data_d       = 0;
        end
        if (handshake_dram_r) begin
            data_valid_d = 1;
            data_d       = rdata_m_inf_data;
        end
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        counter    <= 0;

        data_valid <= 0;
        data       <= 0;
    end
    else begin
        counter    <= counter_d;

        data_valid <= data_valid_d;
        data       <= data_d;
    end
end

//
// AW & W channel
//
reg                  awvalid_m_inf_data_d;
reg [ID_WIDTH-1:0]   awid_m_inf_data_d   ;
reg [ADDR_WIDTH-1:0] awaddr_m_inf_data_d ;
reg [2:0]            awsize_m_inf_data_d ;
reg [1:0]            awburst_m_inf_data_d;
reg [BURST_LEN-1:0]  awlen_m_inf_data_d  ;

reg                  wvalid_m_inf_data_d;
reg [DATA_WIDTH-1:0] wdata_m_inf_data_d ;
reg                  wlast_m_inf_data_d ;
reg                  bready_m_inf_data_d;

always @(*) begin
    // AW
    awid_m_inf_data_d    = 0;
    
    awvalid_m_inf_data_d = awvalid_m_inf_data;
    awaddr_m_inf_data_d  = awaddr_m_inf_data ;
    awlen_m_inf_data_d   = awlen_m_inf_data  ;
    awburst_m_inf_data_d = awburst_m_inf_data;
    awsize_m_inf_data_d  = awsize_m_inf_data ;

    if (bus_state_d == BS_WA_VALID) begin
        awvalid_m_inf_data_d = 1;
        awaddr_m_inf_data_d  = {da_addr, {POSTFIX_W{1'b0}}} + 'h1000;
        awlen_m_inf_data_d   = 0;
        awsize_m_inf_data_d  = 3'b001;
        awburst_m_inf_data_d = 2'b01;
    end

    if (handshake_dram_aw) begin
        awvalid_m_inf_data_d = 0;
        awaddr_m_inf_data_d  = 0;
        awlen_m_inf_data_d   = 0;
        awburst_m_inf_data_d = 0;
        awsize_m_inf_data_d  = 0;
    end

    // W
    wvalid_m_inf_data_d = wvalid_m_inf_data;
    wdata_m_inf_data_d  = wdata_m_inf_data ;
    wlast_m_inf_data_d  = wlast_m_inf_data ;
    
    if (handshake_dram_w) begin
        wvalid_m_inf_data_d = 0;
        wdata_m_inf_data_d  = 0;
        wlast_m_inf_data_d  = 0;
    end

    if (bus_state_d == BS_WD_VALID) begin
        wvalid_m_inf_data_d = 1;
        wdata_m_inf_data_d  = da_data;
        wlast_m_inf_data_d  = 1; 
    end

    bready_m_inf_data_d  = (bus_state_d == BS_W_READY);
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        awvalid_m_inf_data <= 0;
        awid_m_inf_data    <= 0;
        awaddr_m_inf_data  <= 0;
        awlen_m_inf_data   <= 0;
        awsize_m_inf_data  <= 0;
        awburst_m_inf_data <= 0;

        wvalid_m_inf_data <= 0;
        wdata_m_inf_data  <= 0;
        wlast_m_inf_data  <= 0;
        bready_m_inf_data <= 0;
    end
    else begin
        awvalid_m_inf_data <= awvalid_m_inf_data_d;
        awid_m_inf_data    <= awid_m_inf_data_d   ;
        awaddr_m_inf_data  <= awaddr_m_inf_data_d ;
        awlen_m_inf_data   <= awlen_m_inf_data_d  ;
        awsize_m_inf_data  <= awsize_m_inf_data_d ;
        awburst_m_inf_data <= awburst_m_inf_data_d;

        wvalid_m_inf_data <= wvalid_m_inf_data_d;
        wdata_m_inf_data  <= wdata_m_inf_data_d ;
        wlast_m_inf_data  <= wlast_m_inf_data_d ;
        bready_m_inf_data <= bready_m_inf_data_d;
    end
end


//
// AR & R channel
//

reg                  arvalid_m_inf_data_d;
reg [ID_WIDTH-1:0]   arid_m_inf_data_d   ;
reg [ADDR_WIDTH-1:0] araddr_m_inf_data_d ;
reg [BURST_LEN-1:0]  arlen_m_inf_data_d  ;
reg [2:0]            arsize_m_inf_data_d ;
reg [1:0]            arburst_m_inf_data_d;

reg                  rready_m_inf_data_d ;

always @(*) begin
    arid_m_inf_data_d    = 0;

    arvalid_m_inf_data_d = arvalid_m_inf_data;
    araddr_m_inf_data_d  = araddr_m_inf_data ;
    arlen_m_inf_data_d   = arlen_m_inf_data  ;
    arsize_m_inf_data_d  = arsize_m_inf_data ;
    arburst_m_inf_data_d = arburst_m_inf_data;

    if (bus_state_d == BS_R_VALID) begin
        arvalid_m_inf_data_d = 1;
        araddr_m_inf_data_d  = {da_addr[11:W_BLOCK], {W_BLOCK{1'b0}}, {POSTFIX_W{1'b0}}} + 'h1000;
        arlen_m_inf_data_d   = SINGLE_BURST;
        arsize_m_inf_data_d  = 3'b001;
        arburst_m_inf_data_d = 2'b01;
    end

    if (handshake_dram_ar) begin
        arvalid_m_inf_data_d = 0;
        araddr_m_inf_data_d  = 0;
        arlen_m_inf_data_d   = 0;
        arsize_m_inf_data_d  = 0;
        arburst_m_inf_data_d = 0;
    end

    rready_m_inf_data_d = !data_valid_d;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        arvalid_m_inf_data <= 0;
        arid_m_inf_data    <= 0;
        araddr_m_inf_data  <= 0;
        arlen_m_inf_data   <= 0;
        arsize_m_inf_data  <= 0;
        arburst_m_inf_data <= 0;
        rready_m_inf_data  <= 0;
    end
    else begin
        arvalid_m_inf_data <= arvalid_m_inf_data_d;
        arid_m_inf_data    <= arid_m_inf_data_d   ;
        araddr_m_inf_data  <= araddr_m_inf_data_d ;
        arlen_m_inf_data   <= arlen_m_inf_data_d  ;
        arsize_m_inf_data  <= arsize_m_inf_data_d ;
        arburst_m_inf_data <= arburst_m_inf_data_d;
        rready_m_inf_data  <= rready_m_inf_data_d ;
    end
end


endmodule



module Arbitrator #(parameter DATA_WIDTH = 16,
                    parameter C_ADDR_W   = 9,
                    parameter C_DATA_W   = 5) (
    input clk, rst_n,

    // ----------------- IA_1 ----------------- (0 - 127)
    input                           ia1_sram_valid,
    input                           ia1_sram_op,
    input            [C_ADDR_W-3:0] ia1_sram_addr,
    input [DATA_WIDTH+C_DATA_W-1:0] ia1_sram_data,

    output                          ia1_sram_ready,

    output                           ia1_sram_ret_valid,
    output [DATA_WIDTH+C_DATA_W-1:0] ia1_sram_ret_data,

    // ----------------- IA_2 ----------------- (128 - 255)
    input                           ia2_sram_valid,
    input                           ia2_sram_op,
    input            [C_ADDR_W-3:0] ia2_sram_addr,
    input [DATA_WIDTH+C_DATA_W-1:0] ia2_sram_data,

    output                          ia2_sram_ready,

    output                           ia2_sram_ret_valid,
    output [DATA_WIDTH+C_DATA_W-1:0] ia2_sram_ret_data,

    // -----------------  DA  ----------------- (256 - 511)
    input                           da_sram_seize,
    input                           da_sram_valid,
    input                           da_sram_op,
    input            [C_ADDR_W-2:0] da_sram_addr,
    input [DATA_WIDTH+C_DATA_W-1:0] da_sram_data,

    output                          da_sram_ready,

    output                           da_sram_ret_valid,
    output [DATA_WIDTH+C_DATA_W-1:0] da_sram_ret_data,

    // ----------------- SRAM -----------------
    output reg                           WEB,
    output reg            [C_ADDR_W-1:0] A,
    output reg [DATA_WIDTH+C_DATA_W-1:0] DI,
    input      [DATA_WIDTH+C_DATA_W-1:0] DO
);

reg [1:0] judge;
reg [1:0] arbitration;
reg [1:0] arbitration_pipe [2:0];

reg                           WEB_d;
reg            [C_ADDR_W-1:0] A_d;
reg [DATA_WIDTH+C_DATA_W-1:0] DI_d;

reg [DATA_WIDTH+C_DATA_W-1:0] DO_buf;

// Judge
wire [1:0] judge_d = judge + 1;

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        judge <= 0;
    end
    else begin
        judge <= judge_d;
    end
end

// Arbitration & Pipe

parameter GRANT_NONE = 2'd0;
parameter GRANT_IA1  = 2'd1;
parameter GRANT_IA2  = 2'd2;
parameter GRANT_DA   = 2'd3;

always @(*) begin

    // 2'b00: ia1 > data > ia2
    // 2'b01: ia2 > data > ia1
    // 2'b10: data > ia1 > ia2
    // 2'b11: data > ia2 > ia1

    arbitration = GRANT_NONE;
    if (da_sram_seize && da_sram_valid) begin
        arbitration = GRANT_DA;
    end
    else begin
        case (judge)
            2'b00: begin
                if (ia2_sram_valid) arbitration = GRANT_IA2;
                if (da_sram_valid)  arbitration = GRANT_DA;
                if (ia1_sram_valid) arbitration = GRANT_IA1;
            end
            2'b01: begin
                if (ia1_sram_valid) arbitration = GRANT_IA1;
                if (da_sram_valid)  arbitration = GRANT_DA;
                if (ia2_sram_valid) arbitration = GRANT_IA2;
            end
            2'b10: begin
                if (ia2_sram_valid) arbitration = GRANT_IA2;
                if (ia1_sram_valid) arbitration = GRANT_IA1;
                if (da_sram_valid)  arbitration = GRANT_DA;
            end
            2'b11: begin
                if (ia1_sram_valid) arbitration = GRANT_IA1;
                if (ia2_sram_valid) arbitration = GRANT_IA2;
                if (da_sram_valid)  arbitration = GRANT_DA;
            end
        endcase 
    end
end

wire [1:0] r_arbitration = WEB_d? arbitration : GRANT_NONE;

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        arbitration_pipe[0] <= 0;
        arbitration_pipe[1] <= 0;
        arbitration_pipe[2] <= 0;
    end
    else begin
        arbitration_pipe[0] <= r_arbitration;
        arbitration_pipe[1] <= arbitration_pipe[0];
        arbitration_pipe[2] <= arbitration_pipe[1];
    end
end

// Ready signals
assign ia1_sram_ready = (arbitration == GRANT_IA1);
assign ia2_sram_ready = (arbitration == GRANT_IA2);
assign da_sram_ready  = (arbitration == GRANT_DA);

// Return value
assign ia1_sram_ret_valid = (arbitration_pipe[2] == GRANT_IA1);
assign ia2_sram_ret_valid = (arbitration_pipe[2] == GRANT_IA2);
assign da_sram_ret_valid  = (arbitration_pipe[2] == GRANT_DA);

assign ia1_sram_ret_data = ia1_sram_ret_valid? DO_buf : 0;
assign ia2_sram_ret_data = ia2_sram_ret_valid? DO_buf : 0;
assign da_sram_ret_data  = da_sram_ret_valid?  DO_buf : 0;

// SRAM
always @(*) begin
    WEB_d = 1;
    A_d   = 0;
    DI_d  = 0;
    case (arbitration)
        GRANT_IA1: begin
            WEB_d = ~ia1_sram_op;
            A_d   = {2'b00, ia1_sram_addr};
            DI_d  = ia1_sram_op? ia1_sram_data : 0;
        end
        GRANT_IA2: begin
            WEB_d = ~ia2_sram_op;
            A_d   = {2'b01, ia2_sram_addr};
            DI_d  = ia2_sram_op? ia2_sram_data : 0;
        end
        GRANT_DA: begin
            WEB_d = ~da_sram_op;
            A_d   = {1'b1, da_sram_addr};
            DI_d  = da_sram_op? da_sram_data : 0;
        end
    endcase
end
always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        WEB <= 1;
        A   <= 0;
        DI  <= 0;

        DO_buf <= 0;
    end
    else begin
        WEB <= WEB_d;
        A   <= A_d;
        DI  <= DI_d;

        DO_buf <= DO;
    end
end

endmodule