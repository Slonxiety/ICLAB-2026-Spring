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

reg [11:0] I_blc_pipe;

// LSC (counter + 1)
wire [11:0] weighted_gain;
reg  [11:0] LSC_out;
wire [11:0] LSC_out_d;

// DPC (counter + 2 + 35)
reg [11:0] DPC_pipe   [68:0];
reg [11:0] DPC_pipe_d [68:0];

reg [11:0] DPC_table [4:0] [4:0];
reg  [4:0] DPC_h_flip, DPC_h_flip_d;
reg  [4:0] DPC_v_flip, DPC_v_flip_d;

wire [11:0] median [3:0];
wire [12:0] SAD    [3:0];
wire [11:0] target;

reg [11:0] DPC_out, DPC_out_d;

// Bilinear Demosaicing (counter + 38 + 185) (+32 + 1)
parameter BD_PIPE_LENGTH = 228;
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
        I_blc_pipe <= 0;
    end
    else begin
        counter    <= counter_d;
        I_blc      <= I_blc_d;
        I_blc_pipe <= I_blc;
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

wire [13:0] LSC_mult_out = (weighted_gain * I_blc_pipe + 512) >> 10; // 12 should be fine too(?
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

wire [7:0] DPC_counter_next = (counter_d - 38);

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
    //DPC_table[i][j] = DPC_pipe[68 - (      i * 16 +       j)];
    DPC_table[0][0] = DPC_pipe[68 - (16 * 0 + 0) - 32 * (DPC_v_flip[0] + DPC_v_flip[1]) - 2 * (DPC_h_flip[0] + DPC_h_flip[1])];
    DPC_table[1][0] = DPC_pipe[68 - (16 * 1 + 0) - 32 * (                DPC_v_flip[1]) - 2 * (DPC_h_flip[0] + DPC_h_flip[1])];
    DPC_table[2][0] = DPC_pipe[68 - (16 * 2 + 0) - 32 * (                            0) - 2 * (DPC_h_flip[0] + DPC_h_flip[1])];
    DPC_table[3][0] = DPC_pipe[68 - (16 * 3 + 0) + 32 * (                DPC_v_flip[3]) - 2 * (DPC_h_flip[0] + DPC_h_flip[1])];
    DPC_table[4][0] = DPC_pipe[68 - (16 * 4 + 0) + 32 * (DPC_v_flip[4] + DPC_v_flip[3]) - 2 * (DPC_h_flip[0] + DPC_h_flip[1])];
    
    DPC_table[0][1] = DPC_pipe[68 - (16 * 0 + 1) - 32 * (DPC_v_flip[0] + DPC_v_flip[1]) - 2 * (                DPC_h_flip[1])];
    DPC_table[1][1] = DPC_pipe[68 - (16 * 1 + 1) - 32 * (                DPC_v_flip[1]) - 2 * (                DPC_h_flip[1])];
    DPC_table[2][1] = DPC_pipe[68 - (16 * 2 + 1) - 32 * (                            0) - 2 * (                DPC_h_flip[1])];
    DPC_table[3][1] = DPC_pipe[68 - (16 * 3 + 1) + 32 * (                DPC_v_flip[3]) - 2 * (                DPC_h_flip[1])];
    DPC_table[4][1] = DPC_pipe[68 - (16 * 4 + 1) + 32 * (DPC_v_flip[4] + DPC_v_flip[3]) - 2 * (                DPC_h_flip[1])];
    
    DPC_table[0][2] = DPC_pipe[68 - (16 * 0 + 2) - 32 * (DPC_v_flip[0] + DPC_v_flip[1]) - 2 * (                            0)];
    DPC_table[1][2] = DPC_pipe[68 - (16 * 1 + 2) - 32 * (                DPC_v_flip[1]) - 2 * (                            0)];
    DPC_table[2][2] = DPC_pipe[68 - (16 * 2 + 2) - 32 * (                            0) - 2 * (                            0)];
    DPC_table[3][2] = DPC_pipe[68 - (16 * 3 + 2) + 32 * (                DPC_v_flip[3]) - 2 * (                            0)];
    DPC_table[4][2] = DPC_pipe[68 - (16 * 4 + 2) + 32 * (DPC_v_flip[4] + DPC_v_flip[3]) - 2 * (                            0)];
    
    DPC_table[0][3] = DPC_pipe[68 - (16 * 0 + 3) - 32 * (DPC_v_flip[0] + DPC_v_flip[1]) + 2 * (                DPC_h_flip[3])];
    DPC_table[1][3] = DPC_pipe[68 - (16 * 1 + 3) - 32 * (                DPC_v_flip[1]) + 2 * (                DPC_h_flip[3])];
    DPC_table[2][3] = DPC_pipe[68 - (16 * 2 + 3) - 32 * (                            0) + 2 * (                DPC_h_flip[3])];
    DPC_table[3][3] = DPC_pipe[68 - (16 * 3 + 3) + 32 * (                DPC_v_flip[3]) + 2 * (                DPC_h_flip[3])];
    DPC_table[4][3] = DPC_pipe[68 - (16 * 4 + 3) + 32 * (DPC_v_flip[4] + DPC_v_flip[3]) + 2 * (                DPC_h_flip[3])];

    DPC_table[0][4] = DPC_pipe[68 - (16 * 0 + 4) - 32 * (DPC_v_flip[0] + DPC_v_flip[1]) + 2 * (DPC_h_flip[4] + DPC_h_flip[3])];
    DPC_table[1][4] = DPC_pipe[68 - (16 * 1 + 4) - 32 * (                DPC_v_flip[1]) + 2 * (DPC_h_flip[4] + DPC_h_flip[3])];
    DPC_table[2][4] = DPC_pipe[68 - (16 * 2 + 4) - 32 * (                            0) + 2 * (DPC_h_flip[4] + DPC_h_flip[3])];
    DPC_table[3][4] = DPC_pipe[68 - (16 * 3 + 4) + 32 * (                DPC_v_flip[3]) + 2 * (DPC_h_flip[4] + DPC_h_flip[3])];
    DPC_table[4][4] = DPC_pipe[68 - (16 * 4 + 4) + 32 * (DPC_v_flip[4] + DPC_v_flip[3]) + 2 * (DPC_h_flip[4] + DPC_h_flip[3])];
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


