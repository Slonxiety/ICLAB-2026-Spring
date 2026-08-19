module HARVESTER(
    input               clk, 
    input               rst_n,
    input               in_mode_valid,
    input               in_valid,
    input       [1:0]   in_mode,
    input       [1:0]   in_bank,
    input       [5:0]   in_src_row,
    input       [5:0]   in_dst_row,
    input       [63:0]  in_data,
    output reg          out_valid,
    output reg  [63:0]  out_data,
    
    output reg  [31:0]  aw_addr, 
    output reg          aw_valid, 
    input               aw_ready,
    output reg  [63:0]  w_data,  
    output reg          w_valid,  
    input               w_ready,
    input       [1:0]   b_resp,  
    input               b_valid,  
    output reg          b_ready,
    output reg  [31:0]  ar_addr, 
    output reg          ar_valid, 
    input               ar_ready,
    input       [63:0]  r_data,  
    input       [1:0]   r_resp, 
    input wire          r_valid, 
    output reg          r_ready
);

// Input
reg in_mode_buf;

reg  [1:0] mode, mode_d;
reg  [1:0] bank, bank_d;
reg  [5:0] src_row, src_row_d;
reg  [5:0] dst_row, dst_row_d;
reg [63:0] data, data_d;

// Active
reg active, active_d;
reg read_active;
reg write_active;
reg calc_active;
reg sort_active;

// Machines
wire        read_out_valid_d;
wire [63:0] read_out_data_d;
wire        read_ar_valid_d;
wire [15:0] read_ar_addr_d;

wire        write_out_valid_d;
wire        write_aw_valid_d;
wire [15:0] write_aw_addr_d;
wire [63:0] write_w_data_d;

wire        calc_out_valid_d;
wire [63:0] calc_out_data_d;
wire        calc_ar_valid_d;
wire [15:0] calc_ar_addr_d;
wire        calc_st_push;
wire        calc_st_pop;
wire [67:0] calc_st_in_data;

wire        sort_out_valid_d;
wire        sort_ar_valid_d;
wire [15:0] sort_ar_addr_d;
wire        sort_aw_valid_d;
wire [15:0] sort_aw_addr_d;
wire [63:0] sort_w_data_d;
wire        sort_st_pop;
wire        sort_st_insert_d;
wire [67:0] sort_st_in_data;

// Hybrid Stack
reg        st_reset;
reg        st_push;
reg        st_pop;
reg        st_insert_d;
reg [67:0] st_in_data;

wire        st_top_valid;
wire [67:0] st_top;

// AW+W Queue
// Queue data = {16b addr, 64b data}
reg        qw_in_data_valid;
reg [79:0] qw_in_data;
reg        qw_pop;

wire        qw_full, qw_full_d;
wire        qw_top_valid;
wire [79:0] qw_top;

// AR Queue
reg        qr_in_data_valid;
reg [15:0] qr_in_data;
reg        qr_pop;

wire        qr_full, qr_full_d;
wire        qr_top_valid;
wire [15:0] qr_top;

// AXI buffer
reg b_ready_d;
reg r_ready_d;

reg [3:0] w_incomplete, w_incomplete_d;
reg [3:0] r_incomplete, r_incomplete_d;
reg       axi_clear;
reg       axi_busy, axi_busy_d;

reg        r_valid_buf;
reg [63:0] r_data_buf, r_data_buf_d;

// Output
reg        out_valid_d;
reg [63:0] out_data_d;

//
// Wires
//

wire handshake_aw = (aw_valid && aw_ready);
wire handshake_w  = ( w_valid &&  w_ready);
wire handshake_b  = ( b_valid &&  b_ready);
wire handshake_ar = (ar_valid && ar_ready);
wire handshake_r  = ( r_valid &&  r_ready);

//
// Input mode & parameters
//

