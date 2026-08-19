module ISP(
    //Input Port
    clk,
    rst_n,

    in_valid,
    in,
    param_valid,
    param_gain,

    //Output Port
    out_valid,
    r_out,
    g_out,
    b_out
    );

parameter LSC_PIPE_LENGTH = 4;
parameter DPC_PIPE_LENGTH = 5;
parameter BD_PIPE_LENGTH = 223;

//==============================
//   INPUT/OUTPUT DECLARATION
//==============================
input clk;
input rst_n;
input in_valid;
input [11:0] in;
input param_valid;
input [11:0] param_gain;

output reg out_valid;
output reg [11:0] r_out;
output reg [11:0] g_out;
output reg [11:0] b_out;

//==============================
//   Declare
//==============================

integer i, j;

// Input buffers
reg in_valid_buffer;
reg param_valid_buffer;
reg [11:0] in_buffer, in_buffer_d;

// BLC & Counter
reg  [8:0] counter, counter_d;
reg [11:0] I_blc, I_blc_d;

reg [11:0] I_blc_pipe [LSC_PIPE_LENGTH-1:0];

// LSC (counter + 1)
wire [11:0] weighted_gain;
reg  [11:0] LSC_out;
wire [11:0] LSC_out_d;

// DPC (counter + 2 + 35)
reg [11:0] DPC_pipe   [68:0];
reg [11:0] DPC_pipe_d [68:0];

reg [11:0] DPC_table_temp [4:0] [4:0];

reg [11:0] DPC_table [4:0] [4:0];
reg  [4:0] DPC_h_flip, DPC_h_flip_d;
reg  [4:0] DPC_v_flip, DPC_v_flip_d;


wire [11:0] median [3:0];
wire [12:0] SAD    [3:0];
wire [11:0] target;

reg [11:0] DPC_out, DPC_out_d;

// Bilinear Demosaicing (counter + 38 + 185) (+32 + 1)
reg [11:0] BD_pipe   [BD_PIPE_LENGTH - 1:0];
reg [11:0] BD_pipe_d [BD_PIPE_LENGTH - 1:0];

reg [11:0] BD_table [2:0] [2:0];
reg  [2:0] BD_h_flip, BD_h_flip_d;
reg  [2:0] BD_v_flip, BD_v_flip_d;

reg  [1:0] BD_color_code;
reg [11:0] BD_r_out, BD_r_out_d;
reg [11:0] BD_g_out, BD_g_out_d;
reg [11:0] BD_b_out, BD_b_out_d;

// CCM
reg [11:0] r_out_d;
reg [11:0] g_out_d;
reg [11:0] b_out_d;

wire out_valid_d;

//==============================
//   Design
//==============================

//
// Input buffers
//

wire in_valid_buffer_d = in_valid;
wire param_valid_buffer_d = param_valid;

always @(*) begin
    in_buffer_d = 0;
    if (in_valid)    in_buffer_d = in;
    if (param_valid) in_buffer_d = param_gain;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        in_valid_buffer    <= 0;
        param_valid_buffer <= 0;
        in_buffer          <= 0;
    end
    else begin
        in_valid_buffer    <= in_valid_buffer_d;
        param_valid_buffer <= param_valid_buffer_d;
        in_buffer          <= in_buffer_d;
    end
end

//
// Counter & BLC
//

always @(*) begin
    counter_d = counter;
    if (counter != 0) begin
        if (counter == 510)
            counter_d = 0;
        else
            counter_d = counter + 1;
    end
    else if (in_valid_buffer) begin
        counter_d = 1;
    end
end

always @(*) begin
    I_blc_d = 0;
    if (in_valid_buffer) begin
        case ({counter[4], counter[0]})
            2'b00: I_blc_d = (in_buffer >= 64)? (in_buffer - 64) : 0;
            2'b01: I_blc_d = (in_buffer >= 48)? (in_buffer - 48) : 0;
            2'b10: I_blc_d = (in_buffer >= 52)? (in_buffer - 52) : 0;
            2'b11: I_blc_d = (in_buffer >= 72)? (in_buffer - 72) : 0;
        endcase 
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        counter    <= 0;
        I_blc      <= 0;
        
        for (i = 0; i < LSC_PIPE_LENGTH; i = i + 1)
            I_blc_pipe[i] <= 0;
    end
    else begin
        counter    <= counter_d;
        I_blc      <= I_blc_d;
        
        for (i = 1; i < LSC_PIPE_LENGTH; i = i + 1)
            I_blc_pipe[i] <= I_blc_pipe[i - 1];
        I_blc_pipe[0] <= I_blc;
    end
end

//
// LSC
//

Gain_Extractor u_Gain_Extractor(
    .clk                 (clk                 ),
    .rst_n               (rst_n               ),
    .in_valid_buffer     (in_valid_buffer     ),
    .param_valid         (param_valid         ),
    .param_valid_buffer  (param_valid_buffer  ),
    .param_gain_buffer   (in_buffer           ),
    .weighted_gain       (weighted_gain       )
);

wire [13:0] LSC_mult_out = (weighted_gain * I_blc_pipe[LSC_PIPE_LENGTH - 1] + 512) >> 10; // 12 should be fine too(?
assign         LSC_out_d = (LSC_mult_out > 4095)? 4095 : LSC_mult_out;

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        LSC_out <= 0;
    end
    else begin
        LSC_out <= LSC_out_d;
    end
end

//
// DPC
//

always @(*) begin
    for (i = 1; i < 69; i = i + 1)
        DPC_pipe_d[i] = DPC_pipe[i - 1];
    DPC_pipe_d[0] = LSC_out;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 69; i = i + 1)
            DPC_pipe[i] <= 0;
    end
    else begin
        for (i = 0; i < 69; i = i + 1)
            DPC_pipe[i] <= DPC_pipe_d[i];
    end
end

wire [7:0] DPC_counter_next = (counter_d - 37 - LSC_PIPE_LENGTH);

always @(*) begin
    DPC_h_flip_d[0] = (DPC_counter_next[3:0] < 2);
    DPC_h_flip_d[1] = (DPC_counter_next[3:0] < 1);
    DPC_h_flip_d[2] = 0;
    DPC_h_flip_d[3] = (DPC_counter_next[3:0] > 14);
    DPC_h_flip_d[4] = (DPC_counter_next[3:0] > 13);

    DPC_v_flip_d[0] = (DPC_counter_next[7:4] < 2);
    DPC_v_flip_d[1] = (DPC_counter_next[7:4] < 1);
    DPC_v_flip_d[2] = 0;
    DPC_v_flip_d[3] = (DPC_counter_next[7:4] > 14);
    DPC_v_flip_d[4] = (DPC_counter_next[7:4] > 13);
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        DPC_h_flip <= 0;
        DPC_v_flip <= 0;
    end
    else begin
        DPC_h_flip <= DPC_h_flip_d;
        DPC_v_flip <= DPC_v_flip_d;
    end
end

always @(*) begin
    for (i = 0; i < 5; i = i + 1) begin
        DPC_table_temp[i][0] = DPC_pipe[68 - 16 * i - 0 - 2 * (DPC_h_flip[0] + DPC_h_flip[1])];
        DPC_table_temp[i][1] = DPC_pipe[68 - 16 * i - 1 - 2 * (                DPC_h_flip[1])];
        DPC_table_temp[i][2] = DPC_pipe[68 - 16 * i - 2 - 2 * (                            0)];
        DPC_table_temp[i][3] = DPC_pipe[68 - 16 * i - 3 + 2 * (                DPC_h_flip[3])];
        DPC_table_temp[i][4] = DPC_pipe[68 - 16 * i - 4 + 2 * (DPC_h_flip[4] + DPC_h_flip[3])];
    end
    for (i = 0; i < 5; i = i + 1) begin
        DPC_table[0][i] = DPC_table_temp[0 + 2 * (DPC_v_flip[0] + DPC_v_flip[1])][i];
        DPC_table[1][i] = DPC_table_temp[1 + 2 * (                DPC_v_flip[1])][i];
        DPC_table[2][i] = DPC_table_temp[2 + 2 * (                            0)][i];
        DPC_table[3][i] = DPC_table_temp[3 - 2 * (                DPC_v_flip[3])][i];
        DPC_table[4][i] = DPC_table_temp[4 - 2 * (DPC_v_flip[4] + DPC_v_flip[3])][i];
    end
end

DPC_Vector_Calculator u_DPC_Vector_Calculator_H(
    .clk     (clk             ),
    .rst_n   (rst_n           ),
    .vec_0_d (DPC_table[2][0] ),
    .vec_1_d (DPC_table[2][1] ),
    .vec_2_d (DPC_table[2][3] ),
    .vec_3_d (DPC_table[2][4] ),
    .median  (median[0]       ),
    .SAD     (SAD[0]          )
);
DPC_Vector_Calculator u_DPC_Vector_Calculator_V(
    .clk     (clk             ),
    .rst_n   (rst_n           ),
    .vec_0_d (DPC_table[0][2] ),
    .vec_1_d (DPC_table[1][2] ),
    .vec_2_d (DPC_table[3][2] ),
    .vec_3_d (DPC_table[4][2] ),
    .median  (median[1]       ),
    .SAD     (SAD[1]          )
);
DPC_Vector_Calculator u_DPC_Vector_Calculator_D1(
    .clk     (clk             ),
    .rst_n   (rst_n           ),
    .vec_0_d (DPC_table[0][0] ),
    .vec_1_d (DPC_table[1][1] ),
    .vec_2_d (DPC_table[3][3] ),
    .vec_3_d (DPC_table[4][4] ),
    .median  (median[2]       ),
    .SAD     (SAD[2]          )
);
DPC_Vector_Calculator u_DPC_Vector_Calculator_D2(
    .clk     (clk             ),
    .rst_n   (rst_n           ),
    .vec_0_d (DPC_table[0][4] ),
    .vec_1_d (DPC_table[1][3] ),
    .vec_2_d (DPC_table[3][1] ),
    .vec_3_d (DPC_table[4][0] ),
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


wire [11:0] original = DPC_pipe[34 + DPC_PIPE_LENGTH];

always @(*) begin
    DPC_out_d = original;
    if (((original >= target) && (original - target > 320)) ||
        ((original  < target) && (target - original > 320)))
        DPC_out_d = target;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        DPC_out  <= 0;
    end
    else begin
        DPC_out  <= DPC_out_d;
    end
end

//
// Bilinear Demosaicing
//

always @(*) begin
    for (i = 1; i < BD_PIPE_LENGTH; i = i + 1)
        BD_pipe_d[i] = BD_pipe[i - 1];
    BD_pipe_d[0] = DPC_out;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < BD_PIPE_LENGTH; i = i + 1)
            BD_pipe[i] <= 0;
    end
    else begin
        for (i = 0; i < BD_PIPE_LENGTH; i = i + 1)
            BD_pipe[i] <= BD_pipe_d[i];
    end
end

wire [7:0] BD_counter_next = (counter_d - 253);
wire [1:0] BD_color_code_d = {BD_counter_next[4], BD_counter_next[0]};

always @(*) begin
    BD_h_flip_d[0] = (BD_counter_next[3:0] < 1);
    BD_h_flip_d[1] = 0;
    BD_h_flip_d[2] = (BD_counter_next[3:0] > 14);

    BD_v_flip_d[0] = (BD_counter_next[7:4] < 1);
    BD_v_flip_d[1] = 0;
    BD_v_flip_d[2] = (BD_counter_next[7:4] > 14);
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        BD_h_flip     <= 0;
        BD_v_flip     <= 0;
        BD_color_code <= 0;
    end
    else begin
        BD_h_flip     <= BD_h_flip_d;
        BD_v_flip     <= BD_v_flip_d;
        BD_color_code <= BD_color_code_d;
    end
end

always @(*) begin
    //BD_table[i][j] = BD_pipe[216 - (      i * 16 +       j)];
    BD_table[0][0] = BD_pipe[BD_PIPE_LENGTH - 1 - (16 * 0 + 0) - 32 * BD_v_flip[0] - 2 * BD_h_flip[0]];
    BD_table[1][0] = BD_pipe[BD_PIPE_LENGTH - 1 - (16 * 1 + 0) - 32 *            0 - 2 * BD_h_flip[0]];
    BD_table[2][0] = BD_pipe[BD_PIPE_LENGTH - 1 - (16 * 2 + 0) + 32 * BD_v_flip[2] - 2 * BD_h_flip[0]];
    
    BD_table[0][1] = BD_pipe[BD_PIPE_LENGTH - 1 - (16 * 0 + 1) - 32 * BD_v_flip[0] - 2 *            0];
    BD_table[1][1] = BD_pipe[BD_PIPE_LENGTH - 1 - (16 * 1 + 1) - 32 *            0 - 2 *            0];
    BD_table[2][1] = BD_pipe[BD_PIPE_LENGTH - 1 - (16 * 2 + 1) + 32 * BD_v_flip[2] - 2 *            0];

    BD_table[0][2] = BD_pipe[BD_PIPE_LENGTH - 1 - (16 * 0 + 2) - 32 * BD_v_flip[0] + 2 * BD_h_flip[2]];
    BD_table[1][2] = BD_pipe[BD_PIPE_LENGTH - 1 - (16 * 1 + 2) - 32 *            0 + 2 * BD_h_flip[2]];
    BD_table[2][2] = BD_pipe[BD_PIPE_LENGTH - 1 - (16 * 2 + 2) + 32 * BD_v_flip[2] + 2 * BD_h_flip[2]];
end

wire [11:0] BD_mid  = BD_table[1][1];
wire [12:0] BD_ns   = BD_table[0][1] + BD_table[2][1];
wire [12:0] BD_we   = BD_table[1][0] + BD_table[1][2];
wire [13:0] BD_nswe = BD_ns + BD_we;
wire [13:0] BD_edge = BD_table[0][0] + BD_table[0][2] + BD_table[2][0] + BD_table[2][2];

always @(*) begin
    case (BD_color_code)
        2'b00: begin
            BD_r_out_d = BD_mid;
            BD_g_out_d = BD_nswe >> 2;
            BD_b_out_d = BD_edge >> 2;
        end
        2'b11: begin
            BD_r_out_d = BD_edge >> 2;
            BD_g_out_d = BD_nswe >> 2;
            BD_b_out_d = BD_mid;
        end
        2'b01: begin
            BD_r_out_d = BD_we >> 1;
            BD_g_out_d = BD_mid;
            BD_b_out_d = BD_ns >> 1;
        end
        2'b10: begin
            BD_r_out_d = BD_ns >> 1;
            BD_g_out_d = BD_mid;
            BD_b_out_d = BD_we >> 1;
        end
    endcase
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        BD_r_out <= 0;
        BD_g_out <= 0;
        BD_b_out <= 0;
    end
    else begin
        BD_r_out <= BD_r_out_d;
        BD_g_out <= BD_g_out_d;
        BD_b_out <= BD_b_out_d;
    end
end

//
// CCM
//

wire [23:0] r_round = ( BD_r_out * 1100 - BD_g_out *   50 - BD_b_out *   50 + 512);
wire [23:0] g_round = (-BD_r_out *   50 + BD_g_out * 1100 - BD_b_out *   50 + 512);
wire [23:0] b_round = (-BD_r_out *   50 - BD_g_out *   50 + BD_b_out * 1100 + 512);

wire [13:0] r_shift = r_round >> 10;
wire [13:0] g_shift = g_round >> 10;
wire [13:0] b_shift = b_round >> 10;

assign out_valid_d = (255 <= counter_d) && (counter_d <= 510);

always @(*) begin
    r_out_d = 0;
    g_out_d = 0;
    b_out_d = 0;
    if (out_valid_d) begin
        r_out_d = r_shift[13]? 0 : (r_shift[12:0] > 4095? 4095 : r_shift[11:0]);
        g_out_d = g_shift[13]? 0 : (g_shift[12:0] > 4095? 4095 : g_shift[11:0]);
        b_out_d = b_shift[13]? 0 : (b_shift[12:0] > 4095? 4095 : b_shift[11:0]);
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

module Gain_Extractor(
    //Input Port
    input clk, rst_n,

    input in_valid_buffer,

    input        param_valid,
    input        param_valid_buffer,
    input [11:0] param_gain_buffer,

    output [11:0] weighted_gain
);

parameter MODE_ROT = 2'b01;
parameter MODE_THR = 2'b11;

integer i;

// counter
reg [7:0] counter, counter_d;

// Rotate / Through based
reg first_round_anomaly, first_round_anomaly_d;
reg c0_condition;
reg c1_condition;
reg r0_condition;
reg r1_condition;

// mode = {Through, Rotate}
reg [1:0] r_mode;
reg [1:0] gr_mode;
reg [1:0] b_mode;
reg [1:0] gb_mode;

// channel out
wire [11:0] r_out  [3:0];
wire [11:0] gr_out [3:0];
wire [11:0] b_out  [3:0];
wire [11:0] gb_out [3:0];

reg [11:0] mux_out   [3:0];
reg [11:0] mux_out_d [3:0];
reg  [1:0] x_0, x_0_d;
reg  [1:0] y_0, y_0_d;

reg        mux_valid;
reg        out_valid;

//
// Counter
//

always @(*) begin
    counter_d = counter;

    if (param_valid_buffer) begin
        if (!param_valid) counter_d = 0;
        else              counter_d = counter + 1; 
    end

    if (in_valid_buffer) begin
        counter_d = counter + 1;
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

//
// Control
//

always @(*) begin
    first_round_anomaly_d = first_round_anomaly;
    if (param_valid_buffer)
        first_round_anomaly_d = 1;
    if (in_valid_buffer && counter == 32)
        first_round_anomaly_d = 0;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        first_round_anomaly <= 0;
    end
    else begin
        first_round_anomaly <= first_round_anomaly_d;
    end
end

//
// Control
//

always @(*) begin
    r_mode = 0;
    if (param_valid_buffer && counter < 36) begin
        r_mode = MODE_THR;
    end
    else if (in_valid_buffer) begin
        case (counter[3:0])
            2, 4, 8, 10, 14, 15: begin
                case(counter[7:4])
                    0, 6, 12:            r_mode = MODE_ROT;
                    2, 4, 8, 10, 14, 15: r_mode = MODE_THR;
                endcase
            end
        endcase
    end
    
    gr_mode = 0;
    if (param_valid_buffer && 36 <= counter && counter < 72) begin
        gr_mode = MODE_THR;
    end
    else if (in_valid_buffer) begin
        case (counter[3:0])
            0: begin
                case(counter[7:4])
                    0:                gr_mode = first_round_anomaly? 0 : MODE_THR;
                    2, 8, 14:         gr_mode = MODE_ROT;
                    4, 6, 10, 12, 15: gr_mode = MODE_THR;
                endcase
            end
            1, 5, 7, 11, 15: begin
                case(counter[7:4])
                    0, 6, 12:            gr_mode = MODE_ROT;
                    2, 4, 8, 10, 14, 15: gr_mode = MODE_THR;
                endcase
            end
        endcase
    end

    gb_mode = 0;
    if (param_valid_buffer && 72 <= counter && counter < 108) begin
        gb_mode = MODE_THR;
    end
    else if (in_valid_buffer) begin
        case (counter[3:0])
            2, 4, 8, 10, 14, 15: begin
                case(counter[7:4])
                    0:               gb_mode = first_round_anomaly? 0 : MODE_THR;
                    3, 9, 13:        gb_mode = MODE_ROT;
                    1, 5, 7, 11, 15: gb_mode = MODE_THR;
                endcase
            end
        endcase
    end
    
    
    b_mode = 0;
    if (param_valid_buffer && 108 <= counter && counter < 144) begin
        b_mode = MODE_THR;
    end
    else if (in_valid_buffer) begin
        case (counter[3:0])
            0: begin
                case(counter[7:4])
                    0, 1:        b_mode = first_round_anomaly? 0 : MODE_THR;
                    5, 11, 15:   b_mode = MODE_ROT;
                    3, 7, 9, 13: b_mode = MODE_THR;
                endcase
            end
            1, 5, 7, 11, 15: begin
                case(counter[7:4])
                    0:               b_mode = first_round_anomaly? 0 : MODE_THR;
                    3, 9, 13:        b_mode = MODE_ROT;
                    1, 5, 7, 11, 15: b_mode = MODE_THR;
                endcase
            end
        endcase
    end
end

wire [11:0] r_in_data  = param_valid_buffer? param_gain_buffer : r_out[0];
wire [11:0] gr_in_data = param_valid_buffer? param_gain_buffer : gr_out[0];
wire [11:0] b_in_data  = param_valid_buffer? param_gain_buffer : b_out[0];
wire [11:0] gb_in_data = param_valid_buffer? param_gain_buffer : gb_out[0];

//
// Channel Queues
//

Channel_Queue #(.SIDE(6), .DEPTH(6)) u_R_Channel_Queue (
    .clk          (clk       ),
    .rst_n        (rst_n     ),
    .data_through (r_mode[1] ),
    .data_rotate  (r_mode[0] ),
    .in_data      (r_in_data ),
    .out_data_1   (r_out[0]  ),
    .out_data_2   (r_out[1]  ),
    .out_data_3   (r_out[2]  ),
    .out_data_4   (r_out[3]  )
);
Channel_Queue #(.SIDE(6), .DEPTH(6)) u_Gr_Channel_Queue (
    .clk          (clk        ),
    .rst_n        (rst_n      ),
    .data_through (gr_mode[1] ),
    .data_rotate  (gr_mode[0] ),
    .in_data      (gr_in_data ),
    .out_data_1   (gr_out[0]  ),
    .out_data_2   (gr_out[1]  ),
    .out_data_3   (gr_out[2]  ),
    .out_data_4   (gr_out[3]  )
);
Channel_Queue #(.SIDE(6), .DEPTH(6)) u_B_Channel_Queue (
    .clk          (clk       ),
    .rst_n        (rst_n     ),
    .data_through (b_mode[1] ),
    .data_rotate  (b_mode[0] ),
    .in_data      (b_in_data ),
    .out_data_1   (b_out[0]  ),
    .out_data_2   (b_out[1]  ),
    .out_data_3   (b_out[2]  ),
    .out_data_4   (b_out[3]  )
);
Channel_Queue #(.SIDE(6), .DEPTH(6)) u_Gb_Channel_Queue (
    .clk          (clk        ),
    .rst_n        (rst_n      ),
    .data_through (gb_mode[1] ),
    .data_rotate  (gb_mode[0] ),
    .in_data      (gb_in_data ),
    .out_data_1   (gb_out[0]  ),
    .out_data_2   (gb_out[1]  ),
    .out_data_3   (gb_out[2]  ),
    .out_data_4   (gb_out[3]  )
);

always @(*) begin
    for (i = 0; i < 4; i = i + 1) begin
        mux_out_d[i] = 0;
        if (in_valid_buffer) begin
            case ({counter[4], counter[0]})
                2'b00: mux_out_d[i] = r_out[i];
                2'b01: mux_out_d[i] = gr_out[i];
                2'b10: mux_out_d[i] = gb_out[i];
                2'b11: mux_out_d[i] = b_out[i];
            endcase
        end
    end

    x_0_d = (counter[3:0] == 15)? 2 : counter[3:0] % 3;
    y_0_d = (counter[7:4] == 15)? 2 : counter[7:4] % 3;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 4; i = i + 1)
            mux_out[i] <= 0;
        x_0       <= 0;
        y_0       <= 0;
        mux_valid <= 0;
        out_valid <= 0;
    end
    else begin
        for (i = 0; i < 4; i = i + 1)
            mux_out[i] <= mux_out_d[i];
        x_0       <= x_0_d;
        y_0       <= y_0_d;
        mux_valid <= in_valid_buffer;
        out_valid <= mux_valid;
    end
end

Custom_Multiplier u_Custom_Multiplier(
    .clk   (clk             ),
    .rst_n (rst_n           ),
    .a     (mux_out[0]      ),
    .b     (mux_out[1]      ),
    .c     (mux_out[2]      ),
    .d     (mux_out[3]      ),
    .x_0   (x_0             ),
    .y_0   (y_0             ),
    .out   (weighted_gain   )
);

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

module Channel_Queue #(parameter SIDE  = 8,
                       parameter DEPTH = 2) (
    input clk, rst_n,
    
    input data_through,
    input data_rotate,
    input [11:0] in_data,

    output [11:0] out_data_1,
    output [11:0] out_data_2,
    output [11:0] out_data_3,
    output [11:0] out_data_4
);

integer i, j;

reg [11:0] queue   [DEPTH-1:0] [SIDE-1:0];
reg [11:0] queue_d [DEPTH-1:0] [SIDE-1:0];

always @(*) begin
    for (i = 0; i < DEPTH; i = i + 1)
        for (j = 0; j < SIDE; j = j + 1)
            queue_d[i][j] = queue[i][j];

    // Important: data_through > data_rotate
    if (data_through) begin
        for (i = 1; i < DEPTH; i = i + 1) begin
            for (j = 1; j < SIDE; j = j + 1)
                queue_d[i][j] = queue[i][j - 1];
            queue_d[i][0] = queue[i - 1][SIDE-1];
        end

        for (j = 1; j < SIDE; j = j + 1)
            queue_d[0][j] = queue[0][j - 1];
        queue_d[0][0] = in_data;
    end
    else if (data_rotate) begin
        for (i = 1; i < 3; i = i + 1) begin
            for (j = 1; j < SIDE; j = j + 1)
                queue_d[DEPTH-i][j] = queue[DEPTH-i][j - 1];
            queue_d[DEPTH-i][0] = queue[DEPTH-i][SIDE-1];
        end
    end
end

