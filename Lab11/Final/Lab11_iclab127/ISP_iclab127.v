module ISP(
    //Input Port
    clk,
    rst_n,

    in_data_valid,
    in_data,
    cmd_valid,
    cmd,

    //Output Port
    out_valid,
    r_out,
    g_out,
    b_out
    );

//==============================
//   INPUT/OUTPUT DECLARATION
//==============================
input clk;
input rst_n;
input in_data_valid;
input [11:0] in_data;
input cmd_valid;
input [5:0] cmd;

output reg out_valid;
output reg [7:0] r_out;
output reg [7:0] g_out;
output reg [7:0] b_out;

//==============================
//   param gain
//==============================

reg [11:0] gain_table [0:15] [0:15];

always_comb begin
    gain_table ='{
      '{12'h640 ,12'h5c1 ,12'h5fd ,12'h58c ,12'h5cb ,12'h564 ,12'h5aa ,12'h550 ,12'h5aa ,12'h550 ,12'h5bb ,12'h578 ,12'h5dc ,12'h5a7 ,12'h61f ,12'h5c1},
      '{12'h5c1 ,12'h650 ,12'h57f ,12'h5f7 ,12'h547 ,12'h5bd ,12'h51b ,12'h5a0 ,12'h51b ,12'h5a0 ,12'h531 ,12'h5da ,12'h55e ,12'h623 ,12'h5a0 ,12'h650},
      '{12'h5fd ,12'h57f ,12'h5a4 ,12'h52e ,12'h55c ,12'h4fd ,12'h524 ,12'h4e5 ,12'h524 ,12'h4e5 ,12'h540 ,12'h516 ,12'h578 ,12'h556 ,12'h5d1 ,12'h57f},
      '{12'h58c ,12'h5f7 ,12'h52e ,12'h58c ,12'h4e5 ,12'h549 ,12'h4b0 ,12'h528 ,12'h4b0 ,12'h528 ,12'h4cb ,12'h56b ,12'h500 ,12'h5c1 ,12'h55e ,12'h5f7},
      '{12'h5cb ,12'h547 ,12'h55c ,12'h4e5 ,12'h4fe ,12'h4a7 ,12'h4b0 ,12'h488 ,12'h4b0 ,12'h488 ,12'h4d7 ,12'h4c6 ,12'h525 ,12'h516 ,12'h594 ,12'h547},
      '{12'h564 ,12'h5bd ,12'h4fd ,12'h549 ,12'h4a7 ,12'h4e7 ,12'h460 ,12'h4b6 ,12'h460 ,12'h4b6 ,12'h483 ,12'h518 ,12'h4cb ,12'h583 ,12'h531 ,12'h5bd},
      '{12'h5aa ,12'h51b ,12'h524 ,12'h4b0 ,12'h4b0 ,12'h460 ,12'h44c ,12'h438 ,12'h44c ,12'h438 ,12'h47e ,12'h488 ,12'h4e2 ,12'h4e5 ,12'h568 ,12'h51b},
      '{12'h550 ,12'h5a0 ,12'h4e5 ,12'h528 ,12'h488 ,12'h4b6 ,12'h438 ,12'h47e ,12'h438 ,12'h47e ,12'h460 ,12'h4f0 ,12'h4b0 ,12'h564 ,12'h51b ,12'h5a0},
      '{12'h5aa ,12'h51b ,12'h524 ,12'h4b0 ,12'h4b0 ,12'h460 ,12'h44c ,12'h438 ,12'h44c ,12'h438 ,12'h47e ,12'h488 ,12'h4e2 ,12'h4e5 ,12'h568 ,12'h51b},
      '{12'h550 ,12'h5a0 ,12'h4e5 ,12'h528 ,12'h488 ,12'h4b6 ,12'h438 ,12'h47e ,12'h438 ,12'h47e ,12'h460 ,12'h4f0 ,12'h4b0 ,12'h564 ,12'h51b ,12'h5a0},
      '{12'h5bb ,12'h531 ,12'h540 ,12'h4cb ,12'h4d7 ,12'h483 ,12'h47e ,12'h460 ,12'h47e ,12'h460 ,12'h4aa ,12'h4a7 ,12'h503 ,12'h4fd ,12'h57e ,12'h531},
      '{12'h578 ,12'h5da ,12'h516 ,12'h56b ,12'h4c6 ,12'h518 ,12'h488 ,12'h4f0 ,12'h488 ,12'h4f0 ,12'h4a7 ,12'h542 ,12'h4e5 ,12'h5a2 ,12'h547 ,12'h5da},
      '{12'h5dc ,12'h55e ,12'h578 ,12'h500 ,12'h525 ,12'h4cb ,12'h4e2 ,12'h4b0 ,12'h4e2 ,12'h4b0 ,12'h503 ,12'h4e5 ,12'h546 ,12'h52e ,12'h5aa ,12'h55e},
      '{12'h5a7 ,12'h623 ,12'h556 ,12'h5c1 ,12'h516 ,12'h583 ,12'h4e5 ,12'h564 ,12'h4e5 ,12'h564 ,12'h4fd ,12'h5a2 ,12'h52e ,12'h5f2 ,12'h57f ,12'h623},
      '{12'h61f ,12'h5a0 ,12'h5d1 ,12'h55e ,12'h594 ,12'h531 ,12'h568 ,12'h51b ,12'h568 ,12'h51b ,12'h57e ,12'h547 ,12'h5aa ,12'h57f ,12'h5f8 ,12'h5a0},
      '{12'h5c1 ,12'h650 ,12'h57f ,12'h5f7 ,12'h547 ,12'h5bd ,12'h51b ,12'h5a0 ,12'h51b ,12'h5a0 ,12'h531 ,12'h5da ,12'h55e ,12'h623 ,12'h5a0 ,12'h650}
    };
