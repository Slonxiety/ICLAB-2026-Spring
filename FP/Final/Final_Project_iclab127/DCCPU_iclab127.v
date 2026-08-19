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

interface INF_CPU;
    // From sram
    logic        cpu_valid;
    logic [15:0] inst_1;
    logic [15:0] inst_2;

    logic        cpu_ready;

    // To reg
    logic        r_valid;
    logic  [3:0] r_reg; // {core, reg}
    logic [15:0] r_value;
    
    logic        wb_valid;
    logic        wb_core;
    logic [15:0] wb_value;

    // To READER
    logic        pc1_tag_missed;
    logic        pc2_tag_missed;

    // To ddc
    logic        c1_mem_set_valid;
    logic        c1_mem_set_write;

    logic        c2_mem_set_valid;
    logic        c2_mem_set_write;

    // Scoreboards
    logic [12:0] pc1;
    logic [12:0] pc2;

    logic  [5:0] c1_wb_reg;
    logic  [5:0] c2_wb_reg;

    logic [15:0] store_value;
    logic [11:0] c1_mem_addr;
    logic [11:0] c2_mem_addr;

    modport CPU(
        input  cpu_valid,
               inst_1,
               inst_2,
               r_value,

        output cpu_ready,
               r_valid,
               r_reg,
               wb_valid, 
               wb_core,
               wb_value,
               pc1_tag_missed,
               pc2_tag_missed,
               c1_mem_set_valid,
               c1_mem_set_write,
               c2_mem_set_valid,
               c2_mem_set_write,
               
               pc1,
               pc2,
               c1_wb_reg,
               c2_wb_reg,
               store_value,
               c1_mem_addr,
               c2_mem_addr
    );
endinterface

interface INF_DRAM_READER;
    // Main connections
    logic        fetch_valid;
    logic        fetch_single;
    logic [11:0] fetch_addr;
    logic        fetch_ready;

    // SRAM connections
    logic       write_valid;
    logic [8:0] write_addr;
    logic [7:0] write_data;

    logic       write_ready;
    
    modport DRAM_READER(
        input  fetch_valid, fetch_single, fetch_addr,
        output fetch_ready,
        input  write_ready,
        output write_valid, write_addr, write_data
    );
endinterface

interface INF_DRAM_WRITER;
    // Main connections
    logic       store_valid;
    logic [3:0] store_index; // 0 ~ 7: block, 8: single
    
    logic       store_ready;

    // SRAM connections
    logic       read_req_valid;
    logic [8:0] read_req_addr;

    logic       read_req_ready;
    
    logic       read_valid;
    logic [7:0] read_data;

    modport DRAM_WRITER(
        input  store_valid, store_index,
        output store_ready,
        input  read_req_ready, read_valid, read_data,
        output read_req_valid, read_req_addr
    );
endinterface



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

    // awid_m_inf_inst_1,
    // awaddr_m_inf_inst_1,
    // awsize_m_inf_inst_1,
    // awburst_m_inf_inst_1,
    // awlen_m_inf_inst_1,
    // awvalid_m_inf_inst_1,
    // awready_m_inf_inst_1,
                
    // wdata_m_inf_inst_1,
    // wlast_m_inf_inst_1,
    // wvalid_m_inf_inst_1,
    // wready_m_inf_inst_1,

    // bid_m_inf_inst_1,
    // bresp_m_inf_inst_1,
    // bvalid_m_inf_inst_1,
    // bready_m_inf_inst_1,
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

    // awid_m_inf_inst_2,
    // awaddr_m_inf_inst_2,
    // awsize_m_inf_inst_2,
    // awburst_m_inf_inst_2,
    // awlen_m_inf_inst_2,
    // awvalid_m_inf_inst_2,
    // awready_m_inf_inst_2,
                
    // wdata_m_inf_inst_2,
    // wlast_m_inf_inst_2,
    // wvalid_m_inf_inst_2,
    // wready_m_inf_inst_2,

    // bid_m_inf_inst_2,
    // bresp_m_inf_inst_2,
    // bvalid_m_inf_inst_2,
    // bready_m_inf_inst_2,  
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

//########################################### Instruction1 DRAM
// // axi write addr channel 
// // src master
// output wire [ID_WIDTH-1:0]   awid_m_inf_inst_1; 
// output wire [ADDR_WIDTH-1:0] awaddr_m_inf_inst_1;
// output wire [2:0]            awsize_m_inf_inst_1; 
// output wire [1:0]            awburst_m_inf_inst_1; 
// output wire [BURST_LEN-1:0]  awlen_m_inf_inst_1;
// output wire                  awvalid_m_inf_inst_1;
// // src slave
// input wire                   awready_m_inf_inst_1;
// // -------------------------

// // axi write data channel 
// // src master
// output wire [DATA_WIDTH-1:0] wdata_m_inf_inst_1;
// output wire                  wlast_m_inf_inst_1;
// output wire                  wvalid_m_inf_inst_1;
// // src slave
// input wire                   wready_m_inf_inst_1;

// // axi write resp channel 
// // src slave
// input wire  [ID_WIDTH-1:0] bid_m_inf_inst_1; 
// input wire  [1:0]          bresp_m_inf_inst_1; 
// input wire                 bvalid_m_inf_inst_1;
// // src master 
// output wire                bready_m_inf_inst_1;
// // ------------------------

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
// // axi write addr channel 
// // src master
// output wire [ID_WIDTH-1:0]   awid_m_inf_inst_2; 
// output wire [ADDR_WIDTH-1:0] awaddr_m_inf_inst_2;
// output wire [2:0]            awsize_m_inf_inst_2; 
// output wire [1:0]            awburst_m_inf_inst_2; 
// output wire [BURST_LEN-1:0]  awlen_m_inf_inst_2;
// output wire                  awvalid_m_inf_inst_2;
// // src slave
// input wire                   awready_m_inf_inst_2;
// // -------------------------

// // axi write data channel 
// // src master
// output wire [DATA_WIDTH-1:0] wdata_m_inf_inst_2;
// output wire                  wlast_m_inf_inst_2;
// output wire                  wvalid_m_inf_inst_2;
// // src slave
// input wire                   wready_m_inf_inst_2;

// // axi write resp channel 
// // src slave
// input wire  [ID_WIDTH-1:0] bid_m_inf_inst_2; 
// input wire  [1:0]          bresp_m_inf_inst_2; 
// input wire                 bvalid_m_inf_inst_2;
// // src master 
// output wire                bready_m_inf_inst_2;
// // ------------------------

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

// Interfaces
INF_CPU         inf_cpu();
INF_DRAM_READER inf_dr_inst_1();
INF_DRAM_READER inf_dr_inst_2();
INF_DRAM_READER inf_dr_data();
INF_DRAM_WRITER inf_dw_data();

// Control
logic [5:0] ic, ic_d;
logic [5:0] seq_counter, seq_counter_d;
logic       complete;
logic       store_all_condition;
logic       stall_1_d, stall_2_d;

enum {
    SEQ_INIT,      // 16 (initial sram tags)
    SEQ_EXE      , // 1
    SEQ_LOAD_INST, // 7
    SEQ_FD_R_HIT , // 5
    SEQ_FD_REQ   , // 4
    SEQ_FD_W_MISS, // 4
    SEQ_FD_W_HIT , // 2
    SEQ_GRANT_D  , // 1
    SEQ_GRANT_I1 , // 1
    SEQ_GRANT_I2 , // 1
    SEQ_COMPLETE , // 1
    NUM_SEQ      
} seq_counter_type;

integer SEQ_LEN[NUM_SEQ];
integer SEQ_BASE[NUM_SEQ];
always_comb begin
    SEQ_LEN = '{16, 1, 7, 5, 4, 4, 2, 1, 1, 1, 1};
    for (int i = 0; i < NUM_SEQ; i = i + 1) begin
        SEQ_BASE[i] = 0;
        for (int j = 0; j < i; j = j + 1)
            SEQ_BASE[i] += SEQ_LEN[j];
        
        if (seq_counter >= SEQ_BASE[i]) begin
            //seq_counter_type = i;
        end
    end
end

// Inst status
enum logic [1:0] {
    FI_HIT,
    FI_MISS,
    FI_NORMAL,
    FI_MEM
} c1_inst_flag, c1_inst_flag_d, c2_inst_flag, c2_inst_flag_d;

logic [15:0] inst_1, inst_1_d;
logic [15:0] inst_2, inst_2_d;

// Data Flag
typedef enum logic [2:0] {
    FD_NONE,
    FD_R_REQ,
    FD_R_HIT,
    FD_R_MISS,
    FD_W_REQ,
    FD_W_HIT,
    FD_W_MISS,
    FD_W_FILLED
} d_flag_t;

d_flag_t c1_mem_flag, c1_mem_flag_d;
d_flag_t c2_mem_flag, c2_mem_flag_d;

logic        process_mem;
d_flag_t     process_mem_flag;
logic [11:0] process_mem_addr;

// Data Access
enum logic [1:0] {
    DA_IDLE,
    DA_READING,
    DA_S_WRITING,
    DA_B_WRITING
} da_state, da_state_d;

logic       dirty_valid, dirty_valid_d;
logic [2:0] dirty_block, dirty_block_d;

// Regfile
logic [15:0] core_reg_d [15:0];

logic c1_wb_toggle, c1_wb_toggle_d;
logic c2_wb_toggle, c2_wb_toggle_d;

logic        wb_upper, wb_upper_d;
logic        wb_lower, wb_lower_d;
logic        wb_core,  wb_core_d ;
logic [15:0] wb_value, wb_value_d;

// SRAM
logic       CS, CS_d;
logic       WEB, WEB_d;
logic [8:0] A, A_d;
logic [7:0] DI, DI_d;

logic       CS_READ, CS_READ_d;
logic [7:0] DO;

enum logic [3:0] {
    DOUT_NONE,
    DOUT_I1_UPPER,
    DOUT_I1_LOWER,
    DOUT_I2_UPPER,
    DOUT_I2_LOWER,
    DOUT_D_TAG,
    DOUT_D_UPPER,
    DOUT_D_LOWER,
    DOUT_DW_DATA
} dout_type, dout_type_d;

logic [7:0] DOUT, DOUT_d;

//##################################################
//               Control System
//##################################################

always_comb begin
    ic_d = ic;
    if (complete) begin
        if (ic == 51) ic_d = 2;
        else          ic_d = ic + 1;
    end
end