assign out_data_1 = queue[DEPTH-1][SIDE-1];
assign out_data_2 = queue[DEPTH-1][SIDE-2];
assign out_data_3 = queue[DEPTH-2][SIDE-1];
assign out_data_4 = queue[DEPTH-2][SIDE-2];

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < DEPTH; i = i + 1)
            for (j = 0; j < SIDE; j = j + 1)
                queue[i][j] <= 0;
    end
    else begin
        for (i = 0; i < DEPTH; i = i + 1)
            for (j = 0; j < SIDE; j = j + 1)
                queue[i][j] <= queue_d[i][j];
    end
end

endmodule


module Custom_Multiplier(
    input clk, rst_n,

    input [11:0] a,
    input [11:0] b,
    input [11:0] c,
    input [11:0] d,
    input  [1:0] x_0, y_0,

    output [11:0] out
);

reg [11:0] tops [3:0];
reg [11:0] mid1;
reg [11:0] mid2; // neg

reg [11:0] bot1 [1:0];
reg [11:0] bot2 [1:0]; // neg

wire [11:0] neg_mid2;
wire [11:0] neg_bot2 [1:0];

wire [27:0] cout;

assign neg_mid2    = ~mid2;
assign neg_bot2[0] = ~bot2[0];
assign neg_bot2[1] = ~bot2[1];

always @(*) begin
    tops[0] = a;
    tops[1] = (x_0 == 0)? a : b;
    tops[2] = (y_0 == 0)? a : c;
    tops[3] = (y_0 == 0)? ((x_0 == 0)? a : b):
                          ((x_0 == 0)? c : d);
    
    mid1 = 0;
    case ({2'b0, y_0, 2'b0, x_0})
        8'h01: mid1 = a;
        8'h02: mid1 = b;
        8'h10: mid1 = a;
        8'h11: mid1 = a;
        8'h12: mid1 = b;
        8'h20: mid1 = c;
        8'h21: mid1 = c;
        8'h22: mid1 = d;
    endcase
    
    mid2 = 0;
    case ({2'b0, y_0, 2'b0, x_0})
        8'h01: mid2 = b;
        8'h02: mid2 = a;
        8'h10: mid2 = c;
        8'h11: mid2 = d;
        8'h12: mid2 = c;
        8'h20: mid2 = a;
        8'h21: mid2 = b;
        8'h22: mid2 = a;
    endcase

    if (x_0 == 0 || y_0 == 0) begin
        bot1[0] = 0;
        bot1[1] = 0;

        bot2[0] = 0;
        bot2[1] = 0;
    end
    else begin
        bot1[0] = (x_0 == y_0)? a : b;
        bot1[1] = (x_0 == y_0)? d : c;

        bot2[0] = (x_0 == y_0)? b : a;
        bot2[1] = (x_0 == y_0)? c : d;
    end
end

//==================================================================
// Signals (Generated)
//==================================================================
reg [1:0] add_outs_s_0, add_outs_c_0;
reg [2:0] add_outs_s_1, add_outs_c_1;
reg [2:0] add_outs_s_2, add_outs_c_2;
reg [4:0] add_outs_s_3, add_outs_c_3;
reg [8:0] add_outs_s_4, add_outs_c_4;
reg [12:0] add_outs_s_5, add_outs_c_5;
reg [14:0] add_outs_s_6, add_outs_c_6;
reg [14:0] add_outs_s_7, add_outs_c_7;
reg [18:0] add_outs_s_8, add_outs_c_8;
reg [22:0] add_outs_s_9, add_outs_c_9;
reg [26:0] add_outs_s_10, add_outs_c_10;
reg [30:0] add_outs_s_11, add_outs_c_11;
reg [30:0] add_outs_s_12, add_outs_c_12;
reg [30:0] add_outs_s_13, add_outs_c_13;
reg [32:0] add_outs_s_14, add_outs_c_14;
reg [32:0] add_outs_s_15, add_outs_c_15;
reg [30:0] add_outs_s_16, add_outs_c_16;
reg [26:0] add_outs_s_17, add_outs_c_17;
reg [24:0] add_outs_s_18, add_outs_c_18;
reg [24:0] add_outs_s_19, add_outs_c_19;
reg [20:0] add_outs_s_20, add_outs_c_20;
reg [16:0] add_outs_s_21, add_outs_c_21;
reg [12:0] add_outs_s_22, add_outs_c_22;
reg [8:0] add_outs_s_23, add_outs_c_23;
reg [6:0] add_outs_s_24, add_outs_c_24;
reg [4:0] add_outs_s_25, add_outs_c_25;
reg [2:0] add_outs_s_26, add_outs_c_26;
reg [1:0] add_outs_s_27, add_outs_c_27;

wire p1_add_outs_s_2_ind_2, p1_add_outs_c_2_ind_2, p1_add_outs_s_3_ind_4, p1_add_outs_c_3_ind_4, p1_add_outs_s_4_ind_7, p1_add_outs_c_4_ind_7, p1_add_outs_s_4_ind_8, p1_add_outs_c_4_ind_8, p1_add_outs_s_5_ind_10, p1_add_outs_c_5_ind_10, p1_add_outs_s_5_ind_11, p1_add_outs_c_5_ind_11, p2_add_outs_s_5_ind_12, p2_add_outs_c_5_ind_12, p1_add_outs_s_6_ind_10, p1_add_outs_c_6_ind_10, p1_add_outs_s_6_ind_11, p1_add_outs_c_6_ind_11, p1_add_outs_s_6_ind_12, p1_add_outs_c_6_ind_12, p1_add_outs_s_6_ind_13, p1_add_outs_c_6_ind_13, p2_add_outs_s_6_ind_14, p2_add_outs_c_6_ind_14, p1_add_outs_s_7_ind_10, p1_add_outs_c_7_ind_10, p1_add_outs_s_7_ind_11, p1_add_outs_c_7_ind_11, p1_add_outs_s_7_ind_12, p1_add_outs_c_7_ind_12, p1_add_outs_s_7_ind_13, p1_add_outs_c_7_ind_13, p2_add_outs_s_7_ind_14, p2_add_outs_c_7_ind_14, p1_add_outs_s_8_ind_13, p1_add_outs_c_8_ind_13, p1_add_outs_s_8_ind_14, p1_add_outs_c_8_ind_14, p1_add_outs_s_8_ind_15, p1_add_outs_c_8_ind_15, p1_add_outs_s_8_ind_16, p1_add_outs_c_8_ind_16, p2_add_outs_s_8_ind_17, p2_add_outs_c_8_ind_17, p2_add_outs_s_8_ind_18, p2_add_outs_c_8_ind_18, p1_add_outs_s_9_ind_16, p1_add_outs_c_9_ind_16, p1_add_outs_s_9_ind_17, p1_add_outs_c_9_ind_17, p1_add_outs_s_9_ind_18, p1_add_outs_c_9_ind_18, p1_add_outs_s_9_ind_19, p1_add_outs_c_9_ind_19, p1_add_outs_s_9_ind_20, p1_add_outs_c_9_ind_20, p2_add_outs_s_9_ind_21, p2_add_outs_c_9_ind_21, p2_add_outs_s_9_ind_22, p2_add_outs_c_9_ind_22, p1_add_outs_s_10_ind_19, p1_add_outs_c_10_ind_19, p1_add_outs_s_10_ind_20, p1_add_outs_c_10_ind_20, p1_add_outs_s_10_ind_21, p1_add_outs_c_10_ind_21, p1_add_outs_s_10_ind_22, p1_add_outs_c_10_ind_22, p1_add_outs_s_10_ind_23, p1_add_outs_c_10_ind_23, p1_add_outs_s_10_ind_24, p1_add_outs_c_10_ind_24, p2_add_outs_s_10_ind_25, p2_add_outs_c_10_ind_25, p2_add_outs_s_10_ind_26, p2_add_outs_c_10_ind_26, p1_add_outs_s_11_ind_22, p1_add_outs_c_11_ind_22, p1_add_outs_s_11_ind_23, p1_add_outs_c_11_ind_23, p1_add_outs_s_11_ind_24, p1_add_outs_c_11_ind_24, p1_add_outs_s_11_ind_25, p1_add_outs_c_11_ind_25, p1_add_outs_s_11_ind_26, p1_add_outs_c_11_ind_26, p1_add_outs_s_11_ind_27, p1_add_outs_c_11_ind_27, p2_add_outs_s_11_ind_28, p2_add_outs_c_11_ind_28, p2_add_outs_s_11_ind_29, p2_add_outs_c_11_ind_29, p3_add_outs_s_11_ind_30, p3_add_outs_c_11_ind_30, p1_add_outs_s_12_ind_21, p1_add_outs_c_12_ind_21, p1_add_outs_s_12_ind_22, p1_add_outs_c_12_ind_22, p1_add_outs_s_12_ind_23, p1_add_outs_c_12_ind_23, p1_add_outs_s_12_ind_24, p1_add_outs_c_12_ind_24, p1_add_outs_s_12_ind_25, p1_add_outs_c_12_ind_25, p1_add_outs_s_12_ind_26, p1_add_outs_c_12_ind_26, p2_add_outs_s_12_ind_27, p2_add_outs_c_12_ind_27, p2_add_outs_s_12_ind_28, p2_add_outs_c_12_ind_28, p2_add_outs_s_12_ind_29, p2_add_outs_c_12_ind_29, p3_add_outs_s_12_ind_30, p3_add_outs_c_12_ind_30, p1_add_outs_s_13_ind_21, p1_add_outs_c_13_ind_21, p1_add_outs_s_13_ind_22, p1_add_outs_c_13_ind_22, p1_add_outs_s_13_ind_23, p1_add_outs_c_13_ind_23, p1_add_outs_s_13_ind_24, p1_add_outs_c_13_ind_24, p1_add_outs_s_13_ind_25, p1_add_outs_c_13_ind_25, p1_add_outs_s_13_ind_26, p1_add_outs_c_13_ind_26, p2_add_outs_s_13_ind_27, p2_add_outs_c_13_ind_27, p2_add_outs_s_13_ind_28, p2_add_outs_c_13_ind_28, p2_add_outs_s_13_ind_29, p2_add_outs_c_13_ind_29, p3_add_outs_s_13_ind_30, p3_add_outs_c_13_ind_30, p1_add_outs_s_14_ind_22, p1_add_outs_c_14_ind_22, p1_add_outs_s_14_ind_23, p1_add_outs_c_14_ind_23, p1_add_outs_s_14_ind_24, p1_add_outs_c_14_ind_24, p1_add_outs_s_14_ind_25, p1_add_outs_c_14_ind_25, p1_add_outs_s_14_ind_26, p1_add_outs_c_14_ind_26, p1_add_outs_s_14_ind_27, p1_add_outs_c_14_ind_27, p1_add_outs_s_14_ind_28, p1_add_outs_c_14_ind_28, p2_add_outs_s_14_ind_29, p2_add_outs_c_14_ind_29, p2_add_outs_s_14_ind_30, p2_add_outs_c_14_ind_30, p2_add_outs_s_14_ind_31, p2_add_outs_c_14_ind_31, p3_add_outs_s_14_ind_32, p3_add_outs_c_14_ind_32, p1_add_outs_s_15_ind_22, p1_add_outs_c_15_ind_22, p1_add_outs_s_15_ind_23, p1_add_outs_c_15_ind_23, p1_add_outs_s_15_ind_24, p1_add_outs_c_15_ind_24, p1_add_outs_s_15_ind_25, p1_add_outs_c_15_ind_25, p1_add_outs_s_15_ind_26, p1_add_outs_c_15_ind_26, p1_add_outs_s_15_ind_27, p1_add_outs_c_15_ind_27, p1_add_outs_s_15_ind_28, p1_add_outs_c_15_ind_28, p2_add_outs_s_15_ind_29, p2_add_outs_c_15_ind_29, p2_add_outs_s_15_ind_30, p2_add_outs_c_15_ind_30, p2_add_outs_s_15_ind_31, p2_add_outs_c_15_ind_31, p3_add_outs_s_15_ind_32, p3_add_outs_c_15_ind_32, p1_add_outs_s_16_ind_20, p1_add_outs_c_16_ind_20, p1_add_outs_s_16_ind_21, p1_add_outs_c_16_ind_21, p1_add_outs_s_16_ind_22, p1_add_outs_c_16_ind_22, p1_add_outs_s_16_ind_23, p1_add_outs_c_16_ind_23, p1_add_outs_s_16_ind_24, p1_add_outs_c_16_ind_24, p1_add_outs_s_16_ind_25, p1_add_outs_c_16_ind_25, p2_add_outs_s_16_ind_26, p2_add_outs_c_16_ind_26, p2_add_outs_s_16_ind_27, p2_add_outs_c_16_ind_27, p2_add_outs_s_16_ind_28, p2_add_outs_c_16_ind_28, p3_add_outs_s_16_ind_29, p3_add_outs_c_16_ind_29, p3_add_outs_s_16_ind_30, p3_add_outs_c_16_ind_30, p1_add_outs_s_17_ind_17, p1_add_outs_c_17_ind_17, p1_add_outs_s_17_ind_18, p1_add_outs_c_17_ind_18, p1_add_outs_s_17_ind_19, p1_add_outs_c_17_ind_19, p1_add_outs_s_17_ind_20, p1_add_outs_c_17_ind_20, p1_add_outs_s_17_ind_21, p1_add_outs_c_17_ind_21, p1_add_outs_s_17_ind_22, p1_add_outs_c_17_ind_22, p2_add_outs_s_17_ind_23, p2_add_outs_c_17_ind_23, p2_add_outs_s_17_ind_24, p2_add_outs_c_17_ind_24, p2_add_outs_s_17_ind_25, p2_add_outs_c_17_ind_25, p3_add_outs_s_17_ind_26, p3_add_outs_c_17_ind_26, p1_add_outs_s_18_ind_15, p1_add_outs_c_18_ind_15, p1_add_outs_s_18_ind_16, p1_add_outs_c_18_ind_16, p1_add_outs_s_18_ind_17, p1_add_outs_c_18_ind_17, p1_add_outs_s_18_ind_18, p1_add_outs_c_18_ind_18, p1_add_outs_s_18_ind_19, p1_add_outs_c_18_ind_19, p1_add_outs_s_18_ind_20, p1_add_outs_c_18_ind_20, p1_add_outs_s_18_ind_21, p1_add_outs_c_18_ind_21, p2_add_outs_s_18_ind_22, p2_add_outs_c_18_ind_22, p2_add_outs_s_18_ind_23, p2_add_outs_c_18_ind_23, p3_add_outs_s_18_ind_24, p3_add_outs_c_18_ind_24, p1_add_outs_s_19_ind_16, p1_add_outs_c_19_ind_16, p1_add_outs_s_19_ind_17, p1_add_outs_c_19_ind_17, p1_add_outs_s_19_ind_18, p1_add_outs_c_19_ind_18, p1_add_outs_s_19_ind_19, p1_add_outs_c_19_ind_19, p1_add_outs_s_19_ind_20, p1_add_outs_c_19_ind_20, p2_add_outs_s_19_ind_21, p2_add_outs_c_19_ind_21, p2_add_outs_s_19_ind_22, p2_add_outs_c_19_ind_22, p2_add_outs_s_19_ind_23, p2_add_outs_c_19_ind_23, p3_add_outs_s_19_ind_24, p3_add_outs_c_19_ind_24, p1_add_outs_s_20_ind_13, p1_add_outs_c_20_ind_13, p1_add_outs_s_20_ind_14, p1_add_outs_c_20_ind_14, p1_add_outs_s_20_ind_15, p1_add_outs_c_20_ind_15, p1_add_outs_s_20_ind_16, p1_add_outs_c_20_ind_16, p1_add_outs_s_20_ind_17, p1_add_outs_c_20_ind_17, p2_add_outs_s_20_ind_18, p2_add_outs_c_20_ind_18, p2_add_outs_s_20_ind_19, p2_add_outs_c_20_ind_19, p3_add_outs_s_20_ind_20, p3_add_outs_c_20_ind_20, p1_add_outs_s_21_ind_9, p1_add_outs_c_21_ind_9, p1_add_outs_s_21_ind_10, p1_add_outs_c_21_ind_10, p1_add_outs_s_21_ind_11, p1_add_outs_c_21_ind_11, p1_add_outs_s_21_ind_12, p1_add_outs_c_21_ind_12, p1_add_outs_s_21_ind_13, p1_add_outs_c_21_ind_13, p2_add_outs_s_21_ind_14, p2_add_outs_c_21_ind_14, p2_add_outs_s_21_ind_15, p2_add_outs_c_21_ind_15, p3_add_outs_s_21_ind_16, p3_add_outs_c_21_ind_16, p1_add_outs_s_22_ind_6, p1_add_outs_c_22_ind_6, p1_add_outs_s_22_ind_7, p1_add_outs_c_22_ind_7, p1_add_outs_s_22_ind_8, p1_add_outs_c_22_ind_8, p1_add_outs_s_22_ind_9, p1_add_outs_c_22_ind_9, p2_add_outs_s_22_ind_10, p2_add_outs_c_22_ind_10, p3_add_outs_s_22_ind_11, p3_add_outs_c_22_ind_11, p3_add_outs_s_22_ind_12, p3_add_outs_c_22_ind_12, p1_add_outs_s_23_ind_4, p1_add_outs_c_23_ind_4, p1_add_outs_s_23_ind_5, p1_add_outs_c_23_ind_5, p1_add_outs_s_23_ind_6, p1_add_outs_c_23_ind_6, p2_add_outs_s_23_ind_7, p2_add_outs_c_23_ind_7, p3_add_outs_s_23_ind_8, p3_add_outs_c_23_ind_8, p1_add_outs_s_24_ind_3, p1_add_outs_c_24_ind_3, p1_add_outs_s_24_ind_4, p1_add_outs_c_24_ind_4, p2_add_outs_s_24_ind_5, p2_add_outs_c_24_ind_5, p3_add_outs_s_24_ind_6, p3_add_outs_c_24_ind_6, p1_add_outs_s_25_ind_3, p1_add_outs_c_25_ind_3, p3_add_outs_s_25_ind_4, p3_add_outs_c_25_ind_4, p2_add_outs_s_26_ind_1, p2_add_outs_c_26_ind_1, p3_add_outs_s_26_ind_2, p3_add_outs_c_26_ind_2, p2_add_outs_s_27_ind_0, p2_add_outs_c_27_ind_0, p3_add_outs_s_27_ind_1, p3_add_outs_c_27_ind_1, p1_add_outs_s_0_ind_1, p2_add_outs_s_0_ind_1, p3_add_outs_s_0_ind_1, p4_add_outs_s_0_ind_1, p1_add_outs_s_1_ind_2, p2_add_outs_s_1_ind_2, p3_add_outs_s_1_ind_2, p4_add_outs_s_1_ind_2, p2_add_outs_s_2_ind_2, p3_add_outs_s_2_ind_2, p4_add_outs_s_2_ind_2, p2_add_outs_s_3_ind_4, p3_add_outs_s_3_ind_4, p4_add_outs_s_3_ind_4, p2_add_outs_s_4_ind_8, p3_add_outs_s_4_ind_8, p4_add_outs_s_4_ind_8, p3_add_outs_s_5_ind_12, p4_add_outs_s_5_ind_12, p3_add_outs_s_6_ind_14, p4_add_outs_s_6_ind_14, p3_add_outs_s_7_ind_14, p4_add_outs_s_7_ind_14, p3_add_outs_s_8_ind_18, p4_add_outs_s_8_ind_18, p3_add_outs_s_9_ind_22, p4_add_outs_s_9_ind_22, p3_add_outs_s_10_ind_26, p4_add_outs_s_10_ind_26, p4_add_outs_s_11_ind_30, p4_add_outs_s_12_ind_30, p4_add_outs_s_13_ind_30, p4_add_outs_s_14_ind_32, p4_add_outs_s_15_ind_32, p4_add_outs_s_16_ind_30, p4_add_outs_s_17_ind_26, p4_add_outs_s_18_ind_24, p4_add_outs_s_19_ind_24, p4_add_outs_s_20_ind_20, p4_add_outs_s_21_ind_16, p4_add_outs_s_22_ind_12, p4_add_outs_s_23_ind_8, p4_add_outs_s_24_ind_6, p4_add_outs_s_25_ind_4, p4_add_outs_s_26_ind_2, p4_add_outs_s_27_ind_1, p1_add_outs_c_26_ind_0, p1__1db1_, p1_add_outs_s_26_ind_0, p1_add_outs_c_25_ind_2, p1_add_outs_s_3_ind_3, p1_add_outs_s_3_ind_2, p1_add_outs_s_2_ind_1, p1_add_outs_c_1_ind_1, p1_add_outs_c_1_ind_2, p1_add_outs_s_5_ind_9, p1_add_outs_c_3_ind_3, p1_add_outs_s_4_ind_5, p1_add_outs_s_4_ind_6, p1_add_outs_s_6_ind_9, p1_add_outs_c_4_ind_6, p1_add_outs_s_5_ind_7, p1_add_outs_s_5_ind_8, p1_add_outs_s_7_ind_9, p1_add_outs_s_6_ind_8, p1_add_outs_s_6_ind_7, p1_add_outs_c_5_ind_9, p1_add_outs_s_7_ind_8, p1_add_outs_c_6_ind_9, p1_add_outs_s_6_ind_6, p1_add_outs_s_6_ind_5, p1_add_outs_c_5_ind_8, p1_add_outs_s_8_ind_12, p1_add_outs_s_7_ind_6, p1_add_outs_s_7_ind_5, p1_add_outs_s_7_ind_7, p1_add_outs_s_9_ind_14, p1_add_outs_c_8_ind_12, p1_add_outs_c_7_ind_8, p1_add_outs_s_8_ind_8, p1_add_outs_s_8_ind_10, p1_add_outs_s_9_ind_15, p1_add_outs_c_7_ind_9, p1_add_outs_s_8_ind_9, p1_add_outs_s_8_ind_11, p1_add_outs_s_11_ind_20, p1_add_outs_s_11_ind_19, p1_add_outs_s_11_ind_21, p1_add_outs_c_10_ind_17, p1_add_outs_s_11_ind_17, p1_add_outs_c_10_ind_18, p1_add_outs_s_11_ind_18, p1_add_outs_s_10_ind_14, p1_add_outs_s_10_ind_13, p1_add_outs_s_10_ind_15, p1_add_outs_s_10_ind_12, p1_add_outs_s_10_ind_11, p1_add_outs_c_9_ind_14, p1_add_outs_s_10_ind_17, p1_add_outs_s_10_ind_18, p1_add_outs_s_9_ind_12, p1_add_outs_s_9_ind_11, p1_add_outs_s_9_ind_13, p1_add_outs_c_9_ind_15, p1_add_outs_s_10_ind_16, p1_add_outs_s_9_ind_9, p1_add_outs_s_9_ind_10, p1_add_outs_c_8_ind_11, p1_add_outs_s_12_ind_17, p1_add_outs_c_11_ind_21, p1_add_outs_s_11_ind_15, p1_add_outs_s_11_ind_14, p1_add_outs_s_11_ind_16, p1_add_outs_c_11_ind_19, p1_add_outs_s_12_ind_16, p1_add_outs_c_11_ind_20, p1_add_outs_s_12_ind_19, p1_add_outs_s_12_ind_18, p1_add_outs_s_12_ind_20, p1_add_outs_s_13_ind_19, p1_add_outs_s_13_ind_18, p1_add_outs_s_13_ind_20, p1_add_outs_s_15_ind_21, p1_add_outs_c_13_ind_18, p1_add_outs_s_14_ind_18, p1_add_outs_c_13_ind_19, p1_add_outs_s_13_ind_17, p1_add_outs_c_12_ind_20, p1_add_outs_s_12_ind_14, p1_add_outs_c_11_ind_18, p1_add_outs_s_12_ind_15, p1_add_outs_s_15_ind_19, p1_add_outs_s_15_ind_20, p1_add_outs_s_14_ind_16, p1_add_outs_s_14_ind_15, p1_add_outs_s_14_ind_17, p1_add_outs_s_14_ind_21, p1_add_outs_s_14_ind_20, p1_add_outs_c_12_ind_18, p1_add_outs_s_13_ind_16, p1_add_outs_c_12_ind_19, p1_add_outs_s_14_ind_19, p1_add_outs_c_13_ind_20, p1_add_outs_s_13_ind_14, p1_add_outs_c_12_ind_17, p1_add_outs_s_13_ind_15, p1_add_outs_s_15_ind_18, p1_add_outs_c_14_ind_21, p1_add_outs_s_14_ind_14, p1_add_outs_s_14_ind_13, p1_add_outs_c_13_ind_17, p1_add_outs_s_15_ind_17, p1_add_outs_s_15_ind_16, p1_add_outs_c_14_ind_20, p1_add_outs_s_17_ind_16, p1_add_outs_s_17_ind_15, p1_add_outs_c_15_ind_19, p1_add_outs_s_16_ind_15, p1_add_outs_c_15_ind_20, p1_add_outs_s_17_ind_14, p1_add_outs_s_17_ind_13, p1_add_outs_s_16_ind_13, p1_add_outs_c_15_ind_18, p1_add_outs_s_16_ind_14, p1_add_outs_s_16_ind_18, p1_add_outs_s_16_ind_17, p1_add_outs_s_16_ind_19, p1_add_outs_s_16_ind_16, p1_add_outs_c_15_ind_21, p1_add_outs_c_14_ind_19, p1_add_outs_s_15_ind_14, p1_add_outs_s_15_ind_15, p1_add_outs_s_19_ind_15, p1_add_outs_c_17_ind_15, p1_add_outs_s_18_ind_12, p1_add_outs_c_17_ind_16, p1_add_outs_c_16_ind_18, p1_add_outs_c_16_ind_17, p1_add_outs_c_16_ind_19, p1_add_outs_s_18_ind_13, p1_add_outs_s_18_ind_14, p1_add_outs_s_17_ind_11, p1_add_outs_c_16_ind_16, p1_add_outs_s_17_ind_12, p1_add_outs_s_20_ind_11, p1_add_outs_s_20_ind_12, p1_add_outs_c_18_ind_13, p1_add_outs_s_19_ind_9, p1_add_outs_s_19_ind_11, p1_add_outs_c_19_ind_15, p1_add_outs_c_19_ind_14, p1_add_outs_s_20_ind_10, p1_add_outs_s_19_ind_14, p1_add_outs_s_18_ind_9, p1_add_outs_s_18_ind_8, p1_add_outs_c_17_ind_13, p1_add_outs_s_18_ind_10, p1_add_outs_c_17_ind_14, p1_add_outs_s_18_ind_11, p1_add_outs_c_18_ind_14, p1_add_outs_s_19_ind_12, p1_add_outs_s_19_ind_13, p1_add_outs_s_21_ind_7, p1_add_outs_s_21_ind_8, p1_add_outs_s_20_ind_8, p1_add_outs_c_19_ind_13, p1_add_outs_s_20_ind_9, p1_add_outs_s_23_ind_3, p1_add_outs_c_21_ind_8, p1_add_outs_s_22_ind_4, p1_add_outs_s_22_ind_5, p1_add_outs_s_22_ind_3, p1_add_outs_c_21_ind_6, p1_add_outs_c_21_ind_7, p1_add_outs_s_21_ind_5, p1_add_outs_s_21_ind_4, p1_add_outs_c_20_ind_10, p1_add_outs_c_20_ind_11, p1_add_outs_s_21_ind_6, p1_add_outs_c_20_ind_12, p1_add_outs_s_25_ind_2, p1_add_outs_s_24_ind_2, p1_add_outs_c_23_ind_2, p1_add_outs_s_24_ind_1, p1_add_outs_c_23_ind_3, p1_add_outs_s_23_ind_2, p1_add_outs_c_22_ind_4, p1_add_outs_c_22_ind_5, p2_add_outs_c_26_ind_0, p2__1db1_, p2_add_outs_s_26_ind_0, p2_add_outs_c_25_ind_2, p2_add_outs_c_25_ind_3, p2_add_outs_s_25_ind_3, p2_add_outs_s_21_ind_12, p2_add_outs_c_20_ind_17, p2_add_outs_s_21_ind_13, p2_add_outs_s_15_ind_28, p2_add_outs_s_11_ind_27, p2_add_outs_c_7_ind_13, p2_add_outs_s_8_ind_15, p2_add_outs_s_8_ind_16, p2_add_outs_s_7_ind_13, p2_add_outs_c_6_ind_13, p2_add_outs_s_6_ind_13, p2_add_outs_s_5_ind_11, p2_add_outs_c_4_ind_8, p2_add_outs_c_8_ind_16, p2_add_outs_s_9_ind_19, p2_add_outs_s_9_ind_20, p2_add_outs_s_10_ind_23, p2_add_outs_c_9_ind_20, p2_add_outs_s_10_ind_24, p2_add_outs_s_12_ind_26, p2_add_outs_s_12_ind_25, p2_add_outs_c_10_ind_24, p2_add_outs_c_10_ind_23, p2_add_outs_s_11_ind_26, p2_add_outs_s_14_ind_28, p2_add_outs_s_14_ind_27, p2_add_outs_c_12_ind_25, p2_add_outs_s_13_ind_24, p2_add_outs_c_12_ind_26, p2_add_outs_s_14_ind_26, p2_add_outs_c_13_ind_25, p2_add_outs_c_13_ind_26, p2_add_outs_s_13_ind_26, p2_add_outs_s_13_ind_25, p2_add_outs_c_11_ind_26, p2_add_outs_s_12_ind_24, p2_add_outs_c_11_ind_27, p2_add_outs_c_14_ind_28, p2_add_outs_s_15_ind_26, p2_add_outs_s_15_ind_27, p2_add_outs_s_18_ind_21, p2_add_outs_s_18_ind_20, p2_add_outs_c_17_ind_22, p2_add_outs_c_16_ind_25, p2_add_outs_s_17_ind_20, p2_add_outs_s_17_ind_21, p2_add_outs_s_17_ind_22, p2_add_outs_c_15_ind_28, p2_add_outs_s_16_ind_24, p2_add_outs_s_16_ind_25, p2_add_outs_s_16_ind_23, p2_add_outs_s_16_ind_22, p2_add_outs_c_15_ind_27, p2_add_outs_s_19_ind_20, p2_add_outs_c_18_ind_21, p2_add_outs_s_19_ind_19, p2_add_outs_s_19_ind_18, p2_add_outs_c_18_ind_20, p2_add_outs_s_20_ind_16, p2_add_outs_c_19_ind_20, p2_add_outs_s_20_ind_17, p2_add_outs_s_23_ind_6, p2_add_outs_c_22_ind_9, p2_add_outs_c_21_ind_13, p2_add_outs_s_22_ind_8, p2_add_outs_s_22_ind_9, p2_add_outs_s_24_ind_4, p2_add_outs_c_23_ind_5, p2_add_outs_c_23_ind_6, p3_add_outs_s_27_ind_0, p3_add_outs_s_26_ind_1, p3_add_outs_c_24_ind_5, p3_add_outs_s_25_ind_3, p3_add_outs_c_23_ind_7, p3_add_outs_s_24_ind_5, p3_add_outs_s_23_ind_7, p3_add_outs_s_22_ind_10, p3_add_outs_c_21_ind_14, p3_add_outs_c_21_ind_15, p3_add_outs_s_21_ind_15, p3_add_outs_c_19_ind_23, p3_add_outs_s_20_ind_19, p3_add_outs_s_19_ind_23, p3_add_outs_s_18_ind_23, p3_add_outs_c_17_ind_25, p3_add_outs_s_17_ind_25, p3_add_outs_s_16_ind_28, p3_add_outs_c_15_ind_30, p3_add_outs_c_15_ind_31, p3_add_outs_s_15_ind_31, p3_add_outs_s_14_ind_31, p3_add_outs_c_13_ind_29, p3_add_outs_s_13_ind_29, p3_add_outs_c_12_ind_29, p3_add_outs_s_12_ind_29, p3_add_outs_c_10_ind_26, p3_add_outs_s_11_ind_29;