end

//==============================
//   Declare
//==============================

integer i, j;

// Counters
reg [14:0] in_counter, in_counter_d; // 0 - (16383 + 35)
reg  [8:0] out_counter, out_counter_d; // 0 - (255 + x)

wire  [7:0] dpc_counter_next = (in_counter - 35);
wire [14:0] sram_in_counter  = (in_counter - 42);
wire  [8:0] sram_do_counter  = (out_counter - 2);
wire  [7:0] bd_counter_next  = (out_counter - 21);
wire  [8:0] output_counter   = (out_counter - 23);

// Input buffers
reg        buf_in_valid;
reg [11:0] buf_in_data;

reg        cmd_active, cmd_active_d;
reg  [5:0] current_cmd;

// BLC
reg [11:0] blc_out, blc_out_d;

// LSC
reg [11:0] lsc_gain, lsc_gain_d;

reg  [3:0] x_0, y_0;
reg [13:0] lsc_mult;
reg [11:0] lsc_out;

// DPC
reg [11:0] dpc_pipe [68:0];

reg  [4:0] DPC_h_flip, DPC_h_flip_d;
reg  [4:0] DPC_v_flip, DPC_v_flip_d;

reg [11:0] dpc_table_v [4:0] [4:0];
reg [11:0] dpc_table   [4:0] [4:0];

wire [11:0] median [3:0];
wire [12:0] SAD    [3:0];
wire [11:0] target;

reg [11:0] dpc_out, dpc_out_d;

// SRAM
reg  [3:0] WEB, WEB_d;
reg [11:0] A    [3:0]; 
reg [11:0] A_d  [3:0];
reg [11:0] DI   [3:0];
reg [11:0] DI_d [3:0];

wire [11:0] DO [3:0];
reg  [11:0] sram_out   [3:0];
reg  [11:0] sram_out_d [3:0];

reg  [11:0] sram_select, sram_select_d;

// BD
reg [11:0] bd_pipe   [34:0];

reg  [2:0] bd_h_flip, bd_h_flip_d;
reg  [2:0] bd_v_flip, bd_v_flip_d;
reg [11:0] bd_table [2:0] [2:0];

reg  [1:0] bd_color_code;
reg [11:0] bd_r_out, bd_r_out_d;
reg [11:0] bd_g_out, bd_g_out_d;
reg [11:0] bd_b_out, bd_b_out_d;

// CCM
reg [11:0] r_out_d;
reg [11:0] g_out_d;
reg [11:0] b_out_d;

wire out_valid_d;

//==============================
//   Design
//==============================

//
// Input buffers & Counter
//