always_comb begin
    store_all_condition = (ic == 50) || inf_cpu.pc1[12] || inf_cpu.pc2[12] || (c1_inst_flag == FI_MEM && c2_inst_flag == FI_MEM);

    complete = 0;
    if (seq_counter inside {SEQ_BASE[SEQ_GRANT_D], SEQ_BASE[SEQ_GRANT_I1], SEQ_BASE[SEQ_GRANT_I2]}
            && !(inf_dr_data.write_valid || inf_dw_data.read_req_valid || inf_dr_inst_1.write_valid || inf_dr_inst_2.write_valid)
            && c1_mem_flag == FD_NONE && c2_mem_flag == FD_NONE 
            && c1_inst_flag inside {FI_NORMAL, FI_MEM} 
            && c2_inst_flag inside {FI_NORMAL, FI_MEM}) begin
        if ((c1_inst_flag != FI_NORMAL && c2_inst_flag != FI_NORMAL) || store_all_condition) begin
            if (!dirty_valid && da_state == DA_IDLE) complete = 1;
        end
        else if (c1_inst_flag != FI_NORMAL || c2_inst_flag != FI_NORMAL) begin
            if (!dirty_valid || da_state != DA_S_WRITING) complete = 1;
        end
        else complete = 1;
    end

    seq_counter_d = seq_counter;
    if (seq_counter == SEQ_BASE[SEQ_COMPLETE]) begin
        seq_counter_d = seq_counter;
    end
    else if (seq_counter == SEQ_BASE[SEQ_EXE]) begin
        if (inf_cpu.cpu_ready)
            seq_counter_d = SEQ_BASE[SEQ_GRANT_D];
    end
    else if (seq_counter inside {SEQ_BASE[SEQ_GRANT_D], SEQ_BASE[SEQ_GRANT_I1], SEQ_BASE[SEQ_GRANT_I2]}) begin
        if (inf_dr_data.write_valid || inf_dw_data.read_req_valid)
                seq_counter_d = SEQ_BASE[SEQ_GRANT_D];
            else if (inf_dr_inst_1.write_valid)
                seq_counter_d = SEQ_BASE[SEQ_GRANT_I1];
            else if (inf_dr_inst_2.write_valid)
                seq_counter_d = SEQ_BASE[SEQ_GRANT_I2];
        
        if (c1_mem_flag == FD_NONE && c2_mem_flag == FD_NONE  
                && c1_inst_flag == FI_HIT && c2_inst_flag == FI_HIT
                && da_state == DA_IDLE) begin
            seq_counter_d = SEQ_BASE[SEQ_LOAD_INST];
        end
        
        // Mem Flag resolution has higher priority
        case (process_mem_flag)
            FD_R_REQ, FD_W_REQ: begin
                seq_counter_d = SEQ_BASE[SEQ_FD_REQ];
            end
            FD_R_HIT:  begin
                seq_counter_d = SEQ_BASE[SEQ_FD_R_HIT];
            end
            FD_W_HIT:  begin
                if (!dirty_valid || dirty_block == process_mem_addr[6])
                    seq_counter_d = SEQ_BASE[SEQ_FD_W_HIT];
            end
            FD_W_MISS: begin
                if (da_state != DA_S_WRITING)
                    seq_counter_d = SEQ_BASE[SEQ_FD_W_MISS];
            end
        endcase
    end
    else begin
        seq_counter_d = seq_counter + 1;
        if (seq_counter inside {SEQ_BASE[SEQ_INIT+1]-1,  SEQ_BASE[SEQ_LOAD_INST+1]-1,
                                SEQ_BASE[SEQ_FD_R_HIT+1]-1, SEQ_BASE[SEQ_FD_REQ+1]-1, 
                                SEQ_BASE[SEQ_FD_W_MISS+1]-1, SEQ_BASE[SEQ_FD_W_HIT+1]-1}) begin
            seq_counter_d = SEQ_BASE[SEQ_GRANT_D];
        end
    end
    if (complete) begin
        if (inf_cpu.pc1[12] || inf_cpu.pc2[12]) seq_counter_d = SEQ_BASE[SEQ_COMPLETE];
        else                                    seq_counter_d = SEQ_BASE[SEQ_EXE];
    end

    stall_1_d = 1;
    stall_2_d = 1;
    if (ic != 0 && complete) begin
        stall_1_d = 0;
        stall_2_d = 0;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        seq_counter <= SEQ_BASE[SEQ_INIT];

        ic      <= 0;
        stall_1 <= 1;
        stall_2 <= 1;
    end
    else begin
        seq_counter <= seq_counter_d;

        ic      <= ic_d;
        stall_1 <= stall_1_d;
        stall_2 <= stall_2_d;
    end
end

//##################################################
//               Instruction Flags
//##################################################

always_comb begin
    c1_inst_flag_d = c1_inst_flag;
    case (c1_inst_flag)
        FI_HIT: begin
            if (inf_cpu.pc1_tag_missed)    c1_inst_flag_d = FI_MISS;
            if (dout_type == DOUT_I1_UPPER) begin
                if (DOUT[7:5] inside {3'b100, 3'b101})
                    c1_inst_flag_d = FI_MEM;
                else
                    c1_inst_flag_d = FI_NORMAL;
            end
        end
        FI_NORMAL, FI_MEM: begin
            if (complete) c1_inst_flag_d = FI_HIT;
        end
        FI_MISS: begin
            if (inf_dr_inst_1.fetch_ready) c1_inst_flag_d = FI_HIT;
        end
    endcase
    
    c2_inst_flag_d = c2_inst_flag;
    case (c2_inst_flag)
        FI_HIT: begin
            if (inf_cpu.pc2_tag_missed)    c2_inst_flag_d = FI_MISS;
            if (dout_type == DOUT_I2_UPPER) begin
                if (DOUT[7:5] inside {3'b100, 3'b101})
                    c2_inst_flag_d = FI_MEM;
                else
                    c2_inst_flag_d = FI_NORMAL;
            end
        end
        FI_NORMAL, FI_MEM: begin
            if (complete) c2_inst_flag_d = FI_HIT;
        end
        FI_MISS: begin
            if (inf_dr_inst_2.fetch_ready) c2_inst_flag_d = FI_HIT;
        end
    endcase
end

always_comb begin
    inst_1_d = inst_1;
    inst_2_d = inst_2;
    if (seq_counter == SEQ_BASE[SEQ_LOAD_INST] + 3) inst_1_d[15:8] = DOUT;
    if (seq_counter == SEQ_BASE[SEQ_LOAD_INST] + 4) inst_1_d[ 7:0] = DOUT;
    if (seq_counter == SEQ_BASE[SEQ_LOAD_INST] + 5) inst_2_d[15:8] = DOUT;
    if (seq_counter == SEQ_BASE[SEQ_LOAD_INST] + 6) inst_2_d[ 7:0] = DOUT;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        c1_inst_flag <= FI_MISS;
        c2_inst_flag <= FI_MISS;

        inst_1 <= 0;
        inst_2 <= 0;
    end
    else begin
        c1_inst_flag <= c1_inst_flag_d;
        c2_inst_flag <= c2_inst_flag_d;
        
        inst_1 <= inst_1_d;
        inst_2 <= inst_2_d;
    end
end

//##################################################
//                   Data Flags
//##################################################

always_comb begin
    process_mem = 0;
    if (c2_mem_flag inside {FD_R_REQ, FD_R_HIT, FD_R_MISS} || c1_mem_flag == FD_NONE) begin
        process_mem = 1;
    end
    process_mem_flag = process_mem? c2_mem_flag : c1_mem_flag;
    process_mem_addr = process_mem? inf_cpu.c2_mem_addr : inf_cpu.c1_mem_addr;
end

d_flag_t next_mem_flag;

always_comb begin
    next_mem_flag = process_mem_flag;
    case (process_mem_flag)
        FD_R_REQ: begin
            if (inf_cpu.c1_mem_addr == inf_cpu.c2_mem_addr
                    && (c1_mem_flag == FD_W_REQ || c2_mem_flag == FD_W_REQ)) begin
                next_mem_flag = FD_NONE;
            end
            if (dout_type == DOUT_D_TAG) begin
                if (DOUT[7] && (DOUT[4:0] == process_mem_addr[11:7]))
                    next_mem_flag = FD_R_HIT;
                else
                    next_mem_flag = FD_R_MISS;
            end
        end
        FD_W_REQ: begin
            if (dout_type == DOUT_D_TAG) begin
                if (DOUT[7] && (DOUT[4:0] == process_mem_addr[11:7]))
                    next_mem_flag = FD_W_HIT;
                else
                    next_mem_flag = FD_W_MISS;
            end
        end
        FD_R_MISS: begin
            if (da_state == DA_READING && inf_dr_data.fetch_ready)
                next_mem_flag = FD_R_HIT;
        end
        FD_R_HIT: begin
            if (seq_counter == SEQ_BASE[SEQ_FD_R_HIT] + 4)
                next_mem_flag = FD_NONE;
        end
        FD_W_MISS: begin
            if (seq_counter == SEQ_BASE[SEQ_FD_W_MISS] + 3)
                next_mem_flag = FD_W_FILLED;
        end
        FD_W_FILLED: begin
            if (da_state == DA_IDLE)
                next_mem_flag = FD_NONE;
            //if (inf_dw_data.store_ready)
            //    next_mem_flag = FD_NONE;
        end
        FD_W_HIT: begin
            if (seq_counter == SEQ_BASE[SEQ_FD_W_HIT] + 1)
                next_mem_flag = FD_NONE;
        end
    endcase
    
    c1_mem_flag_d = c1_mem_flag;
    if (!process_mem) c1_mem_flag_d = next_mem_flag; 
    if (inf_cpu.c1_mem_set_valid) begin
        if (inf_cpu.c1_mem_set_write) c1_mem_flag_d = FD_W_REQ;
        else                          c1_mem_flag_d = FD_R_REQ;
    end
    
    c2_mem_flag_d = c2_mem_flag;
    if (process_mem) c2_mem_flag_d = next_mem_flag; 
    if (inf_cpu.c2_mem_set_valid) begin
        if (inf_cpu.c2_mem_set_write) c2_mem_flag_d = FD_W_REQ;
        else                          c2_mem_flag_d = FD_R_REQ;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        c1_mem_flag <= FD_NONE;
        c2_mem_flag <= FD_NONE;
    end
    else begin
        c1_mem_flag <= c1_mem_flag_d;
        c2_mem_flag <= c2_mem_flag_d;
    end
end

//##################################################
//                   Data Access
//##################################################

always_comb begin
    da_state_d = da_state;
    if (seq_counter != SEQ_BASE[SEQ_EXE]) begin
        case (da_state)
            DA_IDLE: begin
                if (process_mem_flag == FD_R_MISS) begin
                    if (dirty_valid && dirty_block == process_mem_addr[6]) begin
                        da_state_d = DA_B_WRITING;
                    end
                    else begin
                        da_state_d = DA_READING;
                    end
                end
                else if (process_mem_flag == FD_W_HIT) begin
                    if (dirty_valid && (process_mem_addr[6] != dirty_block)) begin
                        da_state_d = DA_B_WRITING;
                    end
                end
                else if (process_mem_flag == FD_W_FILLED) begin
                    da_state_d = DA_S_WRITING;
                end
                else if (process_mem_flag == FD_NONE) begin
                    if (store_all_condition && dirty_valid) begin
                        da_state_d = DA_B_WRITING;
                    end
                end
            end
            DA_READING: begin
                if (inf_dr_data.fetch_ready) da_state_d = DA_IDLE;
            end
            DA_S_WRITING, DA_B_WRITING: begin
                if (inf_dw_data.store_ready) da_state_d = DA_IDLE;
            end
        endcase
    end
end