//==================================================================
// Submodules (Generated)
//==================================================================
FA Normal_Adder_0_0 ( .x(bot1[1][0]), .y(bot1[0][0]), .z(neg_bot2[0][0]), .s(add_outs_s_0[0]), .c(add_outs_c_0[0]) );
HA Normal_Adder_0_1 ( .x(add_outs_s_0[0]), .y(neg_bot2[1][0]), .s(add_outs_s_0[1]), .c(add_outs_c_0[1]) );
FA Normal_Adder_1_0 ( .x(bot1[1][1]), .y(bot1[0][1]), .z(neg_bot2[0][1]), .s(add_outs_s_1[0]), .c(add_outs_c_1[0]) );
FA Normal_Adder_1_1 ( .x({1'b1}), .y(neg_bot2[1][1]), .z(add_outs_c_0[0]), .s(add_outs_s_1[1]), .c(add_outs_c_1[1]) );
FA Normal_Adder_1_2 ( .x(add_outs_c_0[1]), .y(add_outs_s_1[0]), .z(add_outs_s_1[1]), .s(add_outs_s_1[2]), .c(add_outs_c_1[2]) );
FA Normal_Adder_2_0 ( .x(bot1[1][2]), .y(bot1[0][2]), .z(neg_bot2[0][2]), .s(add_outs_s_2[0]), .c(add_outs_c_2[0]) );
FA Normal_Adder_2_1 ( .x(add_outs_c_1[0]), .y(neg_bot2[1][2]), .z(add_outs_s_2[0]), .s(add_outs_s_2[1]), .c(add_outs_c_2[1]) );
FA Normal_Adder_2_2 ( .x(p1_add_outs_s_2_ind_1), .y(p1_add_outs_c_1_ind_1), .z(p1_add_outs_c_1_ind_2), .s(p1_add_outs_s_2_ind_2), .c(p1_add_outs_c_2_ind_2) );
FA Normal_Adder_3_0 ( .x(bot1[0][3]), .y(bot1[0][0]), .z(bot1[1][0]), .s(add_outs_s_3[0]), .c(add_outs_c_3[0]) );
FA Normal_Adder_3_1 ( .x(neg_bot2[0][0]), .y(bot1[1][3]), .z(neg_bot2[0][3]), .s(add_outs_s_3[1]), .c(add_outs_c_3[1]) );
FA Normal_Adder_3_2 ( .x(neg_bot2[1][3]), .y(neg_bot2[1][0]), .z(add_outs_c_2[0]), .s(add_outs_s_3[2]), .c(add_outs_c_3[2]) );
FA Normal_Adder_3_3 ( .x(add_outs_s_3[1]), .y(add_outs_s_3[0]), .z(add_outs_c_2[1]), .s(add_outs_s_3[3]), .c(add_outs_c_3[3]) );
FA Normal_Adder_3_4 ( .x(p1_add_outs_s_3_ind_3), .y(p1_add_outs_s_3_ind_2), .z(p1_add_outs_c_2_ind_2), .s(p1_add_outs_s_3_ind_4), .c(p1_add_outs_c_3_ind_4) );
FA Normal_Adder_4_0 ( .x(bot1[0][1]), .y(bot1[0][0]), .z(bot1[0][4]), .s(add_outs_s_4[0]), .c(add_outs_c_4[0]) );
FA Normal_Adder_4_1 ( .x(bot1[1][1]), .y(bot1[1][0]), .z(bot1[1][4]), .s(add_outs_s_4[1]), .c(add_outs_c_4[1]) );
FA Normal_Adder_4_2 ( .x(neg_bot2[0][1]), .y(neg_bot2[0][0]), .z(neg_bot2[0][4]), .s(add_outs_s_4[2]), .c(add_outs_c_4[2]) );
FA Normal_Adder_4_3 ( .x(neg_bot2[1][1]), .y(neg_bot2[1][0]), .z(neg_bot2[1][4]), .s(add_outs_s_4[3]), .c(add_outs_c_4[3]) );
FA Normal_Adder_4_4 ( .x(add_outs_c_3[0]), .y({1'b1}), .z(add_outs_c_3[1]), .s(add_outs_s_4[4]), .c(add_outs_c_4[4]) );
FA Normal_Adder_4_5 ( .x(add_outs_s_4[1]), .y(add_outs_s_4[0]), .z(add_outs_s_4[2]), .s(add_outs_s_4[5]), .c(add_outs_c_4[5]) );
FA Normal_Adder_4_6 ( .x(add_outs_c_3[2]), .y(add_outs_s_4[3]), .z(add_outs_s_4[4]), .s(add_outs_s_4[6]), .c(add_outs_c_4[6]) );
FA Normal_Adder_4_7 ( .x(p1_add_outs_c_3_ind_3), .y(p1_add_outs_s_4_ind_5), .z(p1_add_outs_s_4_ind_6), .s(p1_add_outs_s_4_ind_7), .c(p1_add_outs_c_4_ind_7) );
HA Normal_Adder_4_8 ( .x(p1_add_outs_s_4_ind_7), .y(p1_add_outs_c_3_ind_4), .s(p1_add_outs_s_4_ind_8), .c(p1_add_outs_c_4_ind_8) );
FA Normal_Adder_5_0 ( .x(bot1[0][1]), .y(bot1[0][0]), .z(bot1[0][2]), .s(add_outs_s_5[0]), .c(add_outs_c_5[0]) );
FA Normal_Adder_5_1 ( .x(bot1[1][0]), .y(bot1[0][5]), .z(bot1[1][1]), .s(add_outs_s_5[1]), .c(add_outs_c_5[1]) );
FA Normal_Adder_5_2 ( .x(bot1[1][5]), .y(bot1[1][2]), .z(neg_bot2[0][0]), .s(add_outs_s_5[2]), .c(add_outs_c_5[2]) );
FA Normal_Adder_5_3 ( .x(neg_bot2[0][2]), .y(neg_bot2[0][1]), .z(neg_bot2[0][5]), .s(add_outs_s_5[3]), .c(add_outs_c_5[3]) );
FA Normal_Adder_5_4 ( .x(neg_bot2[1][1]), .y(neg_bot2[1][0]), .z(neg_bot2[1][2]), .s(add_outs_s_5[4]), .c(add_outs_c_5[4]) );
FA Normal_Adder_5_5 ( .x({1'b1}), .y(neg_bot2[1][5]), .z(add_outs_c_4[0]), .s(add_outs_s_5[5]), .c(add_outs_c_5[5]) );
FA Normal_Adder_5_6 ( .x(add_outs_c_4[2]), .y(add_outs_c_4[1]), .z(add_outs_c_4[3]), .s(add_outs_s_5[6]), .c(add_outs_c_5[6]) );
FA Normal_Adder_5_7 ( .x(add_outs_s_5[1]), .y(add_outs_s_5[0]), .z(add_outs_s_5[2]), .s(add_outs_s_5[7]), .c(add_outs_c_5[7]) );
FA Normal_Adder_5_8 ( .x(add_outs_s_5[4]), .y(add_outs_s_5[3]), .z(add_outs_c_4[4]), .s(add_outs_s_5[8]), .c(add_outs_c_5[8]) );
FA Normal_Adder_5_9 ( .x(add_outs_s_5[5]), .y(add_outs_c_4[5]), .z(add_outs_s_5[6]), .s(add_outs_s_5[9]), .c(add_outs_c_5[9]) );
FA Normal_Adder_5_10 ( .x(p1_add_outs_c_4_ind_6), .y(p1_add_outs_s_5_ind_7), .z(p1_add_outs_s_5_ind_8), .s(p1_add_outs_s_5_ind_10), .c(p1_add_outs_c_5_ind_10) );
FA Normal_Adder_5_11 ( .x(p1_add_outs_c_4_ind_7), .y(p1_add_outs_s_5_ind_9), .z(p1_add_outs_s_5_ind_10), .s(p1_add_outs_s_5_ind_11), .c(p1_add_outs_c_5_ind_11) );
HA Normal_Adder_5_12 ( .x(p2_add_outs_s_5_ind_11), .y(p2_add_outs_c_4_ind_8), .s(p2_add_outs_s_5_ind_12), .c(p2_add_outs_c_5_ind_12) );
FA Normal_Adder_6_0 ( .x(bot1[0][2]), .y(bot1[0][1]), .z(bot1[0][3]), .s(add_outs_s_6[0]), .c(add_outs_c_6[0]) );
FA Normal_Adder_6_1 ( .x(bot1[1][1]), .y(bot1[0][6]), .z(bot1[1][2]), .s(add_outs_s_6[1]), .c(add_outs_c_6[1]) );
FA Normal_Adder_6_2 ( .x(bot1[1][6]), .y(bot1[1][3]), .z(neg_bot2[0][1]), .s(add_outs_s_6[2]), .c(add_outs_c_6[2]) );
FA Normal_Adder_6_3 ( .x(neg_bot2[0][3]), .y(neg_bot2[0][2]), .z(neg_bot2[0][6]), .s(add_outs_s_6[3]), .c(add_outs_c_6[3]) );
FA Normal_Adder_6_4 ( .x(neg_bot2[1][2]), .y(neg_bot2[1][1]), .z(neg_bot2[1][3]), .s(add_outs_s_6[4]), .c(add_outs_c_6[4]) );
FA Normal_Adder_6_5 ( .x({1'b1}), .y(neg_bot2[1][6]), .z(add_outs_c_5[0]), .s(add_outs_s_6[5]), .c(add_outs_c_6[5]) );
FA Normal_Adder_6_6 ( .x(add_outs_c_5[2]), .y(add_outs_c_5[1]), .z(add_outs_c_5[3]), .s(add_outs_s_6[6]), .c(add_outs_c_6[6]) );
FA Normal_Adder_6_7 ( .x(add_outs_s_6[0]), .y(add_outs_c_5[4]), .z(add_outs_s_6[1]), .s(add_outs_s_6[7]), .c(add_outs_c_6[7]) );
FA Normal_Adder_6_8 ( .x(add_outs_s_6[3]), .y(add_outs_s_6[2]), .z(add_outs_s_6[4]), .s(add_outs_s_6[8]), .c(add_outs_c_6[8]) );
FA Normal_Adder_6_9 ( .x(add_outs_c_5[6]), .y(add_outs_c_5[5]), .z(add_outs_c_5[7]), .s(add_outs_s_6[9]), .c(add_outs_c_6[9]) );
FA Normal_Adder_6_10 ( .x(p1_add_outs_s_6_ind_6), .y(p1_add_outs_s_6_ind_5), .z(p1_add_outs_c_5_ind_8), .s(p1_add_outs_s_6_ind_10), .c(p1_add_outs_c_6_ind_10) );
FA Normal_Adder_6_11 ( .x(p1_add_outs_s_6_ind_8), .y(p1_add_outs_s_6_ind_7), .z(p1_add_outs_c_5_ind_9), .s(p1_add_outs_s_6_ind_11), .c(p1_add_outs_c_6_ind_11) );
FA Normal_Adder_6_12 ( .x(p1_add_outs_c_5_ind_10), .y(p1_add_outs_s_6_ind_9), .z(p1_add_outs_s_6_ind_10), .s(p1_add_outs_s_6_ind_12), .c(p1_add_outs_c_6_ind_12) );
FA Normal_Adder_6_13 ( .x(p1_add_outs_c_5_ind_11), .y(p1_add_outs_s_6_ind_11), .z(p1_add_outs_s_6_ind_12), .s(p1_add_outs_s_6_ind_13), .c(p1_add_outs_c_6_ind_13) );
HA Normal_Adder_6_14 ( .x(p2_add_outs_s_6_ind_13), .y(p2_add_outs_c_5_ind_12), .s(p2_add_outs_s_6_ind_14), .c(p2_add_outs_c_6_ind_14) );
FA Normal_Adder_7_0 ( .x(bot1[0][3]), .y(bot1[0][2]), .z(bot1[0][4]), .s(add_outs_s_7[0]), .c(add_outs_c_7[0]) );
FA Normal_Adder_7_1 ( .x(bot1[1][2]), .y(bot1[0][7]), .z(bot1[1][3]), .s(add_outs_s_7[1]), .c(add_outs_c_7[1]) );
FA Normal_Adder_7_2 ( .x(bot1[1][7]), .y(bot1[1][4]), .z(neg_bot2[0][2]), .s(add_outs_s_7[2]), .c(add_outs_c_7[2]) );
FA Normal_Adder_7_3 ( .x(neg_bot2[0][4]), .y(neg_bot2[0][3]), .z(neg_bot2[0][7]), .s(add_outs_s_7[3]), .c(add_outs_c_7[3]) );
FA Normal_Adder_7_4 ( .x(neg_bot2[1][3]), .y(neg_bot2[1][2]), .z(neg_bot2[1][4]), .s(add_outs_s_7[4]), .c(add_outs_c_7[4]) );
FA Normal_Adder_7_5 ( .x(add_outs_c_6[0]), .y(neg_bot2[1][7]), .z(add_outs_c_6[1]), .s(add_outs_s_7[5]), .c(add_outs_c_7[5]) );
FA Normal_Adder_7_6 ( .x(add_outs_c_6[3]), .y(add_outs_c_6[2]), .z(add_outs_c_6[4]), .s(add_outs_s_7[6]), .c(add_outs_c_7[6]) );
FA Normal_Adder_7_7 ( .x(add_outs_s_7[1]), .y(add_outs_s_7[0]), .z(add_outs_s_7[2]), .s(add_outs_s_7[7]), .c(add_outs_c_7[7]) );
FA Normal_Adder_7_8 ( .x(add_outs_s_7[4]), .y(add_outs_s_7[3]), .z(add_outs_c_6[5]), .s(add_outs_s_7[8]), .c(add_outs_c_7[8]) );
FA Normal_Adder_7_9 ( .x(add_outs_c_6[7]), .y(add_outs_c_6[6]), .z(add_outs_c_6[8]), .s(add_outs_s_7[9]), .c(add_outs_c_7[9]) );
FA Normal_Adder_7_10 ( .x(p1_add_outs_s_7_ind_6), .y(p1_add_outs_s_7_ind_5), .z(p1_add_outs_s_7_ind_7), .s(p1_add_outs_s_7_ind_10), .c(p1_add_outs_c_7_ind_10) );
FA Normal_Adder_7_11 ( .x(p1_add_outs_s_7_ind_8), .y(p1_add_outs_c_6_ind_9), .z(p1_add_outs_c_6_ind_10), .s(p1_add_outs_s_7_ind_11), .c(p1_add_outs_c_7_ind_11) );
FA Normal_Adder_7_12 ( .x(p1_add_outs_c_6_ind_11), .y(p1_add_outs_s_7_ind_9), .z(p1_add_outs_s_7_ind_10), .s(p1_add_outs_s_7_ind_12), .c(p1_add_outs_c_7_ind_12) );
FA Normal_Adder_7_13 ( .x(p1_add_outs_s_7_ind_11), .y(p1_add_outs_c_6_ind_12), .z(p1_add_outs_s_7_ind_12), .s(p1_add_outs_s_7_ind_13), .c(p1_add_outs_c_7_ind_13) );
FA Normal_Adder_7_14 ( .x(p2_add_outs_s_7_ind_13), .y(p2_add_outs_c_6_ind_13), .z(p2_add_outs_c_6_ind_14), .s(p2_add_outs_s_7_ind_14), .c(p2_add_outs_c_7_ind_14) );
FA Normal_Adder_8_0 ( .x(bot1[0][3]), .y(bot1[0][0]), .z(bot1[0][4]), .s(add_outs_s_8[0]), .c(add_outs_c_8[0]) );
FA Normal_Adder_8_1 ( .x(bot1[0][8]), .y(bot1[0][5]), .z(bot1[1][0]), .s(add_outs_s_8[1]), .c(add_outs_c_8[1]) );
FA Normal_Adder_8_2 ( .x(bot1[1][4]), .y(bot1[1][3]), .z(bot1[1][5]), .s(add_outs_s_8[2]), .c(add_outs_c_8[2]) );
FA Normal_Adder_8_3 ( .x(mid1[0]), .y(bot1[1][8]), .z(neg_bot2[0][0]), .s(add_outs_s_8[3]), .c(add_outs_c_8[3]) );
FA Normal_Adder_8_4 ( .x(neg_bot2[0][4]), .y(neg_bot2[0][3]), .z(neg_bot2[0][5]), .s(add_outs_s_8[4]), .c(add_outs_c_8[4]) );
FA Normal_Adder_8_5 ( .x(neg_bot2[1][0]), .y(neg_bot2[0][8]), .z(neg_bot2[1][3]), .s(add_outs_s_8[5]), .c(add_outs_c_8[5]) );
FA Normal_Adder_8_6 ( .x(neg_bot2[1][5]), .y(neg_bot2[1][4]), .z(neg_bot2[1][8]), .s(add_outs_s_8[6]), .c(add_outs_c_8[6]) );
FA Normal_Adder_8_7 ( .x({1'b1}), .y(neg_mid2[0]), .z(add_outs_c_7[0]), .s(add_outs_s_8[7]), .c(add_outs_c_8[7]) );
FA Normal_Adder_8_8 ( .x(add_outs_c_7[2]), .y(add_outs_c_7[1]), .z(add_outs_c_7[3]), .s(add_outs_s_8[8]), .c(add_outs_c_8[8]) );
FA Normal_Adder_8_9 ( .x(add_outs_s_8[0]), .y(add_outs_c_7[4]), .z(add_outs_s_8[1]), .s(add_outs_s_8[9]), .c(add_outs_c_8[9]) );
FA Normal_Adder_8_10 ( .x(add_outs_s_8[3]), .y(add_outs_s_8[2]), .z(add_outs_s_8[4]), .s(add_outs_s_8[10]), .c(add_outs_c_8[10]) );
FA Normal_Adder_8_11 ( .x(add_outs_s_8[6]), .y(add_outs_s_8[5]), .z(add_outs_c_7[5]), .s(add_outs_s_8[11]), .c(add_outs_c_8[11]) );
FA Normal_Adder_8_12 ( .x(add_outs_c_7[7]), .y(add_outs_c_7[6]), .z(add_outs_s_8[7]), .s(add_outs_s_8[12]), .c(add_outs_c_8[12]) );
FA Normal_Adder_8_13 ( .x(p1_add_outs_c_7_ind_8), .y(p1_add_outs_s_8_ind_8), .z(p1_add_outs_s_8_ind_10), .s(p1_add_outs_s_8_ind_13), .c(p1_add_outs_c_8_ind_13) );
FA Normal_Adder_8_14 ( .x(p1_add_outs_c_7_ind_9), .y(p1_add_outs_s_8_ind_9), .z(p1_add_outs_s_8_ind_11), .s(p1_add_outs_s_8_ind_14), .c(p1_add_outs_c_8_ind_14) );
FA Normal_Adder_8_15 ( .x(p1_add_outs_s_8_ind_12), .y(p1_add_outs_c_7_ind_10), .z(p1_add_outs_s_8_ind_13), .s(p1_add_outs_s_8_ind_15), .c(p1_add_outs_c_8_ind_15) );
FA Normal_Adder_8_16 ( .x(p1_add_outs_s_8_ind_14), .y(p1_add_outs_c_7_ind_11), .z(p1_add_outs_c_7_ind_12), .s(p1_add_outs_s_8_ind_16), .c(p1_add_outs_c_8_ind_16) );
FA Normal_Adder_8_17 ( .x(p2_add_outs_c_7_ind_13), .y(p2_add_outs_s_8_ind_15), .z(p2_add_outs_s_8_ind_16), .s(p2_add_outs_s_8_ind_17), .c(p2_add_outs_c_8_ind_17) );
HA Normal_Adder_8_18 ( .x(p2_add_outs_c_7_ind_14), .y(p2_add_outs_s_8_ind_17), .s(p2_add_outs_s_8_ind_18), .c(p2_add_outs_c_8_ind_18) );
FA Normal_Adder_9_0 ( .x(bot1[0][1]), .y(bot1[0][0]), .z(bot1[0][4]), .s(add_outs_s_9[0]), .c(add_outs_c_9[0]) );
FA Normal_Adder_9_1 ( .x(bot1[0][6]), .y(bot1[0][5]), .z(bot1[0][9]), .s(add_outs_s_9[1]), .c(add_outs_c_9[1]) );
FA Normal_Adder_9_2 ( .x(bot1[1][1]), .y(bot1[1][0]), .z(bot1[1][4]), .s(add_outs_s_9[2]), .c(add_outs_c_9[2]) );
FA Normal_Adder_9_3 ( .x(bot1[1][6]), .y(bot1[1][5]), .z(bot1[1][9]), .s(add_outs_s_9[3]), .c(add_outs_c_9[3]) );
FA Normal_Adder_9_4 ( .x(mid1[1]), .y(mid1[0]), .z(neg_bot2[0][0]), .s(add_outs_s_9[4]), .c(add_outs_c_9[4]) );
FA Normal_Adder_9_5 ( .x(neg_bot2[0][4]), .y(neg_bot2[0][1]), .z(neg_bot2[0][5]), .s(add_outs_s_9[5]), .c(add_outs_c_9[5]) );
FA Normal_Adder_9_6 ( .x(neg_bot2[0][9]), .y(neg_bot2[0][6]), .z(neg_bot2[1][0]), .s(add_outs_s_9[6]), .c(add_outs_c_9[6]) );
FA Normal_Adder_9_7 ( .x(neg_bot2[1][4]), .y(neg_bot2[1][1]), .z(neg_bot2[1][5]), .s(add_outs_s_9[7]), .c(add_outs_c_9[7]) );
FA Normal_Adder_9_8 ( .x(neg_bot2[1][9]), .y(neg_bot2[1][6]), .z(neg_mid2[0]), .s(add_outs_s_9[8]), .c(add_outs_c_9[8]) );
FA Normal_Adder_9_9 ( .x(add_outs_c_8[0]), .y(neg_mid2[1]), .z(add_outs_c_8[1]), .s(add_outs_s_9[9]), .c(add_outs_c_9[9]) );
FA Normal_Adder_9_10 ( .x(add_outs_c_8[3]), .y(add_outs_c_8[2]), .z(add_outs_c_8[4]), .s(add_outs_s_9[10]), .c(add_outs_c_9[10]) );
FA Normal_Adder_9_11 ( .x(add_outs_c_8[6]), .y(add_outs_c_8[5]), .z(add_outs_s_9[0]), .s(add_outs_s_9[11]), .c(add_outs_c_9[11]) );
FA Normal_Adder_9_12 ( .x(add_outs_s_9[2]), .y(add_outs_s_9[1]), .z(add_outs_s_9[3]), .s(add_outs_s_9[12]), .c(add_outs_c_9[12]) );
FA Normal_Adder_9_13 ( .x(add_outs_s_9[5]), .y(add_outs_s_9[4]), .z(add_outs_s_9[6]), .s(add_outs_s_9[13]), .c(add_outs_c_9[13]) );
FA Normal_Adder_9_14 ( .x(add_outs_s_9[8]), .y(add_outs_s_9[7]), .z(add_outs_c_8[7]), .s(add_outs_s_9[14]), .c(add_outs_c_9[14]) );
FA Normal_Adder_9_15 ( .x(add_outs_c_8[10]), .y(add_outs_c_8[8]), .z(add_outs_c_8[9]), .s(add_outs_s_9[15]), .c(add_outs_c_9[15]) );
FA Normal_Adder_9_16 ( .x(p1_add_outs_s_9_ind_9), .y(p1_add_outs_s_9_ind_10), .z(p1_add_outs_c_8_ind_11), .s(p1_add_outs_s_9_ind_16), .c(p1_add_outs_c_9_ind_16) );
FA Normal_Adder_9_17 ( .x(p1_add_outs_s_9_ind_12), .y(p1_add_outs_s_9_ind_11), .z(p1_add_outs_s_9_ind_13), .s(p1_add_outs_s_9_ind_17), .c(p1_add_outs_c_9_ind_17) );
FA Normal_Adder_9_18 ( .x(p1_add_outs_s_9_ind_14), .y(p1_add_outs_c_8_ind_12), .z(p1_add_outs_c_8_ind_13), .s(p1_add_outs_s_9_ind_18), .c(p1_add_outs_c_9_ind_18) );
FA Normal_Adder_9_19 ( .x(p1_add_outs_c_8_ind_14), .y(p1_add_outs_s_9_ind_15), .z(p1_add_outs_s_9_ind_16), .s(p1_add_outs_s_9_ind_19), .c(p1_add_outs_c_9_ind_19) );
FA Normal_Adder_9_20 ( .x(p1_add_outs_c_8_ind_15), .y(p1_add_outs_s_9_ind_17), .z(p1_add_outs_s_9_ind_18), .s(p1_add_outs_s_9_ind_20), .c(p1_add_outs_c_9_ind_20) );
FA Normal_Adder_9_21 ( .x(p2_add_outs_c_8_ind_16), .y(p2_add_outs_s_9_ind_19), .z(p2_add_outs_s_9_ind_20), .s(p2_add_outs_s_9_ind_21), .c(p2_add_outs_c_9_ind_21) );
FA Normal_Adder_9_22 ( .x(p2_add_outs_s_9_ind_21), .y(p2_add_outs_c_8_ind_17), .z(p2_add_outs_c_8_ind_18), .s(p2_add_outs_s_9_ind_22), .c(p2_add_outs_c_9_ind_22) );
FA Normal_Adder_10_0 ( .x(bot1[0][10]), .y(bot1[0][0]), .z(bot1[0][1]), .s(add_outs_s_10[0]), .c(add_outs_c_10[0]) );
FA Normal_Adder_10_1 ( .x(bot1[0][5]), .y(bot1[0][2]), .z(bot1[0][6]), .s(add_outs_s_10[1]), .c(add_outs_c_10[1]) );
FA Normal_Adder_10_2 ( .x(bot1[1][0]), .y(bot1[0][7]), .z(bot1[1][10]), .s(add_outs_s_10[2]), .c(add_outs_c_10[2]) );
FA Normal_Adder_10_3 ( .x(bot1[1][2]), .y(bot1[1][1]), .z(bot1[1][5]), .s(add_outs_s_10[3]), .c(add_outs_c_10[3]) );
FA Normal_Adder_10_4 ( .x(bot1[1][7]), .y(bot1[1][6]), .z(mid1[1]), .s(add_outs_s_10[4]), .c(add_outs_c_10[4]) );
FA Normal_Adder_10_5 ( .x(neg_bot2[0][0]), .y(mid1[2]), .z(neg_bot2[0][10]), .s(add_outs_s_10[5]), .c(add_outs_c_10[5]) );
FA Normal_Adder_10_6 ( .x(neg_bot2[0][2]), .y(neg_bot2[0][1]), .z(neg_bot2[0][5]), .s(add_outs_s_10[6]), .c(add_outs_c_10[6]) );
FA Normal_Adder_10_7 ( .x(neg_bot2[0][7]), .y(neg_bot2[0][6]), .z(neg_bot2[1][0]), .s(add_outs_s_10[7]), .c(add_outs_c_10[7]) );
FA Normal_Adder_10_8 ( .x(neg_bot2[1][1]), .y(neg_bot2[1][10]), .z(neg_bot2[1][2]), .s(add_outs_s_10[8]), .c(add_outs_c_10[8]) );
FA Normal_Adder_10_9 ( .x(neg_bot2[1][6]), .y(neg_bot2[1][5]), .z(neg_bot2[1][7]), .s(add_outs_s_10[9]), .c(add_outs_c_10[9]) );
FA Normal_Adder_10_10 ( .x(neg_mid2[2]), .y(neg_mid2[1]), .z(add_outs_c_9[0]), .s(add_outs_s_10[10]), .c(add_outs_c_10[10]) );
FA Normal_Adder_10_11 ( .x(add_outs_c_9[2]), .y(add_outs_c_9[1]), .z(add_outs_c_9[3]), .s(add_outs_s_10[11]), .c(add_outs_c_10[11]) );
FA Normal_Adder_10_12 ( .x(add_outs_c_9[5]), .y(add_outs_c_9[4]), .z(add_outs_c_9[6]), .s(add_outs_s_10[12]), .c(add_outs_c_10[12]) );
FA Normal_Adder_10_13 ( .x(add_outs_c_9[8]), .y(add_outs_c_9[7]), .z(add_outs_s_10[0]), .s(add_outs_s_10[13]), .c(add_outs_c_10[13]) );
FA Normal_Adder_10_14 ( .x(add_outs_s_10[2]), .y(add_outs_s_10[1]), .z(add_outs_s_10[3]), .s(add_outs_s_10[14]), .c(add_outs_c_10[14]) );
FA Normal_Adder_10_15 ( .x(add_outs_s_10[5]), .y(add_outs_s_10[4]), .z(add_outs_s_10[6]), .s(add_outs_s_10[15]), .c(add_outs_c_10[15]) );
FA Normal_Adder_10_16 ( .x(add_outs_s_10[8]), .y(add_outs_s_10[7]), .z(add_outs_s_10[9]), .s(add_outs_s_10[16]), .c(add_outs_c_10[16]) );
FA Normal_Adder_10_17 ( .x(add_outs_c_9[9]), .y(add_outs_c_9[10]), .z(add_outs_c_9[11]), .s(add_outs_s_10[17]), .c(add_outs_c_10[17]) );
FA Normal_Adder_10_18 ( .x(add_outs_c_9[13]), .y(add_outs_c_9[12]), .z(add_outs_s_10[10]), .s(add_outs_s_10[18]), .c(add_outs_c_10[18]) );
FA Normal_Adder_10_19 ( .x(p1_add_outs_s_10_ind_12), .y(p1_add_outs_s_10_ind_11), .z(p1_add_outs_c_9_ind_14), .s(p1_add_outs_s_10_ind_19), .c(p1_add_outs_c_10_ind_19) );
FA Normal_Adder_10_20 ( .x(p1_add_outs_s_10_ind_14), .y(p1_add_outs_s_10_ind_13), .z(p1_add_outs_s_10_ind_15), .s(p1_add_outs_s_10_ind_20), .c(p1_add_outs_c_10_ind_20) );
FA Normal_Adder_10_21 ( .x(p1_add_outs_c_9_ind_15), .y(p1_add_outs_s_10_ind_16), .z(p1_add_outs_c_9_ind_16), .s(p1_add_outs_s_10_ind_21), .c(p1_add_outs_c_10_ind_21) );
FA Normal_Adder_10_22 ( .x(p1_add_outs_s_10_ind_17), .y(p1_add_outs_c_9_ind_17), .z(p1_add_outs_s_10_ind_18), .s(p1_add_outs_s_10_ind_22), .c(p1_add_outs_c_10_ind_22) );
FA Normal_Adder_10_23 ( .x(p1_add_outs_s_10_ind_20), .y(p1_add_outs_s_10_ind_19), .z(p1_add_outs_c_9_ind_18), .s(p1_add_outs_s_10_ind_23), .c(p1_add_outs_c_10_ind_23) );
FA Normal_Adder_10_24 ( .x(p1_add_outs_s_10_ind_21), .y(p1_add_outs_c_9_ind_19), .z(p1_add_outs_s_10_ind_22), .s(p1_add_outs_s_10_ind_24), .c(p1_add_outs_c_10_ind_24) );
FA Normal_Adder_10_25 ( .x(p2_add_outs_s_10_ind_23), .y(p2_add_outs_c_9_ind_20), .z(p2_add_outs_s_10_ind_24), .s(p2_add_outs_s_10_ind_25), .c(p2_add_outs_c_10_ind_25) );
FA Normal_Adder_10_26 ( .x(p2_add_outs_s_10_ind_25), .y(p2_add_outs_c_9_ind_21), .z(p2_add_outs_c_9_ind_22), .s(p2_add_outs_s_10_ind_26), .c(p2_add_outs_c_10_ind_26) );
FA Normal_Adder_11_0 ( .x(bot1[0][1]), .y(bot1[0][11]), .z(bot1[0][2]), .s(add_outs_s_11[0]), .c(add_outs_c_11[0]) );
FA Normal_Adder_11_1 ( .x(bot1[0][6]), .y(bot1[0][3]), .z(bot1[0][7]), .s(add_outs_s_11[1]), .c(add_outs_c_11[1]) );
FA Normal_Adder_11_2 ( .x(bot1[1][11]), .y(bot1[0][8]), .z(bot1[1][1]), .s(add_outs_s_11[2]), .c(add_outs_c_11[2]) );
FA Normal_Adder_11_3 ( .x(bot1[1][3]), .y(bot1[1][2]), .z(bot1[1][6]), .s(add_outs_s_11[3]), .c(add_outs_c_11[3]) );
FA Normal_Adder_11_4 ( .x(bot1[1][8]), .y(bot1[1][7]), .z(mid1[0]), .s(add_outs_s_11[4]), .c(add_outs_c_11[4]) );
FA Normal_Adder_11_5 ( .x(mid1[3]), .y(mid1[2]), .z(neg_bot2[0][11]), .s(add_outs_s_11[5]), .c(add_outs_c_11[5]) );
FA Normal_Adder_11_6 ( .x(neg_bot2[0][2]), .y(neg_bot2[0][1]), .z(neg_bot2[0][3]), .s(add_outs_s_11[6]), .c(add_outs_c_11[6]) );
FA Normal_Adder_11_7 ( .x(neg_bot2[0][7]), .y(neg_bot2[0][6]), .z(neg_bot2[0][8]), .s(add_outs_s_11[7]), .c(add_outs_c_11[7]) );
FA Normal_Adder_11_8 ( .x(neg_bot2[1][1]), .y(neg_bot2[1][11]), .z(neg_bot2[1][2]), .s(add_outs_s_11[8]), .c(add_outs_c_11[8]) );
FA Normal_Adder_11_9 ( .x(neg_bot2[1][6]), .y(neg_bot2[1][3]), .z(neg_bot2[1][7]), .s(add_outs_s_11[9]), .c(add_outs_c_11[9]) );
FA Normal_Adder_11_10 ( .x(neg_mid2[0]), .y(neg_bot2[1][8]), .z(neg_mid2[2]), .s(add_outs_s_11[10]), .c(add_outs_c_11[10]) );
FA Normal_Adder_11_11 ( .x({1'b1}), .y(neg_mid2[3]), .z(add_outs_c_10[0]), .s(add_outs_s_11[11]), .c(add_outs_c_11[11]) );
FA Normal_Adder_11_12 ( .x(add_outs_c_10[2]), .y(add_outs_c_10[1]), .z(add_outs_c_10[3]), .s(add_outs_s_11[12]), .c(add_outs_c_11[12]) );
FA Normal_Adder_11_13 ( .x(add_outs_c_10[5]), .y(add_outs_c_10[4]), .z(add_outs_c_10[6]), .s(add_outs_s_11[13]), .c(add_outs_c_11[13]) );
FA Normal_Adder_11_14 ( .x(add_outs_c_10[8]), .y(add_outs_c_10[7]), .z(add_outs_c_10[9]), .s(add_outs_s_11[14]), .c(add_outs_c_11[14]) );
FA Normal_Adder_11_15 ( .x(add_outs_s_11[10]), .y(add_outs_s_11[0]), .z(add_outs_s_11[1]), .s(add_outs_s_11[15]), .c(add_outs_c_11[15]) );
FA Normal_Adder_11_16 ( .x(add_outs_s_11[3]), .y(add_outs_s_11[2]), .z(add_outs_s_11[4]), .s(add_outs_s_11[16]), .c(add_outs_c_11[16]) );
FA Normal_Adder_11_17 ( .x(add_outs_s_11[6]), .y(add_outs_s_11[5]), .z(add_outs_s_11[7]), .s(add_outs_s_11[17]), .c(add_outs_c_11[17]) );
FA Normal_Adder_11_18 ( .x(add_outs_s_11[9]), .y(add_outs_s_11[8]), .z(add_outs_c_10[10]), .s(add_outs_s_11[18]), .c(add_outs_c_11[18]) );
FA Normal_Adder_11_19 ( .x(add_outs_c_10[12]), .y(add_outs_c_10[11]), .z(add_outs_c_10[13]), .s(add_outs_s_11[19]), .c(add_outs_c_11[19]) );
FA Normal_Adder_11_20 ( .x(add_outs_c_10[15]), .y(add_outs_c_10[14]), .z(add_outs_c_10[16]), .s(add_outs_s_11[20]), .c(add_outs_c_11[20]) );
FA Normal_Adder_11_21 ( .x(add_outs_s_11[12]), .y(add_outs_s_11[11]), .z(add_outs_s_11[13]), .s(add_outs_s_11[21]), .c(add_outs_c_11[21]) );
FA Normal_Adder_11_22 ( .x(p1_add_outs_s_11_ind_15), .y(p1_add_outs_s_11_ind_14), .z(p1_add_outs_s_11_ind_16), .s(p1_add_outs_s_11_ind_22), .c(p1_add_outs_c_11_ind_22) );
FA Normal_Adder_11_23 ( .x(p1_add_outs_c_10_ind_17), .y(p1_add_outs_s_11_ind_17), .z(p1_add_outs_c_10_ind_18), .s(p1_add_outs_s_11_ind_23), .c(p1_add_outs_c_11_ind_23) );
FA Normal_Adder_11_24 ( .x(p1_add_outs_c_10_ind_19), .y(p1_add_outs_s_11_ind_18), .z(p1_add_outs_c_10_ind_20), .s(p1_add_outs_s_11_ind_24), .c(p1_add_outs_c_11_ind_24) );
FA Normal_Adder_11_25 ( .x(p1_add_outs_s_11_ind_20), .y(p1_add_outs_s_11_ind_19), .z(p1_add_outs_s_11_ind_21), .s(p1_add_outs_s_11_ind_25), .c(p1_add_outs_c_11_ind_25) );
FA Normal_Adder_11_26 ( .x(p1_add_outs_c_10_ind_21), .y(p1_add_outs_s_11_ind_22), .z(p1_add_outs_c_10_ind_22), .s(p1_add_outs_s_11_ind_26), .c(p1_add_outs_c_11_ind_26) );
FA Normal_Adder_11_27 ( .x(p1_add_outs_s_11_ind_24), .y(p1_add_outs_s_11_ind_23), .z(p1_add_outs_s_11_ind_25), .s(p1_add_outs_s_11_ind_27), .c(p1_add_outs_c_11_ind_27) );
FA Normal_Adder_11_28 ( .x(p2_add_outs_c_10_ind_24), .y(p2_add_outs_c_10_ind_23), .z(p2_add_outs_s_11_ind_26), .s(p2_add_outs_s_11_ind_28), .c(p2_add_outs_c_11_ind_28) );
FA Normal_Adder_11_29 ( .x(p2_add_outs_c_10_ind_25), .y(p2_add_outs_s_11_ind_27), .z(p2_add_outs_s_11_ind_28), .s(p2_add_outs_s_11_ind_29), .c(p2_add_outs_c_11_ind_29) );
HA Normal_Adder_11_30 ( .x(p3_add_outs_c_10_ind_26), .y(p3_add_outs_s_11_ind_29), .s(p3_add_outs_s_11_ind_30), .c(p3_add_outs_c_11_ind_30) );
FA Normal_Adder_12_0 ( .x(bot1[0][3]), .y(bot1[0][2]), .z(bot1[0][4]), .s(add_outs_s_12[0]), .c(add_outs_c_12[0]) );
FA Normal_Adder_12_1 ( .x(bot1[0][8]), .y(bot1[0][7]), .z(bot1[0][9]), .s(add_outs_s_12[1]), .c(add_outs_c_12[1]) );
FA Normal_Adder_12_2 ( .x(bot1[1][3]), .y(bot1[1][2]), .z(bot1[1][4]), .s(add_outs_s_12[2]), .c(add_outs_c_12[2]) );
FA Normal_Adder_12_3 ( .x(bot1[1][8]), .y(bot1[1][7]), .z(bot1[1][9]), .s(add_outs_s_12[3]), .c(add_outs_c_12[3]) );
FA Normal_Adder_12_4 ( .x(mid1[3]), .y(mid1[1]), .z(mid1[4]), .s(add_outs_s_12[4]), .c(add_outs_c_12[4]) );
FA Normal_Adder_12_5 ( .x(neg_bot2[0][3]), .y(neg_bot2[0][2]), .z(neg_bot2[0][4]), .s(add_outs_s_12[5]), .c(add_outs_c_12[5]) );
FA Normal_Adder_12_6 ( .x(neg_bot2[0][8]), .y(neg_bot2[0][7]), .z(neg_bot2[0][9]), .s(add_outs_s_12[6]), .c(add_outs_c_12[6]) );
FA Normal_Adder_12_7 ( .x(neg_bot2[1][3]), .y(neg_bot2[1][2]), .z(neg_bot2[1][4]), .s(add_outs_s_12[7]), .c(add_outs_c_12[7]) );
FA Normal_Adder_12_8 ( .x(neg_bot2[1][8]), .y(neg_bot2[1][7]), .z(neg_bot2[1][9]), .s(add_outs_s_12[8]), .c(add_outs_c_12[8]) );
FA Normal_Adder_12_9 ( .x(neg_mid2[3]), .y(neg_mid2[1]), .z(neg_mid2[4]), .s(add_outs_s_12[9]), .c(add_outs_c_12[9]) );
FA Normal_Adder_12_10 ( .x(add_outs_c_11[0]), .y({1'b1}), .z(add_outs_c_11[10]), .s(add_outs_s_12[10]), .c(add_outs_c_12[10]) );
FA Normal_Adder_12_11 ( .x(add_outs_c_11[2]), .y(add_outs_c_11[1]), .z(add_outs_c_11[3]), .s(add_outs_s_12[11]), .c(add_outs_c_12[11]) );
FA Normal_Adder_12_12 ( .x(add_outs_c_11[5]), .y(add_outs_c_11[4]), .z(add_outs_c_11[6]), .s(add_outs_s_12[12]), .c(add_outs_c_12[12]) );
FA Normal_Adder_12_13 ( .x(add_outs_c_11[8]), .y(add_outs_c_11[7]), .z(add_outs_c_11[9]), .s(add_outs_s_12[13]), .c(add_outs_c_12[13]) );
FA Normal_Adder_12_14 ( .x(add_outs_s_12[1]), .y(add_outs_s_12[0]), .z(add_outs_s_12[2]), .s(add_outs_s_12[14]), .c(add_outs_c_12[14]) );
FA Normal_Adder_12_15 ( .x(add_outs_s_12[4]), .y(add_outs_s_12[3]), .z(add_outs_s_12[5]), .s(add_outs_s_12[15]), .c(add_outs_c_12[15]) );
FA Normal_Adder_12_16 ( .x(add_outs_s_12[7]), .y(add_outs_s_12[6]), .z(add_outs_s_12[8]), .s(add_outs_s_12[16]), .c(add_outs_c_12[16]) );
FA Normal_Adder_12_17 ( .x(add_outs_c_11[11]), .y(add_outs_s_12[9]), .z(add_outs_c_11[12]), .s(add_outs_s_12[17]), .c(add_outs_c_12[17]) );
FA Normal_Adder_12_18 ( .x(add_outs_c_11[14]), .y(add_outs_c_11[13]), .z(add_outs_c_11[15]), .s(add_outs_s_12[18]), .c(add_outs_c_12[18]) );
FA Normal_Adder_12_19 ( .x(add_outs_c_11[17]), .y(add_outs_c_11[16]), .z(add_outs_s_12[10]), .s(add_outs_s_12[19]), .c(add_outs_c_12[19]) );
FA Normal_Adder_12_20 ( .x(add_outs_s_12[12]), .y(add_outs_s_12[11]), .z(add_outs_s_12[13]), .s(add_outs_s_12[20]), .c(add_outs_c_12[20]) );
FA Normal_Adder_12_21 ( .x(p1_add_outs_s_12_ind_14), .y(p1_add_outs_c_11_ind_18), .z(p1_add_outs_s_12_ind_15), .s(p1_add_outs_s_12_ind_21), .c(p1_add_outs_c_12_ind_21) );
FA Normal_Adder_12_22 ( .x(p1_add_outs_c_11_ind_19), .y(p1_add_outs_s_12_ind_16), .z(p1_add_outs_c_11_ind_20), .s(p1_add_outs_s_12_ind_22), .c(p1_add_outs_c_12_ind_22) );
FA Normal_Adder_12_23 ( .x(p1_add_outs_s_12_ind_17), .y(p1_add_outs_c_11_ind_21), .z(p1_add_outs_c_11_ind_22), .s(p1_add_outs_s_12_ind_23), .c(p1_add_outs_c_12_ind_23) );
FA Normal_Adder_12_24 ( .x(p1_add_outs_s_12_ind_19), .y(p1_add_outs_s_12_ind_18), .z(p1_add_outs_s_12_ind_20), .s(p1_add_outs_s_12_ind_24), .c(p1_add_outs_c_12_ind_24) );
FA Normal_Adder_12_25 ( .x(p1_add_outs_s_12_ind_21), .y(p1_add_outs_c_11_ind_23), .z(p1_add_outs_c_11_ind_24), .s(p1_add_outs_s_12_ind_25), .c(p1_add_outs_c_12_ind_25) );
FA Normal_Adder_12_26 ( .x(p1_add_outs_s_12_ind_22), .y(p1_add_outs_c_11_ind_25), .z(p1_add_outs_s_12_ind_23), .s(p1_add_outs_s_12_ind_26), .c(p1_add_outs_c_12_ind_26) );
FA Normal_Adder_12_27 ( .x(p2_add_outs_c_11_ind_26), .y(p2_add_outs_s_12_ind_24), .z(p2_add_outs_c_11_ind_27), .s(p2_add_outs_s_12_ind_27), .c(p2_add_outs_c_12_ind_27) );
FA Normal_Adder_12_28 ( .x(p2_add_outs_s_12_ind_26), .y(p2_add_outs_s_12_ind_25), .z(p2_add_outs_c_11_ind_28), .s(p2_add_outs_s_12_ind_28), .c(p2_add_outs_c_12_ind_28) );
FA Normal_Adder_12_29 ( .x(p2_add_outs_c_11_ind_29), .y(p2_add_outs_s_12_ind_27), .z(p2_add_outs_s_12_ind_28), .s(p2_add_outs_s_12_ind_29), .c(p2_add_outs_c_12_ind_29) );
HA Normal_Adder_12_30 ( .x(p3_add_outs_c_11_ind_30), .y(p3_add_outs_s_12_ind_29), .s(p3_add_outs_s_12_ind_30), .c(p3_add_outs_c_12_ind_30) );
FA Normal_Adder_13_0 ( .x(bot1[0][3]), .y(bot1[0][10]), .z(bot1[0][4]), .s(add_outs_s_13[0]), .c(add_outs_c_13[0]) );
FA Normal_Adder_13_1 ( .x(bot1[0][8]), .y(bot1[0][5]), .z(bot1[0][9]), .s(add_outs_s_13[1]), .c(add_outs_c_13[1]) );
FA Normal_Adder_13_2 ( .x(bot1[1][3]), .y(bot1[1][10]), .z(bot1[1][4]), .s(add_outs_s_13[2]), .c(add_outs_c_13[2]) );
FA Normal_Adder_13_3 ( .x(bot1[1][8]), .y(bot1[1][5]), .z(bot1[1][9]), .s(add_outs_s_13[3]), .c(add_outs_c_13[3]) );
FA Normal_Adder_13_4 ( .x(mid1[2]), .y(mid1[0]), .z(mid1[4]), .s(add_outs_s_13[4]), .c(add_outs_c_13[4]) );
FA Normal_Adder_13_5 ( .x(neg_bot2[0][10]), .y(mid1[5]), .z(neg_bot2[0][3]), .s(add_outs_s_13[5]), .c(add_outs_c_13[5]) );
FA Normal_Adder_13_6 ( .x(neg_bot2[0][5]), .y(neg_bot2[0][4]), .z(neg_bot2[0][8]), .s(add_outs_s_13[6]), .c(add_outs_c_13[6]) );
FA Normal_Adder_13_7 ( .x(neg_bot2[1][10]), .y(neg_bot2[0][9]), .z(neg_bot2[1][3]), .s(add_outs_s_13[7]), .c(add_outs_c_13[7]) );
FA Normal_Adder_13_8 ( .x(neg_bot2[1][5]), .y(neg_bot2[1][4]), .z(neg_bot2[1][8]), .s(add_outs_s_13[8]), .c(add_outs_c_13[8]) );
FA Normal_Adder_13_9 ( .x(neg_mid2[0]), .y(neg_bot2[1][9]), .z(neg_mid2[2]), .s(add_outs_s_13[9]), .c(add_outs_c_13[9]) );
FA Normal_Adder_13_10 ( .x(neg_mid2[5]), .y(neg_mid2[4]), .z(add_outs_c_12[0]), .s(add_outs_s_13[10]), .c(add_outs_c_13[10]) );
FA Normal_Adder_13_11 ( .x(add_outs_c_12[2]), .y(add_outs_c_12[1]), .z(add_outs_c_12[3]), .s(add_outs_s_13[11]), .c(add_outs_c_13[11]) );
FA Normal_Adder_13_12 ( .x(add_outs_c_12[5]), .y(add_outs_c_12[4]), .z(add_outs_c_12[6]), .s(add_outs_s_13[12]), .c(add_outs_c_13[12]) );
FA Normal_Adder_13_13 ( .x(add_outs_c_12[8]), .y(add_outs_c_12[7]), .z(add_outs_c_12[9]), .s(add_outs_s_13[13]), .c(add_outs_c_13[13]) );
FA Normal_Adder_13_14 ( .x(add_outs_s_13[1]), .y(add_outs_s_13[0]), .z(add_outs_s_13[2]), .s(add_outs_s_13[14]), .c(add_outs_c_13[14]) );
FA Normal_Adder_13_15 ( .x(add_outs_s_13[4]), .y(add_outs_s_13[3]), .z(add_outs_s_13[5]), .s(add_outs_s_13[15]), .c(add_outs_c_13[15]) );
FA Normal_Adder_13_16 ( .x(add_outs_s_13[7]), .y(add_outs_s_13[6]), .z(add_outs_s_13[8]), .s(add_outs_s_13[16]), .c(add_outs_c_13[16]) );
FA Normal_Adder_13_17 ( .x(add_outs_c_12[10]), .y(add_outs_s_13[9]), .z(add_outs_c_12[11]), .s(add_outs_s_13[17]), .c(add_outs_c_13[17]) );
FA Normal_Adder_13_18 ( .x(add_outs_c_12[13]), .y(add_outs_c_12[12]), .z(add_outs_c_12[14]), .s(add_outs_s_13[18]), .c(add_outs_c_13[18]) );
FA Normal_Adder_13_19 ( .x(add_outs_c_12[16]), .y(add_outs_c_12[15]), .z(add_outs_s_13[10]), .s(add_outs_s_13[19]), .c(add_outs_c_13[19]) );
FA Normal_Adder_13_20 ( .x(add_outs_s_13[12]), .y(add_outs_s_13[11]), .z(add_outs_s_13[13]), .s(add_outs_s_13[20]), .c(add_outs_c_13[20]) );
FA Normal_Adder_13_21 ( .x(p1_add_outs_s_13_ind_14), .y(p1_add_outs_c_12_ind_17), .z(p1_add_outs_s_13_ind_15), .s(p1_add_outs_s_13_ind_21), .c(p1_add_outs_c_13_ind_21) );
FA Normal_Adder_13_22 ( .x(p1_add_outs_c_12_ind_18), .y(p1_add_outs_s_13_ind_16), .z(p1_add_outs_c_12_ind_19), .s(p1_add_outs_s_13_ind_22), .c(p1_add_outs_c_13_ind_22) );
FA Normal_Adder_13_23 ( .x(p1_add_outs_s_13_ind_17), .y(p1_add_outs_c_12_ind_20), .z(p1_add_outs_c_12_ind_21), .s(p1_add_outs_s_13_ind_23), .c(p1_add_outs_c_13_ind_23) );
FA Normal_Adder_13_24 ( .x(p1_add_outs_s_13_ind_19), .y(p1_add_outs_s_13_ind_18), .z(p1_add_outs_s_13_ind_20), .s(p1_add_outs_s_13_ind_24), .c(p1_add_outs_c_13_ind_24) );
FA Normal_Adder_13_25 ( .x(p1_add_outs_s_13_ind_21), .y(p1_add_outs_c_12_ind_22), .z(p1_add_outs_c_12_ind_23), .s(p1_add_outs_s_13_ind_25), .c(p1_add_outs_c_13_ind_25) );
FA Normal_Adder_13_26 ( .x(p1_add_outs_s_13_ind_22), .y(p1_add_outs_c_12_ind_24), .z(p1_add_outs_s_13_ind_23), .s(p1_add_outs_s_13_ind_26), .c(p1_add_outs_c_13_ind_26) );
FA Normal_Adder_13_27 ( .x(p2_add_outs_c_12_ind_25), .y(p2_add_outs_s_13_ind_24), .z(p2_add_outs_c_12_ind_26), .s(p2_add_outs_s_13_ind_27), .c(p2_add_outs_c_13_ind_27) );
FA Normal_Adder_13_28 ( .x(p2_add_outs_s_13_ind_26), .y(p2_add_outs_s_13_ind_25), .z(p2_add_outs_c_12_ind_27), .s(p2_add_outs_s_13_ind_28), .c(p2_add_outs_c_13_ind_28) );
FA Normal_Adder_13_29 ( .x(p2_add_outs_c_12_ind_28), .y(p2_add_outs_s_13_ind_27), .z(p2_add_outs_s_13_ind_28), .s(p2_add_outs_s_13_ind_29), .c(p2_add_outs_c_13_ind_29) );
FA Normal_Adder_13_30 ( .x(p3_add_outs_s_13_ind_29), .y(p3_add_outs_c_12_ind_29), .z(p3_add_outs_c_12_ind_30), .s(p3_add_outs_s_13_ind_30), .c(p3_add_outs_c_13_ind_30) );
FA Normal_Adder_14_0 ( .x(bot1[0][11]), .y(bot1[0][10]), .z(bot1[0][4]), .s(add_outs_s_14[0]), .c(add_outs_c_14[0]) );
FA Normal_Adder_14_1 ( .x(bot1[0][6]), .y(bot1[0][5]), .z(bot1[0][9]), .s(add_outs_s_14[1]), .c(add_outs_c_14[1]) );
FA Normal_Adder_14_2 ( .x(bot1[1][11]), .y(bot1[1][10]), .z(bot1[1][4]), .s(add_outs_s_14[2]), .c(add_outs_c_14[2]) );
FA Normal_Adder_14_3 ( .x(bot1[1][6]), .y(bot1[1][5]), .z(bot1[1][9]), .s(add_outs_s_14[3]), .c(add_outs_c_14[3]) );
FA Normal_Adder_14_4 ( .x(mid1[3]), .y(mid1[1]), .z(mid1[5]), .s(add_outs_s_14[4]), .c(add_outs_c_14[4]) );
FA Normal_Adder_14_5 ( .x(neg_bot2[0][10]), .y(mid1[6]), .z(neg_bot2[0][11]), .s(add_outs_s_14[5]), .c(add_outs_c_14[5]) );
FA Normal_Adder_14_6 ( .x(neg_bot2[0][5]), .y(neg_bot2[0][4]), .z(neg_bot2[0][6]), .s(add_outs_s_14[6]), .c(add_outs_c_14[6]) );
FA Normal_Adder_14_7 ( .x(neg_bot2[1][10]), .y(neg_bot2[0][9]), .z(neg_bot2[1][11]), .s(add_outs_s_14[7]), .c(add_outs_c_14[7]) );
FA Normal_Adder_14_8 ( .x(neg_bot2[1][5]), .y(neg_bot2[1][4]), .z(neg_bot2[1][6]), .s(add_outs_s_14[8]), .c(add_outs_c_14[8]) );
FA Normal_Adder_14_9 ( .x(neg_mid2[1]), .y(neg_bot2[1][9]), .z(neg_mid2[3]), .s(add_outs_s_14[9]), .c(add_outs_c_14[9]) );
FA Normal_Adder_14_10 ( .x(neg_mid2[6]), .y(neg_mid2[5]), .z(tops[0][0]), .s(add_outs_s_14[10]), .c(add_outs_c_14[10]) );
FA Normal_Adder_14_11 ( .x(tops[2][0]), .y(tops[1][0]), .z(tops[3][0]), .s(add_outs_s_14[11]), .c(add_outs_c_14[11]) );
FA Normal_Adder_14_12 ( .x(add_outs_c_13[1]), .y(add_outs_c_13[0]), .z(add_outs_c_13[2]), .s(add_outs_s_14[12]), .c(add_outs_c_14[12]) );
FA Normal_Adder_14_13 ( .x(add_outs_c_13[4]), .y(add_outs_c_13[3]), .z(add_outs_c_13[5]), .s(add_outs_s_14[13]), .c(add_outs_c_14[13]) );
FA Normal_Adder_14_14 ( .x(add_outs_c_13[7]), .y(add_outs_c_13[6]), .z(add_outs_c_13[8]), .s(add_outs_s_14[14]), .c(add_outs_c_14[14]) );
FA Normal_Adder_14_15 ( .x(add_outs_s_14[0]), .y(add_outs_c_13[9]), .z(add_outs_s_14[10]), .s(add_outs_s_14[15]), .c(add_outs_c_14[15]) );
FA Normal_Adder_14_16 ( .x(add_outs_s_14[1]), .y(add_outs_s_14[11]), .z(add_outs_s_14[2]), .s(add_outs_s_14[16]), .c(add_outs_c_14[16]) );
FA Normal_Adder_14_17 ( .x(add_outs_s_14[4]), .y(add_outs_s_14[3]), .z(add_outs_s_14[5]), .s(add_outs_s_14[17]), .c(add_outs_c_14[17]) );
FA Normal_Adder_14_18 ( .x(add_outs_s_14[7]), .y(add_outs_s_14[6]), .z(add_outs_s_14[8]), .s(add_outs_s_14[18]), .c(add_outs_c_14[18]) );
FA Normal_Adder_14_19 ( .x(add_outs_c_13[10]), .y(add_outs_s_14[9]), .z(add_outs_c_13[11]), .s(add_outs_s_14[19]), .c(add_outs_c_14[19]) );
FA Normal_Adder_14_20 ( .x(add_outs_c_13[13]), .y(add_outs_c_13[12]), .z(add_outs_c_13[14]), .s(add_outs_s_14[20]), .c(add_outs_c_14[20]) );
FA Normal_Adder_14_21 ( .x(add_outs_c_13[16]), .y(add_outs_c_13[15]), .z(add_outs_s_14[12]), .s(add_outs_s_14[21]), .c(add_outs_c_14[21]) );
FA Normal_Adder_14_22 ( .x(p1_add_outs_s_14_ind_14), .y(p1_add_outs_s_14_ind_13), .z(p1_add_outs_c_13_ind_17), .s(p1_add_outs_s_14_ind_22), .c(p1_add_outs_c_14_ind_22) );
FA Normal_Adder_14_23 ( .x(p1_add_outs_s_14_ind_16), .y(p1_add_outs_s_14_ind_15), .z(p1_add_outs_s_14_ind_17), .s(p1_add_outs_s_14_ind_23), .c(p1_add_outs_c_14_ind_23) );
FA Normal_Adder_14_24 ( .x(p1_add_outs_c_13_ind_18), .y(p1_add_outs_s_14_ind_18), .z(p1_add_outs_c_13_ind_19), .s(p1_add_outs_s_14_ind_24), .c(p1_add_outs_c_14_ind_24) );
FA Normal_Adder_14_25 ( .x(p1_add_outs_s_14_ind_19), .y(p1_add_outs_c_13_ind_20), .z(p1_add_outs_c_13_ind_21), .s(p1_add_outs_s_14_ind_25), .c(p1_add_outs_c_14_ind_25) );
FA Normal_Adder_14_26 ( .x(p1_add_outs_s_14_ind_21), .y(p1_add_outs_s_14_ind_20), .z(p1_add_outs_c_13_ind_22), .s(p1_add_outs_s_14_ind_26), .c(p1_add_outs_c_14_ind_26) );
FA Normal_Adder_14_27 ( .x(p1_add_outs_s_14_ind_23), .y(p1_add_outs_s_14_ind_22), .z(p1_add_outs_c_13_ind_23), .s(p1_add_outs_s_14_ind_27), .c(p1_add_outs_c_14_ind_27) );
FA Normal_Adder_14_28 ( .x(p1_add_outs_s_14_ind_24), .y(p1_add_outs_c_13_ind_24), .z(p1_add_outs_s_14_ind_25), .s(p1_add_outs_s_14_ind_28), .c(p1_add_outs_c_14_ind_28) );
FA Normal_Adder_14_29 ( .x(p2_add_outs_s_14_ind_26), .y(p2_add_outs_c_13_ind_25), .z(p2_add_outs_c_13_ind_26), .s(p2_add_outs_s_14_ind_29), .c(p2_add_outs_c_14_ind_29) );
FA Normal_Adder_14_30 ( .x(p2_add_outs_s_14_ind_28), .y(p2_add_outs_s_14_ind_27), .z(p2_add_outs_c_13_ind_27), .s(p2_add_outs_s_14_ind_30), .c(p2_add_outs_c_14_ind_30) );
FA Normal_Adder_14_31 ( .x(p2_add_outs_c_13_ind_28), .y(p2_add_outs_s_14_ind_29), .z(p2_add_outs_s_14_ind_30), .s(p2_add_outs_s_14_ind_31), .c(p2_add_outs_c_14_ind_31) );
FA Normal_Adder_14_32 ( .x(p3_add_outs_s_14_ind_31), .y(p3_add_outs_c_13_ind_29), .z(p3_add_outs_c_13_ind_30), .s(p3_add_outs_s_14_ind_32), .c(p3_add_outs_c_14_ind_32) );
FA Normal_Adder_15_0 ( .x(bot1[0][11]), .y(bot1[0][10]), .z(bot1[0][5]), .s(add_outs_s_15[0]), .c(add_outs_c_15[0]) );
FA Normal_Adder_15_1 ( .x(bot1[0][7]), .y(bot1[0][6]), .z(bot1[1][10]), .s(add_outs_s_15[1]), .c(add_outs_c_15[1]) );
FA Normal_Adder_15_2 ( .x(bot1[1][5]), .y(bot1[1][11]), .z(bot1[1][6]), .s(add_outs_s_15[2]), .c(add_outs_c_15[2]) );
FA Normal_Adder_15_3 ( .x(mid1[2]), .y(bot1[1][7]), .z(mid1[4]), .s(add_outs_s_15[3]), .c(add_outs_c_15[3]) );
FA Normal_Adder_15_4 ( .x(mid1[7]), .y(mid1[6]), .z(neg_bot2[0][10]), .s(add_outs_s_15[4]), .c(add_outs_c_15[4]) );
FA Normal_Adder_15_5 ( .x(neg_bot2[0][5]), .y(neg_bot2[0][11]), .z(neg_bot2[0][6]), .s(add_outs_s_15[5]), .c(add_outs_c_15[5]) );
FA Normal_Adder_15_6 ( .x(neg_bot2[1][10]), .y(neg_bot2[0][7]), .z(neg_bot2[1][11]), .s(add_outs_s_15[6]), .c(add_outs_c_15[6]) );
FA Normal_Adder_15_7 ( .x(neg_bot2[1][6]), .y(neg_bot2[1][5]), .z(neg_bot2[1][7]), .s(add_outs_s_15[7]), .c(add_outs_c_15[7]) );
FA Normal_Adder_15_8 ( .x(neg_mid2[4]), .y(neg_mid2[2]), .z(neg_mid2[6]), .s(add_outs_s_15[8]), .c(add_outs_c_15[8]) );
FA Normal_Adder_15_9 ( .x(tops[0][1]), .y(neg_mid2[7]), .z(tops[1][1]), .s(add_outs_s_15[9]), .c(add_outs_c_15[9]) );
FA Normal_Adder_15_10 ( .x(tops[3][1]), .y(tops[2][1]), .z({1'b1}), .s(add_outs_s_15[10]), .c(add_outs_c_15[10]) );
FA Normal_Adder_15_11 ( .x(add_outs_c_14[10]), .y(add_outs_c_14[0]), .z(add_outs_c_14[11]), .s(add_outs_s_15[11]), .c(add_outs_c_15[11]) );
FA Normal_Adder_15_12 ( .x(add_outs_c_14[2]), .y(add_outs_c_14[1]), .z(add_outs_c_14[3]), .s(add_outs_s_15[12]), .c(add_outs_c_15[12]) );
FA Normal_Adder_15_13 ( .x(add_outs_c_14[5]), .y(add_outs_c_14[4]), .z(add_outs_c_14[6]), .s(add_outs_s_15[13]), .c(add_outs_c_15[13]) );
FA Normal_Adder_15_14 ( .x(add_outs_c_14[8]), .y(add_outs_c_14[7]), .z(add_outs_c_14[9]), .s(add_outs_s_15[14]), .c(add_outs_c_15[14]) );
FA Normal_Adder_15_15 ( .x(add_outs_s_15[10]), .y(add_outs_s_15[0]), .z(add_outs_s_15[1]), .s(add_outs_s_15[15]), .c(add_outs_c_15[15]) );
FA Normal_Adder_15_16 ( .x(add_outs_s_15[3]), .y(add_outs_s_15[2]), .z(add_outs_s_15[4]), .s(add_outs_s_15[16]), .c(add_outs_c_15[16]) );
FA Normal_Adder_15_17 ( .x(add_outs_s_15[6]), .y(add_outs_s_15[5]), .z(add_outs_s_15[7]), .s(add_outs_s_15[17]), .c(add_outs_c_15[17]) );
FA Normal_Adder_15_18 ( .x(add_outs_s_15[9]), .y(add_outs_s_15[8]), .z(add_outs_c_14[12]), .s(add_outs_s_15[18]), .c(add_outs_c_15[18]) );
FA Normal_Adder_15_19 ( .x(add_outs_c_14[14]), .y(add_outs_c_14[13]), .z(add_outs_c_14[15]), .s(add_outs_s_15[19]), .c(add_outs_c_15[19]) );
FA Normal_Adder_15_20 ( .x(add_outs_c_14[17]), .y(add_outs_c_14[16]), .z(add_outs_c_14[18]), .s(add_outs_s_15[20]), .c(add_outs_c_15[20]) );
FA Normal_Adder_15_21 ( .x(add_outs_s_15[12]), .y(add_outs_s_15[11]), .z(add_outs_s_15[13]), .s(add_outs_s_15[21]), .c(add_outs_c_15[21]) );
FA Normal_Adder_15_22 ( .x(p1_add_outs_c_14_ind_19), .y(p1_add_outs_s_15_ind_14), .z(p1_add_outs_s_15_ind_15), .s(p1_add_outs_s_15_ind_22), .c(p1_add_outs_c_15_ind_22) );
FA Normal_Adder_15_23 ( .x(p1_add_outs_s_15_ind_17), .y(p1_add_outs_s_15_ind_16), .z(p1_add_outs_c_14_ind_20), .s(p1_add_outs_s_15_ind_23), .c(p1_add_outs_c_15_ind_23) );
FA Normal_Adder_15_24 ( .x(p1_add_outs_s_15_ind_18), .y(p1_add_outs_c_14_ind_21), .z(p1_add_outs_c_14_ind_22), .s(p1_add_outs_s_15_ind_24), .c(p1_add_outs_c_15_ind_24) );
FA Normal_Adder_15_25 ( .x(p1_add_outs_s_15_ind_19), .y(p1_add_outs_c_14_ind_23), .z(p1_add_outs_s_15_ind_20), .s(p1_add_outs_s_15_ind_25), .c(p1_add_outs_c_15_ind_25) );
FA Normal_Adder_15_26 ( .x(p1_add_outs_c_14_ind_24), .y(p1_add_outs_s_15_ind_21), .z(p1_add_outs_s_15_ind_22), .s(p1_add_outs_s_15_ind_26), .c(p1_add_outs_c_15_ind_26) );
FA Normal_Adder_15_27 ( .x(p1_add_outs_s_15_ind_23), .y(p1_add_outs_c_14_ind_25), .z(p1_add_outs_c_14_ind_26), .s(p1_add_outs_s_15_ind_27), .c(p1_add_outs_c_15_ind_27) );
FA Normal_Adder_15_28 ( .x(p1_add_outs_s_15_ind_25), .y(p1_add_outs_s_15_ind_24), .z(p1_add_outs_c_14_ind_27), .s(p1_add_outs_s_15_ind_28), .c(p1_add_outs_c_15_ind_28) );
FA Normal_Adder_15_29 ( .x(p2_add_outs_c_14_ind_28), .y(p2_add_outs_s_15_ind_26), .z(p2_add_outs_s_15_ind_27), .s(p2_add_outs_s_15_ind_29), .c(p2_add_outs_c_15_ind_29) );
FA Normal_Adder_15_30 ( .x(p2_add_outs_s_15_ind_28), .y(p2_add_outs_c_14_ind_29), .z(p2_add_outs_c_14_ind_30), .s(p2_add_outs_s_15_ind_30), .c(p2_add_outs_c_15_ind_30) );
FA Normal_Adder_15_31 ( .x(p2_add_outs_c_14_ind_31), .y(p2_add_outs_s_15_ind_29), .z(p2_add_outs_s_15_ind_30), .s(p2_add_outs_s_15_ind_31), .c(p2_add_outs_c_15_ind_31) );
HA Normal_Adder_15_32 ( .x(p3_add_outs_c_14_ind_32), .y(p3_add_outs_s_15_ind_31), .s(p3_add_outs_s_15_ind_32), .c(p3_add_outs_c_15_ind_32) );
FA Normal_Adder_16_0 ( .x(bot1[0][6]), .y(bot1[0][11]), .z(bot1[0][7]), .s(add_outs_s_16[0]), .c(add_outs_c_16[0]) );
FA Normal_Adder_16_1 ( .x(bot1[1][11]), .y(bot1[0][8]), .z(bot1[1][6]), .s(add_outs_s_16[1]), .c(add_outs_c_16[1]) );
FA Normal_Adder_16_2 ( .x(bot1[1][8]), .y(bot1[1][7]), .z(mid1[3]), .s(add_outs_s_16[2]), .c(add_outs_c_16[2]) );
FA Normal_Adder_16_3 ( .x(mid1[7]), .y(mid1[5]), .z(mid1[8]), .s(add_outs_s_16[3]), .c(add_outs_c_16[3]) );
FA Normal_Adder_16_4 ( .x(neg_bot2[0][6]), .y(neg_bot2[0][11]), .z(neg_bot2[0][7]), .s(add_outs_s_16[4]), .c(add_outs_c_16[4]) );
FA Normal_Adder_16_5 ( .x(neg_bot2[1][11]), .y(neg_bot2[0][8]), .z(neg_bot2[1][6]), .s(add_outs_s_16[5]), .c(add_outs_c_16[5]) );
FA Normal_Adder_16_6 ( .x(neg_bot2[1][8]), .y(neg_bot2[1][7]), .z(neg_mid2[3]), .s(add_outs_s_16[6]), .c(add_outs_c_16[6]) );
FA Normal_Adder_16_7 ( .x(neg_mid2[7]), .y(neg_mid2[5]), .z(neg_mid2[8]), .s(add_outs_s_16[7]), .c(add_outs_c_16[7]) );
FA Normal_Adder_16_8 ( .x(tops[1][2]), .y(tops[0][2]), .z(tops[2][2]), .s(add_outs_s_16[8]), .c(add_outs_c_16[8]) );
FA Normal_Adder_16_9 ( .x({1'b1}), .y(tops[3][2]), .z(add_outs_c_15[0]), .s(add_outs_s_16[9]), .c(add_outs_c_16[9]) );
FA Normal_Adder_16_10 ( .x(add_outs_c_15[1]), .y(add_outs_c_15[10]), .z(add_outs_c_15[2]), .s(add_outs_s_16[10]), .c(add_outs_c_16[10]) );
FA Normal_Adder_16_11 ( .x(add_outs_c_15[4]), .y(add_outs_c_15[3]), .z(add_outs_c_15[5]), .s(add_outs_s_16[11]), .c(add_outs_c_16[11]) );
FA Normal_Adder_16_12 ( .x(add_outs_c_15[7]), .y(add_outs_c_15[6]), .z(add_outs_c_15[8]), .s(add_outs_s_16[12]), .c(add_outs_c_16[12]) );
FA Normal_Adder_16_13 ( .x(add_outs_s_16[0]), .y(add_outs_c_15[9]), .z(add_outs_s_16[1]), .s(add_outs_s_16[13]), .c(add_outs_c_16[13]) );
FA Normal_Adder_16_14 ( .x(add_outs_s_16[3]), .y(add_outs_s_16[2]), .z(add_outs_s_16[4]), .s(add_outs_s_16[14]), .c(add_outs_c_16[14]) );
FA Normal_Adder_16_15 ( .x(add_outs_s_16[6]), .y(add_outs_s_16[5]), .z(add_outs_s_16[7]), .s(add_outs_s_16[15]), .c(add_outs_c_16[15]) );
FA Normal_Adder_16_16 ( .x(add_outs_c_15[11]), .y(add_outs_s_16[8]), .z(add_outs_c_15[12]), .s(add_outs_s_16[16]), .c(add_outs_c_16[16]) );
FA Normal_Adder_16_17 ( .x(add_outs_c_15[14]), .y(add_outs_c_15[13]), .z(add_outs_c_15[15]), .s(add_outs_s_16[17]), .c(add_outs_c_16[17]) );
FA Normal_Adder_16_18 ( .x(add_outs_c_15[17]), .y(add_outs_c_15[16]), .z(add_outs_s_16[10]), .s(add_outs_s_16[18]), .c(add_outs_c_16[18]) );
FA Normal_Adder_16_19 ( .x(add_outs_s_16[12]), .y(add_outs_s_16[11]), .z(add_outs_s_16[9]), .s(add_outs_s_16[19]), .c(add_outs_c_16[19]) );
FA Normal_Adder_16_20 ( .x(p1_add_outs_s_16_ind_13), .y(p1_add_outs_c_15_ind_18), .z(p1_add_outs_s_16_ind_14), .s(p1_add_outs_s_16_ind_20), .c(p1_add_outs_c_16_ind_20) );
FA Normal_Adder_16_21 ( .x(p1_add_outs_c_15_ind_19), .y(p1_add_outs_s_16_ind_15), .z(p1_add_outs_c_15_ind_20), .s(p1_add_outs_s_16_ind_21), .c(p1_add_outs_c_16_ind_21) );
FA Normal_Adder_16_22 ( .x(p1_add_outs_s_16_ind_16), .y(p1_add_outs_c_15_ind_21), .z(p1_add_outs_c_15_ind_22), .s(p1_add_outs_s_16_ind_22), .c(p1_add_outs_c_16_ind_22) );
FA Normal_Adder_16_23 ( .x(p1_add_outs_s_16_ind_18), .y(p1_add_outs_s_16_ind_17), .z(p1_add_outs_s_16_ind_19), .s(p1_add_outs_s_16_ind_23), .c(p1_add_outs_c_16_ind_23) );
FA Normal_Adder_16_24 ( .x(p1_add_outs_s_16_ind_20), .y(p1_add_outs_c_15_ind_23), .z(p1_add_outs_c_15_ind_24), .s(p1_add_outs_s_16_ind_24), .c(p1_add_outs_c_16_ind_24) );
FA Normal_Adder_16_25 ( .x(p1_add_outs_s_16_ind_21), .y(p1_add_outs_c_15_ind_25), .z(p1_add_outs_c_15_ind_26), .s(p1_add_outs_s_16_ind_25), .c(p1_add_outs_c_16_ind_25) );
FA Normal_Adder_16_26 ( .x(p2_add_outs_s_16_ind_23), .y(p2_add_outs_s_16_ind_22), .z(p2_add_outs_c_15_ind_27), .s(p2_add_outs_s_16_ind_26), .c(p2_add_outs_c_16_ind_26) );
FA Normal_Adder_16_27 ( .x(p2_add_outs_c_15_ind_28), .y(p2_add_outs_s_16_ind_24), .z(p2_add_outs_s_16_ind_25), .s(p2_add_outs_s_16_ind_27), .c(p2_add_outs_c_16_ind_27) );
FA Normal_Adder_16_28 ( .x(p2_add_outs_s_16_ind_26), .y(p2_add_outs_c_15_ind_29), .z(p2_add_outs_s_16_ind_27), .s(p2_add_outs_s_16_ind_28), .c(p2_add_outs_c_16_ind_28) );
FA Normal_Adder_16_29 ( .x(p3_add_outs_s_16_ind_28), .y(p3_add_outs_c_15_ind_30), .z(p3_add_outs_c_15_ind_31), .s(p3_add_outs_s_16_ind_29), .c(p3_add_outs_c_16_ind_29) );
HA Normal_Adder_16_30 ( .x(p3_add_outs_c_15_ind_32), .y(p3_add_outs_s_16_ind_29), .s(p3_add_outs_s_16_ind_30), .c(p3_add_outs_c_16_ind_30) );
FA Normal_Adder_17_0 ( .x(bot1[0][8]), .y(bot1[0][7]), .z(bot1[0][9]), .s(add_outs_s_17[0]), .c(add_outs_c_17[0]) );
FA Normal_Adder_17_1 ( .x(bot1[1][8]), .y(bot1[1][7]), .z(bot1[1][9]), .s(add_outs_s_17[1]), .c(add_outs_c_17[1]) );
FA Normal_Adder_17_2 ( .x(mid1[6]), .y(mid1[4]), .z(mid1[8]), .s(add_outs_s_17[2]), .c(add_outs_c_17[2]) );
FA Normal_Adder_17_3 ( .x(neg_bot2[0][7]), .y(mid1[9]), .z(neg_bot2[0][8]), .s(add_outs_s_17[3]), .c(add_outs_c_17[3]) );
FA Normal_Adder_17_4 ( .x(neg_bot2[1][7]), .y(neg_bot2[0][9]), .z(neg_bot2[1][8]), .s(add_outs_s_17[4]), .c(add_outs_c_17[4]) );
FA Normal_Adder_17_5 ( .x(neg_mid2[4]), .y(neg_bot2[1][9]), .z(neg_mid2[6]), .s(add_outs_s_17[5]), .c(add_outs_c_17[5]) );
FA Normal_Adder_17_6 ( .x(neg_mid2[9]), .y(neg_mid2[8]), .z(tops[0][3]), .s(add_outs_s_17[6]), .c(add_outs_c_17[6]) );
FA Normal_Adder_17_7 ( .x(tops[2][3]), .y(tops[1][3]), .z(tops[3][3]), .s(add_outs_s_17[7]), .c(add_outs_c_17[7]) );
FA Normal_Adder_17_8 ( .x(add_outs_c_16[1]), .y(add_outs_c_16[0]), .z(add_outs_c_16[2]), .s(add_outs_s_17[8]), .c(add_outs_c_17[8]) );
FA Normal_Adder_17_9 ( .x(add_outs_c_16[4]), .y(add_outs_c_16[3]), .z(add_outs_c_16[5]), .s(add_outs_s_17[9]), .c(add_outs_c_17[9]) );
FA Normal_Adder_17_10 ( .x(add_outs_c_16[7]), .y(add_outs_c_16[6]), .z(add_outs_c_16[8]), .s(add_outs_s_17[10]), .c(add_outs_c_17[10]) );
FA Normal_Adder_17_11 ( .x(add_outs_s_17[1]), .y(add_outs_s_17[0]), .z(add_outs_s_17[2]), .s(add_outs_s_17[11]), .c(add_outs_c_17[11]) );
FA Normal_Adder_17_12 ( .x(add_outs_s_17[4]), .y(add_outs_s_17[3]), .z(add_outs_s_17[5]), .s(add_outs_s_17[12]), .c(add_outs_c_17[12]) );
FA Normal_Adder_17_13 ( .x(add_outs_s_17[7]), .y(add_outs_s_17[6]), .z(add_outs_c_16[10]), .s(add_outs_s_17[13]), .c(add_outs_c_17[13]) );
FA Normal_Adder_17_14 ( .x(add_outs_c_16[12]), .y(add_outs_c_16[11]), .z(add_outs_c_16[9]), .s(add_outs_s_17[14]), .c(add_outs_c_17[14]) );
FA Normal_Adder_17_15 ( .x(add_outs_c_16[14]), .y(add_outs_c_16[13]), .z(add_outs_c_16[15]), .s(add_outs_s_17[15]), .c(add_outs_c_17[15]) );
FA Normal_Adder_17_16 ( .x(add_outs_s_17[8]), .y(add_outs_s_17[10]), .z(add_outs_s_17[9]), .s(add_outs_s_17[16]), .c(add_outs_c_17[16]) );
FA Normal_Adder_17_17 ( .x(p1_add_outs_s_17_ind_11), .y(p1_add_outs_c_16_ind_16), .z(p1_add_outs_s_17_ind_12), .s(p1_add_outs_s_17_ind_17), .c(p1_add_outs_c_17_ind_17) );
FA Normal_Adder_17_18 ( .x(p1_add_outs_c_16_ind_18), .y(p1_add_outs_c_16_ind_17), .z(p1_add_outs_c_16_ind_19), .s(p1_add_outs_s_17_ind_18), .c(p1_add_outs_c_17_ind_18) );
FA Normal_Adder_17_19 ( .x(p1_add_outs_s_17_ind_14), .y(p1_add_outs_s_17_ind_13), .z(p1_add_outs_c_16_ind_20), .s(p1_add_outs_s_17_ind_19), .c(p1_add_outs_c_17_ind_19) );
FA Normal_Adder_17_20 ( .x(p1_add_outs_s_17_ind_16), .y(p1_add_outs_s_17_ind_15), .z(p1_add_outs_c_16_ind_21), .s(p1_add_outs_s_17_ind_20), .c(p1_add_outs_c_17_ind_20) );
FA Normal_Adder_17_21 ( .x(p1_add_outs_c_16_ind_22), .y(p1_add_outs_s_17_ind_17), .z(p1_add_outs_c_16_ind_23), .s(p1_add_outs_s_17_ind_21), .c(p1_add_outs_c_17_ind_21) );
FA Normal_Adder_17_22 ( .x(p1_add_outs_s_17_ind_19), .y(p1_add_outs_s_17_ind_18), .z(p1_add_outs_c_16_ind_24), .s(p1_add_outs_s_17_ind_22), .c(p1_add_outs_c_17_ind_22) );
FA Normal_Adder_17_23 ( .x(p2_add_outs_c_16_ind_25), .y(p2_add_outs_s_17_ind_20), .z(p2_add_outs_s_17_ind_21), .s(p2_add_outs_s_17_ind_23), .c(p2_add_outs_c_17_ind_23) );
FA Normal_Adder_17_24 ( .x(p2_add_outs_s_17_ind_22), .y(p2_add_outs_c_16_ind_26), .z(p2_add_outs_c_16_ind_27), .s(p2_add_outs_s_17_ind_24), .c(p2_add_outs_c_17_ind_24) );
FA Normal_Adder_17_25 ( .x(p2_add_outs_c_16_ind_28), .y(p2_add_outs_s_17_ind_23), .z(p2_add_outs_s_17_ind_24), .s(p2_add_outs_s_17_ind_25), .c(p2_add_outs_c_17_ind_25) );
FA Normal_Adder_17_26 ( .x(p3_add_outs_c_16_ind_29), .y(p3_add_outs_s_17_ind_25), .z(p3_add_outs_c_16_ind_30), .s(p3_add_outs_s_17_ind_26), .c(p3_add_outs_c_17_ind_26) );
FA Normal_Adder_18_0 ( .x(bot1[0][8]), .y(bot1[0][10]), .z(bot1[0][9]), .s(add_outs_s_18[0]), .c(add_outs_c_18[0]) );
FA Normal_Adder_18_1 ( .x(bot1[1][8]), .y(bot1[1][10]), .z(bot1[1][9]), .s(add_outs_s_18[1]), .c(add_outs_c_18[1]) );
FA Normal_Adder_18_2 ( .x(mid1[5]), .y(mid1[10]), .z(mid1[7]), .s(add_outs_s_18[2]), .c(add_outs_c_18[2]) );
FA Normal_Adder_18_3 ( .x(neg_bot2[0][10]), .y(mid1[9]), .z(neg_bot2[0][8]), .s(add_outs_s_18[3]), .c(add_outs_c_18[3]) );
FA Normal_Adder_18_4 ( .x(neg_bot2[1][10]), .y(neg_bot2[0][9]), .z(neg_bot2[1][8]), .s(add_outs_s_18[4]), .c(add_outs_c_18[4]) );
FA Normal_Adder_18_5 ( .x(neg_mid2[10]), .y(neg_bot2[1][9]), .z(neg_mid2[5]), .s(add_outs_s_18[5]), .c(add_outs_c_18[5]) );
FA Normal_Adder_18_6 ( .x(neg_mid2[9]), .y(neg_mid2[7]), .z(tops[0][4]), .s(add_outs_s_18[6]), .c(add_outs_c_18[6]) );
FA Normal_Adder_18_7 ( .x(tops[2][4]), .y(tops[1][4]), .z(tops[3][4]), .s(add_outs_s_18[7]), .c(add_outs_c_18[7]) );
FA Normal_Adder_18_8 ( .x(add_outs_c_17[1]), .y(add_outs_c_17[0]), .z(add_outs_c_17[2]), .s(add_outs_s_18[8]), .c(add_outs_c_18[8]) );
FA Normal_Adder_18_9 ( .x(add_outs_c_17[4]), .y(add_outs_c_17[3]), .z(add_outs_c_17[5]), .s(add_outs_s_18[9]), .c(add_outs_c_18[9]) );
FA Normal_Adder_18_10 ( .x(add_outs_c_17[7]), .y(add_outs_c_17[6]), .z(add_outs_s_18[0]), .s(add_outs_s_18[10]), .c(add_outs_c_18[10]) );
FA Normal_Adder_18_11 ( .x(add_outs_s_18[2]), .y(add_outs_s_18[1]), .z(add_outs_s_18[3]), .s(add_outs_s_18[11]), .c(add_outs_c_18[11]) );
FA Normal_Adder_18_12 ( .x(add_outs_s_18[5]), .y(add_outs_s_18[4]), .z(add_outs_s_18[6]), .s(add_outs_s_18[12]), .c(add_outs_c_18[12]) );
FA Normal_Adder_18_13 ( .x(add_outs_c_17[10]), .y(add_outs_s_18[7]), .z(add_outs_c_17[8]), .s(add_outs_s_18[13]), .c(add_outs_c_18[13]) );
FA Normal_Adder_18_14 ( .x(add_outs_c_17[11]), .y(add_outs_c_17[9]), .z(add_outs_c_17[12]), .s(add_outs_s_18[14]), .c(add_outs_c_18[14]) );
FA Normal_Adder_18_15 ( .x(p1_add_outs_s_18_ind_9), .y(p1_add_outs_s_18_ind_8), .z(p1_add_outs_c_17_ind_13), .s(p1_add_outs_s_18_ind_15), .c(p1_add_outs_c_18_ind_15) );
FA Normal_Adder_18_16 ( .x(p1_add_outs_s_18_ind_10), .y(p1_add_outs_c_17_ind_14), .z(p1_add_outs_s_18_ind_11), .s(p1_add_outs_s_18_ind_16), .c(p1_add_outs_c_18_ind_16) );
FA Normal_Adder_18_17 ( .x(p1_add_outs_c_17_ind_15), .y(p1_add_outs_s_18_ind_12), .z(p1_add_outs_c_17_ind_16), .s(p1_add_outs_s_18_ind_17), .c(p1_add_outs_c_18_ind_17) );
FA Normal_Adder_18_18 ( .x(p1_add_outs_c_17_ind_17), .y(p1_add_outs_s_18_ind_13), .z(p1_add_outs_s_18_ind_14), .s(p1_add_outs_s_18_ind_18), .c(p1_add_outs_c_18_ind_18) );
FA Normal_Adder_18_19 ( .x(p1_add_outs_s_18_ind_15), .y(p1_add_outs_c_17_ind_18), .z(p1_add_outs_s_18_ind_16), .s(p1_add_outs_s_18_ind_19), .c(p1_add_outs_c_18_ind_19) );
FA Normal_Adder_18_20 ( .x(p1_add_outs_s_18_ind_17), .y(p1_add_outs_c_17_ind_19), .z(p1_add_outs_c_17_ind_20), .s(p1_add_outs_s_18_ind_20), .c(p1_add_outs_c_18_ind_20) );
FA Normal_Adder_18_21 ( .x(p1_add_outs_c_17_ind_21), .y(p1_add_outs_s_18_ind_18), .z(p1_add_outs_s_18_ind_19), .s(p1_add_outs_s_18_ind_21), .c(p1_add_outs_c_18_ind_21) );
FA Normal_Adder_18_22 ( .x(p2_add_outs_s_18_ind_20), .y(p2_add_outs_c_17_ind_22), .z(p2_add_outs_c_17_ind_23), .s(p2_add_outs_s_18_ind_22), .c(p2_add_outs_c_18_ind_22) );
FA Normal_Adder_18_23 ( .x(p2_add_outs_c_17_ind_24), .y(p2_add_outs_s_18_ind_21), .z(p2_add_outs_s_18_ind_22), .s(p2_add_outs_s_18_ind_23), .c(p2_add_outs_c_18_ind_23) );
FA Normal_Adder_18_24 ( .x(p3_add_outs_s_18_ind_23), .y(p3_add_outs_c_17_ind_25), .z(p3_add_outs_c_17_ind_26), .s(p3_add_outs_s_18_ind_24), .c(p3_add_outs_c_18_ind_24) );
FA Normal_Adder_19_0 ( .x(bot1[0][11]), .y(bot1[0][10]), .z(bot1[0][9]), .s(add_outs_s_19[0]), .c(add_outs_c_19[0]) );
FA Normal_Adder_19_1 ( .x(bot1[1][11]), .y(bot1[1][10]), .z(bot1[1][9]), .s(add_outs_s_19[1]), .c(add_outs_c_19[1]) );
FA Normal_Adder_19_2 ( .x(mid1[11]), .y(mid1[10]), .z(mid1[6]), .s(add_outs_s_19[2]), .c(add_outs_c_19[2]) );
FA Normal_Adder_19_3 ( .x(neg_bot2[0][10]), .y(mid1[8]), .z(neg_bot2[0][11]), .s(add_outs_s_19[3]), .c(add_outs_c_19[3]) );
FA Normal_Adder_19_4 ( .x(neg_bot2[1][10]), .y(neg_bot2[0][9]), .z(neg_bot2[1][11]), .s(add_outs_s_19[4]), .c(add_outs_c_19[4]) );
FA Normal_Adder_19_5 ( .x(neg_mid2[10]), .y(neg_bot2[1][9]), .z(neg_mid2[11]), .s(add_outs_s_19[5]), .c(add_outs_c_19[5]) );
FA Normal_Adder_19_6 ( .x(neg_mid2[8]), .y(neg_mid2[6]), .z(tops[0][5]), .s(add_outs_s_19[6]), .c(add_outs_c_19[6]) );
FA Normal_Adder_19_7 ( .x(tops[2][5]), .y(tops[1][5]), .z(tops[3][5]), .s(add_outs_s_19[7]), .c(add_outs_c_19[7]) );
FA Normal_Adder_19_8 ( .x(add_outs_c_18[0]), .y({1'b1}), .z(add_outs_c_18[1]), .s(add_outs_s_19[8]), .c(add_outs_c_19[8]) );
FA Normal_Adder_19_9 ( .x(add_outs_c_18[3]), .y(add_outs_c_18[2]), .z(add_outs_c_18[4]), .s(add_outs_s_19[9]), .c(add_outs_c_19[9]) );
FA Normal_Adder_19_10 ( .x(add_outs_c_18[6]), .y(add_outs_c_18[5]), .z(add_outs_c_18[7]), .s(add_outs_s_19[10]), .c(add_outs_c_19[10]) );
FA Normal_Adder_19_11 ( .x(add_outs_s_19[1]), .y(add_outs_s_19[0]), .z(add_outs_s_19[2]), .s(add_outs_s_19[11]), .c(add_outs_c_19[11]) );
FA Normal_Adder_19_12 ( .x(add_outs_s_19[4]), .y(add_outs_s_19[3]), .z(add_outs_s_19[5]), .s(add_outs_s_19[12]), .c(add_outs_c_19[12]) );
FA Normal_Adder_19_13 ( .x(add_outs_s_19[7]), .y(add_outs_s_19[6]), .z(add_outs_c_18[8]), .s(add_outs_s_19[13]), .c(add_outs_c_19[13]) );
FA Normal_Adder_19_14 ( .x(add_outs_c_18[10]), .y(add_outs_c_18[9]), .z(add_outs_c_18[11]), .s(add_outs_s_19[14]), .c(add_outs_c_19[14]) );
FA Normal_Adder_19_15 ( .x(add_outs_s_19[10]), .y(add_outs_c_18[12]), .z(add_outs_s_19[8]), .s(add_outs_s_19[15]), .c(add_outs_c_19[15]) );
FA Normal_Adder_19_16 ( .x(p1_add_outs_c_18_ind_13), .y(p1_add_outs_s_19_ind_9), .z(p1_add_outs_s_19_ind_11), .s(p1_add_outs_s_19_ind_16), .c(p1_add_outs_c_19_ind_16) );
FA Normal_Adder_19_17 ( .x(p1_add_outs_c_18_ind_14), .y(p1_add_outs_s_19_ind_12), .z(p1_add_outs_s_19_ind_13), .s(p1_add_outs_s_19_ind_17), .c(p1_add_outs_c_19_ind_17) );
FA Normal_Adder_19_18 ( .x(p1_add_outs_c_18_ind_16), .y(p1_add_outs_c_18_ind_15), .z(p1_add_outs_s_19_ind_14), .s(p1_add_outs_s_19_ind_18), .c(p1_add_outs_c_19_ind_18) );
FA Normal_Adder_19_19 ( .x(p1_add_outs_c_18_ind_17), .y(p1_add_outs_s_19_ind_15), .z(p1_add_outs_s_19_ind_16), .s(p1_add_outs_s_19_ind_19), .c(p1_add_outs_c_19_ind_19) );
FA Normal_Adder_19_20 ( .x(p1_add_outs_s_19_ind_17), .y(p1_add_outs_c_18_ind_18), .z(p1_add_outs_c_18_ind_19), .s(p1_add_outs_s_19_ind_20), .c(p1_add_outs_c_19_ind_20) );
FA Normal_Adder_19_21 ( .x(p2_add_outs_s_19_ind_19), .y(p2_add_outs_s_19_ind_18), .z(p2_add_outs_c_18_ind_20), .s(p2_add_outs_s_19_ind_21), .c(p2_add_outs_c_19_ind_21) );
FA Normal_Adder_19_22 ( .x(p2_add_outs_s_19_ind_20), .y(p2_add_outs_c_18_ind_21), .z(p2_add_outs_s_19_ind_21), .s(p2_add_outs_s_19_ind_22), .c(p2_add_outs_c_19_ind_22) );
FA Normal_Adder_19_23 ( .x(p2_add_outs_s_19_ind_22), .y(p2_add_outs_c_18_ind_22), .z(p2_add_outs_c_18_ind_23), .s(p2_add_outs_s_19_ind_23), .c(p2_add_outs_c_19_ind_23) );
HA Normal_Adder_19_24 ( .x(p3_add_outs_c_18_ind_24), .y(p3_add_outs_s_19_ind_23), .s(p3_add_outs_s_19_ind_24), .c(p3_add_outs_c_19_ind_24) );
FA Normal_Adder_20_0 ( .x(bot1[0][11]), .y(bot1[0][10]), .z(bot1[1][10]), .s(add_outs_s_20[0]), .c(add_outs_c_20[0]) );
FA Normal_Adder_20_1 ( .x(mid1[11]), .y(bot1[1][11]), .z(mid1[7]), .s(add_outs_s_20[1]), .c(add_outs_c_20[1]) );
FA Normal_Adder_20_2 ( .x(neg_bot2[0][10]), .y(mid1[9]), .z(neg_bot2[0][11]), .s(add_outs_s_20[2]), .c(add_outs_c_20[2]) );
FA Normal_Adder_20_3 ( .x(neg_bot2[1][11]), .y(neg_bot2[1][10]), .z(neg_mid2[11]), .s(add_outs_s_20[3]), .c(add_outs_c_20[3]) );
FA Normal_Adder_20_4 ( .x(neg_mid2[9]), .y(neg_mid2[7]), .z(tops[0][6]), .s(add_outs_s_20[4]), .c(add_outs_c_20[4]) );
FA Normal_Adder_20_5 ( .x(tops[2][6]), .y(tops[1][6]), .z(tops[3][6]), .s(add_outs_s_20[5]), .c(add_outs_c_20[5]) );
FA Normal_Adder_20_6 ( .x(add_outs_c_19[1]), .y(add_outs_c_19[0]), .z(add_outs_c_19[2]), .s(add_outs_s_20[6]), .c(add_outs_c_20[6]) );
FA Normal_Adder_20_7 ( .x(add_outs_c_19[4]), .y(add_outs_c_19[3]), .z(add_outs_c_19[5]), .s(add_outs_s_20[7]), .c(add_outs_c_20[7]) );
FA Normal_Adder_20_8 ( .x(add_outs_c_19[7]), .y(add_outs_c_19[6]), .z(add_outs_s_20[0]), .s(add_outs_s_20[8]), .c(add_outs_c_20[8]) );
FA Normal_Adder_20_9 ( .x(add_outs_s_20[2]), .y(add_outs_s_20[1]), .z(add_outs_s_20[3]), .s(add_outs_s_20[9]), .c(add_outs_c_20[9]) );
FA Normal_Adder_20_10 ( .x(add_outs_s_20[5]), .y(add_outs_s_20[4]), .z(add_outs_c_19[10]), .s(add_outs_s_20[10]), .c(add_outs_c_20[10]) );
FA Normal_Adder_20_11 ( .x(add_outs_c_19[9]), .y(add_outs_c_19[8]), .z(add_outs_c_19[11]), .s(add_outs_s_20[11]), .c(add_outs_c_20[11]) );
FA Normal_Adder_20_12 ( .x(add_outs_s_20[6]), .y(add_outs_c_19[12]), .z(add_outs_s_20[7]), .s(add_outs_s_20[12]), .c(add_outs_c_20[12]) );
FA Normal_Adder_20_13 ( .x(p1_add_outs_s_20_ind_8), .y(p1_add_outs_c_19_ind_13), .z(p1_add_outs_s_20_ind_9), .s(p1_add_outs_s_20_ind_13), .c(p1_add_outs_c_20_ind_13) );
FA Normal_Adder_20_14 ( .x(p1_add_outs_c_19_ind_15), .y(p1_add_outs_c_19_ind_14), .z(p1_add_outs_s_20_ind_10), .s(p1_add_outs_s_20_ind_14), .c(p1_add_outs_c_20_ind_14) );
FA Normal_Adder_20_15 ( .x(p1_add_outs_s_20_ind_11), .y(p1_add_outs_c_19_ind_16), .z(p1_add_outs_s_20_ind_12), .s(p1_add_outs_s_20_ind_15), .c(p1_add_outs_c_20_ind_15) );
FA Normal_Adder_20_16 ( .x(p1_add_outs_s_20_ind_13), .y(p1_add_outs_c_19_ind_17), .z(p1_add_outs_c_19_ind_18), .s(p1_add_outs_s_20_ind_16), .c(p1_add_outs_c_20_ind_16) );
FA Normal_Adder_20_17 ( .x(p1_add_outs_c_19_ind_19), .y(p1_add_outs_s_20_ind_14), .z(p1_add_outs_s_20_ind_15), .s(p1_add_outs_s_20_ind_17), .c(p1_add_outs_c_20_ind_17) );
FA Normal_Adder_20_18 ( .x(p2_add_outs_s_20_ind_16), .y(p2_add_outs_c_19_ind_20), .z(p2_add_outs_s_20_ind_17), .s(p2_add_outs_s_20_ind_18), .c(p2_add_outs_c_20_ind_18) );
FA Normal_Adder_20_19 ( .x(p2_add_outs_s_20_ind_18), .y(p2_add_outs_c_19_ind_21), .z(p2_add_outs_c_19_ind_22), .s(p2_add_outs_s_20_ind_19), .c(p2_add_outs_c_20_ind_19) );
FA Normal_Adder_20_20 ( .x(p3_add_outs_c_19_ind_23), .y(p3_add_outs_s_20_ind_19), .z(p3_add_outs_c_19_ind_24), .s(p3_add_outs_s_20_ind_20), .c(p3_add_outs_c_20_ind_20) );
FA Normal_Adder_21_0 ( .x(bot1[1][11]), .y(bot1[0][11]), .z(mid1[10]), .s(add_outs_s_21[0]), .c(add_outs_c_21[0]) );
FA Normal_Adder_21_1 ( .x(neg_bot2[0][11]), .y(mid1[8]), .z(neg_bot2[1][11]), .s(add_outs_s_21[1]), .c(add_outs_c_21[1]) );
FA Normal_Adder_21_2 ( .x(neg_mid2[8]), .y(neg_mid2[10]), .z(tops[0][7]), .s(add_outs_s_21[2]), .c(add_outs_c_21[2]) );
FA Normal_Adder_21_3 ( .x(tops[2][7]), .y(tops[1][7]), .z(tops[3][7]), .s(add_outs_s_21[3]), .c(add_outs_c_21[3]) );
FA Normal_Adder_21_4 ( .x(add_outs_c_20[0]), .y({1'b1}), .z(add_outs_c_20[1]), .s(add_outs_s_21[4]), .c(add_outs_c_21[4]) );
FA Normal_Adder_21_5 ( .x(add_outs_c_20[3]), .y(add_outs_c_20[2]), .z(add_outs_c_20[4]), .s(add_outs_s_21[5]), .c(add_outs_c_21[5]) );
FA Normal_Adder_21_6 ( .x(add_outs_s_21[0]), .y(add_outs_c_20[5]), .z(add_outs_s_21[1]), .s(add_outs_s_21[6]), .c(add_outs_c_21[6]) );
FA Normal_Adder_21_7 ( .x(add_outs_s_21[3]), .y(add_outs_s_21[2]), .z(add_outs_c_20[6]), .s(add_outs_s_21[7]), .c(add_outs_c_21[7]) );
FA Normal_Adder_21_8 ( .x(add_outs_c_20[8]), .y(add_outs_c_20[7]), .z(add_outs_c_20[9]), .s(add_outs_s_21[8]), .c(add_outs_c_21[8]) );
FA Normal_Adder_21_9 ( .x(p1_add_outs_s_21_ind_5), .y(p1_add_outs_s_21_ind_4), .z(p1_add_outs_c_20_ind_10), .s(p1_add_outs_s_21_ind_9), .c(p1_add_outs_c_21_ind_9) );
FA Normal_Adder_21_10 ( .x(p1_add_outs_c_20_ind_11), .y(p1_add_outs_s_21_ind_6), .z(p1_add_outs_c_20_ind_12), .s(p1_add_outs_s_21_ind_10), .c(p1_add_outs_c_21_ind_10) );
FA Normal_Adder_21_11 ( .x(p1_add_outs_c_20_ind_13), .y(p1_add_outs_s_21_ind_7), .z(p1_add_outs_s_21_ind_8), .s(p1_add_outs_s_21_ind_11), .c(p1_add_outs_c_21_ind_11) );
FA Normal_Adder_21_12 ( .x(p1_add_outs_s_21_ind_9), .y(p1_add_outs_c_20_ind_14), .z(p1_add_outs_c_20_ind_15), .s(p1_add_outs_s_21_ind_12), .c(p1_add_outs_c_21_ind_12) );
FA Normal_Adder_21_13 ( .x(p1_add_outs_s_21_ind_11), .y(p1_add_outs_s_21_ind_10), .z(p1_add_outs_c_20_ind_16), .s(p1_add_outs_s_21_ind_13), .c(p1_add_outs_c_21_ind_13) );
FA Normal_Adder_21_14 ( .x(p2_add_outs_s_21_ind_12), .y(p2_add_outs_c_20_ind_17), .z(p2_add_outs_s_21_ind_13), .s(p2_add_outs_s_21_ind_14), .c(p2_add_outs_c_21_ind_14) );
FA Normal_Adder_21_15 ( .x(p2_add_outs_s_21_ind_14), .y(p2_add_outs_c_20_ind_18), .z(p2_add_outs_c_20_ind_19), .s(p2_add_outs_s_21_ind_15), .c(p2_add_outs_c_21_ind_15) );
HA Normal_Adder_21_16 ( .x(p3_add_outs_c_20_ind_20), .y(p3_add_outs_s_21_ind_15), .s(p3_add_outs_s_21_ind_16), .c(p3_add_outs_c_21_ind_16) );
FA Normal_Adder_22_0 ( .x(mid1[9]), .y(mid1[11]), .z(neg_mid2[11]), .s(add_outs_s_22[0]), .c(add_outs_c_22[0]) );
FA Normal_Adder_22_1 ( .x(tops[0][8]), .y(neg_mid2[9]), .z(tops[1][8]), .s(add_outs_s_22[1]), .c(add_outs_c_22[1]) );
FA Normal_Adder_22_2 ( .x(tops[3][8]), .y(tops[2][8]), .z({1'b1}), .s(add_outs_s_22[2]), .c(add_outs_c_22[2]) );
FA Normal_Adder_22_3 ( .x(add_outs_c_21[1]), .y(add_outs_c_21[0]), .z(add_outs_c_21[2]), .s(add_outs_s_22[3]), .c(add_outs_c_22[3]) );
FA Normal_Adder_22_4 ( .x(add_outs_s_22[0]), .y(add_outs_c_21[3]), .z(add_outs_s_22[1]), .s(add_outs_s_22[4]), .c(add_outs_c_22[4]) );
FA Normal_Adder_22_5 ( .x(add_outs_c_21[4]), .y(add_outs_s_22[2]), .z(add_outs_c_21[5]), .s(add_outs_s_22[5]), .c(add_outs_c_22[5]) );
FA Normal_Adder_22_6 ( .x(p1_add_outs_s_22_ind_3), .y(p1_add_outs_c_21_ind_6), .z(p1_add_outs_c_21_ind_7), .s(p1_add_outs_s_22_ind_6), .c(p1_add_outs_c_22_ind_6) );
FA Normal_Adder_22_7 ( .x(p1_add_outs_c_21_ind_8), .y(p1_add_outs_s_22_ind_4), .z(p1_add_outs_s_22_ind_5), .s(p1_add_outs_s_22_ind_7), .c(p1_add_outs_c_22_ind_7) );
FA Normal_Adder_22_8 ( .x(p1_add_outs_c_21_ind_10), .y(p1_add_outs_c_21_ind_9), .z(p1_add_outs_s_22_ind_6), .s(p1_add_outs_s_22_ind_8), .c(p1_add_outs_c_22_ind_8) );
FA Normal_Adder_22_9 ( .x(p1_add_outs_s_22_ind_7), .y(p1_add_outs_c_21_ind_11), .z(p1_add_outs_c_21_ind_12), .s(p1_add_outs_s_22_ind_9), .c(p1_add_outs_c_22_ind_9) );
FA Normal_Adder_22_10 ( .x(p2_add_outs_c_21_ind_13), .y(p2_add_outs_s_22_ind_8), .z(p2_add_outs_s_22_ind_9), .s(p2_add_outs_s_22_ind_10), .c(p2_add_outs_c_22_ind_10) );
FA Normal_Adder_22_11 ( .x(p3_add_outs_s_22_ind_10), .y(p3_add_outs_c_21_ind_14), .z(p3_add_outs_c_21_ind_15), .s(p3_add_outs_s_22_ind_11), .c(p3_add_outs_c_22_ind_11) );
HA Normal_Adder_22_12 ( .x(p3_add_outs_c_21_ind_16), .y(p3_add_outs_s_22_ind_11), .s(p3_add_outs_s_22_ind_12), .c(p3_add_outs_c_22_ind_12) );
FA Normal_Adder_23_0 ( .x(neg_mid2[10]), .y(mid1[10]), .z(tops[0][9]), .s(add_outs_s_23[0]), .c(add_outs_c_23[0]) );
FA Normal_Adder_23_1 ( .x(tops[2][9]), .y(tops[1][9]), .z(tops[3][9]), .s(add_outs_s_23[1]), .c(add_outs_c_23[1]) );
FA Normal_Adder_23_2 ( .x(add_outs_c_22[1]), .y(add_outs_c_22[0]), .z(add_outs_c_22[2]), .s(add_outs_s_23[2]), .c(add_outs_c_23[2]) );
FA Normal_Adder_23_3 ( .x(add_outs_s_23[1]), .y(add_outs_s_23[0]), .z(add_outs_c_22[3]), .s(add_outs_s_23[3]), .c(add_outs_c_23[3]) );
FA Normal_Adder_23_4 ( .x(p1_add_outs_s_23_ind_2), .y(p1_add_outs_c_22_ind_4), .z(p1_add_outs_c_22_ind_5), .s(p1_add_outs_s_23_ind_4), .c(p1_add_outs_c_23_ind_4) );
FA Normal_Adder_23_5 ( .x(p1_add_outs_c_22_ind_6), .y(p1_add_outs_s_23_ind_3), .z(p1_add_outs_c_22_ind_7), .s(p1_add_outs_s_23_ind_5), .c(p1_add_outs_c_23_ind_5) );
FA Normal_Adder_23_6 ( .x(p1_add_outs_c_22_ind_8), .y(p1_add_outs_s_23_ind_4), .z(p1_add_outs_s_23_ind_5), .s(p1_add_outs_s_23_ind_6), .c(p1_add_outs_c_23_ind_6) );
FA Normal_Adder_23_7 ( .x(p2_add_outs_s_23_ind_6), .y(p2_add_outs_c_22_ind_9), .z(p2_add_outs_c_22_ind_10), .s(p2_add_outs_s_23_ind_7), .c(p2_add_outs_c_23_ind_7) );
FA Normal_Adder_23_8 ( .x(p3_add_outs_c_22_ind_11), .y(p3_add_outs_s_23_ind_7), .z(p3_add_outs_c_22_ind_12), .s(p3_add_outs_s_23_ind_8), .c(p3_add_outs_c_23_ind_8) );
FA Normal_Adder_24_0 ( .x(neg_mid2[11]), .y(mid1[11]), .z(tops[0][10]), .s(add_outs_s_24[0]), .c(add_outs_c_24[0]) );
FA Normal_Adder_24_1 ( .x(tops[2][10]), .y(tops[1][10]), .z(tops[3][10]), .s(add_outs_s_24[1]), .c(add_outs_c_24[1]) );
FA Normal_Adder_24_2 ( .x(add_outs_c_23[1]), .y(add_outs_c_23[0]), .z(add_outs_s_24[0]), .s(add_outs_s_24[2]), .c(add_outs_c_24[2]) );
FA Normal_Adder_24_3 ( .x(p1_add_outs_c_23_ind_2), .y(p1_add_outs_s_24_ind_1), .z(p1_add_outs_c_23_ind_3), .s(p1_add_outs_s_24_ind_3), .c(p1_add_outs_c_24_ind_3) );
FA Normal_Adder_24_4 ( .x(p1_add_outs_c_23_ind_4), .y(p1_add_outs_s_24_ind_2), .z(p1_add_outs_s_24_ind_3), .s(p1_add_outs_s_24_ind_4), .c(p1_add_outs_c_24_ind_4) );
FA Normal_Adder_24_5 ( .x(p2_add_outs_s_24_ind_4), .y(p2_add_outs_c_23_ind_5), .z(p2_add_outs_c_23_ind_6), .s(p2_add_outs_s_24_ind_5), .c(p2_add_outs_c_24_ind_5) );
FA Normal_Adder_24_6 ( .x(p3_add_outs_c_23_ind_7), .y(p3_add_outs_s_24_ind_5), .z(p3_add_outs_c_23_ind_8), .s(p3_add_outs_s_24_ind_6), .c(p3_add_outs_c_24_ind_6) );
FA Normal_Adder_25_0 ( .x(tops[1][11]), .y(tops[0][11]), .z(tops[2][11]), .s(add_outs_s_25[0]), .c(add_outs_c_25[0]) );
FA Normal_Adder_25_1 ( .x(add_outs_c_24[0]), .y(tops[3][11]), .z(add_outs_c_24[1]), .s(add_outs_s_25[1]), .c(add_outs_c_25[1]) );
FA Normal_Adder_25_2 ( .x(add_outs_c_24[2]), .y(add_outs_s_25[0]), .z(add_outs_s_25[1]), .s(add_outs_s_25[2]), .c(add_outs_c_25[2]) );
FA Normal_Adder_25_3 ( .x(p1_add_outs_s_25_ind_2), .y(p1_add_outs_c_24_ind_3), .z(p1_add_outs_c_24_ind_4), .s(p1_add_outs_s_25_ind_3), .c(p1_add_outs_c_25_ind_3) );
FA Normal_Adder_25_4 ( .x(p3_add_outs_c_24_ind_5), .y(p3_add_outs_s_25_ind_3), .z(p3_add_outs_c_24_ind_6), .s(p3_add_outs_s_25_ind_4), .c(p3_add_outs_c_25_ind_4) );
FA Normal_Adder_26_0 ( .x(add_outs_c_25[0]), .y({1'b1}), .z(add_outs_c_25[1]), .s(add_outs_s_26[0]), .c(add_outs_c_26[0]) );
FA Normal_Adder_26_1 ( .x(p2_add_outs_s_26_ind_0), .y(p2_add_outs_c_25_ind_2), .z(p2_add_outs_c_25_ind_3), .s(p2_add_outs_s_26_ind_1), .c(p2_add_outs_c_26_ind_1) );
HA Normal_Adder_26_2 ( .x(p3_add_outs_c_25_ind_4), .y(p3_add_outs_s_26_ind_1), .s(p3_add_outs_s_26_ind_2), .c(p3_add_outs_c_26_ind_2) );
FA Normal_Adder_27_0 ( .x(p2_add_outs_c_26_ind_0), .y(p2__1db1_), .z(p2_add_outs_c_26_ind_1), .s(p2_add_outs_s_27_ind_0), .c(p2_add_outs_c_27_ind_0) );
HA Normal_Adder_27_1 ( .x(p3_add_outs_c_26_ind_2), .y(p3_add_outs_s_27_ind_0), .s(p3_add_outs_s_27_ind_1), .c(p3_add_outs_c_27_ind_1) );
DFF DFF_0 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_0[1]), .q(p1_add_outs_s_0_ind_1) );
DFF DFF_1 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_0_ind_1), .q(p2_add_outs_s_0_ind_1) );
DFF DFF_2 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_0_ind_1), .q(p3_add_outs_s_0_ind_1) );
DFF DFF_3 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_0_ind_1), .q(p4_add_outs_s_0_ind_1) );
DFF DFF_4 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_1[2]), .q(p1_add_outs_s_1_ind_2) );
DFF DFF_5 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_1_ind_2), .q(p2_add_outs_s_1_ind_2) );
DFF DFF_6 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_1_ind_2), .q(p3_add_outs_s_1_ind_2) );
DFF DFF_7 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_1_ind_2), .q(p4_add_outs_s_1_ind_2) );
DFF DFF_8 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_2_ind_2), .q(p2_add_outs_s_2_ind_2) );
DFF DFF_9 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_2_ind_2), .q(p3_add_outs_s_2_ind_2) );
DFF DFF_10 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_2_ind_2), .q(p4_add_outs_s_2_ind_2) );
DFF DFF_11 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_3_ind_4), .q(p2_add_outs_s_3_ind_4) );
DFF DFF_12 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_3_ind_4), .q(p3_add_outs_s_3_ind_4) );
DFF DFF_13 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_3_ind_4), .q(p4_add_outs_s_3_ind_4) );
DFF DFF_14 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_4_ind_8), .q(p2_add_outs_s_4_ind_8) );
DFF DFF_15 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_4_ind_8), .q(p3_add_outs_s_4_ind_8) );
DFF DFF_16 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_4_ind_8), .q(p4_add_outs_s_4_ind_8) );
DFF DFF_17 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_5_ind_12), .q(p3_add_outs_s_5_ind_12) );
DFF DFF_18 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_5_ind_12), .q(p4_add_outs_s_5_ind_12) );
DFF DFF_19 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_6_ind_14), .q(p3_add_outs_s_6_ind_14) );
DFF DFF_20 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_6_ind_14), .q(p4_add_outs_s_6_ind_14) );
DFF DFF_21 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_7_ind_14), .q(p3_add_outs_s_7_ind_14) );
DFF DFF_22 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_7_ind_14), .q(p4_add_outs_s_7_ind_14) );
DFF DFF_23 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_8_ind_18), .q(p3_add_outs_s_8_ind_18) );
DFF DFF_24 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_8_ind_18), .q(p4_add_outs_s_8_ind_18) );
DFF DFF_25 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_9_ind_22), .q(p3_add_outs_s_9_ind_22) );
DFF DFF_26 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_9_ind_22), .q(p4_add_outs_s_9_ind_22) );
DFF DFF_27 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_10_ind_26), .q(p3_add_outs_s_10_ind_26) );
DFF DFF_28 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_10_ind_26), .q(p4_add_outs_s_10_ind_26) );
DFF DFF_29 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_11_ind_30), .q(p4_add_outs_s_11_ind_30) );
DFF DFF_30 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_12_ind_30), .q(p4_add_outs_s_12_ind_30) );
DFF DFF_31 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_13_ind_30), .q(p4_add_outs_s_13_ind_30) );
DFF DFF_32 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_14_ind_32), .q(p4_add_outs_s_14_ind_32) );
DFF DFF_33 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_15_ind_32), .q(p4_add_outs_s_15_ind_32) );
DFF DFF_34 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_16_ind_30), .q(p4_add_outs_s_16_ind_30) );
DFF DFF_35 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_17_ind_26), .q(p4_add_outs_s_17_ind_26) );
DFF DFF_36 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_18_ind_24), .q(p4_add_outs_s_18_ind_24) );
DFF DFF_37 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_19_ind_24), .q(p4_add_outs_s_19_ind_24) );
DFF DFF_38 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_20_ind_20), .q(p4_add_outs_s_20_ind_20) );
DFF DFF_39 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_21_ind_16), .q(p4_add_outs_s_21_ind_16) );
DFF DFF_40 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_22_ind_12), .q(p4_add_outs_s_22_ind_12) );
DFF DFF_41 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_23_ind_8), .q(p4_add_outs_s_23_ind_8) );
DFF DFF_42 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_24_ind_6), .q(p4_add_outs_s_24_ind_6) );
DFF DFF_43 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_25_ind_4), .q(p4_add_outs_s_25_ind_4) );
DFF DFF_44 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_26_ind_2), .q(p4_add_outs_s_26_ind_2) );
DFF DFF_45 ( .clk(clk), .rst_n(rst_n), .d(p3_add_outs_s_27_ind_1), .q(p4_add_outs_s_27_ind_1) );
DFF DFF_46 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_26[0]), .q(p1_add_outs_c_26_ind_0) );
DFF DFF_47 ( .clk(clk), .rst_n(rst_n), .d({1'b1}), .q(p1__1db1_) );
DFF DFF_48 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_26[0]), .q(p1_add_outs_s_26_ind_0) );
DFF DFF_49 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_25[2]), .q(p1_add_outs_c_25_ind_2) );
DFF DFF_50 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_3[3]), .q(p1_add_outs_s_3_ind_3) );
DFF DFF_51 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_3[2]), .q(p1_add_outs_s_3_ind_2) );
DFF DFF_52 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_2[1]), .q(p1_add_outs_s_2_ind_1) );
DFF DFF_53 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_1[1]), .q(p1_add_outs_c_1_ind_1) );
DFF DFF_54 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_1[2]), .q(p1_add_outs_c_1_ind_2) );
DFF DFF_55 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_5[9]), .q(p1_add_outs_s_5_ind_9) );
DFF DFF_56 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_3[3]), .q(p1_add_outs_c_3_ind_3) );
DFF DFF_57 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_4[5]), .q(p1_add_outs_s_4_ind_5) );
DFF DFF_58 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_4[6]), .q(p1_add_outs_s_4_ind_6) );
DFF DFF_59 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_6[9]), .q(p1_add_outs_s_6_ind_9) );
DFF DFF_60 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_4[6]), .q(p1_add_outs_c_4_ind_6) );
DFF DFF_61 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_5[7]), .q(p1_add_outs_s_5_ind_7) );
DFF DFF_62 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_5[8]), .q(p1_add_outs_s_5_ind_8) );
DFF DFF_63 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_7[9]), .q(p1_add_outs_s_7_ind_9) );
DFF DFF_64 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_6[8]), .q(p1_add_outs_s_6_ind_8) );
DFF DFF_65 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_6[7]), .q(p1_add_outs_s_6_ind_7) );
DFF DFF_66 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_5[9]), .q(p1_add_outs_c_5_ind_9) );
DFF DFF_67 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_7[8]), .q(p1_add_outs_s_7_ind_8) );
DFF DFF_68 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_6[9]), .q(p1_add_outs_c_6_ind_9) );
DFF DFF_69 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_6[6]), .q(p1_add_outs_s_6_ind_6) );
DFF DFF_70 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_6[5]), .q(p1_add_outs_s_6_ind_5) );
DFF DFF_71 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_5[8]), .q(p1_add_outs_c_5_ind_8) );
DFF DFF_72 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_8[12]), .q(p1_add_outs_s_8_ind_12) );
DFF DFF_73 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_7[6]), .q(p1_add_outs_s_7_ind_6) );
DFF DFF_74 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_7[5]), .q(p1_add_outs_s_7_ind_5) );
DFF DFF_75 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_7[7]), .q(p1_add_outs_s_7_ind_7) );
DFF DFF_76 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_9[14]), .q(p1_add_outs_s_9_ind_14) );
DFF DFF_77 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_8[12]), .q(p1_add_outs_c_8_ind_12) );
DFF DFF_78 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_7[8]), .q(p1_add_outs_c_7_ind_8) );
DFF DFF_79 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_8[8]), .q(p1_add_outs_s_8_ind_8) );
DFF DFF_80 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_8[10]), .q(p1_add_outs_s_8_ind_10) );
DFF DFF_81 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_9[15]), .q(p1_add_outs_s_9_ind_15) );
DFF DFF_82 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_7[9]), .q(p1_add_outs_c_7_ind_9) );
DFF DFF_83 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_8[9]), .q(p1_add_outs_s_8_ind_9) );
DFF DFF_84 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_8[11]), .q(p1_add_outs_s_8_ind_11) );
DFF DFF_85 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_11[20]), .q(p1_add_outs_s_11_ind_20) );
DFF DFF_86 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_11[19]), .q(p1_add_outs_s_11_ind_19) );
DFF DFF_87 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_11[21]), .q(p1_add_outs_s_11_ind_21) );
DFF DFF_88 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_10[17]), .q(p1_add_outs_c_10_ind_17) );
DFF DFF_89 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_11[17]), .q(p1_add_outs_s_11_ind_17) );
DFF DFF_90 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_10[18]), .q(p1_add_outs_c_10_ind_18) );
DFF DFF_91 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_11[18]), .q(p1_add_outs_s_11_ind_18) );
DFF DFF_92 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_10[14]), .q(p1_add_outs_s_10_ind_14) );
DFF DFF_93 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_10[13]), .q(p1_add_outs_s_10_ind_13) );
DFF DFF_94 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_10[15]), .q(p1_add_outs_s_10_ind_15) );
DFF DFF_95 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_10[12]), .q(p1_add_outs_s_10_ind_12) );
DFF DFF_96 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_10[11]), .q(p1_add_outs_s_10_ind_11) );
DFF DFF_97 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_9[14]), .q(p1_add_outs_c_9_ind_14) );
DFF DFF_98 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_10[17]), .q(p1_add_outs_s_10_ind_17) );
DFF DFF_99 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_10[18]), .q(p1_add_outs_s_10_ind_18) );
DFF DFF_100 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_9[12]), .q(p1_add_outs_s_9_ind_12) );
DFF DFF_101 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_9[11]), .q(p1_add_outs_s_9_ind_11) );
DFF DFF_102 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_9[13]), .q(p1_add_outs_s_9_ind_13) );
DFF DFF_103 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_9[15]), .q(p1_add_outs_c_9_ind_15) );
DFF DFF_104 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_10[16]), .q(p1_add_outs_s_10_ind_16) );
DFF DFF_105 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_9[9]), .q(p1_add_outs_s_9_ind_9) );
DFF DFF_106 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_9[10]), .q(p1_add_outs_s_9_ind_10) );
DFF DFF_107 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_8[11]), .q(p1_add_outs_c_8_ind_11) );
DFF DFF_108 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_12[17]), .q(p1_add_outs_s_12_ind_17) );
DFF DFF_109 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_11[21]), .q(p1_add_outs_c_11_ind_21) );
DFF DFF_110 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_11[15]), .q(p1_add_outs_s_11_ind_15) );
DFF DFF_111 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_11[14]), .q(p1_add_outs_s_11_ind_14) );
DFF DFF_112 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_11[16]), .q(p1_add_outs_s_11_ind_16) );
DFF DFF_113 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_11[19]), .q(p1_add_outs_c_11_ind_19) );
DFF DFF_114 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_12[16]), .q(p1_add_outs_s_12_ind_16) );
DFF DFF_115 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_11[20]), .q(p1_add_outs_c_11_ind_20) );
DFF DFF_116 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_12[19]), .q(p1_add_outs_s_12_ind_19) );
DFF DFF_117 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_12[18]), .q(p1_add_outs_s_12_ind_18) );
DFF DFF_118 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_12[20]), .q(p1_add_outs_s_12_ind_20) );
DFF DFF_119 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_13[19]), .q(p1_add_outs_s_13_ind_19) );
DFF DFF_120 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_13[18]), .q(p1_add_outs_s_13_ind_18) );
DFF DFF_121 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_13[20]), .q(p1_add_outs_s_13_ind_20) );
DFF DFF_122 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_15[21]), .q(p1_add_outs_s_15_ind_21) );
DFF DFF_123 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_13[18]), .q(p1_add_outs_c_13_ind_18) );
DFF DFF_124 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_14[18]), .q(p1_add_outs_s_14_ind_18) );
DFF DFF_125 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_13[19]), .q(p1_add_outs_c_13_ind_19) );
DFF DFF_126 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_13[17]), .q(p1_add_outs_s_13_ind_17) );
DFF DFF_127 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_12[20]), .q(p1_add_outs_c_12_ind_20) );
DFF DFF_128 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_12[14]), .q(p1_add_outs_s_12_ind_14) );
DFF DFF_129 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_11[18]), .q(p1_add_outs_c_11_ind_18) );
DFF DFF_130 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_12[15]), .q(p1_add_outs_s_12_ind_15) );
DFF DFF_131 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_15[19]), .q(p1_add_outs_s_15_ind_19) );
DFF DFF_132 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_15[20]), .q(p1_add_outs_s_15_ind_20) );
DFF DFF_133 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_14[16]), .q(p1_add_outs_s_14_ind_16) );
DFF DFF_134 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_14[15]), .q(p1_add_outs_s_14_ind_15) );
DFF DFF_135 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_14[17]), .q(p1_add_outs_s_14_ind_17) );
DFF DFF_136 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_14[21]), .q(p1_add_outs_s_14_ind_21) );
DFF DFF_137 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_14[20]), .q(p1_add_outs_s_14_ind_20) );
DFF DFF_138 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_12[18]), .q(p1_add_outs_c_12_ind_18) );
DFF DFF_139 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_13[16]), .q(p1_add_outs_s_13_ind_16) );
DFF DFF_140 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_12[19]), .q(p1_add_outs_c_12_ind_19) );
DFF DFF_141 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_14[19]), .q(p1_add_outs_s_14_ind_19) );
DFF DFF_142 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_13[20]), .q(p1_add_outs_c_13_ind_20) );
DFF DFF_143 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_13[14]), .q(p1_add_outs_s_13_ind_14) );
DFF DFF_144 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_12[17]), .q(p1_add_outs_c_12_ind_17) );
DFF DFF_145 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_13[15]), .q(p1_add_outs_s_13_ind_15) );
DFF DFF_146 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_15[18]), .q(p1_add_outs_s_15_ind_18) );
DFF DFF_147 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_14[21]), .q(p1_add_outs_c_14_ind_21) );
DFF DFF_148 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_14[14]), .q(p1_add_outs_s_14_ind_14) );
DFF DFF_149 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_14[13]), .q(p1_add_outs_s_14_ind_13) );
DFF DFF_150 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_13[17]), .q(p1_add_outs_c_13_ind_17) );
DFF DFF_151 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_15[17]), .q(p1_add_outs_s_15_ind_17) );
DFF DFF_152 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_15[16]), .q(p1_add_outs_s_15_ind_16) );
DFF DFF_153 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_14[20]), .q(p1_add_outs_c_14_ind_20) );
DFF DFF_154 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_17[16]), .q(p1_add_outs_s_17_ind_16) );
DFF DFF_155 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_17[15]), .q(p1_add_outs_s_17_ind_15) );
DFF DFF_156 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_15[19]), .q(p1_add_outs_c_15_ind_19) );
DFF DFF_157 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_16[15]), .q(p1_add_outs_s_16_ind_15) );
DFF DFF_158 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_15[20]), .q(p1_add_outs_c_15_ind_20) );
DFF DFF_159 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_17[14]), .q(p1_add_outs_s_17_ind_14) );
DFF DFF_160 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_17[13]), .q(p1_add_outs_s_17_ind_13) );
DFF DFF_161 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_16[13]), .q(p1_add_outs_s_16_ind_13) );
DFF DFF_162 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_15[18]), .q(p1_add_outs_c_15_ind_18) );
DFF DFF_163 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_16[14]), .q(p1_add_outs_s_16_ind_14) );
DFF DFF_164 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_16[18]), .q(p1_add_outs_s_16_ind_18) );
DFF DFF_165 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_16[17]), .q(p1_add_outs_s_16_ind_17) );
DFF DFF_166 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_16[19]), .q(p1_add_outs_s_16_ind_19) );
DFF DFF_167 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_16[16]), .q(p1_add_outs_s_16_ind_16) );
DFF DFF_168 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_15[21]), .q(p1_add_outs_c_15_ind_21) );
DFF DFF_169 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_14[19]), .q(p1_add_outs_c_14_ind_19) );
DFF DFF_170 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_15[14]), .q(p1_add_outs_s_15_ind_14) );
DFF DFF_171 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_15[15]), .q(p1_add_outs_s_15_ind_15) );
DFF DFF_172 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_19[15]), .q(p1_add_outs_s_19_ind_15) );
DFF DFF_173 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_17[15]), .q(p1_add_outs_c_17_ind_15) );
DFF DFF_174 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_18[12]), .q(p1_add_outs_s_18_ind_12) );
DFF DFF_175 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_17[16]), .q(p1_add_outs_c_17_ind_16) );
DFF DFF_176 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_16[18]), .q(p1_add_outs_c_16_ind_18) );
DFF DFF_177 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_16[17]), .q(p1_add_outs_c_16_ind_17) );
DFF DFF_178 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_16[19]), .q(p1_add_outs_c_16_ind_19) );
DFF DFF_179 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_18[13]), .q(p1_add_outs_s_18_ind_13) );
DFF DFF_180 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_18[14]), .q(p1_add_outs_s_18_ind_14) );
DFF DFF_181 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_17[11]), .q(p1_add_outs_s_17_ind_11) );
DFF DFF_182 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_16[16]), .q(p1_add_outs_c_16_ind_16) );
DFF DFF_183 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_17[12]), .q(p1_add_outs_s_17_ind_12) );
DFF DFF_184 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_20[11]), .q(p1_add_outs_s_20_ind_11) );
DFF DFF_185 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_20[12]), .q(p1_add_outs_s_20_ind_12) );
DFF DFF_186 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_18[13]), .q(p1_add_outs_c_18_ind_13) );
DFF DFF_187 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_19[9]), .q(p1_add_outs_s_19_ind_9) );
DFF DFF_188 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_19[11]), .q(p1_add_outs_s_19_ind_11) );
DFF DFF_189 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_19[15]), .q(p1_add_outs_c_19_ind_15) );
DFF DFF_190 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_19[14]), .q(p1_add_outs_c_19_ind_14) );
DFF DFF_191 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_20[10]), .q(p1_add_outs_s_20_ind_10) );
DFF DFF_192 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_19[14]), .q(p1_add_outs_s_19_ind_14) );
DFF DFF_193 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_18[9]), .q(p1_add_outs_s_18_ind_9) );
DFF DFF_194 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_18[8]), .q(p1_add_outs_s_18_ind_8) );
DFF DFF_195 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_17[13]), .q(p1_add_outs_c_17_ind_13) );
DFF DFF_196 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_18[10]), .q(p1_add_outs_s_18_ind_10) );
DFF DFF_197 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_17[14]), .q(p1_add_outs_c_17_ind_14) );
DFF DFF_198 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_18[11]), .q(p1_add_outs_s_18_ind_11) );
DFF DFF_199 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_18[14]), .q(p1_add_outs_c_18_ind_14) );
DFF DFF_200 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_19[12]), .q(p1_add_outs_s_19_ind_12) );
DFF DFF_201 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_19[13]), .q(p1_add_outs_s_19_ind_13) );
DFF DFF_202 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_21[7]), .q(p1_add_outs_s_21_ind_7) );
DFF DFF_203 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_21[8]), .q(p1_add_outs_s_21_ind_8) );
DFF DFF_204 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_20[8]), .q(p1_add_outs_s_20_ind_8) );
DFF DFF_205 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_19[13]), .q(p1_add_outs_c_19_ind_13) );
DFF DFF_206 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_20[9]), .q(p1_add_outs_s_20_ind_9) );
DFF DFF_207 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_23[3]), .q(p1_add_outs_s_23_ind_3) );
DFF DFF_208 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_21[8]), .q(p1_add_outs_c_21_ind_8) );
DFF DFF_209 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_22[4]), .q(p1_add_outs_s_22_ind_4) );
DFF DFF_210 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_22[5]), .q(p1_add_outs_s_22_ind_5) );
DFF DFF_211 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_22[3]), .q(p1_add_outs_s_22_ind_3) );
DFF DFF_212 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_21[6]), .q(p1_add_outs_c_21_ind_6) );
DFF DFF_213 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_21[7]), .q(p1_add_outs_c_21_ind_7) );
DFF DFF_214 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_21[5]), .q(p1_add_outs_s_21_ind_5) );
DFF DFF_215 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_21[4]), .q(p1_add_outs_s_21_ind_4) );
DFF DFF_216 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_20[10]), .q(p1_add_outs_c_20_ind_10) );
DFF DFF_217 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_20[11]), .q(p1_add_outs_c_20_ind_11) );
DFF DFF_218 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_21[6]), .q(p1_add_outs_s_21_ind_6) );
DFF DFF_219 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_20[12]), .q(p1_add_outs_c_20_ind_12) );
DFF DFF_220 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_25[2]), .q(p1_add_outs_s_25_ind_2) );
DFF DFF_221 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_24[2]), .q(p1_add_outs_s_24_ind_2) );
DFF DFF_222 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_23[2]), .q(p1_add_outs_c_23_ind_2) );
DFF DFF_223 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_24[1]), .q(p1_add_outs_s_24_ind_1) );
DFF DFF_224 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_23[3]), .q(p1_add_outs_c_23_ind_3) );
DFF DFF_225 ( .clk(clk), .rst_n(rst_n), .d(add_outs_s_23[2]), .q(p1_add_outs_s_23_ind_2) );
DFF DFF_226 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_22[4]), .q(p1_add_outs_c_22_ind_4) );
DFF DFF_227 ( .clk(clk), .rst_n(rst_n), .d(add_outs_c_22[5]), .q(p1_add_outs_c_22_ind_5) );
DFF DFF_228 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_26_ind_0), .q(p2_add_outs_c_26_ind_0) );
DFF DFF_229 ( .clk(clk), .rst_n(rst_n), .d(p1__1db1_), .q(p2__1db1_) );
DFF DFF_230 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_26_ind_0), .q(p2_add_outs_s_26_ind_0) );
DFF DFF_231 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_25_ind_2), .q(p2_add_outs_c_25_ind_2) );
DFF DFF_232 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_25_ind_3), .q(p2_add_outs_c_25_ind_3) );
DFF DFF_233 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_25_ind_3), .q(p2_add_outs_s_25_ind_3) );
DFF DFF_234 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_21_ind_12), .q(p2_add_outs_s_21_ind_12) );
DFF DFF_235 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_20_ind_17), .q(p2_add_outs_c_20_ind_17) );
DFF DFF_236 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_21_ind_13), .q(p2_add_outs_s_21_ind_13) );
DFF DFF_237 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_15_ind_28), .q(p2_add_outs_s_15_ind_28) );
DFF DFF_238 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_11_ind_27), .q(p2_add_outs_s_11_ind_27) );
DFF DFF_239 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_7_ind_13), .q(p2_add_outs_c_7_ind_13) );
DFF DFF_240 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_8_ind_15), .q(p2_add_outs_s_8_ind_15) );
DFF DFF_241 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_8_ind_16), .q(p2_add_outs_s_8_ind_16) );
DFF DFF_242 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_7_ind_13), .q(p2_add_outs_s_7_ind_13) );
DFF DFF_243 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_6_ind_13), .q(p2_add_outs_c_6_ind_13) );
DFF DFF_244 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_6_ind_13), .q(p2_add_outs_s_6_ind_13) );
DFF DFF_245 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_5_ind_11), .q(p2_add_outs_s_5_ind_11) );
DFF DFF_246 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_4_ind_8), .q(p2_add_outs_c_4_ind_8) );
DFF DFF_247 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_8_ind_16), .q(p2_add_outs_c_8_ind_16) );
DFF DFF_248 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_9_ind_19), .q(p2_add_outs_s_9_ind_19) );
DFF DFF_249 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_9_ind_20), .q(p2_add_outs_s_9_ind_20) );
DFF DFF_250 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_10_ind_23), .q(p2_add_outs_s_10_ind_23) );
DFF DFF_251 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_9_ind_20), .q(p2_add_outs_c_9_ind_20) );
DFF DFF_252 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_10_ind_24), .q(p2_add_outs_s_10_ind_24) );
DFF DFF_253 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_12_ind_26), .q(p2_add_outs_s_12_ind_26) );
DFF DFF_254 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_12_ind_25), .q(p2_add_outs_s_12_ind_25) );
DFF DFF_255 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_10_ind_24), .q(p2_add_outs_c_10_ind_24) );
DFF DFF_256 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_10_ind_23), .q(p2_add_outs_c_10_ind_23) );
DFF DFF_257 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_11_ind_26), .q(p2_add_outs_s_11_ind_26) );
DFF DFF_258 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_14_ind_28), .q(p2_add_outs_s_14_ind_28) );
DFF DFF_259 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_14_ind_27), .q(p2_add_outs_s_14_ind_27) );
DFF DFF_260 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_12_ind_25), .q(p2_add_outs_c_12_ind_25) );
DFF DFF_261 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_13_ind_24), .q(p2_add_outs_s_13_ind_24) );
DFF DFF_262 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_12_ind_26), .q(p2_add_outs_c_12_ind_26) );
DFF DFF_263 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_14_ind_26), .q(p2_add_outs_s_14_ind_26) );
DFF DFF_264 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_13_ind_25), .q(p2_add_outs_c_13_ind_25) );
DFF DFF_265 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_13_ind_26), .q(p2_add_outs_c_13_ind_26) );
DFF DFF_266 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_13_ind_26), .q(p2_add_outs_s_13_ind_26) );
DFF DFF_267 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_13_ind_25), .q(p2_add_outs_s_13_ind_25) );
DFF DFF_268 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_11_ind_26), .q(p2_add_outs_c_11_ind_26) );
DFF DFF_269 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_12_ind_24), .q(p2_add_outs_s_12_ind_24) );
DFF DFF_270 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_11_ind_27), .q(p2_add_outs_c_11_ind_27) );
DFF DFF_271 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_14_ind_28), .q(p2_add_outs_c_14_ind_28) );
DFF DFF_272 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_15_ind_26), .q(p2_add_outs_s_15_ind_26) );
DFF DFF_273 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_15_ind_27), .q(p2_add_outs_s_15_ind_27) );
DFF DFF_274 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_18_ind_21), .q(p2_add_outs_s_18_ind_21) );
DFF DFF_275 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_18_ind_20), .q(p2_add_outs_s_18_ind_20) );
DFF DFF_276 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_17_ind_22), .q(p2_add_outs_c_17_ind_22) );
DFF DFF_277 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_16_ind_25), .q(p2_add_outs_c_16_ind_25) );
DFF DFF_278 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_17_ind_20), .q(p2_add_outs_s_17_ind_20) );
DFF DFF_279 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_17_ind_21), .q(p2_add_outs_s_17_ind_21) );
DFF DFF_280 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_17_ind_22), .q(p2_add_outs_s_17_ind_22) );
DFF DFF_281 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_15_ind_28), .q(p2_add_outs_c_15_ind_28) );
DFF DFF_282 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_16_ind_24), .q(p2_add_outs_s_16_ind_24) );
DFF DFF_283 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_16_ind_25), .q(p2_add_outs_s_16_ind_25) );
DFF DFF_284 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_16_ind_23), .q(p2_add_outs_s_16_ind_23) );
DFF DFF_285 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_16_ind_22), .q(p2_add_outs_s_16_ind_22) );
DFF DFF_286 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_15_ind_27), .q(p2_add_outs_c_15_ind_27) );
DFF DFF_287 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_19_ind_20), .q(p2_add_outs_s_19_ind_20) );
DFF DFF_288 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_18_ind_21), .q(p2_add_outs_c_18_ind_21) );
DFF DFF_289 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_19_ind_19), .q(p2_add_outs_s_19_ind_19) );
DFF DFF_290 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_19_ind_18), .q(p2_add_outs_s_19_ind_18) );
DFF DFF_291 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_18_ind_20), .q(p2_add_outs_c_18_ind_20) );
DFF DFF_292 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_20_ind_16), .q(p2_add_outs_s_20_ind_16) );
DFF DFF_293 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_19_ind_20), .q(p2_add_outs_c_19_ind_20) );
DFF DFF_294 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_20_ind_17), .q(p2_add_outs_s_20_ind_17) );
DFF DFF_295 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_23_ind_6), .q(p2_add_outs_s_23_ind_6) );
DFF DFF_296 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_22_ind_9), .q(p2_add_outs_c_22_ind_9) );
DFF DFF_297 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_21_ind_13), .q(p2_add_outs_c_21_ind_13) );
DFF DFF_298 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_22_ind_8), .q(p2_add_outs_s_22_ind_8) );
DFF DFF_299 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_22_ind_9), .q(p2_add_outs_s_22_ind_9) );
DFF DFF_300 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_s_24_ind_4), .q(p2_add_outs_s_24_ind_4) );
DFF DFF_301 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_23_ind_5), .q(p2_add_outs_c_23_ind_5) );
DFF DFF_302 ( .clk(clk), .rst_n(rst_n), .d(p1_add_outs_c_23_ind_6), .q(p2_add_outs_c_23_ind_6) );
DFF DFF_303 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_27_ind_0), .q(p3_add_outs_s_27_ind_0) );
DFF DFF_304 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_26_ind_1), .q(p3_add_outs_s_26_ind_1) );
DFF DFF_305 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_c_24_ind_5), .q(p3_add_outs_c_24_ind_5) );
DFF DFF_306 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_25_ind_3), .q(p3_add_outs_s_25_ind_3) );
DFF DFF_307 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_c_23_ind_7), .q(p3_add_outs_c_23_ind_7) );
DFF DFF_308 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_24_ind_5), .q(p3_add_outs_s_24_ind_5) );
DFF DFF_309 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_23_ind_7), .q(p3_add_outs_s_23_ind_7) );
DFF DFF_310 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_22_ind_10), .q(p3_add_outs_s_22_ind_10) );
DFF DFF_311 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_c_21_ind_14), .q(p3_add_outs_c_21_ind_14) );
DFF DFF_312 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_c_21_ind_15), .q(p3_add_outs_c_21_ind_15) );
DFF DFF_313 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_21_ind_15), .q(p3_add_outs_s_21_ind_15) );
DFF DFF_314 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_c_19_ind_23), .q(p3_add_outs_c_19_ind_23) );
DFF DFF_315 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_20_ind_19), .q(p3_add_outs_s_20_ind_19) );
DFF DFF_316 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_19_ind_23), .q(p3_add_outs_s_19_ind_23) );
DFF DFF_317 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_18_ind_23), .q(p3_add_outs_s_18_ind_23) );
DFF DFF_318 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_c_17_ind_25), .q(p3_add_outs_c_17_ind_25) );
DFF DFF_319 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_17_ind_25), .q(p3_add_outs_s_17_ind_25) );
DFF DFF_320 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_16_ind_28), .q(p3_add_outs_s_16_ind_28) );
DFF DFF_321 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_c_15_ind_30), .q(p3_add_outs_c_15_ind_30) );
DFF DFF_322 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_c_15_ind_31), .q(p3_add_outs_c_15_ind_31) );
DFF DFF_323 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_15_ind_31), .q(p3_add_outs_s_15_ind_31) );
DFF DFF_324 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_14_ind_31), .q(p3_add_outs_s_14_ind_31) );
DFF DFF_325 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_c_13_ind_29), .q(p3_add_outs_c_13_ind_29) );
DFF DFF_326 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_13_ind_29), .q(p3_add_outs_s_13_ind_29) );
DFF DFF_327 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_c_12_ind_29), .q(p3_add_outs_c_12_ind_29) );
DFF DFF_328 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_12_ind_29), .q(p3_add_outs_s_12_ind_29) );
DFF DFF_329 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_c_10_ind_26), .q(p3_add_outs_c_10_ind_26) );
DFF DFF_330 ( .clk(clk), .rst_n(rst_n), .d(p2_add_outs_s_11_ind_29), .q(p3_add_outs_s_11_ind_29) );