wire        buf_in_valid_d = in_data_valid;
wire [11:0] buf_in_data_d  = in_data_valid? in_data : 0;

wire  [5:0] current_cmd_d  = cmd_valid? cmd : current_cmd;

always @(*) begin
    in_counter_d = 0;
    if (in_counter != 0 || buf_in_valid) in_counter_d = in_counter + 1;
    if (sram_in_counter == 16383)        in_counter_d = 0;

    cmd_active_d = cmd_active;
    if (cmd_valid)             cmd_active_d = 1;
    if (output_counter == 255) cmd_active_d = 0;

    out_counter_d = out_counter;
    if (cmd_active && in_counter == 0) out_counter_d = out_counter + 1;
    if (output_counter == 255)         out_counter_d = 0;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        buf_in_valid <= 0;
        buf_in_data  <= 0;
        in_counter   <= 0;

        cmd_active  <= 0;
        current_cmd <= 0;
        out_counter <= 0;
    end
    else begin
        buf_in_valid <= buf_in_valid_d;
        buf_in_data  <= buf_in_data_d;
        in_counter   <= in_counter_d;
        
        cmd_active  <= cmd_active_d;
        current_cmd <= current_cmd_d;
        out_counter <= out_counter_d;
    end
end

//
// BLC + LSC
//

always @(*) begin
    blc_out_d = 0;
    if (buf_in_valid) begin
        case ({in_counter[4], in_counter[0]})
            2'b00: blc_out_d = (buf_in_data >= 64)? (buf_in_data - 64) : 0;
            2'b01: blc_out_d = (buf_in_data >= 48)? (buf_in_data - 48) : 0;
            2'b10: blc_out_d = (buf_in_data >= 52)? (buf_in_data - 52) : 0;
            2'b11: blc_out_d = (buf_in_data >= 72)? (buf_in_data - 72) : 0;
        endcase 
    end
end

always @(*) begin
    x_0 = in_counter[3:0];
    y_0 = in_counter[7:4];
    lsc_gain_d = gain_table[y_0][x_0];

    lsc_mult = (blc_out * lsc_gain + 512) >> 10;
    lsc_out = (lsc_mult > 4095)? 4095 : lsc_mult;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        blc_out  <= 0;
        lsc_gain <= 0;
    end
    else begin
        blc_out  <= blc_out_d;
        lsc_gain <= lsc_gain_d;
    end
end

//
// DPC
//

always @(*) begin
    DPC_h_flip_d[0] = (dpc_counter_next[3:0] < 2);
    DPC_h_flip_d[1] = (dpc_counter_next[3:0] < 1);
    DPC_h_flip_d[2] = 0;
    DPC_h_flip_d[3] = (dpc_counter_next[3:0] > 14);
    DPC_h_flip_d[4] = (dpc_counter_next[3:0] > 13);

    DPC_v_flip_d[0] = (dpc_counter_next[7:4] < 2);
    DPC_v_flip_d[1] = (dpc_counter_next[7:4] < 1);
    DPC_v_flip_d[2] = 0;
    DPC_v_flip_d[3] = (dpc_counter_next[7:4] > 14);
    DPC_v_flip_d[4] = (dpc_counter_next[7:4] > 13);
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 69; i = i + 1) dpc_pipe[i] <= 0;
        
        DPC_h_flip <= 0;
        DPC_v_flip <= 0;
    end
    else begin
        for (i = 0; i < 68; i = i + 1) dpc_pipe[i + 1] <= dpc_pipe[i];
        dpc_pipe[0] <= lsc_out;
        
        DPC_h_flip <= DPC_h_flip_d;
        DPC_v_flip <= DPC_v_flip_d;
    end
end