always_comb begin
    dirty_valid_d = dirty_valid;
    dirty_block_d = dirty_block;
    if (seq_counter == SEQ_BASE[SEQ_FD_W_HIT] + 1) begin
        dirty_valid_d = 1;
        dirty_block_d = process_mem_addr[6];
    end
    if (da_state == DA_B_WRITING && inf_dw_data.store_ready) begin
        dirty_valid_d = 0;
        dirty_block_d = 0;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        da_state <= DA_IDLE;
        
        dirty_valid <= 0;
        dirty_block <= 0;
    end
    else begin
        da_state <= da_state_d;
    
        dirty_valid <= dirty_valid_d;
        dirty_block <= dirty_block_d;
    end
end

//##################################################
//               REGFILE System
//##################################################

always_comb begin
    wb_upper_d = 0;
    wb_lower_d = 0;
    wb_core_d  = 0;
    wb_value_d = 0;
    if (inf_cpu.wb_valid) begin
        wb_upper_d = 1;
        wb_lower_d = 1;
        wb_core_d  = inf_cpu.wb_core;
        wb_value_d = inf_cpu.wb_value;
    end
    if (dout_type == DOUT_D_UPPER) begin
        wb_upper_d       = 1;
        wb_core_d        = process_mem;
        wb_value_d[15:8] = DOUT;
    end
    if (dout_type == DOUT_D_LOWER) begin
        wb_lower_d       = 1;
        wb_core_d        = process_mem;
        wb_value_d[ 7:0] = DOUT;
    end
end

logic [3:0] wb_reg;