wire [11:0] original = DPC_pipe[34 + 3];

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

    output reg [11:0] weighted_gain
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
reg [11:0] weighted_gain_d;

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

always @(*) begin
    weighted_gain_d = 0;
    if (mux_valid) begin
        case ({2'b0, y_0, 2'b0, x_0})
            8'h00: weighted_gain_d = (mux_out[0] * (256 * 256) + mux_out[2] * (256 *   0) + mux_out[1] * (  0 * 256) + mux_out[3] * (  0 *   0) + 32768) >> 16;
            8'h01: weighted_gain_d = (mux_out[0] * (171 * 256) + mux_out[2] * (171 *   0) + mux_out[1] * ( 85 * 256) + mux_out[3] * ( 85 *   0) + 32768) >> 16;
            8'h02: weighted_gain_d = (mux_out[0] * ( 85 * 256) + mux_out[2] * ( 85 *   0) + mux_out[1] * (171 * 256) + mux_out[3] * (171 *   0) + 32768) >> 16;

            8'h10: weighted_gain_d = (mux_out[0] * (256 * 171) + mux_out[2] * (256 *  85) + mux_out[1] * (  0 * 171) + mux_out[3] * (  0 *  85) + 32768) >> 16;
            8'h11: weighted_gain_d = (mux_out[0] * (171 * 171) + mux_out[2] * (171 *  85) + mux_out[1] * ( 85 * 171) + mux_out[3] * ( 85 *  85) + 32768) >> 16;
            8'h12: weighted_gain_d = (mux_out[0] * ( 85 * 171) + mux_out[2] * ( 85 *  85) + mux_out[1] * (171 * 171) + mux_out[3] * (171 *  85) + 32768) >> 16;

            8'h20: weighted_gain_d = (mux_out[0] * (256 *  85) + mux_out[2] * (256 * 171) + mux_out[1] * (  0 *  85) + mux_out[3] * (  0 * 171) + 32768) >> 16;
            8'h21: weighted_gain_d = (mux_out[0] * (171 *  85) + mux_out[2] * (171 * 171) + mux_out[1] * ( 85 *  85) + mux_out[3] * ( 85 * 171) + 32768) >> 16;
            8'h22: weighted_gain_d = (mux_out[0] * ( 85 *  85) + mux_out[2] * ( 85 * 171) + mux_out[1] * (171 *  85) + mux_out[3] * (171 * 171) + 32768) >> 16;
        endcase
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        weighted_gain <= 0;
    end
    else begin
        weighted_gain <= weighted_gain_d;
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

wire [11:0] temp     [5:0];
reg  [11:0] sorted   [3:0];
wire [11:0] sorted_d [3:0];
wire [12:0] twice_median;

wire [11:0] median_d;
wire [12:0] SAD_d;

assign temp[0] = (vec_0 > vec_1)? vec_0 : vec_1;
assign temp[1] = (vec_0 > vec_1)? vec_1 : vec_0;
assign temp[2] = (vec_2 > vec_3)? vec_2 : vec_3;
assign temp[3] = (vec_2 > vec_3)? vec_3 : vec_2;

assign sorted_d[0] = (temp[0] > temp[2])? temp[0] : temp[2];
assign temp[4]   = (temp[1] > temp[3])? temp[1] : temp[3];
assign temp[5]   = (temp[0] > temp[2])? temp[2] : temp[0];
assign sorted_d[3] = (temp[1] > temp[3])? temp[3] : temp[1];

assign sorted_d[1] = (temp[4] > temp[5])? temp[4] : temp[5];
assign sorted_d[2] = (temp[4] > temp[5])? temp[5] : temp[4];

assign twice_median = (sorted[1] + sorted[2]);
assign median_d     = (twice_median >> 1);
assign SAD_d        = (sorted[0] + sorted[1] - sorted[2] - sorted[3]);

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        vec_0 <= 0;
        vec_1 <= 0;
        vec_2 <= 0;
        vec_3 <= 0;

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

wire [12:0] SAD_temp [1:0];
wire [11:0] median_temp [1:0];

assign SAD_temp[0] = (SAD_0 > SAD_1)? SAD_1 : SAD_0;
assign SAD_temp[1] = (SAD_2 > SAD_3)? SAD_3 : SAD_2;

assign median_temp[0] = (SAD_0 > SAD_1)? median_1 : median_0;
assign median_temp[1] = (SAD_2 > SAD_3)? median_3 : median_2;

assign median = (SAD_temp[0] > SAD_temp[1])? median_temp[1] : median_temp[0];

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