always @(*) begin
    for (i = 0; i < 5; i = i + 1) begin
        dpc_table_v[i][0] = dpc_pipe[68 - 16 * i - 0 - 2 * (DPC_h_flip[0] + DPC_h_flip[1])];
        dpc_table_v[i][1] = dpc_pipe[68 - 16 * i - 1 - 2 * (                DPC_h_flip[1])];
        dpc_table_v[i][2] = dpc_pipe[68 - 16 * i - 2 - 2 * (                            0)];
        dpc_table_v[i][3] = dpc_pipe[68 - 16 * i - 3 + 2 * (                DPC_h_flip[3])];
        dpc_table_v[i][4] = dpc_pipe[68 - 16 * i - 4 + 2 * (DPC_h_flip[4] + DPC_h_flip[3])];
    end
    for (i = 0; i < 5; i = i + 1) begin
        dpc_table[0][i] = dpc_table_v[0 + 2 * (DPC_v_flip[0] + DPC_v_flip[1])][i];
        dpc_table[1][i] = dpc_table_v[1 + 2 * (                DPC_v_flip[1])][i];
        dpc_table[2][i] = dpc_table_v[2 + 2 * (                            0)][i];
        dpc_table[3][i] = dpc_table_v[3 - 2 * (                DPC_v_flip[3])][i];
        dpc_table[4][i] = dpc_table_v[4 - 2 * (DPC_v_flip[4] + DPC_v_flip[3])][i];
    end
end

DPC_Vector_Calculator u_DPC_Vector_Calculator_H(
    .clk     (clk             ),
    .rst_n   (rst_n           ),
    .vec_0_d (dpc_table[2][0] ),
    .vec_1_d (dpc_table[2][1] ),
    .vec_2_d (dpc_table[2][3] ),
    .vec_3_d (dpc_table[2][4] ),
    .median  (median[0]       ),
    .SAD     (SAD[0]          )
);
DPC_Vector_Calculator u_DPC_Vector_Calculator_V(
    .clk     (clk             ),
    .rst_n   (rst_n           ),
    .vec_0_d (dpc_table[0][2] ),
    .vec_1_d (dpc_table[1][2] ),
    .vec_2_d (dpc_table[3][2] ),
    .vec_3_d (dpc_table[4][2] ),
    .median  (median[1]       ),
    .SAD     (SAD[1]          )
);
DPC_Vector_Calculator u_DPC_Vector_Calculator_D1(
    .clk     (clk             ),
    .rst_n   (rst_n           ),
    .vec_0_d (dpc_table[0][0] ),
    .vec_1_d (dpc_table[1][1] ),
    .vec_2_d (dpc_table[3][3] ),
    .vec_3_d (dpc_table[4][4] ),
    .median  (median[2]       ),
    .SAD     (SAD[2]          )
);
DPC_Vector_Calculator u_DPC_Vector_Calculator_D2(
    .clk     (clk             ),
    .rst_n   (rst_n           ),
    .vec_0_d (dpc_table[0][4] ),
    .vec_1_d (dpc_table[1][3] ),
    .vec_2_d (dpc_table[3][1] ),
    .vec_3_d (dpc_table[4][0] ),
    .median  (median[3]       ),
    .SAD     (SAD[3]          )
);

DPC_Median_Selector u_DPC_Median_Selector(
    .clk      (clk       ),
    .rst_n    (rst_n     ),
    .median_0 (median[0] ),
    .median_1 (median[1] ),
    .median_2 (median[2] ),
    .median_3 (median[3] ),
    .SAD_0    (SAD[0]    ),
    .SAD_1    (SAD[1]    ),
    .SAD_2    (SAD[2]    ),
    .SAD_3    (SAD[3]    ),
    .median   (target    )
);

wire [11:0] original = dpc_pipe[34 + 5];

always @(*) begin
    dpc_out_d = original;
    if (((original >= target) && (original - target > 320)) ||
        ((original  < target) && (target - original > 320)))
        dpc_out_d = target;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        dpc_out <= 0;
    end
    else begin
        dpc_out <= dpc_out_d;
    end
end

//
// SRAM
//

always @(*) begin
    for (i = 0; i < 4; i = i + 1) begin
        WEB_d[i] = 1;
        A_d[i]   = 0;
        DI_d[i]  = 0;
    end
    if (sram_in_counter < 16384) begin
        WEB_d[sram_in_counter[13:12]] = 0;
        A_d[sram_in_counter[13:12]]   = sram_in_counter[11:0];
        DI_d[sram_in_counter[13:12]]  = dpc_out;
    end
    else if (cmd_active && (out_counter < 256)) begin
        A_d[current_cmd[5:4]] = {current_cmd[3:0], out_counter[7:0]};
    end