always_comb begin
    core_reg_d[ 0] = core_1_r0;
    core_reg_d[ 1] = core_1_r1;
    core_reg_d[ 2] = core_1_r2;
    core_reg_d[ 3] = core_1_r3;
    core_reg_d[ 4] = core_1_r4;
    core_reg_d[ 5] = core_1_r5;
    core_reg_d[ 6] = core_1_r6;
    core_reg_d[ 7] = core_1_r7;
    core_reg_d[ 8] = core_2_r0;
    core_reg_d[ 9] = core_2_r1;
    core_reg_d[10] = core_2_r2;
    core_reg_d[11] = core_2_r3;
    core_reg_d[12] = core_2_r4;
    core_reg_d[13] = core_2_r5;
    core_reg_d[14] = core_2_r6;
    core_reg_d[15] = core_2_r7;

    wb_reg = 0;
    if (!wb_core) begin
        if (!c1_wb_toggle) wb_reg = {1'b0, inf_cpu.c1_wb_reg[2:0]};
        else               wb_reg = {1'b0, inf_cpu.c1_wb_reg[5:3]};
    end
    else begin
        if (!c2_wb_toggle) wb_reg = {1'b1, inf_cpu.c2_wb_reg[2:0]};
        else               wb_reg = {1'b1, inf_cpu.c2_wb_reg[5:3]};
    end

    if (wb_upper) core_reg_d[wb_reg][15:8] = wb_value[15:8];
    if (wb_lower) core_reg_d[wb_reg][ 7:0] = wb_value[ 7:0];

    c1_wb_toggle_d = c1_wb_toggle;
    c2_wb_toggle_d = c2_wb_toggle;
    if (wb_lower) begin
        if (!wb_core && inf_cpu.c1_wb_reg[5:3] != inf_cpu.c1_wb_reg[2:0]) c1_wb_toggle_d = !c1_wb_toggle;
        if ( wb_core && inf_cpu.c2_wb_reg[5:3] != inf_cpu.c2_wb_reg[2:0]) c2_wb_toggle_d = !c2_wb_toggle;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        wb_upper <= 0;
        wb_lower <= 0;
        wb_core  <= 0;
        wb_value <= 0;
    end
    else begin
        wb_upper <= wb_upper_d;
        wb_lower <= wb_lower_d;
        wb_core  <= wb_core_d ;
        wb_value <= wb_value_d;
    end
end

// ------------------------- 
//  CLK REG GATING
// -------------------------

wire [15:0] clk_reg_upp;
wire [15:0] clk_reg_low;

genvar gi;
generate
    for (gi = 0; gi < 16; gi = gi + 1) begin : CLK_REG
        assign clk_reg_upp[gi] = clk && (wb_upper_d || wb_upper);
        assign clk_reg_low[gi] = clk && (wb_lower_d || wb_lower);
    end
endgenerate

always @(posedge clk_reg_upp[ 0], negedge rst_n) if (!rst_n) core_1_r0[15:8] <= 0; else core_1_r0[15:8] <= core_reg_d[0][15:8];
always @(posedge clk_reg_upp[ 1], negedge rst_n) if (!rst_n) core_1_r1[15:8] <= 0; else core_1_r1[15:8] <= core_reg_d[1][15:8];
always @(posedge clk_reg_upp[ 2], negedge rst_n) if (!rst_n) core_1_r2[15:8] <= 0; else core_1_r2[15:8] <= core_reg_d[2][15:8];
always @(posedge clk_reg_upp[ 3], negedge rst_n) if (!rst_n) core_1_r3[15:8] <= 0; else core_1_r3[15:8] <= core_reg_d[3][15:8];
always @(posedge clk_reg_upp[ 4], negedge rst_n) if (!rst_n) core_1_r4[15:8] <= 0; else core_1_r4[15:8] <= core_reg_d[4][15:8];
always @(posedge clk_reg_upp[ 5], negedge rst_n) if (!rst_n) core_1_r5[15:8] <= 0; else core_1_r5[15:8] <= core_reg_d[5][15:8];
always @(posedge clk_reg_upp[ 6], negedge rst_n) if (!rst_n) core_1_r6[15:8] <= 0; else core_1_r6[15:8] <= core_reg_d[6][15:8];
always @(posedge clk_reg_upp[ 7], negedge rst_n) if (!rst_n) core_1_r7[15:8] <= 0; else core_1_r7[15:8] <= core_reg_d[7][15:8];

always @(posedge clk_reg_low[ 0], negedge rst_n) if (!rst_n) core_1_r0[ 7:0] <= 0; else core_1_r0[ 7:0] <= core_reg_d[0][ 7:0];
always @(posedge clk_reg_low[ 1], negedge rst_n) if (!rst_n) core_1_r1[ 7:0] <= 0; else core_1_r1[ 7:0] <= core_reg_d[1][ 7:0];
always @(posedge clk_reg_low[ 2], negedge rst_n) if (!rst_n) core_1_r2[ 7:0] <= 0; else core_1_r2[ 7:0] <= core_reg_d[2][ 7:0];
always @(posedge clk_reg_low[ 3], negedge rst_n) if (!rst_n) core_1_r3[ 7:0] <= 0; else core_1_r3[ 7:0] <= core_reg_d[3][ 7:0];
always @(posedge clk_reg_low[ 4], negedge rst_n) if (!rst_n) core_1_r4[ 7:0] <= 0; else core_1_r4[ 7:0] <= core_reg_d[4][ 7:0];
always @(posedge clk_reg_low[ 5], negedge rst_n) if (!rst_n) core_1_r5[ 7:0] <= 0; else core_1_r5[ 7:0] <= core_reg_d[5][ 7:0];
always @(posedge clk_reg_low[ 6], negedge rst_n) if (!rst_n) core_1_r6[ 7:0] <= 0; else core_1_r6[ 7:0] <= core_reg_d[6][ 7:0];
always @(posedge clk_reg_low[ 7], negedge rst_n) if (!rst_n) core_1_r7[ 7:0] <= 0; else core_1_r7[ 7:0] <= core_reg_d[7][ 7:0];


always @(posedge clk_reg_upp[ 8], negedge rst_n) if (!rst_n) core_2_r0[15:8] <= 0; else core_2_r0[15:8] <= core_reg_d[ 8][15:8];
always @(posedge clk_reg_upp[ 9], negedge rst_n) if (!rst_n) core_2_r1[15:8] <= 0; else core_2_r1[15:8] <= core_reg_d[ 9][15:8];
always @(posedge clk_reg_upp[10], negedge rst_n) if (!rst_n) core_2_r2[15:8] <= 0; else core_2_r2[15:8] <= core_reg_d[10][15:8];
always @(posedge clk_reg_upp[11], negedge rst_n) if (!rst_n) core_2_r3[15:8] <= 0; else core_2_r3[15:8] <= core_reg_d[11][15:8];
always @(posedge clk_reg_upp[12], negedge rst_n) if (!rst_n) core_2_r4[15:8] <= 0; else core_2_r4[15:8] <= core_reg_d[12][15:8];
always @(posedge clk_reg_upp[13], negedge rst_n) if (!rst_n) core_2_r5[15:8] <= 0; else core_2_r5[15:8] <= core_reg_d[13][15:8];
always @(posedge clk_reg_upp[14], negedge rst_n) if (!rst_n) core_2_r6[15:8] <= 0; else core_2_r6[15:8] <= core_reg_d[14][15:8];
always @(posedge clk_reg_upp[15], negedge rst_n) if (!rst_n) core_2_r7[15:8] <= 0; else core_2_r7[15:8] <= core_reg_d[15][15:8];

always @(posedge clk_reg_low[ 8], negedge rst_n) if (!rst_n) core_2_r0[ 7:0] <= 0; else core_2_r0[ 7:0] <= core_reg_d[ 8][ 7:0];
always @(posedge clk_reg_low[ 9], negedge rst_n) if (!rst_n) core_2_r1[ 7:0] <= 0; else core_2_r1[ 7:0] <= core_reg_d[ 9][ 7:0];
always @(posedge clk_reg_low[10], negedge rst_n) if (!rst_n) core_2_r2[ 7:0] <= 0; else core_2_r2[ 7:0] <= core_reg_d[10][ 7:0];
always @(posedge clk_reg_low[11], negedge rst_n) if (!rst_n) core_2_r3[ 7:0] <= 0; else core_2_r3[ 7:0] <= core_reg_d[11][ 7:0];
always @(posedge clk_reg_low[12], negedge rst_n) if (!rst_n) core_2_r4[ 7:0] <= 0; else core_2_r4[ 7:0] <= core_reg_d[12][ 7:0];
always @(posedge clk_reg_low[13], negedge rst_n) if (!rst_n) core_2_r5[ 7:0] <= 0; else core_2_r5[ 7:0] <= core_reg_d[13][ 7:0];
always @(posedge clk_reg_low[14], negedge rst_n) if (!rst_n) core_2_r6[ 7:0] <= 0; else core_2_r6[ 7:0] <= core_reg_d[14][ 7:0];
always @(posedge clk_reg_low[15], negedge rst_n) if (!rst_n) core_2_r7[ 7:0] <= 0; else core_2_r7[ 7:0] <= core_reg_d[15][ 7:0];

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        c1_wb_toggle <= 0;
        c2_wb_toggle <= 0;
    end
    else begin
        c1_wb_toggle <= c1_wb_toggle_d;
        c2_wb_toggle <= c2_wb_toggle_d;
    end
end

//##################################################
//                SRAM control
//##################################################

always_comb begin
    // SRAM input
    CS_d  = 0;
    WEB_d = 1;
    A_d   = 0;
    DI_d  = 0;
    // SEQ_INIT
    if (seq_counter - SEQ_BASE[SEQ_INIT] < 16) begin
        CS_d  = 1;
        WEB_d = 0;
        A_d   = 384 + (seq_counter - SEQ_BASE[SEQ_INIT]) % 16;
        DI_d  = 0;
    end
    case (seq_counter)
        // SEQ_LOAD_INST
        SEQ_BASE[SEQ_LOAD_INST], SEQ_BASE[SEQ_LOAD_INST] + 1: begin
            CS_d  = 1;
            A_d   = 256 + 2 * inf_cpu.pc1[4:0] + (seq_counter - SEQ_BASE[SEQ_LOAD_INST]) % 2;;
        end
        
        SEQ_BASE[SEQ_LOAD_INST] + 2, SEQ_BASE[SEQ_LOAD_INST] + 3: begin
            CS_d  = 1;
            A_d   = 320 + 2 * inf_cpu.pc2[4:0] + (seq_counter - SEQ_BASE[SEQ_LOAD_INST] - 2) % 2;;
        end


        // SEQ_FD_REQ
        SEQ_BASE[SEQ_FD_REQ]: begin
            CS_d  = 1;
            A_d   = 384 + process_mem_addr[6];
        end

        // SEQ_FD_R_HIT
        SEQ_BASE[SEQ_FD_R_HIT], SEQ_BASE[SEQ_FD_R_HIT] + 1: begin
            CS_d  = 1;
            A_d   = 2 * process_mem_addr[6:0] + (seq_counter - SEQ_BASE[SEQ_FD_R_HIT]) % 2;
        end

        // SEQ_FD_W_MISS
        SEQ_BASE[SEQ_FD_W_MISS]: begin
            CS_d  = 1;
            WEB_d = 0;
            A_d   = 392;
            DI_d  = {1'b1, 2'b0, process_mem_addr[11:7]};
        end
        SEQ_BASE[SEQ_FD_W_MISS] + 1: begin
            CS_d  = 1;
            WEB_d = 0;
            A_d   = 393;
            DI_d  = {process_mem_addr[6:0], 1'b0};
        end
        SEQ_BASE[SEQ_FD_W_MISS] + 2: begin
            CS_d  = 1;
            WEB_d = 0;
            A_d   = 394;
            DI_d  = inf_cpu.store_value[15:8];
        end
        SEQ_BASE[SEQ_FD_W_MISS] + 3: begin
            CS_d  = 1;
            WEB_d = 0;
            A_d   = 395;
            DI_d  = inf_cpu.store_value[7:0];
        end

        // SEQ_FD_W_HIT
        SEQ_BASE[SEQ_FD_W_HIT]: begin
            CS_d  = 1;
            WEB_d = 0;
            A_d   = 2 * process_mem_addr[6:0];
            DI_d  = inf_cpu.store_value[15:8];
        end
        SEQ_BASE[SEQ_FD_W_HIT] + 1: begin
            CS_d  = 1;
            WEB_d = 0;
            A_d   = 2 * process_mem_addr[6:0] + 1;
            DI_d  = inf_cpu.store_value[7:0];
        end

        // SEQ_GRANT
        SEQ_BASE[SEQ_GRANT_D]: begin
            CS_d  = (inf_dr_data.write_valid | inf_dw_data.read_req_valid);
            WEB_d = !inf_dr_data.write_valid;
            A_d   = (inf_dr_data.write_addr | inf_dw_data.read_req_addr);
            DI_d  =  inf_dr_data.write_data;
        end
        
        SEQ_BASE[SEQ_GRANT_I1]: begin
            CS_d  = inf_dr_inst_1.write_valid;
            WEB_d = !inf_dr_inst_1.write_valid;
            A_d   = inf_dr_inst_1.write_addr;
            DI_d  = inf_dr_inst_1.write_data;
        end
        
        SEQ_BASE[SEQ_GRANT_I2]: begin
            CS_d  = inf_dr_inst_2.write_valid;
            WEB_d = !inf_dr_inst_2.write_valid;
            A_d   = inf_dr_inst_2.write_addr;
            DI_d  = inf_dr_inst_2.write_data;
        end
    endcase

    CS_READ_d = CS && WEB;
end

always_comb begin
    // SRAM output
    dout_type_d = DOUT_NONE;
    if (CS_READ )
        dout_type_d = DOUT_DW_DATA;

    if (seq_counter - SEQ_BASE[SEQ_LOAD_INST] == 2)
        dout_type_d = DOUT_I1_UPPER;
    if (seq_counter - SEQ_BASE[SEQ_LOAD_INST] == 3)
        dout_type_d = DOUT_I1_LOWER;
    if (seq_counter - SEQ_BASE[SEQ_LOAD_INST] == 4)
        dout_type_d = DOUT_I2_UPPER;
    if (seq_counter - SEQ_BASE[SEQ_LOAD_INST] == 5)
        dout_type_d = DOUT_I2_LOWER;
    
    if (seq_counter - SEQ_BASE[SEQ_FD_REQ] == 2)
        dout_type_d = DOUT_D_TAG;

    if (seq_counter - SEQ_BASE[SEQ_FD_R_HIT] == 2)
        dout_type_d = DOUT_D_UPPER;
    if (seq_counter - SEQ_BASE[SEQ_FD_R_HIT] == 3)
        dout_type_d = DOUT_D_LOWER;
    
    DOUT_d = CS_READ? DO : 0;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        CS  <= 0;
        WEB <= 1;
        A   <= 0;
        DI  <= 0;
        
        CS_READ   <= 0;
        dout_type <= DOUT_NONE;
        DOUT      <= 0;
    end
    else begin
        CS  <= CS_d;
        WEB <= WEB_d;
        A   <= A_d;
        DI  <= DI_d;

        CS_READ   <= CS_READ_d;
        dout_type <= dout_type_d;
        DOUT      <= DOUT_d;
    end
end

//##################################################
//                 Interfaces
//##################################################

always_comb begin
    inf_cpu.cpu_valid = (seq_counter == SEQ_BASE[SEQ_EXE]);
    inf_cpu.inst_1    = inst_1;
    inf_cpu.inst_2    = inst_2;
    case ({!inf_cpu.r_valid, inf_cpu.r_reg})
        0:       inf_cpu.r_value = core_1_r0;
        1:       inf_cpu.r_value = core_1_r1;
        2:       inf_cpu.r_value = core_1_r2;
        3:       inf_cpu.r_value = core_1_r3;
        4:       inf_cpu.r_value = core_1_r4;
        5:       inf_cpu.r_value = core_1_r5;
        6:       inf_cpu.r_value = core_1_r6;
        7:       inf_cpu.r_value = core_1_r7;
        8:       inf_cpu.r_value = core_2_r0;
        9:       inf_cpu.r_value = core_2_r1;
        10:      inf_cpu.r_value = core_2_r2;
        11:      inf_cpu.r_value = core_2_r3;
        12:      inf_cpu.r_value = core_2_r4;
        13:      inf_cpu.r_value = core_2_r5;
        14:      inf_cpu.r_value = core_2_r6;
        15:      inf_cpu.r_value = core_2_r7;
        default: inf_cpu.r_value = 0;
    endcase
    
    inf_dr_inst_1.fetch_valid  = (c1_inst_flag == FI_MISS);
    inf_dr_inst_1.fetch_single = 0;
    inf_dr_inst_1.fetch_addr   = inf_cpu.pc1;
    inf_dr_inst_1.write_ready  = (seq_counter == SEQ_BASE[SEQ_GRANT_I1]);
    
    inf_dr_inst_2.fetch_valid  = (c2_inst_flag == FI_MISS);
    inf_dr_inst_2.fetch_single = 0;
    inf_dr_inst_2.fetch_addr   = inf_cpu.pc2;
    inf_dr_inst_2.write_ready  = (seq_counter == SEQ_BASE[SEQ_GRANT_I2]);

    inf_dr_data.fetch_valid  = (da_state == DA_READING);
    inf_dr_data.fetch_single = (ic <= 1);
    inf_dr_data.fetch_addr   = process_mem_addr;
    inf_dr_data.write_ready  = (seq_counter == SEQ_BASE[SEQ_GRANT_D]);

    inf_dw_data.store_valid    = (da_state inside {DA_S_WRITING, DA_B_WRITING});
    inf_dw_data.store_index    = (da_state == DA_S_WRITING)? 8 : dirty_block;
    inf_dw_data.read_req_ready = (seq_counter == SEQ_BASE[SEQ_GRANT_D]);
    inf_dw_data.read_valid     = (dout_type == DOUT_DW_DATA);
    inf_dw_data.read_data      = (dout_type == DOUT_DW_DATA)? DOUT : 0;
end

//##################################################
//                 Submodules
//##################################################

//wire clk_cpu   = clk;
//wire clk_dr_i1 = clk;
//wire clk_dr_i2 = clk;
//wire clk_dr_d  = clk;
//wire clk_dw_d  = clk;

CPU u_CPU(
    .clk   (clk     ),
    .rst_n (rst_n   ),
    .inf   (inf_cpu )
);

// Data range: 256 - 319
// Tag range:  396 - 397
DRAM_READER #(.B_BURST(2), .B_TOTAL(2), .OFFSET_DATA(256), .OFFSET_TAG(396), .DRAM_OFFSET(0)) u_DRAM_READER_INST_1(
    .clk           (clk                  ),
    .rst_n         (rst_n                ),
    .inf           (inf_dr_inst_1        ),
    .arid_m_inf    (arid_m_inf_inst_1    ),
    .araddr_m_inf  (araddr_m_inf_inst_1  ),
    .arlen_m_inf   (arlen_m_inf_inst_1   ),
    .arsize_m_inf  (arsize_m_inf_inst_1  ),
    .arburst_m_inf (arburst_m_inf_inst_1 ),
    .arvalid_m_inf (arvalid_m_inf_inst_1 ),
    .arready_m_inf (arready_m_inf_inst_1 ),
    .rid_m_inf     (rid_m_inf_inst_1     ),
    .rdata_m_inf   (rdata_m_inf_inst_1   ),
    .rresp_m_inf   (rresp_m_inf_inst_1   ),
    .rlast_m_inf   (rlast_m_inf_inst_1   ),
    .rvalid_m_inf  (rvalid_m_inf_inst_1  ),
    .rready_m_inf  (rready_m_inf_inst_1  )
);

// Data range: 320 - 383
// Tag range:  398 - 399
DRAM_READER #(.B_BURST(2), .B_TOTAL(2), .OFFSET_DATA(320), .OFFSET_TAG(398), .DRAM_OFFSET(0)) u_DRAM_READER_INST_2(
    .clk           (clk                  ),
    .rst_n         (rst_n                ),
    .inf           (inf_dr_inst_2        ),
    .arid_m_inf    (arid_m_inf_inst_2    ),
    .araddr_m_inf  (araddr_m_inf_inst_2  ),
    .arlen_m_inf   (arlen_m_inf_inst_2   ),
    .arsize_m_inf  (arsize_m_inf_inst_2  ),
    .arburst_m_inf (arburst_m_inf_inst_2 ),
    .arvalid_m_inf (arvalid_m_inf_inst_2 ),
    .arready_m_inf (arready_m_inf_inst_2 ),
    .rid_m_inf     (rid_m_inf_inst_2     ),
    .rdata_m_inf   (rdata_m_inf_inst_2   ),
    .rresp_m_inf   (rresp_m_inf_inst_2   ),
    .rlast_m_inf   (rlast_m_inf_inst_2   ),
    .rvalid_m_inf  (rvalid_m_inf_inst_2  ),
    .rready_m_inf  (rready_m_inf_inst_2  )
);

// Data range:   0 - 255
// Tag range:  384 - 391
// Temp range: 392 - 395
DRAM_READER #(.B_SIZE(64), .B_BURST(1), .B_TOTAL(2), .OFFSET_DATA(0), .OFFSET_TAG(384), .DRAM_OFFSET('h1000)) u_DRAM_READER_DATA(
    .clk           (clk                ),
    .rst_n         (rst_n              ),
    .inf           (inf_dr_data        ),
    .arid_m_inf    (arid_m_inf_data    ),
    .araddr_m_inf  (araddr_m_inf_data  ),
    .arlen_m_inf   (arlen_m_inf_data   ),
    .arsize_m_inf  (arsize_m_inf_data  ),
    .arburst_m_inf (arburst_m_inf_data ),
    .arvalid_m_inf (arvalid_m_inf_data ),
    .arready_m_inf (arready_m_inf_data ),
    .rid_m_inf     (rid_m_inf_data     ),
    .rdata_m_inf   (rdata_m_inf_data   ),
    .rresp_m_inf   (rresp_m_inf_data   ),
    .rlast_m_inf   (rlast_m_inf_data   ),
    .rvalid_m_inf  (rvalid_m_inf_data  ),
    .rready_m_inf  (rready_m_inf_data  )
);
DRAM_WRITER #(.B_SIZE(64), .B_TOTAL(2), .OFFSET_DATA(0), .OFFSET_TAG(384), .OFFSET_TEMP(392), .DRAM_OFFSET('h1000)) u_DRAM_WRITER_DATA(
    .clk           (clk                ),
    .rst_n         (rst_n              ),
    .inf           (inf_dw_data        ),
    .awid_m_inf    (awid_m_inf_data    ),
    .awaddr_m_inf  (awaddr_m_inf_data  ),
    .awsize_m_inf  (awsize_m_inf_data  ),
    .awburst_m_inf (awburst_m_inf_data ),
    .awlen_m_inf   (awlen_m_inf_data   ),
    .awvalid_m_inf (awvalid_m_inf_data ),
    .awready_m_inf (awready_m_inf_data ),
    .wdata_m_inf   (wdata_m_inf_data   ),
    .wlast_m_inf   (wlast_m_inf_data   ),
    .wvalid_m_inf  (wvalid_m_inf_data  ),
    .wready_m_inf  (wready_m_inf_data  ),
    .bid_m_inf     (bid_m_inf_data     ),
    .bresp_m_inf   (bresp_m_inf_data   ),
    .bvalid_m_inf  (bvalid_m_inf_data  ),
    .bready_m_inf  (bready_m_inf_data  )
);
SRAM_400X8 u_SRAM_400X8 (
    .A0(A[0]), .A1(A[1]), .A2(A[2]), .A3(A[3]), .A4(A[4]), .A5(A[5]), .A6(A[6]), .A7(A[7]), .A8(A[8]),

    .DO0  (DO[  0]), .DO1  (DO[  1]), .DO2  (DO[  2]), .DO3  (DO[  3]), 
    .DO4  (DO[  4]), .DO5  (DO[  5]), .DO6  (DO[  6]), .DO7  (DO[  7]),

    .DI0  (DI[  0]), .DI1  (DI[  1]), .DI2  (DI[  2]), .DI3  (DI[  3]), 
    .DI4  (DI[  4]), .DI5  (DI[  5]), .DI6  (DI[  6]), .DI7  (DI[  7]),

    .CK(clk), .WEB(WEB), .OE(1'b1), .CS(CS)   
);

endmodule


module CPU(
    input clk, rst_n, INF_CPU.CPU inf
);

// Inst cache tag
logic core_1_burst_index, core_1_burst_index_d;
logic core_2_burst_index, core_2_burst_index_d;

// Stage 1 (ID)
logic [2:0] s1_counter, s1_counter_d;

logic       r_valid_d;
logic [3:0] r_reg_d;

// Stage 2 (EXE + WB)
logic [4:0] s2_counter, s2_counter_d;
logic s2_complete;

logic         [4:0] s2_op, s2_op_d; // {is_mult, op(0-12)}
logic signed [15:0] s2_rs, s2_rs_d;
logic signed [15:0] s2_rt, s2_rt_d;
logic signed  [6:0] s2_imm, s2_imm_d;

logic s2_shift_rs_last, s2_shift_rs_last_d;

// slow adder
logic [17:0] add_left;
logic [17:0] add_right;
logic        add_shift;

logic  [2:0] s2_carry, s2_carry_d;
logic [17:0] add_out;

// Stage 3
enum logic [2:0] {
    NOP,
    WB_UPPER,
    WB_LOWER,
    LOAD,
    STORE,
    SET_PC
} s3_op, s3_op_d;

logic        s3_core, s3_core_d;
logic [31:0] s3_value, s3_value_d;
logic        s3_pc_inc, s3_pc_inc_d;

// inf.pc1_tag_missed;
// inf.pc2_tag_missed;

// inf.c1_mem_set_valid;
// inf.c2_mem_set_valid;
// inf.c1_mem_set_write;
// inf.c2_mem_set_write;

// INF Scoreboards
logic [12:0] pc1_d;
logic [12:0] pc2_d;

logic  [5:0] c1_wb_reg_d;
logic  [5:0] c2_wb_reg_d;

logic [15:0] store_value_d;
logic [11:0] c1_mem_addr_d;
logic [11:0] c2_mem_addr_d;
logic        c1_mem_store_d;
logic        c2_mem_store_d;

//
// Wires
//

wire handshake_cpu = (inf.cpu_valid && inf.cpu_ready);

assign inf.cpu_ready = (s1_counter == 6);

//
// Inst cache tag
//
always_comb begin
    core_1_burst_index_d = core_1_burst_index;
    if (inf.pc1_tag_missed) begin
        if (pc1_d[11:4] == 8'hff) core_1_burst_index_d = 0;
        else                      core_1_burst_index_d = pc1_d[4];
    end

    core_2_burst_index_d = core_2_burst_index;
    if (inf.pc2_tag_missed) begin
        if (pc2_d[11:4] == 8'hff) core_2_burst_index_d = 0;
        else                      core_2_burst_index_d = pc2_d[4];
    end
end

//
// Stage 1
//
logic [15:0] inst;

logic       new_wb_valid;
logic [5:0] new_wb_reg;

always_comb begin
    // Counter
    s1_counter_d = 0;
    if (inf.cpu_valid)                   s1_counter_d = s1_counter + 1;
    if (s1_counter == 3 && !s2_complete) s1_counter_d = s1_counter;
    if (s1_counter == 5 && !s2_complete) s1_counter_d = s1_counter;
    if (s1_counter == 6)                 s1_counter_d = 0;

    // Reg value
    r_valid_d = 0;
    r_reg_d   = 0;
    if (inf.cpu_valid) begin
        case (s1_counter)
            0: begin
                if (inf.inst_1[15:13] != 3'b111) begin
                    r_valid_d = 1;
                    r_reg_d   = {1'b0, inf.inst_1[12:10]}; // rs
                end
            end
            1: begin
                if (inf.inst_1[15:13] inside {3'b000, 3'b001, 3'b101, 3'b110}) begin
                    r_valid_d = 1;
                    r_reg_d   = {1'b0, inf.inst_1[9:7]}; // rt
                end
            end
            2, 3: begin
                if (!s2_complete) begin
                    if (inf.inst_2[15:13] != 3'b111) begin
                        r_valid_d = 1;
                        r_reg_d   = {1'b1, inf.inst_2[12:10]}; // rs
                    end
                end
                else begin
                    if (inf.inst_2[15:13] inside {3'b000, 3'b001, 3'b101, 3'b110}) begin
                        r_valid_d = 1;
                        r_reg_d   = {1'b1, inf.inst_2[9:7]}; // rt
                    end
                end

            end
        endcase
    end
    
    inst = 0;
    if (s1_counter inside {1, 2}) inst = inf.inst_1;
    if (s1_counter inside {3, 4}) inst = inf.inst_2;

    // Reg wb setting
    new_wb_valid = 0;
    new_wb_reg   = 0;
    case (inst[15:13])
        3'b000: begin // r (rd)
            new_wb_valid     = 1;
            new_wb_reg[5:0]  = {inst[6:4], inst[6:4]};
        end
        3'b001: begin // mult (rd, rl)
            new_wb_valid     = 1;
            new_wb_reg[5:0]  = {inst[6:4], inst[3:1]};
        end
        3'b010, 3'b011, 3'b100: begin // addi, subi, load (rt)
            new_wb_valid     = 1;
            new_wb_reg[5:0]  = {inst[9:7], inst[9:7]};
        end
    endcase
        
    c1_wb_reg_d = inf.c1_wb_reg;
    c2_wb_reg_d = inf.c2_wb_reg;
    if (s1_counter == 2 && new_wb_valid) c1_wb_reg_d = new_wb_reg;
    if (s1_counter == 4 && new_wb_valid) c2_wb_reg_d = new_wb_reg;

    // Set to stage 2
    s2_op_d  = s2_op;
    s2_rs_d  = s2_rs;
    s2_rt_d  = s2_rt;
    s2_imm_d = s2_imm;
    s2_shift_rs_last_d = 0;
    case (s1_counter)
        1: begin
            s2_rs_d = (inst[15:13] != 3'b111)? inf.r_value : inst[12:1]; // rs or addr
        end
        3: begin
            if (s2_complete) begin
                s2_rs_d = (inst[15:13] != 3'b111)? inf.r_value : inst[12:1]; // rs or addr
            end
            else if (s2_op[4]) begin // mult: shifter
                s2_rs_d            = {{2{s2_rs[15]}}, s2_rs[15:2]};
                s2_shift_rs_last_d = s2_rs[1];
            end
        end
        2, 4: begin
            s2_op_d[4]   = (inst[15:13] == 3'b001);
            s2_op_d[3]   = (inst[15:13] != 3'b000);
            s2_op_d[2:0] = (inst[15:13] != 3'b000)? inst[15:13] : inst[3:1];
            s2_rt_d      = {inf.r_value}; // rt
            s2_imm_d     = (inst[15:13] inside {2, 3, 4, 5, 6})? inst[6:0] : 0;
        end
        5: begin
            if (s2_complete) begin
                s2_op_d  = 0;
                s2_rs_d  = 0;
                s2_rt_d  = 0;
                s2_imm_d = 0;
            end
            else if (s2_op[4]) begin // mult: shifter
                s2_rs_d            = {{2{s2_rs[15]}}, s2_rs[15:2]};
                s2_shift_rs_last_d = s2_rs[1];
            end
        end
    endcase
end

//
// Stage 2
//

always_comb begin
    s2_counter_d = s2_counter + 1;
    if (s2_counter == 0) begin
        s2_counter_d = 0;
        if (s1_counter == 2) s2_counter_d = 1;
    end
    else if (s2_counter[4] == 0) begin
        if (s2_complete) s2_counter_d = 5'h10;
    end
    else begin
        if (s2_complete) s2_counter_d = 0;
    end
end

always_comb begin
    s2_complete = 0;
    s3_op_d     = NOP;
    case (s2_op[3:0])
        0, 1, 10, 11: begin // add, sub, addi, subi
            if (s2_counter[3:0] == 2) begin
                s2_complete = 1;
                s3_op_d     = WB_UPPER;
            end
        end
        2, 3, 4, 5, 6, 7: begin
            if (s2_counter[3:0] == 1) begin
                s2_complete = 1;
                s3_op_d     = WB_LOWER;
            end
        end
        9: begin
            if (s2_counter[3:0] == 8) s3_op_d = WB_LOWER;
            if (s2_counter[3:0] == 9) begin
                s2_complete = 1;
                s3_op_d = WB_UPPER;
            end
        end
        12: begin // load
            if (s2_counter[3:0] == 2) begin
                s2_complete = 1;
                s3_op_d = LOAD;
            end
        end
        13: begin // store
            if (s2_counter[3:0] == 2) begin
                s2_complete = 1;
                s3_op_d = STORE;
            end
        end
        14: begin
            if (s2_counter[3:0] == 1) begin
                s2_complete = 1;
                s3_op_d     = (s2_rs == s2_rt)? SET_PC : NOP;
            end
        end
        15: begin
            if (s2_counter[3:0] == 1) begin
                s2_complete = 1;
                s3_op_d     = SET_PC;
            end
        end
    endcase

    s3_pc_inc_d = s2_complete;
    s3_core_d   = s2_counter[4];
end

// Slow adder
logic  [2:0] add_first;

always_comb begin
    add_first = s2_carry[1:0] + add_left[9:8];
    
    s2_carry_d = 0;
    add_out    = 0;
    if (s2_counter[3:0] != 0) begin
        if (add_shift) {s2_carry_d[0], add_out[9:0]} = {add_first[1:0], add_left[7:0]} + add_right[9:0];
        else           {s2_carry_d[2], add_out[9:0]} = {add_first[1:0], add_left[7:0]} + add_right[9:0];
    end

    add_out[17:10] = add_first[2] + s2_carry[2] + add_left[17:10] + add_right[17:10];
end

always_comb begin
    add_left  = 0;
    add_right = 0;
    add_shift = 0;
    if (s2_op[4]) begin
        add_left = {{2{s3_value[31]}}, s3_value[31:16]};
        
        case ({s2_rs[1:0], s2_shift_rs_last})
            0, 7: add_right = 0;
            1, 2: add_right = s2_rt;
            3:    add_right = s2_rt * 2;
            4:    add_right = s2_rt * (-2);
            5, 6: add_right = s2_rt * (-1);
        endcase
        if (s2_counter[3:0] < 9)
            add_shift = 1;
    end
    else begin
        case (s2_op[3:0])
            0: begin
                add_left  = s2_rs;
                add_right = s2_rt;
            end
            1, 7: begin
                add_left  = s2_rs;
                add_right = -s2_rt;
            end
            10, 12, 13: begin
                add_left  = s2_rs;
                add_right = s2_imm;
            end
            11: begin
                add_left  = s2_rs;
                add_right = -s2_imm;
            end
            14: begin
                add_left  = s2_counter[4]? (inf.pc2 + 1) : (inf.pc1 + 1);
                add_right = s2_imm;
            end
        endcase
    end
end

always_comb begin
    s3_value_d = 0;
    if (s2_counter[3:0] == 0) s3_value_d = 0;
    else if (s2_op[4]) begin // mult
        if (s2_counter[3:0] == 9) s3_value_d = {add_out[15:0], s3_value[15:0]};
        else                      s3_value_d = {add_out[17:0], s3_value[15:2]};
    end
    else begin
        case (s2_op[3:0])
            0: s3_value_d[31:16] = add_out; // *
            1: s3_value_d[31:16] = add_out; // *
            2: s3_value_d[15: 0] = s2_rs & s2_rt;
            3: s3_value_d[15: 0] = s2_rs | s2_rt;
            4: s3_value_d[15: 0] = ~(s2_rs & s2_rt);
            5: s3_value_d[15: 0] = ~(s2_rs | s2_rt);
            6: s3_value_d[15: 0] = s2_rs ^ s2_rt;
            7: s3_value_d[15: 0] = (s2_rs < s2_rt); // *

            10: s3_value_d[31:16] = add_out;
            11: s3_value_d[31:16] = add_out;
            12: s3_value_d[31:16] = add_out;
            13: begin 
                s3_value_d[31:16] = add_out;
                s3_value_d[15: 0] = s2_rt;
            end
            14: s3_value_d[31:16] = (s2_counter[4]? inf.pc2 : inf.pc1) + 1 + {{9{s2_imm[6]}}, s2_imm};
            15: s3_value_d[31:16] = s2_rs;
        endcase
    end
end

//
// Stage 3
//
always_comb begin
    inf.wb_valid = 0;
    inf.wb_core  = 0;
    inf.wb_value = 0;
    inf.c1_mem_set_valid = 0;
    inf.c1_mem_set_write = 0;
    inf.c2_mem_set_valid = 0;
    inf.c2_mem_set_write = 0;
    c1_mem_addr_d        = inf.c1_mem_addr;
    c2_mem_addr_d        = inf.c2_mem_addr;
    store_value_d        = inf.store_value;
    case (s3_op)
        WB_UPPER: begin
            inf.wb_valid = 1;
            inf.wb_core  = s3_core;
            inf.wb_value = s3_value[31:16];
        end
        WB_LOWER: begin
            inf.wb_valid = 1;
            inf.wb_core  = s3_core;
            inf.wb_value = s3_value[15: 0];
        end
        LOAD: begin
            if (!s3_core) begin
                inf.c1_mem_set_valid = 1;
                c1_mem_addr_d        = s3_value[31:16];
            end
            else begin
                inf.c2_mem_set_valid = 1;
                c2_mem_addr_d        = s3_value[31:16];
                if (inf.inst_1[15:13] == 3'b101 && s3_value[31:16] == inf.c1_mem_addr) begin
                    inf.wb_valid = 1;
                    inf.wb_core  = 1;
                    inf.wb_value = inf.store_value;
                end
            end
        end
        STORE: begin
            if (!s3_core) begin
                inf.c1_mem_set_valid = 1;
                inf.c1_mem_set_write = 1;
                c1_mem_addr_d        = s3_value[31:16];
            end
            else begin
                inf.c2_mem_set_valid = 1;
                inf.c2_mem_set_write = 1;
                c2_mem_addr_d        = s3_value[31:16];
                if (inf.inst_1[15:13] == 3'b100 && s3_value[31:16] == inf.c1_mem_addr) begin
                    inf.wb_valid = 1;
                    inf.wb_core  = 0;
                    inf.wb_value = s3_value[15: 0];
                end
            end
            store_value_d = s3_value[15: 0];
        end
    endcase

    pc1_d = inf.pc1;
    pc2_d = inf.pc2;
    if (s3_pc_inc) begin
        if (!s3_core) pc1_d = inf.pc1 + 1;
        else          pc2_d = inf.pc2 + 1;
    end
    if (s3_op == SET_PC) begin
        if (!s3_core) pc1_d = s3_value[31:16];
        else          pc2_d = s3_value[31:16];
    end
        
    inf.pc1_tag_missed = (inf.pc1[11:5] + (inf.pc1[4] && core_1_burst_index))
            != (pc1_d[11:5] + (pc1_d[4] && core_1_burst_index));
    
    inf.pc2_tag_missed = (inf.pc2[11:5] + (inf.pc2[4] && core_2_burst_index))
            != (pc2_d[11:5] + (pc2_d[4] && core_2_burst_index));
end

// ------------------------- 
//  CLK CPU GATING
// -------------------------
wire [21:0] clk_cpu;
genvar gi;
generate
    for (gi = 0; gi < 22; gi = gi + 1) begin : CLK_CPU
        assign clk_cpu[gi] = clk && (inf.cpu_valid);
    end
endgenerate

always @(posedge clk_cpu[0], negedge rst_n) begin
    if (!rst_n) begin
        s1_counter <= 0;

        inf.r_valid <= 0;
        inf.r_reg   <= 0;
    end
    else begin
        s1_counter <= s1_counter_d;

        inf.r_valid <= r_valid_d;
        inf.r_reg   <= r_reg_d  ;
    end
end

always @(posedge clk_cpu[1], negedge rst_n) begin
    if (!rst_n) begin
        core_1_burst_index <= 0;
        core_2_burst_index <= 0;
        
        s2_counter <= 0;
        s2_shift_rs_last <= 0;
    end
    else begin
        core_1_burst_index <= core_1_burst_index_d;
        core_2_burst_index <= core_2_burst_index_d;

        s2_counter <= s2_counter_d;
        s2_shift_rs_last <= s2_shift_rs_last_d;
    end
end

always @(posedge clk_cpu[2], negedge rst_n) if (!rst_n) s2_rs[15:8] <= 0; else s2_rs[15:8] <= s2_rs_d[15:8];
always @(posedge clk_cpu[3], negedge rst_n) if (!rst_n) s2_rs[ 7:0] <= 0; else s2_rs[ 7:0] <= s2_rs_d[ 7:0];

always @(posedge clk_cpu[4], negedge rst_n) if (!rst_n) s2_rt[15:8] <= 0; else s2_rt[15:8] <= s2_rt_d[15:8];
always @(posedge clk_cpu[5], negedge rst_n) if (!rst_n) s2_rt[ 7:0] <= 0; else s2_rt[ 7:0] <= s2_rt_d[ 7:0];

always @(posedge clk_cpu[6], negedge rst_n) begin
    if (!rst_n) begin
        s2_imm  <= 0;
        s3_core <= 0;
    end
    else begin
        s2_imm  <= s2_imm_d;
        s3_core <= s3_core_d;
    end
end

always @(posedge clk_cpu[7], negedge rst_n) begin
    if (!rst_n) begin
        s2_op     <= 0;
        s2_carry  <= 0;
        s3_pc_inc <= 0;
    end
    else begin
        s3_pc_inc <= s3_pc_inc_d;
        s2_op     <= s2_op_d;
        s2_carry  <= s2_carry_d;
    end
end

always @(posedge clk_cpu[ 8], negedge rst_n) if (!rst_n) s3_value[31:24] <= 0; else s3_value[31:24] <= s3_value_d[31:24];
always @(posedge clk_cpu[ 9], negedge rst_n) if (!rst_n) s3_value[23:16] <= 0; else s3_value[23:16] <= s3_value_d[23:16];
always @(posedge clk_cpu[10], negedge rst_n) if (!rst_n) s3_value[15: 8] <= 0; else s3_value[15: 8] <= s3_value_d[15: 8];
always @(posedge clk_cpu[11], negedge rst_n) if (!rst_n) s3_value[ 7: 0] <= 0; else s3_value[ 7: 0] <= s3_value_d[ 7: 0];

always @(posedge clk_cpu[12], negedge rst_n) begin // 10 fanout
    if (!rst_n) begin
        s3_op     <= NOP;
        
        inf.pc1[12] <= 0;
        inf.pc2[12] <= 0;

        inf.c1_wb_reg[5:4] <= 0;
        inf.c2_wb_reg[5:4] <= 0;
    end
    else begin
        s3_op     <= s3_op_d;
        
        inf.pc1[12] <= pc1_d[12];
        inf.pc2[12] <= pc2_d[12];
        
        inf.c1_wb_reg[5:4] <= c1_wb_reg_d[5:4];
        inf.c2_wb_reg[5:4] <= c2_wb_reg_d[5:4];
    end
end

always @(posedge clk_cpu[13], negedge rst_n) if (!rst_n) inf.pc1[7:0] <= 0; else inf.pc1[7:0] <= pc1_d[7:0];
always @(posedge clk_cpu[14], negedge rst_n) if (!rst_n) inf.pc2[7:0] <= 0; else inf.pc2[7:0] <= pc2_d[7:0];

always @(posedge clk_cpu[15], negedge rst_n) begin
    if (!rst_n) begin
        inf.pc1[11:8] <= 0;
        inf.pc2[11:8] <= 0;
    end
    else begin
        inf.pc1[11:8] <= pc1_d[11:8];
        inf.pc2[11:8] <= pc2_d[11:8];
    end
end

always @(posedge clk_cpu[16], negedge rst_n) begin
    if (!rst_n) begin
        inf.c1_wb_reg[3:0] <= 0;
        inf.c2_wb_reg[3:0] <= 0;
    end
    else begin
        inf.c1_wb_reg[3:0] <= c1_wb_reg_d[3:0];
        inf.c2_wb_reg[3:0] <= c2_wb_reg_d[3:0];
    end
end



always @(posedge clk_cpu[17], negedge rst_n) if (!rst_n) inf.store_value[15:8] <= 0; else inf.store_value[15:8] <= store_value_d[15:8];
always @(posedge clk_cpu[18], negedge rst_n) if (!rst_n) inf.store_value[ 7:0] <= 0; else inf.store_value[ 7:0] <= store_value_d[ 7:0];

always @(posedge clk_cpu[19], negedge rst_n) if (!rst_n) inf.c1_mem_addr[7:0] <= 0; else inf.c1_mem_addr[7:0] <= c1_mem_addr_d[7:0];
always @(posedge clk_cpu[20], negedge rst_n) if (!rst_n) inf.c2_mem_addr[7:0] <= 0; else inf.c2_mem_addr[7:0] <= c2_mem_addr_d[7:0];

always @(posedge clk_cpu[21], negedge rst_n) begin
    if (!rst_n) begin
        inf.c2_mem_addr[11:8] <= 0;
        inf.c1_mem_addr[11:8] <= 0;
    end
    else begin
        inf.c2_mem_addr[11:8] <= c2_mem_addr_d[11:8];
        inf.c1_mem_addr[11:8] <= c1_mem_addr_d[11:8];
    end
end


endmodule


module DRAM_READER #(parameter ID_WIDTH   = 4,
                     parameter ADDR_WIDTH = 32,
                     parameter DATA_WIDTH = 16,
                     parameter BURST_LEN  = 7,
                     
                     parameter B_SIZE  = 16,
                     parameter B_BURST = 2,
                     parameter B_TOTAL = 2,

                     // Data range: OFFSET_DATA + {0 ~ 2 * B_SIZE * B_TOTAL - 1}
                     // Tag range:  OFFSET_TAG  + {0 ~ B_TOTAL - 1}
                     parameter OFFSET_DATA = 256,
                     parameter OFFSET_TAG  = 396,
                     
                     parameter DRAM_OFFSET = 0) (
    input clk, rst_n,

    // ---------------- Main ----------------
    // ---------------- SRAM ----------------
    INF_DRAM_READER.DRAM_READER inf,

    // ------------ AXI Channels ------------
    // Read Address
    output logic [ID_WIDTH-1:0]   arid_m_inf, 
    output logic [ADDR_WIDTH-1:0] araddr_m_inf,
    output logic [BURST_LEN-1:0]  arlen_m_inf,
    output logic [2:0]            arsize_m_inf, 
    output logic [1:0]            arburst_m_inf, 
    output logic                  arvalid_m_inf,
    input                         arready_m_inf,

    // Read Data
    input       [ID_WIDTH-1:0]   rid_m_inf, 
    input       [DATA_WIDTH-1:0] rdata_m_inf,
    input       [1:0]            rresp_m_inf, 
    input                        rlast_m_inf,
    input                        rvalid_m_inf,
    output logic                 rready_m_inf
);

wire clk_dr = clk;// && inf.fetch_valid;

// Control
enum logic [2:0] {
    BS_IDLE, 
    BS_AR_VALID, 
    BS_WRITE_TAG,
    BS_R_AWAIT, 
    BS_R_READY,
    BS_R_DONE,
    BS_READY
} bus_state, bus_state_d;
logic [$clog2(2 * B_SIZE * B_BURST)-1:0] counter, counter_d;

// Data reg
logic [23:0] data, data_d;
logic  [1:0] w_ptr, w_ptr_d;

//
// Wires
//

wire handshake_ar   = (arvalid_m_inf   && arready_m_inf);
wire handshake_r    = (rvalid_m_inf    && rready_m_inf);
wire handshake_sram = (inf.write_valid && inf.write_ready);

wire last_read    = (handshake_r && rlast_m_inf);

wire                             burst_capped = (4096 / B_SIZE - 1 < inf.fetch_addr / B_SIZE + B_BURST);
wire [$clog2(4096 / B_SIZE)-1:0] burst_prefix = burst_capped? (4096 / B_SIZE - B_BURST) : (inf.fetch_addr / B_SIZE);

assign inf.fetch_ready = (bus_state == BS_READY);

//
// Bus state & Counter
//

always_comb begin
    bus_state_d = bus_state;
    case (bus_state)
        BS_IDLE:      if (inf.fetch_valid)  bus_state_d = BS_AR_VALID;
        BS_AR_VALID:  begin
            if (handshake_ar) begin
                if (inf.fetch_single) bus_state_d = BS_R_AWAIT;
                else                  bus_state_d = BS_WRITE_TAG;
            end
        end
        BS_WRITE_TAG: begin
            if (handshake_sram && counter == (B_BURST - 1)) begin
                bus_state_d = BS_R_AWAIT;
            end
        end
        BS_R_AWAIT:  if (rvalid_m_inf) bus_state_d = BS_R_READY;
        BS_R_READY:  if (last_read)    bus_state_d = BS_R_DONE;
        BS_R_DONE:   if (w_ptr_d == 0) bus_state_d = BS_READY;
        BS_READY:                      bus_state_d = BS_IDLE;
    endcase
end

always_comb begin
    counter_d = counter;
    if (handshake_sram)          counter_d = counter + 1;
    if (bus_state == BS_READY)   counter_d = 0;
    if (bus_state == BS_R_AWAIT) counter_d = 0;
end

always @(posedge clk_dr, negedge rst_n) begin
    if (!rst_n) begin
        bus_state <= BS_IDLE;
        counter   <= 0;
    end
    else begin
        bus_state <= bus_state_d;
        counter   <= counter_d;
    end
end

//
// AR channel
//

logic                  arvalid_m_inf_d;
logic [ID_WIDTH-1:0]   arid_m_inf_d   ;
logic [ADDR_WIDTH-1:0] araddr_m_inf_d ;
logic [BURST_LEN-1:0]  arlen_m_inf_d  ;
logic [2:0]            arsize_m_inf_d ;
logic [1:0]            arburst_m_inf_d;

always_comb begin
    arvalid_m_inf_d = arvalid_m_inf;
    arid_m_inf_d    = 0;
    araddr_m_inf_d  = araddr_m_inf ;
    arlen_m_inf_d   = arlen_m_inf  ;
    arsize_m_inf_d  = arsize_m_inf ;
    arburst_m_inf_d = arburst_m_inf;
    if (bus_state == BS_AR_VALID) begin
        arvalid_m_inf_d = 1;
        araddr_m_inf_d  = inf.fetch_single? DRAM_OFFSET + (inf.fetch_addr) * 2 :
                                            DRAM_OFFSET + burst_prefix * B_SIZE * 2;
        arlen_m_inf_d   = inf.fetch_single? 0 : (B_SIZE * B_BURST - 1);
        arsize_m_inf_d  = 3'b001;
        arburst_m_inf_d = 2'b01;
    end
    if (handshake_ar) begin
        arvalid_m_inf_d = 0;
        araddr_m_inf_d  = 0;
        arlen_m_inf_d   = 0;
        arsize_m_inf_d  = 0;
        arburst_m_inf_d = 0;
    end
end

always @(posedge clk_dr, negedge rst_n) begin
    if (!rst_n) begin
        arvalid_m_inf <= 0;
        arid_m_inf    <= 0;
        araddr_m_inf  <= 0;
        arlen_m_inf   <= 0;
        arsize_m_inf  <= 0;
        arburst_m_inf <= 0;
    end
    else begin
        arvalid_m_inf <= arvalid_m_inf_d ;
        arid_m_inf    <= arid_m_inf_d    ;
        araddr_m_inf  <= araddr_m_inf_d  ;
        arlen_m_inf   <= arlen_m_inf_d   ;
        arsize_m_inf  <= arsize_m_inf_d  ;
        arburst_m_inf <= arburst_m_inf_d ;
    end
end

//
// R channel, Data regs, SRAM
//
logic rready_m_inf_d;

always_comb begin
    data_d     = handshake_r? {data[7:0], rdata_m_inf} : data;
    w_ptr_d    = w_ptr + (2 * handshake_r) - (bus_state inside {BS_R_READY, BS_R_DONE} && handshake_sram);

    rready_m_inf_d = (w_ptr_d <= 1) && (rvalid_m_inf || bus_state == BS_R_READY);
    
    inf.write_valid = 0;
    inf.write_addr  = 0;
    inf.write_data  = 0;
    if (bus_state == BS_WRITE_TAG) begin
        inf.write_valid     = 1;
        inf.write_addr      = OFFSET_TAG + ((burst_prefix + counter) % B_TOTAL);
        inf.write_data[7]   = 1;
        inf.write_data[6:0] = (burst_prefix + counter) / B_TOTAL;
    end
    else if (w_ptr != 0) begin
        inf.write_valid = 1;
        inf.write_addr  = inf.fetch_single? ((2 * inf.fetch_addr + counter[0]) % (B_SIZE * B_TOTAL * 2)): 
                OFFSET_DATA + (burst_prefix * B_SIZE * 2 + counter) % (B_TOTAL * B_SIZE * 2);
        inf.write_data  = (w_ptr == 3)? data[23:16] :
                               (w_ptr == 2)? data[15:8] :
                               (w_ptr == 1)? data[7:0] : 0;
    end
end

always @(posedge clk_dr, negedge rst_n) begin
    if (!rst_n) begin
        data     <= 0;
        w_ptr    <= 0;

        rready_m_inf <= 0;
    end
    else begin
        data     <= data_d;
        w_ptr    <= w_ptr_d;
        
        rready_m_inf <= rready_m_inf_d;
    end
end

endmodule

module DRAM_WRITER #(parameter ID_WIDTH   = 4,
                     parameter ADDR_WIDTH = 32,
                     parameter DATA_WIDTH = 16,
                     parameter BURST_LEN  = 7,

                     parameter B_SIZE  = 16,
                     parameter B_TOTAL = 8,

                     // Data range: OFFSET_DATA + {0 ~ 2 * B_SIZE * B_TOTAL - 1}
                     // Tag range:  OFFSET_TAG  + {0 ~ B_TOTAL - 1}
                     // Temp range: OFFSET_TEMP + {0 ~ 3}
                     parameter OFFSET_DATA = 0,
                     parameter OFFSET_TAG  = 384,
                     parameter OFFSET_TEMP = 392,
                     
                     parameter DRAM_OFFSET = 'h1000) (
    input clk, rst_n,
    
    // ---------------- Main ----------------
    // ---------------- SRAM ----------------
    INF_DRAM_WRITER.DRAM_WRITER inf,

    // ------------ AXI Channels ------------
    // Write Address
    output logic [ID_WIDTH-1:0]   awid_m_inf, 
    output logic [ADDR_WIDTH-1:0] awaddr_m_inf,
    output logic [2:0]            awsize_m_inf, 
    output logic [1:0]            awburst_m_inf, 
    output logic [BURST_LEN-1:0]  awlen_m_inf,
    output logic                  awvalid_m_inf,
    
    input                         awready_m_inf,

    // Write Data
    output logic [DATA_WIDTH-1:0] wdata_m_inf,
    output logic                  wlast_m_inf,
    output logic                  wvalid_m_inf,
    
    input                         wready_m_inf,

    // Write Resp
    input        [ID_WIDTH-1:0] bid_m_inf, 
    input        [1:0]          bresp_m_inf, 
    input                       bvalid_m_inf,
    
    output logic                bready_m_inf
);

wire clk_dw = clk;// && inf.store_valid;

// Control
enum logic [2:0] {
    BS_IDLE, 
    BS_AW_SINGLE,
    BS_AW_BLOCK,
    BS_W_BLOCK,
    BS_W_SINGLE,
    BS_B_VALID,
    BS_READY
} bus_state, bus_state_d;
logic [$clog2(2 * B_SIZE):0] counter, counter_d;

// Data queue
logic [7:0] data_queue   [3:0];
logic [7:0] data_queue_d [3:0];
logic [2:0] data_count, data_count_d;

logic [2:0] r_ptr, r_ptr_d;

//
// Wires
//

wire handshake_aw   = (awvalid_m_inf      && awready_m_inf);
wire handshake_w    = (wvalid_m_inf       && wready_m_inf);
wire handshake_b    = (bready_m_inf       && bvalid_m_inf);
wire handshake_sram = (inf.read_req_valid && inf.read_req_ready);

wire last_write = (handshake_w && wlast_m_inf);

wire aw_queue_pop1 = (bus_state == BS_AW_BLOCK && inf.read_valid);
wire aw_queue_pop2 = (bus_state == BS_AW_SINGLE && data_count == 1 && inf.read_valid);
wire w_queue_pop1  = (bus_state == BS_W_BLOCK || bus_state == BS_W_SINGLE) && !wvalid_m_inf && (data_count == 1 && inf.read_valid);
wire w_queue_pop2  = (bus_state == BS_W_BLOCK || bus_state == BS_W_SINGLE) && !wvalid_m_inf && (data_count >= 2);

wire read_complete = (counter == ((inf.store_index < B_TOTAL)? (2 * B_SIZE) : 2));
wire w_last        = (r_ptr == 2) && read_complete;

assign inf.store_ready = (bus_state == BS_READY);

//
// Bus state & Counter
//

always_comb begin
    bus_state_d = bus_state;
    case (bus_state)
        BS_IDLE: begin
            if (inf.store_valid) begin
                if (inf.store_index < B_TOTAL) bus_state_d = BS_AW_BLOCK;
                else                           bus_state_d = BS_AW_SINGLE;
            end
        end 
        BS_AW_BLOCK:  if (handshake_aw) bus_state_d = BS_W_BLOCK;
        BS_AW_SINGLE: if (handshake_aw) bus_state_d = BS_W_SINGLE;
        BS_W_BLOCK, BS_W_SINGLE: begin
            if (last_write) bus_state_d = BS_B_VALID;
        end
        BS_B_VALID: if (handshake_b) bus_state_d = BS_READY;
        BS_READY:                    bus_state_d = BS_IDLE;
    endcase
end

always_comb begin
    counter_d = counter;
    if (handshake_sram)           counter_d = counter + 1;    
    if (bus_state != bus_state_d) counter_d = 0;
end

always @(posedge clk_dw, negedge rst_n) begin
    if (!rst_n) begin
        bus_state <= BS_IDLE;
        counter   <= 0;
    end
    else begin
        bus_state <= bus_state_d;
        counter   <= counter_d;
    end
end

//
// Data queue
//

always_comb begin
    r_ptr_d = r_ptr + handshake_sram + (handshake_sram && bus_state == BS_AW_BLOCK) - (2 * handshake_w) - (2 * handshake_aw);

    data_queue_d[3:0] = data_queue[3:0];
    data_count_d      = data_count;
    if (aw_queue_pop1 || aw_queue_pop2 || w_queue_pop1) begin
        data_queue_d[0] = 0;
        data_count_d    = 0;
    end
    else if (w_queue_pop2) begin
        data_queue_d[3:0] = {8'b0, 8'b0, data_queue[3], data_queue[2]};
        data_count_d      = data_count - 2;
        if (inf.read_valid) begin
            data_queue_d[data_count - 2] = inf.read_data;
            data_count_d                 = data_count - 1;
        end
    end
    else if (inf.read_valid) begin
        data_queue_d[data_count] = inf.read_data;
        data_count_d             = data_count + 1;
    end
end

always @(posedge clk_dw, negedge rst_n) begin
    if (!rst_n) begin
        data_queue[3:0] <= '{default: 0};
        data_count      <= 0;
        
        r_ptr <= 0;
    end
    else begin
        data_queue[3:0] <= data_queue_d[3:0];
        data_count      <= data_count_d;

        r_ptr <= r_ptr_d;
    end
end

//
// SRAM read
//

always_comb begin
    inf.read_req_valid = 0;
    inf.read_req_addr  = 0;
    case (bus_state)
        BS_AW_SINGLE: begin
            if (counter < 2) begin
                inf.read_req_valid = 1;
                inf.read_req_addr  = OFFSET_TEMP + counter;
            end
        end
        BS_AW_BLOCK: begin
            if (counter < 1) begin
                inf.read_req_valid = 1;
                inf.read_req_addr  = OFFSET_TAG + (inf.store_index % B_TOTAL);
            end
        end
        BS_W_BLOCK: begin
            if (!read_complete && r_ptr < 6) begin
                inf.read_req_valid = 1;
                inf.read_req_addr  = OFFSET_DATA + (inf.store_index % B_TOTAL) * B_SIZE * 2 + counter;
            end
        end
        BS_W_SINGLE: begin
            if (counter < 2) begin
                inf.read_req_valid = 1;
                inf.read_req_addr  = OFFSET_TEMP + counter + 2;
            end
        end
    endcase
end

//
// AW & W channel
//

logic                  awvalid_m_inf_d;
logic [ID_WIDTH-1:0]   awid_m_inf_d   ;
logic [ADDR_WIDTH-1:0] awaddr_m_inf_d ;
logic [2:0]            awsize_m_inf_d ;
logic [1:0]            awburst_m_inf_d;
logic [BURST_LEN-1:0]  awlen_m_inf_d  ;

logic                  wvalid_m_inf_d;
logic [DATA_WIDTH-1:0] wdata_m_inf_d ;
logic                  wlast_m_inf_d ;
logic                  bready_m_inf_d;

always_comb begin
    // AW
    awvalid_m_inf_d = awvalid_m_inf;
    awid_m_inf_d    = 0;
    awaddr_m_inf_d  = awaddr_m_inf ;
    awlen_m_inf_d   = awlen_m_inf  ;
    awburst_m_inf_d = awburst_m_inf;
    awsize_m_inf_d  = awsize_m_inf ;

    if (aw_queue_pop2) begin
        awvalid_m_inf_d = 1;
        awaddr_m_inf_d  = DRAM_OFFSET + {data_queue[0][4:0], inf.read_data[7:1], 1'b0};
        awlen_m_inf_d   = 0;
        awsize_m_inf_d  = 3'b001;
        awburst_m_inf_d = 2'b01;
    end

    if (aw_queue_pop1) begin
        awvalid_m_inf_d = 1;
        awaddr_m_inf_d  = DRAM_OFFSET + {inf.read_data[4:0], inf.store_index[0], 6'b0, 1'b0};
        awlen_m_inf_d   = B_SIZE - 1;
        awsize_m_inf_d  = 3'b001;
        awburst_m_inf_d = 2'b01;
    end

    if (handshake_aw) begin
        awvalid_m_inf_d = 0;
        awaddr_m_inf_d  = 0;
        awlen_m_inf_d   = 0;
        awburst_m_inf_d = 0;
        awsize_m_inf_d  = 0;
    end

    // W
    wvalid_m_inf_d = wvalid_m_inf;
    wdata_m_inf_d  = wdata_m_inf ;
    wlast_m_inf_d  = wlast_m_inf ;
    
    if (w_queue_pop1) begin
        wvalid_m_inf_d = 1;
        wdata_m_inf_d  = {data_queue[0], inf.read_data};
        wlast_m_inf_d  = w_last; 
    end
    
    if (w_queue_pop2) begin
        wvalid_m_inf_d = 1;
        wdata_m_inf_d  = {data_queue[0], data_queue[1]};
        wlast_m_inf_d  = w_last; 
    end
    
    if (handshake_w) begin
        wvalid_m_inf_d = 0;
        wdata_m_inf_d  = 0;
        wlast_m_inf_d  = 0;
    end

    bready_m_inf_d  = (bus_state_d == BS_B_VALID);
end

always @(posedge clk_dw, negedge rst_n) begin
    if (!rst_n) begin
        awvalid_m_inf <= 0;
        awid_m_inf    <= 0;
        awaddr_m_inf  <= 0;
        awlen_m_inf   <= 0;
        awsize_m_inf  <= 0;
        awburst_m_inf <= 0;

        wvalid_m_inf <= 0;
        wdata_m_inf  <= 0;
        wlast_m_inf  <= 0;
        bready_m_inf <= 0;
    end
    else begin
        awvalid_m_inf <= awvalid_m_inf_d;
        awid_m_inf    <= awid_m_inf_d   ;
        awaddr_m_inf  <= awaddr_m_inf_d ;
        awlen_m_inf   <= awlen_m_inf_d  ;
        awsize_m_inf  <= awsize_m_inf_d ;
        awburst_m_inf <= awburst_m_inf_d;

        wvalid_m_inf <= wvalid_m_inf_d;
        wdata_m_inf  <= wdata_m_inf_d ;
        wlast_m_inf  <= wlast_m_inf_d ;
        bready_m_inf <= bready_m_inf_d;
    end
end

endmodule