//==================================================================
// Output
//==================================================================
assign cout = {p4_add_outs_s_27_ind_1, p4_add_outs_s_26_ind_2, p4_add_outs_s_25_ind_4, p4_add_outs_s_24_ind_6, p4_add_outs_s_23_ind_8, p4_add_outs_s_22_ind_12, p4_add_outs_s_21_ind_16, p4_add_outs_s_20_ind_20, p4_add_outs_s_19_ind_24, p4_add_outs_s_18_ind_24, p4_add_outs_s_17_ind_26, p4_add_outs_s_16_ind_30, p4_add_outs_s_15_ind_32, p4_add_outs_s_14_ind_32, p4_add_outs_s_13_ind_30, p4_add_outs_s_12_ind_30, p4_add_outs_s_11_ind_30, p4_add_outs_s_10_ind_26, p4_add_outs_s_9_ind_22, p4_add_outs_s_8_ind_18, p4_add_outs_s_7_ind_14, p4_add_outs_s_6_ind_14, p4_add_outs_s_5_ind_12, p4_add_outs_s_4_ind_8, p4_add_outs_s_3_ind_4, p4_add_outs_s_2_ind_2, p4_add_outs_s_1_ind_2, p4_add_outs_s_0_ind_1};
assign out = cout >> 16;

endmodule


//=========================== Submodules ===========================//

module HA (input x, input y, output s, output c);
    assign s = x ^ y;
    assign c = x && y;
endmodule

module FA (input x, input y, input z, output s, output c);
    assign s = x ^ y ^ z;
    assign c = (x && y) || (y && z) || (z && x);
endmodule

module DFF (input clk, input rst_n, input d, output reg q);
    always @(posedge clk, negedge rst_n) begin
        if (!rst_n) q <= 0;
        else        q <= d;
    end
endmodule