end

genvar gi;
generate
    for (gi = 0; gi < 4; gi = gi + 1) begin : SRAMS
        SUMA180_4096X12 u_SRAM (
            .A0(A[gi][0]), .A1(A[gi][1]), .A2 (A[gi][2]) , .A3 (A[gi][3]),
            .A4(A[gi][4]), .A5(A[gi][5]), .A6 (A[gi][6]) , .A7 (A[gi][7]),
            .A8(A[gi][8]), .A9(A[gi][9]), .A10(A[gi][10]), .A11(A[gi][11]),
            
            .DI0(DI[gi][0]), .DI1(DI[gi][1]), .DI2 (DI[gi][2]) , .DI3 (DI[gi][3]),
            .DI4(DI[gi][4]), .DI5(DI[gi][5]), .DI6 (DI[gi][6]) , .DI7 (DI[gi][7]),
            .DI8(DI[gi][8]), .DI9(DI[gi][9]), .DI10(DI[gi][10]), .DI11(DI[gi][11]),
            
            .DO0(DO[gi][0]), .DO1(DO[gi][1]), .DO2 (DO[gi][2]) , .DO3 (DO[gi][3]),
            .DO4(DO[gi][4]), .DO5(DO[gi][5]), .DO6 (DO[gi][6]) , .DO7 (DO[gi][7]),
            .DO8(DO[gi][8]), .DO9(DO[gi][9]), .DO10(DO[gi][10]), .DO11(DO[gi][11]),

            .CK(clk),
            .WEB(WEB[gi]),
            .OE(1'b1), 
            .CS(1'b1)
        );
    end
endgenerate

always @(*) begin
    for (i = 0; i < 4; i = i + 1) begin
        sram_out_d[i] = (sram_do_counter < 256)? DO[i] : 0;
    end

    sram_select_d = sram_out[current_cmd[5:4]];
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        WEB <= 0;
        for (i = 0; i < 4; i = i + 1) A[i]  <= 0;
        for (i = 0; i < 4; i = i + 1) DI[i] <= 0;

        for (i = 0; i < 4; i = i + 1) sram_out[i] <= 0;
        sram_select <= 0;
    end
    else begin
        WEB <= WEB_d;
        for (i = 0; i < 4; i = i + 1) A[i]  <= A_d[i] ;
        for (i = 0; i < 4; i = i + 1) DI[i] <= DI_d[i];

        for (i = 0; i < 4; i = i + 1) sram_out[i] <= sram_out_d[i];
        sram_select <= sram_select_d;
    end
end

//
// Bilinear Demosaicing
//

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 35; i = i + 1) bd_pipe[i] <= 0;
    end
    else begin
        for (i = 0; i < 34; i = i + 1) bd_pipe[i + 1] <= bd_pipe[i];
        bd_pipe[0] <= sram_select;
    end
end

wire [1:0] bd_color_code_d = {bd_counter_next[4], bd_counter_next[0]};

always @(*) begin
    bd_h_flip_d[0] = (bd_counter_next[3:0] < 1);
    bd_h_flip_d[1] = 0;
    bd_h_flip_d[2] = (bd_counter_next[3:0] > 14);

    bd_v_flip_d[0] = (bd_counter_next[7:4] < 1);
    bd_v_flip_d[1] = 0;
    bd_v_flip_d[2] = (bd_counter_next[7:4] > 14);
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        bd_h_flip     <= 0;
        bd_v_flip     <= 0;
        bd_color_code <= 0;
    end
    else begin
        bd_h_flip     <= bd_h_flip_d;
        bd_v_flip     <= bd_v_flip_d;
        bd_color_code <= bd_color_code_d;
    end
end

always @(*) begin
    //bd_table[i][j] = bd_pipe[216 - (      i * 16 +       j)];
    bd_table[0][0] = bd_pipe[35 - 1 - (16 * 0 + 0) - 32 * bd_v_flip[0] - 2 * bd_h_flip[0]];
    bd_table[1][0] = bd_pipe[35 - 1 - (16 * 1 + 0) - 32 *            0 - 2 * bd_h_flip[0]];
    bd_table[2][0] = bd_pipe[35 - 1 - (16 * 2 + 0) + 32 * bd_v_flip[2] - 2 * bd_h_flip[0]];
    
    bd_table[0][1] = bd_pipe[35 - 1 - (16 * 0 + 1) - 32 * bd_v_flip[0] - 2 *            0];
    bd_table[1][1] = bd_pipe[35 - 1 - (16 * 1 + 1) - 32 *            0 - 2 *            0];
    bd_table[2][1] = bd_pipe[35 - 1 - (16 * 2 + 1) + 32 * bd_v_flip[2] - 2 *            0];

    bd_table[0][2] = bd_pipe[35 - 1 - (16 * 0 + 2) - 32 * bd_v_flip[0] + 2 * bd_h_flip[2]];
    bd_table[1][2] = bd_pipe[35 - 1 - (16 * 1 + 2) - 32 *            0 + 2 * bd_h_flip[2]];
    bd_table[2][2] = bd_pipe[35 - 1 - (16 * 2 + 2) + 32 * bd_v_flip[2] + 2 * bd_h_flip[2]];
end

wire [11:0] bd_mid  = bd_table[1][1];
wire [12:0] bd_ns   = bd_table[0][1] + bd_table[2][1];
wire [12:0] bd_we   = bd_table[1][0] + bd_table[1][2];
wire [13:0] bd_nswe = bd_ns + bd_we;
wire [13:0] bd_edge = bd_table[0][0] + bd_table[0][2] + bd_table[2][0] + bd_table[2][2];

always @(*) begin
    case (bd_color_code)
        2'b00: begin
            bd_r_out_d = bd_mid;
            bd_g_out_d = bd_nswe >> 2;
            bd_b_out_d = bd_edge >> 2;
        end
        2'b11: begin
            bd_r_out_d = bd_edge >> 2;
            bd_g_out_d = bd_nswe >> 2;
            bd_b_out_d = bd_mid;
        end
        2'b01: begin
            bd_r_out_d = bd_we >> 1;
            bd_g_out_d = bd_mid;
            bd_b_out_d = bd_ns >> 1;
        end
        2'b10: begin
            bd_r_out_d = bd_ns >> 1;
            bd_g_out_d = bd_mid;
            bd_b_out_d = bd_we >> 1;
        end
    endcase
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        bd_r_out <= 0;
        bd_g_out <= 0;
        bd_b_out <= 0;
    end
    else begin
        bd_r_out <= bd_r_out_d;
        bd_g_out <= bd_g_out_d;
        bd_b_out <= bd_b_out_d;
    end
end

//
// CCM
//

wire [23:0] r_round = ( bd_r_out * 1100 - bd_g_out *   50 - bd_b_out *   50 + 512);
wire [23:0] g_round = (-bd_r_out *   50 + bd_g_out * 1100 - bd_b_out *   50 + 512);
wire [23:0] b_round = (-bd_r_out *   50 - bd_g_out *   50 + bd_b_out * 1100 + 512);

wire [13:0] r_shift = r_round >> 10;
wire [13:0] g_shift = g_round >> 10;
wire [13:0] b_shift = b_round >> 10;

assign out_valid_d = (output_counter < 256);

always @(*) begin
    r_out_d = 0;
    g_out_d = 0;
    b_out_d = 0;
    if (out_valid_d) begin
        r_out_d = (r_shift[13]? 0 : (r_shift[12:0] > 4095? 4095 : r_shift[11:0])) >> 4;
        g_out_d = (g_shift[13]? 0 : (g_shift[12:0] > 4095? 4095 : g_shift[11:0])) >> 4;
        b_out_d = (b_shift[13]? 0 : (b_shift[12:0] > 4095? 4095 : b_shift[11:0])) >> 4;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        out_valid <= 0;
        r_out     <= 0;
        g_out     <= 0;
        b_out     <= 0;
    end
    else begin
        out_valid <= out_valid_d;
        r_out     <= r_out_d;
        g_out     <= g_out_d;
        b_out     <= b_out_d;
    end
end

endmodule


module DPC_Vector_Calculator(
    input clk, rst_n,

    input [11:0] vec_0_d,
    input [11:0] vec_1_d,
    input [11:0] vec_2_d,
    input [11:0] vec_3_d,

    output reg [11:0] median,
    output reg [12:0] SAD 
);

reg [11:0] vec_0;
reg [11:0] vec_1;
reg [11:0] vec_2;
reg [11:0] vec_3;

reg  [11:0] round_1   [3:0];
wire [11:0] round_1_d [3:0];

reg  [11:0] sorted   [3:0];
wire [11:0] sorted_d [3:0];

wire [11:0] median_d;
wire [12:0] SAD_d;

// Wires
wire [11:0] temp [1:0];
wire [12:0] twice_median;

assign round_1_d[0] = (vec_0 > vec_1)? vec_0 : vec_1;
assign round_1_d[1] = (vec_0 > vec_1)? vec_1 : vec_0;
assign round_1_d[2] = (vec_2 > vec_3)? vec_2 : vec_3;
assign round_1_d[3] = (vec_2 > vec_3)? vec_3 : vec_2;

assign sorted_d[0] = (round_1[0] > round_1[2])? round_1[0] : round_1[2];
assign temp[0]   = (round_1[1] > round_1[3])? round_1[1] : round_1[3];
assign temp[1]   = (round_1[0] > round_1[2])? round_1[2] : round_1[0];
assign sorted_d[3] = (round_1[1] > round_1[3])? round_1[3] : round_1[1];

assign sorted_d[1] = (temp[0] > temp[1])? temp[0] : temp[1];
assign sorted_d[2] = (temp[0] > temp[1])? temp[1] : temp[0];

assign twice_median = (sorted[1] + sorted[2]);
assign median_d     = (twice_median >> 1);
assign SAD_d        = (sorted[0] + sorted[1] - sorted[2] - sorted[3]);

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        vec_0 <= 0;
        vec_1 <= 0;
        vec_2 <= 0;
        vec_3 <= 0;

        round_1[0] <= 0;
        round_1[1] <= 0;
        round_1[2] <= 0;
        round_1[3] <= 0;

        sorted[0] <= 0;
        sorted[1] <= 0;
        sorted[2] <= 0;
        sorted[3] <= 0;

        median <= 0;
        SAD    <= 0;
    end
    else begin
        vec_0 <= vec_0_d;
        vec_1 <= vec_1_d;
        vec_2 <= vec_2_d;
        vec_3 <= vec_3_d;

        round_1[0] <= round_1_d[0];
        round_1[1] <= round_1_d[1];
        round_1[2] <= round_1_d[2];
        round_1[3] <= round_1_d[3];

        sorted[0] <= sorted_d[0];
        sorted[1] <= sorted_d[1];
        sorted[2] <= sorted_d[2];
        sorted[3] <= sorted_d[3];

        median <= median_d;
        SAD    <= SAD_d;
    end
end


endmodule


module DPC_Median_Selector(
    input clk, rst_n,

    input [11:0] median_0,
    input [11:0] median_1,
    input [11:0] median_2,
    input [11:0] median_3,

    input [12:0] SAD_0,
    input [12:0] SAD_1,
    input [12:0] SAD_2,
    input [12:0] SAD_3,

    output [11:0] median
);

reg [12:0] SAD_temp    [1:0];
reg [11:0] median_temp [1:0];

wire [12:0] SAD_temp_d    [1:0];
wire [11:0] median_temp_d [1:0];

assign SAD_temp_d[0] = (SAD_0 > SAD_1)? SAD_1 : SAD_0;
assign SAD_temp_d[1] = (SAD_2 > SAD_3)? SAD_3 : SAD_2;

assign median_temp_d[0] = (SAD_0 > SAD_1)? median_1 : median_0;
assign median_temp_d[1] = (SAD_2 > SAD_3)? median_3 : median_2;

assign median = (SAD_temp[0] > SAD_temp[1])? median_temp[1] : median_temp[0];

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        SAD_temp[0]    <= 0;
        SAD_temp[1]    <= 0;
        median_temp[0] <= 0;
        median_temp[1] <= 0;
    end
    else begin
        SAD_temp[0]    <= SAD_temp_d[0]   ;
        SAD_temp[1]    <= SAD_temp_d[1]   ;
        median_temp[0] <= median_temp_d[0];
        median_temp[1] <= median_temp_d[1];
    end
end

endmodule