always @(*) begin
    mode_d = in_mode_valid? in_mode : mode;
    
    bank_d    = bank;
    src_row_d = src_row;
    dst_row_d = dst_row;
    if (in_valid && in_mode_buf) begin
        if (mode == 2'b00) begin
            bank_d    = in_bank;
            src_row_d = in_src_row;
            dst_row_d = 0;
        end
        else if (mode == 2'b01) begin
            bank_d    = in_bank;
            src_row_d = 0;
            dst_row_d = in_dst_row;
        end
        else if (mode == 2'b10) begin
            bank_d    = 0;
            src_row_d = in_src_row;
            dst_row_d = 0;
        end
        else begin
            bank_d    = 0;
            src_row_d = in_src_row;
            dst_row_d = in_dst_row;
        end
    end

    data_d = 0;
    if (in_valid && mode == 2'b01) data_d = in_data;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        in_mode_buf <= 0;
        mode        <= 0;
        
        bank    <= 0;
        src_row <= 0;
        dst_row <= 0;
        data    <= 0;
    end
    else begin
        in_mode_buf <= in_mode_valid;
        mode        <= mode_d;
        
        bank    <= bank_d;
        src_row <= src_row_d;
        dst_row <= dst_row_d;
        data    <= data_d;
    end
end

//
// Active
//

always @(*) begin
    active_d = in_valid && in_mode_buf;

    read_active  = active && (mode == 2'b00);
    write_active = active && (mode == 2'b01);
    calc_active  = active && (mode == 2'b10);
    sort_active  = active && (mode == 2'b11);
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        active <= 0;
    end
    else begin
        active <= active_d;
    end
end

//
// Machines
//

READ_Machine u_READ_Machine(
    .clk              (clk              ),
    .rst_n            (rst_n            ),
    .read_active      (read_active      ),
    .bank             (bank             ),
    .src_row          (src_row          ),
    .read_out_valid_d (read_out_valid_d ),
    .read_out_data_d  (read_out_data_d  ),
    .r_valid          (r_valid_buf      ),
    .r_data           (r_data_buf       ),
    .read_ar_valid_d  (read_ar_valid_d  ),
    .read_ar_addr_d   (read_ar_addr_d   )
);

WRITE_Machine u_WRITE_Machine(
    .clk               (clk               ),
    .rst_n             (rst_n             ),
    .write_active      (write_active      ),
    .bank              (bank              ),
    .dst_row           (dst_row           ),
    .data              (data              ),
    .axi_clear         (axi_clear         ),
    .write_out_valid_d (write_out_valid_d ),
    .write_aw_valid_d  (write_aw_valid_d  ),
    .write_aw_addr_d   (write_aw_addr_d   ),
    .write_w_data_d    (write_w_data_d    )
);

CALC_Machine u_CALC_Machine(
    .clk              (clk              ),
    .rst_n            (rst_n            ),
    .calc_active      (calc_active      ),
    .src_row          (src_row          ),
    .calc_out_valid_d (calc_out_valid_d ),
    .calc_out_data_d  (calc_out_data_d  ),
    .r_valid          (r_valid_buf      ),
    .r_data           (r_data_buf       ),
    .calc_ar_valid_d  (calc_ar_valid_d  ),
    .calc_ar_addr_d   (calc_ar_addr_d   ),
    .st_top_valid     (st_top_valid     ),
    .st_top           (st_top           ),
    .calc_st_push     (calc_st_push     ),
    .calc_st_pop      (calc_st_pop      ),
    .calc_st_in_data  (calc_st_in_data  )
);

SORT_Machine u_SORT_Machine(
    .clk              (clk              ),
    .rst_n            (rst_n            ),
    .sort_active      (sort_active      ),
    .src_row          (src_row          ),
    .dst_row          (dst_row          ),
    .sort_out_valid_d (sort_out_valid_d ),
    .r_valid          (r_valid_buf      ),
    .r_data           (r_data_buf       ),
    .axi_clear        (axi_clear        ),
    .axi_busy         (axi_busy         ),
    .sort_ar_valid_d  (sort_ar_valid_d  ),
    .sort_ar_addr_d   (sort_ar_addr_d   ),
    .sort_aw_valid_d  (sort_aw_valid_d  ),
    .sort_aw_addr_d   (sort_aw_addr_d   ),
    .sort_w_data_d    (sort_w_data_d    ),
    .st_top_valid     (st_top_valid     ),
    .st_top           (st_top           ),
    .sort_st_pop      (sort_st_pop      ),
    .sort_st_insert_d (sort_st_insert_d ),
    .sort_st_in_data  (sort_st_in_data  )
);

//
// Hybrid Stack
//

always @(*) begin
    st_reset    = 0;
    if (active) st_reset = 1;

    st_push     = 0;
    st_pop      = 0;
    st_insert_d = 0;
    st_in_data  = 0;
    case (mode)
        // Read and Write mode don't use stack
        2'b10: begin
            st_push     = calc_st_push;
            st_pop      = calc_st_pop;
            st_insert_d = 0;
            st_in_data  = calc_st_in_data;
        end
        2'b11: begin
            st_push     = 0;
            st_pop      = sort_st_pop;
            st_insert_d = sort_st_insert_d;
            st_in_data  = sort_st_in_data;
        end
    endcase
end

Hybrid_Stack u_Hybrid_Stack(
    .clk       (clk          ),
    .rst_n     (rst_n        ),
    .reset     (st_reset     ),
    .push      (st_push      ),
    .pop       (st_pop       ),
    .insert_d  (st_insert_d  ),
    .in_data   (st_in_data   ),
    .top_valid (st_top_valid ),
    .top       (st_top       )
);

//
// Write Queue + AXI AW/W channel
//

always @(*) begin
    qw_pop = handshake_aw && handshake_w;

    aw_valid = qw_top_valid;
    w_valid  = qw_top_valid;
    aw_addr  = {15'b0, qw_top[79:64]};
    w_data   = qw_top[63:0];

    qw_in_data_valid = 0;
    qw_in_data       = 0;
    case (mode)
        // Read & Calc mode don't use aw/w
        2'b01: begin
            qw_in_data_valid = write_aw_valid_d;
            qw_in_data       = {write_aw_addr_d, write_w_data_d};
        end
        2'b11: begin
            qw_in_data_valid = sort_aw_valid_d;
            qw_in_data       = {sort_aw_addr_d, sort_w_data_d};
        end
    endcase
end

Queue2 #(.DATA_WIDTH(80), .SIZE(8)) u_w_data_Queue2(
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

//
// Read Queue + AXI AR/R channel
//

always @(*) begin
    qr_pop = handshake_ar;

    ar_valid = qr_top_valid;
    ar_addr  = {15'b0, qr_top};

    qr_in_data_valid = 0;
    qr_in_data       = 0;
    case (mode)
        // Write mode don't use r
        2'b00: begin
            qr_in_data_valid = read_ar_valid_d;
            qr_in_data       = read_ar_addr_d;
        end
        2'b10: begin
            qr_in_data_valid = calc_ar_valid_d;
            qr_in_data       = calc_ar_addr_d;
        end
        2'b11: begin
            qr_in_data_valid = sort_ar_valid_d;
            qr_in_data       = sort_ar_addr_d;
        end
    endcase
end

Queue2 #(.DATA_WIDTH(16), .SIZE(16)) u_r_data_Queue2(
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
// Other AXI controls
//

always @(*) begin
    b_ready_d = 1;
    r_ready_d = 1;

    w_incomplete_d = w_incomplete + handshake_aw - handshake_b;
    r_incomplete_d = r_incomplete + handshake_ar - handshake_r;

    axi_clear = (w_incomplete == 0) && (r_incomplete == 0) && (!aw_valid) && (!w_valid) && (!ar_valid);

    axi_busy_d = axi_busy;
    if (qr_full_d || qw_full_d)         axi_busy_d = 1;
    if (!qr_top_valid && !qw_top_valid) axi_busy_d = 0;

    r_data_buf_d = r_valid? r_data : 0;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        b_ready  <= 0;
        r_ready  <= 0;

        w_incomplete <= 0;
        r_incomplete <= 0;

        axi_busy <= 0;

        r_valid_buf <= 0;
        r_data_buf  <= 0;
    end
    else begin
        b_ready  <= b_ready_d;
        r_ready  <= r_ready_d;
    
        w_incomplete <= w_incomplete_d;
        r_incomplete <= r_incomplete_d;

        axi_busy <= axi_busy_d;
        
        r_valid_buf <= r_valid;
        r_data_buf  <= r_data_buf_d;
    end
end

//
// Output
//

always @(*) begin
    out_valid_d = 0;
    out_data_d  = 0;
    case (mode)
        2'b00: begin
            out_valid_d = read_out_valid_d;
            out_data_d  = read_out_data_d;
        end
        2'b01: begin
            out_valid_d = write_out_valid_d;
            out_data_d  = 0;
        end
        2'b10: begin
            out_valid_d = calc_out_valid_d;
            out_data_d  = calc_out_data_d;
        end
        2'b11: begin
            out_valid_d = sort_out_valid_d;
            out_data_d  = 0;
        end
    endcase
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        out_valid <= 0;
        out_data  <= 0;
    end
    else begin
        out_valid <= out_valid_d;
        out_data  <= out_data_d;
    end
end

endmodule

module Hybrid_Stack(
    input clk, rst_n,

    input        reset,
    input        push,
    input        pop,
    input        insert_d, // insert at ascending
    input [67:0] in_data,

    output        top_valid,
    output [67:0] top
);

// Data:
// In calc
// {00, 00, value}
// {10, op, right}
// {11, op, value}
// 
// In sort
// {addr 4b, value 1 + 31 + 32}

integer i;

reg insert;
reg [16:0] cmp_results, cmp_results_d;
reg  [4:0] sum_cmp;

reg [16:0] valid, valid_d;
reg [67:0] data   [16:0];
reg [67:0] data_d [16:0];

assign top_valid = valid[0] || valid[16];
assign top       = (valid[16] && !cmp_results[0] && !cmp_results[16])? data[16] : data[0];

always @(*) begin
    for (i = 0; i < 17; i = i + 1) begin
        cmp_results_d[i] = valid[i] && ({in_data[62:32], in_data[67:64]} > {data[i][62:32], data[i][67:64]});
    end
    if (pop) begin
        if (valid[16] && !cmp_results[0]) cmp_results_d[16] = 0;
        else                              cmp_results_d[0]  = 0;
    end

    sum_cmp = 0;
    for (i = 0; i < 17; i = i + 1) sum_cmp += cmp_results[i];
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        cmp_results <= 0;
        insert      <= 0;
    end
    else begin
        cmp_results <= cmp_results_d;
        insert      <= insert_d;
    end
end

always @(*) begin
    for (i = 0; i < 17; i = i + 1)  begin
        valid_d[i] = valid[i];
        data_d[i]  = data[i];
    end

    if (reset) begin
        for (i = 0; i < 17; i = i + 1)  begin
            valid_d[i] = 0;
            data_d[i]  = 0;
        end
    end

    if (push) begin
        for (i = 1; i < 17; i = i + 1)  begin
            valid_d[i] = valid[i - 1];
            data_d[i]  = data[i - 1];
        end
        valid_d[0] = 1;
        data_d[0]  = in_data;
    end
    
    if (pop) begin
        for (i = 1; i < 17; i = i + 1)  begin
            valid_d[i - 1] = valid[i];
            data_d[i - 1]  = data[i];
        end
        valid_d[16] = 0;
        data_d[16]  = 0;
    end

    if (push && pop) begin
        for (i = 1; i < 17; i = i + 1)  begin
            valid_d[i] = valid[i];
            data_d[i]  = data[i];
        end
        valid_d[0] = 1;
        data_d[0]  = in_data;
    end

    if (insert) begin
        if (!pop) begin
            for (i = 0; i < 16; i = i + 1)  begin
                if (i == sum_cmp) begin
                    valid_d[i] = 1;
                    data_d[i]  = data[16];
                end
                else if (i > sum_cmp) begin
                    valid_d[i] = valid[i - 1];
                    data_d[i]  = data[i - 1];
                end
            end
        end
        else begin
            for (i = 0; i < 16; i = i + 1)  begin
                if (i + 1 == sum_cmp) begin
                    valid_d[i] = 1;
                    data_d[i]  = data[16];
                end
                else if (i + 1 > sum_cmp) begin
                    valid_d[i] = valid[i];
                    data_d[i]  = data[i];
                end
            end
        end
        
        valid_d[16] = 0;
        data_d[16]  = 0;
    end
    
    if (insert_d) begin
        valid_d[16] = 1;
        data_d[16]  = in_data;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 17; i = i + 1) valid[i] <= 0;
        for (i = 0; i < 17; i = i + 1) data[i]  <= 0;
    end
    else begin
        for (i = 0; i < 17; i = i + 1) valid[i] <= valid_d[i];
        for (i = 0; i < 17; i = i + 1) data[i]  <= data_d[i];
    end
end

endmodule

module ALU (
    input clk, rst_n,

    input        in_valid,
    input  [1:0] in_op,
    input [63:0] in_left,
    input [63:0] in_right,

    output reg        out_valid,
    output     [63:0] out
);

// Input
reg         [1:0] op, op_d;
reg signed [63:0] left, left_d;
reg signed [63:0] right, right_d;

// Multiply control
reg [1:0] left_shift;
reg [1:0] right_shift;
reg       result_shift, result_shift_d;

reg  signed [63:0] mult_out;
wire signed [63:0] mult_out_d = left[31:0] * right[31:0];

// Multiply / Result holder
reg signed [95:0] result, result_d;

// Counter
reg [2:0] counter, counter_d;

// Output
reg out_valid_d;

// Multiply Control
always @(*) begin
    left_shift     = 0;
    right_shift    = 0;
    result_shift_d = 0;
    if (op == 2'b10) begin
        case (counter)
            1: left_shift = 2'b10;
            2: left_shift = 2'b01;
        endcase
        case (counter)
            2: right_shift = 2'b10;
        endcase
        case (counter)
            2: result_shift_d = 1;
        endcase
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        result_shift <= 0;
        mult_out     <= 0;
    end
    else begin
        result_shift <= result_shift_d;
        mult_out     <= mult_out_d;
    end
end

//
// Input
//

always @(*) begin
    op_d    = op;
    left_d  = left;
    right_d = right;
    if (in_valid) begin
        op_d = in_op;
        left_d = in_left;
        right_d = in_right;
    end
    if (left_shift == 2'b10) left_d = {left[31:0], left[63:32]};
    if (left_shift == 2'b01) left_d = {left[31:0], left[63:32]};

    if (right_shift == 2'b10) right_d = {right[31:0], right[63:32]};
    if (right_shift == 2'b01) right_d = {right[31:0], right[63:32]};
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        op    <= 0;
        left  <= 0;
        right <= 0;
    end
    else begin
        op    <= op_d;
        left  <= left_d;
        right <= right_d;
    end
end

//
// Counter
//

always @(*) begin
    counter_d = counter;
    if (counter != 0) counter_d = counter + 1;
    if (in_valid)     counter_d = 1;
    if (out_valid_d)  counter_d = 0;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        counter <= 0;
    end
    else begin
        counter <= counter_d;
    end
end


//
// Out
//

assign out = out_valid? result[63:0] : 0;

//
// ALU
//

always @(*) begin
    out_valid_d = 0;
    result_d    = 0;
    case (op)
        2'b00: if (counter == 1) begin
            out_valid_d = 1;
            result_d    = left + right;
        end
        2'b01: if (counter == 1) begin
            out_valid_d = 1;
            result_d    = left - right;
        end
        2'b10: begin
            if (2 <= counter && counter <= 4) begin
                if (result_shift) result_d = (result >>> 32) + (mult_out <<< 32);
                else              result_d = result + (mult_out <<< 32);
            end

            if (counter == 5) begin
                out_valid_d = 1;
                result_d    = result[63:0];
            end
        end
        2'b11: if (counter == 1) begin
            out_valid_d = 1;
            result_d[63:0]    = left >>> right[5:0];
        end
    endcase

    if (out_valid) result_d = 0;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        out_valid <= 0;
        result    <= 0;
    end
    else begin
        out_valid <= out_valid_d;
        result    <= result_d;
    end
end

endmodule

//===============================================================
//   READ/WRITE Machine
//===============================================================

module READ_Machine(
    input clk, rst_n,

    // Main
    input         read_active,
    input   [1:0] bank,
    input   [5:0] src_row,

    output reg        read_out_valid_d,
    output reg [63:0] read_out_data_d,

    // To AXI
    input        r_valid,
    input [63:0] r_data,

    output reg        read_ar_valid_d,
    output reg [15:0] read_ar_addr_d
);

reg [7:0] counter, counter_d;

always @(*) begin
    counter_d = counter;
    if (read_active)  counter_d = 1;
    if (counter != 0) counter_d = counter + 1;

    read_ar_valid_d = 0;
    read_ar_addr_d  = 0;
    if (read_active || counter != 0) begin
        read_ar_valid_d = 1;
        read_ar_addr_d  = {bank, src_row, counter};
    end

    read_out_valid_d = 0;
    read_out_data_d  = 0;
    if (r_valid) begin
        read_out_valid_d = 1;
        read_out_data_d  = r_data;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        counter <= 0;
    end
    else begin
        counter <= counter_d;
    end
end

endmodule

module WRITE_Machine(
    input clk, rst_n,

    // Main
    input         write_active,
    input   [1:0] bank,
    input   [5:0] dst_row,
    input  [63:0] data,

    input         axi_clear,

    output reg        write_out_valid_d,

    // To AXI
    output reg        write_aw_valid_d,
    output reg [15:0] write_aw_addr_d,
    output reg [63:0] write_w_data_d
);

reg [7:0] counter, counter_d;
reg await_axi, await_axi_d;

always @(*) begin
    counter_d = counter;
    if (write_active)  counter_d = 1;
    if (counter != 0) counter_d = counter + 1;

    write_aw_valid_d = 0;
    write_aw_addr_d  = 0;
    write_w_data_d   = 0;
    if (write_active || counter != 0) begin
        write_aw_valid_d = 1;
        write_aw_addr_d  = {bank, dst_row, counter};
        write_w_data_d   = data;
    end

    write_out_valid_d = 0;
    if (axi_clear && await_axi) begin
        write_out_valid_d = 1;
    end

    await_axi_d = await_axi;
    if (counter == 255) await_axi_d = 1;
    if (axi_clear)      await_axi_d = 0;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        counter   <= 0;
        await_axi <= 0;
    end
    else begin
        counter   <= counter_d;
        await_axi <= await_axi_d;
    end
end

endmodule


//===============================================================
//   CALC Machine
//===============================================================

module CALC_Machine(
    input clk, rst_n,

    // Main
    input         calc_active,
    input   [5:0] src_row,

    output reg        calc_out_valid_d,
    output reg [63:0] calc_out_data_d,

    // To AXI
    input        r_valid,
    input [63:0] r_data,

    output reg        calc_ar_valid_d,
    output reg [15:0] calc_ar_addr_d,

    // To Stack
    input         st_top_valid,
    input  [67:0] st_top,

    output reg        calc_st_push,
    output reg        calc_st_pop,
    output reg [67:0] calc_st_in_data
);

parameter S_IDLE      = 2'd0;
parameter S_AWAIT_AXI = 2'd1;
parameter S_AWAIT_ALU = 2'd2;
parameter S_OUTPUT    = 2'd3;

// State
reg [1:0] state, state_d; 
reg [1:0] complete, complete_d;

// ALU
reg         alu_in_valid;
reg   [1:0] alu_in_op;
reg  [63:0] alu_in_left;
reg  [63:0] alu_in_right;

wire        alu_out_valid;
wire [63:0] alu_out;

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
            if (r_valid) begin 
                if (r_data[63] == 0) begin // 0 value x x
                    is_number = 1;
                    number    = {{33{r_data[62]}}, r_data[62:32]};
                end
                else begin // 1 x op L R
                    is_op_node = 1;
                    op_node    = r_data[33:0];
                end
            end
        end
        S_AWAIT_ALU: begin
            if (alu_out_valid) begin
                is_number = 1;
                number    = alu_out;
            end
        end
    endcase
end

//
// State, AXI & Stack & ALU
//

always @(*) begin
    state_d = state;
    complete_d = complete;

    calc_ar_valid_d = 0;
    calc_ar_addr_d  = 0;

    calc_st_push    = 0;
    calc_st_pop     = 0;
    calc_st_in_data = 0;

    alu_in_valid = 0;
    alu_in_op    = 0;
    alu_in_left  = 0;
    alu_in_right = 0;

    case (state)
        S_IDLE: begin
            if (calc_active) begin
                state_d = S_AWAIT_AXI;

                calc_ar_valid_d = 1;
                calc_ar_addr_d  = {2'b11, src_row, 8'b0};
            end
        end
        S_AWAIT_AXI, S_AWAIT_ALU: begin
            if (is_number) begin
                case (st_top[67:66])
                    2'b00: begin
                        complete_d = complete + 1;
                        if (complete == 3) begin
                            state_d = S_OUTPUT;
                        end
                        else begin
                            state_d = S_AWAIT_AXI;

                            calc_ar_valid_d = 1;
                            calc_ar_addr_d  = {~complete_d, src_row, 8'b0};
                        end

                        calc_st_push = 1;
                        calc_st_in_data = {2'b00, 2'b00, number};        
                    end
                    2'b10: begin
                        state_d = S_AWAIT_AXI;
                        
                        calc_ar_valid_d = 1;
                        calc_ar_addr_d  = st_top[15:0];

                        calc_st_pop  = 1;
                        calc_st_push = 1;
                        calc_st_in_data = {2'b11, st_top[65:64], number};
                    end
                    2'b11: begin
                        state_d = S_AWAIT_ALU;

                        calc_st_pop = 1;

                        alu_in_valid = 1;
                        alu_in_op    = st_top[65:64];
                        alu_in_left  = st_top[63:0];
                        alu_in_right = number;
                    end
                endcase
            end
            if (is_op_node) begin
                state_d = S_AWAIT_AXI;

                calc_ar_valid_d = 1;
                calc_ar_addr_d  = op_node[31:16];
                
                calc_st_push = 1;
                calc_st_in_data = {2'b10, op_node[33:32], 48'b0, op_node[15:0]};
            end
        end
        S_OUTPUT: begin
            complete_d = complete + 1;
            if (complete == 3) state_d = S_IDLE;
            
            calc_st_pop = 1;
        end
    endcase    
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        state    <= S_IDLE;
        complete <= 0;
    end
    else begin
        state    <= state_d;
        complete <= complete_d;
    end
end

//
// Output
//

always @(*) begin
    calc_out_valid_d = 0;
    calc_out_data_d  = 0;

    if (state == S_OUTPUT) begin
        calc_out_valid_d = 1;
        calc_out_data_d  = st_top[63:0];
    end
end

//
// ALU
//

ALU u_ALU(
    .clk       (clk           ),
    .rst_n     (rst_n         ),
    .in_valid  (alu_in_valid  ),
    .in_op     (alu_in_op     ),
    .in_left   (alu_in_left   ),
    .in_right  (alu_in_right  ),
    .out_valid (alu_out_valid ),
    .out       (alu_out       )
);

endmodule

//===============================================================
//   SORT Machine
//===============================================================

module SORT_Machine(
    input clk, rst_n,

    // Main
    input         sort_active,
    input   [5:0] src_row,
    input   [5:0] dst_row,

    output reg sort_out_valid_d,

    // To AXI
    input        r_valid,
    input [63:0] r_data,

    input        axi_clear,
    input        axi_busy,

    output reg        sort_ar_valid_d,
    output reg [15:0] sort_ar_addr_d,

    output reg        sort_aw_valid_d,
    output reg [15:0] sort_aw_addr_d,
    output reg [63:0] sort_w_data_d,

    // To Stack
    input         st_top_valid,
    input  [67:0] st_top,

    output reg        sort_st_pop,
    output reg        sort_st_insert_d,
    output reg [67:0] sort_st_in_data
);

// State
parameter S_IDLE   = 2'd0;
parameter S_SORT_1 = 2'd1;
parameter S_SORT_2 = 2'd2;
parameter S_SORT_3 = 2'd3;

// Sort State
parameter SS_IDLE = 2'd0;
parameter SS_INIT = 2'd1;
parameter SS_PEAK = 2'd2;
parameter SS_WAIT = 2'd3; // wait DRAM

integer i;

// States
reg [1:0] state, state_d;
reg [1:0] sort_state, sort_state_d;

wire full_reset   = (state != S_IDLE && state_d == S_IDLE);
wire stage_reset  = (state != state_d);
wire single_reset = (sort_state != SS_INIT && sort_state_d == SS_INIT);

// Counters
reg [10:0] ar_issued, ar_issued_d;
reg [10:0] aw_issued, aw_issued_d;
reg [10:0] r_recieved, r_recieved_d;

reg [4:0] merge_16_counter   [15:0]; 
reg [4:0] merge_16_counter_d [15:0]; 

reg [8:0] merge_4_counter   [3:0];
reg [8:0] merge_4_counter_d [3:0];

reg [3:0] m16_bucket;
reg [6:0] m16_number;

reg [1:0] m4_bucket;
reg [8:0] m4_number;

// For read addr check
reg [4:0] r_merge_16_counter   [15:0]; 
reg [4:0] r_merge_16_counter_d [15:0]; 

reg [8:0] r_merge_4_counter   [3:0];
reg [8:0] r_merge_4_counter_d [3:0];


// Stack action
reg ar_init_issued;
reg r_bucket_cleared;
reg list_initialized;

reg prev_pop;

// Read bucket addr queue
reg       qa_pop;
reg       qa_in_data_valid;
reg [3:0] qa_in_data;

wire       qa_full, qa_full_d;
wire       qa_top_valid;
wire [3:0] qa_top;

reg [3:0] r_addr;

// Quad Quadruple Queue
reg         qqq_w_valid     ;
reg   [3:0] qqq_w_addr      ;
reg  [63:0] qqq_w_data      ;
reg         qqq_r_pop       ;
reg   [3:0] qqq_r_addr      ;
wire        qqq_r_data_valid;
wire [63:0] qqq_r_data      ;

//
// State
//

always @(*) begin
    state_d = state;
    case (state)
        S_IDLE:   if (sort_active)                                             state_d = S_SORT_1;
        S_SORT_1: if (sort_state == SS_WAIT && aw_issued == 1024)              state_d = S_SORT_2;
        S_SORT_2: if (sort_state == SS_WAIT && aw_issued == 1024 && axi_clear) state_d = S_SORT_3;
        S_SORT_3: if (sort_state == SS_WAIT && aw_issued == 1024 && axi_clear) state_d = S_IDLE;
    endcase
end

always @(*) begin
    sort_state_d = sort_state;
    case (sort_state)
        SS_IDLE: if (sort_active) sort_state_d = SS_INIT;
        SS_INIT: begin
            case (state)
                S_SORT_1: if (r_recieved[3:0] == 15 && r_valid) sort_state_d = SS_PEAK;
                S_SORT_2: if (r_recieved[7:0] == 63 && r_valid) sort_state_d = SS_PEAK;
                S_SORT_3: if (r_recieved      ==  3 && r_valid) sort_state_d = SS_PEAK;
            endcase
        end
        SS_PEAK: begin
            case (state)
                S_SORT_1: if (!st_top_valid) sort_state_d = SS_WAIT;
                S_SORT_2: if (aw_issued[7:0] == 255  && sort_aw_valid_d) sort_state_d = SS_WAIT;
                S_SORT_3: if (aw_issued      == 1023 && sort_aw_valid_d) sort_state_d = SS_WAIT;
            endcase
        end
        SS_WAIT: begin
            if (state == S_SORT_1 && (aw_issued_d[4] == ar_issued[4])) sort_state_d = SS_INIT;
            if (axi_clear) begin
                if (state == S_SORT_3) sort_state_d = SS_IDLE;
                else                   sort_state_d = SS_INIT;
            end
        end
    endcase
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        state      <= S_IDLE;
        sort_state <= SS_IDLE;
    end
    else begin
        state      <= state_d;
        sort_state <= sort_state_d;
    end
end

//
// Counters
//
always @(*) begin
    r_recieved_d = r_recieved;
    if (r_valid) r_recieved_d = r_recieved + 1;
    if (stage_reset) r_recieved_d = 0;

    ar_issued_d = ar_issued;
    if (sort_ar_valid_d) ar_issued_d = ar_issued + 1;
    if (stage_reset) ar_issued_d = 0;
    
    aw_issued_d = aw_issued;
    if (sort_aw_valid_d) aw_issued_d = aw_issued + 1;
    if (stage_reset) aw_issued_d = 0;
end

always @(*) begin
    for (i = 0; i < 16; i = i + 1) merge_16_counter_d[i] = merge_16_counter[i];
    for (i = 0; i < 4; i = i + 1)  merge_4_counter_d[i]  = merge_4_counter[i];

    if (single_reset) begin
        for (i = 0; i < 16; i = i + 1) merge_16_counter_d[i] = 0;
        for (i = 0; i < 4; i = i + 1)  merge_4_counter_d[i]  = 0;
    end

    if (sort_ar_valid_d) begin
        if (state == S_SORT_2) begin
            merge_16_counter_d[m16_bucket] = merge_16_counter[m16_bucket] + 1;
        end
        else if (state == S_SORT_3) begin
            merge_4_counter_d[m4_bucket] = merge_4_counter[m4_bucket] + 1;
        end
    end
end

always @(*) begin
    for (i = 0; i < 16; i = i + 1) r_merge_16_counter_d[i] = r_merge_16_counter[i];
    for (i = 0; i < 4; i = i + 1)  r_merge_4_counter_d[i]  = r_merge_4_counter[i];

    if (single_reset) begin
        for (i = 0; i < 16; i = i + 1) r_merge_16_counter_d[i] = 0;
        for (i = 0; i < 4; i = i + 1)  r_merge_4_counter_d[i]  = 0;
    end

    if (r_valid) begin
        if (state == S_SORT_2) begin
            r_merge_16_counter_d[r_addr] = r_merge_16_counter[r_addr] + 1;
        end
        else if (state == S_SORT_3) begin
            r_merge_4_counter_d[r_addr[3:2]] = r_merge_4_counter[r_addr[3:2]] + 1;
        end
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        r_recieved <= 0;
        ar_issued  <= 0;
        aw_issued  <= 0;
        
        for (i = 0; i < 16; i = i + 1) merge_16_counter[i] = 0;
        for (i = 0; i < 4; i = i + 1)  merge_4_counter[i]  = 0;
        
        for (i = 0; i < 16; i = i + 1) r_merge_16_counter[i] = 0;
        for (i = 0; i < 4; i = i + 1)  r_merge_4_counter[i]  = 0;
    end
    else begin
        r_recieved <= r_recieved_d;
        ar_issued  <= ar_issued_d;
        aw_issued  <= aw_issued_d;
        
        for (i = 0; i < 16; i = i + 1) merge_16_counter[i] = merge_16_counter_d[i];
        for (i = 0; i < 4; i = i + 1)  merge_4_counter[i]  = merge_4_counter_d[i];

        for (i = 0; i < 16; i = i + 1) r_merge_16_counter[i] = r_merge_16_counter_d[i];
        for (i = 0; i < 4; i = i + 1)  r_merge_4_counter[i]  = r_merge_4_counter_d[i];
    end
end

//
// Stack pop check
//
always @(*) begin
    ar_init_issued = 0;
    case (state)
        S_SORT_1: ar_init_issued = 1;
        S_SORT_2: ar_init_issued = (ar_issued[7:0] >= 80) || (aw_issued[8] != ar_issued[8]);
        S_SORT_3: ar_init_issued = (ar_issued >= 68);
    endcase
    
    
    r_bucket_cleared = 0;
    case (state)
        S_SORT_1: r_bucket_cleared = 1;
        S_SORT_2: r_bucket_cleared = (r_merge_16_counter[m16_bucket] >= 16);
        S_SORT_3: r_bucket_cleared = (r_merge_4_counter[m4_bucket] >= 256);
    endcase
    

    list_initialized = 0;
    case (state)
        S_SORT_1: list_initialized = (r_recieved[3:0] == 0) && (sort_state != SS_INIT);
        S_SORT_2: list_initialized = (r_recieved[7:0] >= 16) || (aw_issued[8] != ar_issued[8]);
        S_SORT_3: list_initialized = (r_recieved >= 4);
    endcase

    sort_st_pop      = 0;
    sort_st_insert_d = 0;
    sort_st_in_data  = 0;

    if (!list_initialized) begin
        if (r_valid) begin
            sort_st_insert_d = 1;
            sort_st_in_data  = {r_addr, r_data};
        end
    end
    else begin
        if (sort_state == SS_PEAK && !qa_full && !prev_pop && st_top_valid && ar_init_issued && !axi_busy) begin
            if (qqq_r_data_valid || r_bucket_cleared) begin
                sort_st_pop = 1;

                if (qqq_r_data_valid) begin
                    sort_st_insert_d = 1;
                    sort_st_in_data  = {qqq_r_addr, qqq_r_data};
                end
            end
        end
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        prev_pop <= 0;
    end
    else begin
        prev_pop <= sort_st_pop && sort_st_insert_d;
    end
end

//
// Main Output
//

always @(*) begin
    sort_out_valid_d = (state == S_SORT_3 && state_d == S_IDLE);
end

//
// TO AXI
//

// Read
always @(*) begin
    m16_bucket = 0;
    m16_number = 0;
    if (state == S_SORT_2) begin
        if (ar_issued[7:0] < 80 && ar_issued[8] == aw_issued[8]) begin
            m16_bucket = ar_issued[3:0];
        end
        else begin
            m16_bucket = st_top[67:64];
        end
        
        m16_number = merge_16_counter[m16_bucket];
    end

    m4_bucket  = 0;
    m4_number  = 0;
    if (state == S_SORT_3) begin
        if (ar_issued < 68) begin
            m4_bucket = ar_issued[1:0];
        end
        else begin
            m4_bucket = st_top[67:66];
        end
        
        m4_number = merge_4_counter[m4_bucket];
    end

    sort_ar_valid_d = 0;
    sort_ar_addr_d  = 0;
    if (sort_state == SS_INIT || sort_state == SS_PEAK) begin
        case (state)
            S_SORT_1: begin
                if (ar_issued[4] == aw_issued[4] && ar_issued < 1024) begin
                    sort_ar_valid_d = 1;
                    sort_ar_addr_d  = {ar_issued[9:8], src_row, ar_issued[7:0]};
                end
            end
            S_SORT_2: begin
                if (ar_issued[8] == aw_issued[8] && (ar_issued[7:0] < 80 || (sort_st_pop && m16_number < 16))) begin
                    sort_ar_valid_d = 1;
                    if (src_row == dst_row) sort_ar_addr_d  = {ar_issued[9:8], dst_row, m16_bucket, m16_number[3:0]};
                    else                    sort_ar_addr_d  = {~ar_issued[9:8], dst_row, m16_bucket, m16_number[3:0]};
                end
            end
            S_SORT_3: begin
                if (ar_issued < 68 || (sort_st_pop && m4_number < 256)) begin
                    sort_ar_valid_d = 1;
                    case ({m4_bucket, m4_number[7]})
                        3'b000: sort_ar_addr_d  = {2'd2, 6'd63, 1'd0, ~m4_number[6:0]};
                        3'b001: sort_ar_addr_d  = {2'd1, 6'd63, 1'd0, ~m4_number[6:0]};
                        3'b010: sort_ar_addr_d  = {2'd3, 6'd63, 1'd0, ~m4_number[6:0]};
                        3'b011: sort_ar_addr_d  = {2'd0, 6'd63, 1'd0, ~m4_number[6:0]};
                        3'b100: sort_ar_addr_d  = {2'd3, 6'd63, 1'd1, ~m4_number[6:0]};
                        3'b101: sort_ar_addr_d  = {2'd0, 6'd63, 1'd1, ~m4_number[6:0]};
                        3'b110: sort_ar_addr_d  = {2'd2, 6'd63, 1'd1, ~m4_number[6:0]};
                        3'b111: sort_ar_addr_d  = {2'd1, 6'd63, 1'd1, ~m4_number[6:0]};
                    endcase
                end
            end
        endcase
    end
end

// Write
always @(*) begin
    sort_aw_valid_d = sort_st_pop;

    sort_aw_addr_d = 0;
    sort_w_data_d  = 0;
    if (sort_aw_valid_d) begin
        case (state)
            S_SORT_1: begin
                if (src_row == dst_row) sort_aw_addr_d  = {aw_issued[9:8], dst_row, aw_issued[7:0]};
                else                    sort_aw_addr_d  = {~aw_issued[9:8], dst_row, aw_issued[7:0]};
            end
            S_SORT_2: begin
                case (aw_issued[9:7])
                    3'b000: sort_aw_addr_d  = {2'd2, 6'd63, 1'd0, ~aw_issued[6:0]};
                    3'b001: sort_aw_addr_d  = {2'd1, 6'd63, 1'd0, ~aw_issued[6:0]};
                    3'b010: sort_aw_addr_d  = {2'd3, 6'd63, 1'd0, ~aw_issued[6:0]};
                    3'b011: sort_aw_addr_d  = {2'd0, 6'd63, 1'd0, ~aw_issued[6:0]};
                    3'b100: sort_aw_addr_d  = {2'd3, 6'd63, 1'd1, ~aw_issued[6:0]};
                    3'b101: sort_aw_addr_d  = {2'd0, 6'd63, 1'd1, ~aw_issued[6:0]};
                    3'b110: sort_aw_addr_d  = {2'd2, 6'd63, 1'd1, ~aw_issued[6:0]};
                    3'b111: sort_aw_addr_d  = {2'd1, 6'd63, 1'd1, ~aw_issued[6:0]};
                endcase
            end
            S_SORT_3: begin
                sort_aw_addr_d = {aw_issued[9:8], dst_row, aw_issued[7:0]};
            end
        endcase

        sort_w_data_d = st_top[63:0];
    end
end

//
// Load bucket queue
//

always @(*) begin
    qa_pop = 0;
    r_addr = 0;
    if (r_valid) begin
        case (state)
            S_SORT_1: r_addr = r_recieved[3:0];
            S_SORT_2: begin
                if (r_recieved[7:0] < 80) r_addr = r_recieved[3:0];
                else begin
                    qa_pop = 1;
                    r_addr = qa_top;
                end
            end
            S_SORT_3: begin
                if (r_recieved < 68) r_addr = {r_recieved[1:0], 2'b00};
                else begin
                    qa_pop = 1;
                    r_addr = qa_top;
                end
            end
        endcase
    end

    qa_in_data_valid = 0;
    qa_in_data       = 0;
    if (sort_ar_valid_d) begin
        case (state)
            S_SORT_2: begin
                if (ar_issued[7:0] >= 80) begin
                    qa_in_data_valid = 1;
                    qa_in_data       = m16_bucket;
                end
            end
            S_SORT_3: begin
                if (ar_issued >= 68) begin
                    qa_in_data_valid = 1;
                    qa_in_data       = {m4_bucket, 2'b00};
                end
            end
        endcase
    end
end

Queue2 #(.DATA_WIDTH(4),.SIZE(16)) u_Queue2(
    .clk           (clk              ),
    .rst_n         (rst_n            ),
    .pop           (qa_pop           ),
    .in_data_valid (qa_in_data_valid ),
    .in_data       (qa_in_data       ),
    .full          (qa_full          ),
    .full_d        (qa_full_d        ),
    .top_valid     (qa_top_valid     ),
    .top           (qa_top           )
);


//
// Quadruple Queue
//
wire joint_mode = (state == S_SORT_3);

always @(*) begin
    qqq_w_valid = 0;
    if (r_valid) begin
        case (state)
            S_SORT_2: if (r_recieved[7:0] >= 16) qqq_w_valid = 1;
            S_SORT_3: if (r_recieved      >= 4)  qqq_w_valid = 1;
        endcase
    end

    qqq_w_addr  = r_addr;
    qqq_w_data  = r_data;

    qqq_r_pop  = sort_st_insert_d;
    qqq_r_addr = 0;
    if (state == S_SORT_2) qqq_r_addr = m16_bucket;
    if (state == S_SORT_3) qqq_r_addr = {m4_bucket, 2'b0};
end

Quad_Quadruple_Queue u_Quad_Quadruple_Queue(
    .clk          (clk              ),
    .rst_n        (rst_n            ),
    .joint_mode   (joint_mode       ),
    .w_valid      (qqq_w_valid      ),
    .w_addr       (qqq_w_addr       ),
    .w_data       (qqq_w_data       ),
    .r_pop        (qqq_r_pop        ),
    .r_addr       (qqq_r_addr       ),
    .r_data_valid (qqq_r_data_valid ),
    .r_data       (qqq_r_data       )
);

endmodule


//===============================================================
//   Queue & Quadruple Queue
//===============================================================

module Quad_Quadruple_Queue(
    input clk, rst_n,

    input joint_mode,

    input        w_valid,
    input  [3:0] w_addr,
    input [63:0] w_data,

    input       r_pop,
    input [3:0] r_addr,

    output reg        r_data_valid,
    output reg [63:0] r_data
);

integer i;

reg        qq_w_valid [3:0];
reg  [1:0] qq_w_addr  [3:0];
reg [63:0] qq_w_data  [3:0];

reg       qq_r_pop  [3:0];
reg [1:0] qq_r_addr [3:0];

wire        qq_r_data_valid [3:0];
wire [63:0] qq_r_data       [3:0];

genvar gi;
generate
    for (gi = 0; gi < 4; gi = gi + 1) begin : QUAD_QUAD
        Quadruple_Queue u_Quadruple_Queue(
            .clk          (clk                 ),
            .rst_n        (rst_n               ),
            .joint_mode   (joint_mode          ),
            .w_valid      (qq_w_valid[gi]      ),
            .w_addr       (qq_w_addr[gi]       ),
            .w_data       (qq_w_data[gi]       ),
            .r_pop        (qq_r_pop[gi]        ),
            .r_addr       (qq_r_addr[gi]       ),
            .r_data_valid (qq_r_data_valid[gi] ),
            .r_data       (qq_r_data[gi]       )
        );
    end
endgenerate

always @(*) begin
    // Write
    for (i = 0; i < 4; i = i + 1) begin
        qq_w_valid[i] = 0;
        qq_w_addr[i]  = 0;
        qq_w_data[i]  = 0;
    end 

    if (w_valid) begin
        qq_w_valid[w_addr[3:2]] = 1;
        qq_w_addr[w_addr[3:2]] = w_addr[1:0];
        qq_w_data[w_addr[3:2]] = w_data;
    end

    // Pop
    for (i = 0; i < 4; i = i + 1) begin
        qq_r_pop[i] = 0;
    end 

    if (r_pop) begin
        qq_r_pop[r_addr[3:2]] = 1;
    end

    // Read
    for (i = 0; i < 4; i = i + 1) begin
        qq_r_addr[i] = 0;
    end

    qq_r_addr[r_addr[3:2]] = r_addr[1:0];

    // Output
    r_data_valid = qq_r_data_valid[r_addr[3:2]];
    r_data       = qq_r_data[r_addr[3:2]];
end

endmodule

module Quadruple_Queue(
    input clk, rst_n,

    input joint_mode,

    input        w_valid,
    input  [1:0] w_addr,
    input [63:0] w_data,

    input       r_pop,
    input [1:0] r_addr,

    output reg        r_data_valid,
    output reg [63:0] r_data
);

integer i;

reg  [3:0] pop;
reg  [3:0] in_data_valid;
reg [63:0] in_data [3:0];

wire  [3:0] full, full_d;
wire  [3:0] top_valid;
wire [63:0] top [3:0];

genvar gi;
generate
    for (gi = 0; gi < 4; gi = gi + 1) begin : QUAD_QUEUE
        Queue2 #(.DATA_WIDTH(64), .SIZE(4)) u_Queue(
            .clk           (clk               ),
            .rst_n         (rst_n             ),
            .pop           (pop[gi]           ),
            .in_data_valid (in_data_valid[gi] ),
            .in_data       (in_data[gi]       ),
            .full          (full[gi]          ),
            .full_d        (full_d[gi]        ),
            .top_valid     (top_valid[gi]     ),
            .top           (top[gi]           )
        );
    end
endgenerate

always @(*) begin
    for (i = 0; i < 4; i = i + 1) pop[i]           = 0;
    for (i = 0; i < 4; i = i + 1) in_data_valid[i] = 0;
    for (i = 0; i < 4; i = i + 1) in_data[i]       = 0;

    if (!joint_mode) begin // Work independently
        if (w_valid) begin
            in_data_valid[w_addr] = 1;
            in_data[w_addr]       = w_data;
        end

        r_data_valid = top_valid[r_addr];
        r_data       = top[r_addr];

        if (r_pop) begin
            pop[r_addr] = 1;
        end
    end
    else begin
        if (w_valid) begin
            if (!r_pop) begin
                case (full)
                    4'b0000: in_data_valid[0] = 1;
                    4'b0001: in_data_valid[1] = 1;
                    4'b0011: in_data_valid[2] = 1;
                    4'b0111: in_data_valid[3] = 1;
                endcase
            end
            else begin
                case (top_valid)
                    4'b0001: in_data_valid[0] = 1;
                    4'b0011: in_data_valid[1] = 1;
                    4'b0111: in_data_valid[2] = 1;
                    4'b1111: in_data_valid[3] = 1;
                endcase
            end
            in_data[0] = in_data_valid[0]? w_data : 0;
            in_data[1] = in_data_valid[1]? w_data : 0;
            in_data[2] = in_data_valid[2]? w_data : 0;
            in_data[3] = in_data_valid[3]? w_data : 0;
        end

        r_data_valid = top_valid[0];
        r_data       = top[r_addr];

        if (r_pop) begin
            pop = {4{r_pop}};
            if (top_valid[1]) {in_data_valid[0], in_data[0]} = {1'b1, top[1]};
            if (top_valid[2]) {in_data_valid[1], in_data[1]} = {1'b1, top[2]};
            if (top_valid[3]) {in_data_valid[2], in_data[2]} = {1'b1, top[3]};
        end
    end
end

endmodule

module Queue2 #(parameter DATA_WIDTH = 16,
                parameter SIZE       = 4) (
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


