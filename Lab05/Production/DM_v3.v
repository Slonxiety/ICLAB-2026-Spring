module DM(
    clk,
    rst_n,
    i_valid,
    i_iter,
    i_mode,
    i_data,
    i_weight,
    o_valid,
    o_data
);

input       clk, rst_n, i_valid;
input       [7:0] i_data;
input       [2:0] i_iter;
input       [1:0] i_mode;
input       [3:0] i_weight;

output reg  o_valid;
output reg  [7:0] o_data;

integer i, j;

// Matrix Const
parameter matrix_I = {8'd1, 8'd0, 8'd0, 8'd0,
                      8'd0, 8'd1, 8'd0, 8'd0,
                      8'd0, 8'd0, 8'd1, 8'd0,
                      8'd0, 8'd0, 8'd0, 8'd1};

parameter matrix_2I = {8'd2, 8'd0, 8'd0, 8'd0,
                       8'd0, 8'd2, 8'd0, 8'd0,
                       8'd0, 8'd0, 8'd2, 8'd0,
                       8'd0, 8'd0, 8'd0, 8'd2};

parameter matrix_3I = {8'd3, 8'd0, 8'd0, 8'd0,
                       8'd0, 8'd3, 8'd0, 8'd0,
                       8'd0, 8'd0, 8'd3, 8'd0,
                       8'd0, 8'd0, 8'd0, 8'd3};
                      
parameter matrix_grad = {8'd0, 8'd0, 8'd0, 8'd0,
                         8'd0, 8'd1, 8'd0, 8'd0,
                         8'd0, 8'd0, 8'd2, 8'd0,
                         8'd0, 8'd0, 8'd0, 8'd3};

parameter matrix_n_I = {-8'd1,  8'd0,  8'd0,  8'd0,
                         8'd0, -8'd1,  8'd0,  8'd0,
                         8'd0,  8'd0, -8'd1,  8'd0,
                         8'd0,  8'd0,  8'd0, -8'd1};

parameter matrix_n_f72 = {-8'd72, -8'd72, -8'd72, -8'd72,
                          -8'd72, -8'd72, -8'd72, -8'd72,
                          -8'd72, -8'd72, -8'd72, -8'd72,
                          -8'd72, -8'd72, -8'd72, -8'd72 };

// SRAM
parameter SRAM_FLOAT = 2'd0;
parameter SRAM_STAND = 2'd1;
parameter SRAM_READ  = 2'd2;
parameter SRAM_WRITE = 2'd3;

// Mat Mac normalizer
parameter NORM_R0  = 3'd0;
parameter NORM_R2  = 3'd1;
parameter NORM_R3  = 3'd2;
parameter NORM_R4  = 3'd3;
parameter NORM_R6  = 3'd4;
parameter NORM_R16 = 3'd5;

// states
parameter S_AWAIT_WEIGHT = 4'd0;
parameter S_IN_KERNEL_1  = 4'd1;
parameter S_IN_W_MATRIX  = 4'd2;
parameter S_IN_KERNEL_2  = 4'd3;

parameter S_AWAIT_IMAGE  = 4'd4;
parameter S_IN_IMAGE     = 4'd5;
parameter S_CALC_A       = 4'd6;
parameter S_CALC_QKV     = 4'd7;
parameter S_CALC_SFM     = 4'd8;
parameter S_CALC_SFMV    = 4'd9;
parameter S_CALC_T       = 4'd10;
parameter S_CALC_N       = 4'd11;
parameter S_CALC_N_DIFF  = 4'd12;
parameter S_CALC_INTERP  = 4'd13;
parameter S_CALC_DENOISE = 4'd14;
parameter S_ITER_OR_OUT  = 4'd15;

// Input
reg       i_valid_buf;
wire      weight_valid;
wire      image_valid;
reg [7:0] data_buf;

reg [2:0] iter, iter_d;
reg [1:0] mode;

// State & Counter
reg  [3:0] state, state_d;
reg [12:0] counter, counter_d;
reg [13:0] d3_counter, d3_counter_d;
reg [13:0] d9_counter, d9_counter_d;

//  3: d3_counter[15:2], d3_counter[1:0]
// 48: d3_counter[15:6], d3_counter[1:0] + 3 * d3_counter[5:2]

//  9: d9_counter[15:4], d3_counter[3:0]

wire [12:0] r_counter = counter - 3; //read
wire [12:0] c_counter = counter - 6; //clip
wire [12:0] w_counter = counter - 6; //write
wire [12:0] s_counter = counter - 14; //stream for T strips

reg [5:0] sfmv_round;

wire [4:0] denoise_r  = (d3_counter[13:8] + ((d3_counter[1:0] + 3 * d3_counter[5:2]) / 16)) - 1;
wire [1:0] denoise_c  = (d3_counter[13:6]) % 4;
wire [3:0] denoise_ch = counter % 16;

//wire [4:0] r_denoise_r  = (r_counter / 192 + (r_counter / 16) % 3) - 1;
wire [3:0] r_denoise_ch = r_counter % 16;

// Data stream
reg [319:0] stream, stream_d;
reg   [3:0] s4_stream [79:0];
reg   [7:0] s8_stream [39:0];

// SRAM 1
reg   [1:0] s1_act;
reg   [6:0] s1_addr;
reg  [63:0] s1_write;
wire        s1_data_valid;
wire [63:0] s1_data;

reg [127:0] s1_data_ext;

// SRAM 2 [2:0]
reg    [1:0] s2_act        [2:0];
reg    [8:0] s2_addr       [2:0];
reg  [127:0] s2_write      [2:0];
wire         s2_data_valid [2:0];
wire [127:0] s2_data       [2:0];

// Matrix MAC
reg         matmac_unsigned_A;
reg         matmac_transpose_B;
reg         matmac_valid;
reg [127:0] matmac_A_d;
reg [127:0] matmac_B_d;

reg          matmac_reset;
reg    [2:0] matmac_norm_mode;
reg          matmac_clip_and_add;
reg          matmac_special_clip;
wire [127:0] matmac_clip_out;

// Output
reg  o_valid_d;
reg  [7:0] o_data_d;

//
// Data streams
//

wire [63:0] stream_k1 = 
        {s4_stream[28], s4_stream[27], s4_stream[26], 4'b0,
         s4_stream[19], s4_stream[18], s4_stream[17], 4'b0,
         s4_stream[10], s4_stream[ 9], s4_stream[ 8], 4'b0,
         s4_stream[ 1], s4_stream[ 0], data_buf[3:0], 4'b0};

wire [63:0] stream_w_matrix = 
        {s4_stream[50], s4_stream[49], s4_stream[48], s4_stream[47],
         s4_stream[34], s4_stream[33], s4_stream[32], s4_stream[31],
         s4_stream[18], s4_stream[17], s4_stream[16], s4_stream[15],
         s4_stream[ 2], s4_stream[ 1], s4_stream[ 0], data_buf[3:0]};

wire [127:0] stream_in_image = 
        {s8_stream[14], s8_stream[13], s8_stream[12], s8_stream[11],
         s8_stream[10], s8_stream[ 9], s8_stream[ 8], s8_stream[ 7],
         s8_stream[ 6], s8_stream[ 5], s8_stream[ 4], s8_stream[ 3],
         s8_stream[ 2], s8_stream[ 1], s8_stream[ 0], data_buf[7:0]};

wire [127:0] stream_in_image_strip = 
        {s8_stream[13], s8_stream[12], s8_stream[11], 8'b0,
         s8_stream[ 9], s8_stream[ 8], s8_stream[ 7], 8'b0,
         s8_stream[ 5], s8_stream[ 4], s8_stream[ 3], 8'b0,
         s8_stream[ 1], s8_stream[ 0], data_buf[7:0], 8'b0};

wire [127:0] stream_T_strip_1 =
        {s8_stream[33], s8_stream[29], s8_stream[25], 8'b0,
         s8_stream[21], s8_stream[17], s8_stream[13], 8'b0,
         s8_stream[32], s8_stream[28], s8_stream[24], 8'b0,
         s8_stream[20], s8_stream[16], s8_stream[12], 8'b0};

wire [127:0] stream_T_strip_2 =
        {s8_stream[35], s8_stream[31], s8_stream[27], 8'b0,
         s8_stream[23], s8_stream[19], s8_stream[15], 8'b0,
         s8_stream[34], s8_stream[30], s8_stream[26], 8'b0,
         s8_stream[22], s8_stream[18], s8_stream[14], 8'b0};

wire [127:0] stream_T_strip_sel = (!s_counter[0])? stream_T_strip_2 : stream_T_strip_1;

wire [127:0] stream_N =
        {s8_stream[11], s8_stream[10], s8_stream[ 9], s8_stream[ 8],
         s8_stream[ 7], s8_stream[ 6], s8_stream[ 5], s8_stream[ 4],
         s8_stream[ 3], s8_stream[ 2], s8_stream[ 1], s8_stream[ 0],
         matmac_clip_out[127:120], matmac_clip_out[95:88], matmac_clip_out[63:56], matmac_clip_out[31:24]};

wire [127:0] stream_iter = 
        {s8_stream[ 0], s2_data[2][127:112], 8'b0,
                        s2_data[2][103: 80], 8'b0,
                        s2_data[2][ 71: 48], 8'b0,
                        s2_data[2][ 39: 16], 8'b0};

//
// Input
//
assign weight_valid = i_valid_buf && (state == S_IN_KERNEL_1 || state == S_IN_W_MATRIX || state == S_IN_KERNEL_2);
assign image_valid  = i_valid_buf && (state == S_IN_IMAGE);

wire [7:0] data_buf_d = i_valid? ((state != S_AWAIT_IMAGE && state != S_IN_IMAGE)? i_weight : i_data) : 0;

wire [1:0] mode_d     = (i_valid && (state == S_AWAIT_IMAGE))? i_mode : mode;

always @(*) begin
    iter_d = iter;
    if (i_valid && (state == S_AWAIT_IMAGE))                iter_d = i_iter;
    if (state != S_ITER_OR_OUT && state_d == S_ITER_OR_OUT) iter_d = iter - 1;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        i_valid_buf <= 0;
        data_buf    <= 0;
        iter        <= 0;
        mode        <= 0;
    end
    else begin
        i_valid_buf <= i_valid;
        data_buf    <= data_buf_d;
        iter        <= iter_d;
        mode        <= mode_d;
    end
end

//
// State & counter
//
always @(*) begin
    state_d = state;
    case (state)
        S_AWAIT_WEIGHT: if (i_valid) state_d = S_IN_KERNEL_1;
        S_AWAIT_IMAGE:  if (i_valid) state_d = S_IN_IMAGE;

        S_IN_KERNEL_1 : if (counter == 143)  state_d = S_IN_W_MATRIX ;
        S_IN_W_MATRIX : if (counter == 1023) state_d = S_IN_KERNEL_2 ;
        S_IN_KERNEL_2 : if (counter == 143)  state_d = S_AWAIT_IMAGE ;

        S_IN_IMAGE    : if (counter == 4095)   state_d = S_CALC_A      ;
        S_CALC_A      : if (w_counter == 767)  state_d = S_CALC_QKV    ;
        S_CALC_QKV    : if (w_counter == 3071) state_d = S_CALC_SFM    ;
        S_CALC_SFM    : if (w_counter == 255)  state_d = S_CALC_SFMV   ;
        S_CALC_SFMV   : if (w_counter == 255) begin
            if (sfmv_round == 63) state_d = S_CALC_T      ;
            else                  state_d = S_CALC_SFM    ;
        end

        S_CALC_T      : if (s_counter == 1023) state_d = S_CALC_N      ;
        S_CALC_N      : if (w_counter == 3071) begin
            if (mode == 0) state_d = S_CALC_INTERP ;
            else           state_d = S_CALC_N_DIFF ;
        end
        S_CALC_N_DIFF : if (w_counter == 31)  state_d = S_CALC_INTERP ;
        S_CALC_INTERP : if (w_counter == 511) state_d = S_CALC_DENOISE;
        S_CALC_DENOISE: if (w_counter == 767) state_d = S_ITER_OR_OUT ;
        S_ITER_OR_OUT : begin
            if (iter == 0 && r_counter == 4095) state_d = S_AWAIT_IMAGE;
            if (iter != 0 && r_counter == 259)  state_d = S_CALC_A;
        end
    endcase

    counter_d = counter + 1;
    if (state == S_AWAIT_WEIGHT || state == S_AWAIT_IMAGE || state != state_d) counter_d = 0;

    // d3 counter
    if (d3_counter[1:0] == 2) begin
        d3_counter_d[13:2] = d3_counter[13:2] + 1;
        d3_counter_d[1:0]  = 0;
    end
    else begin
        d3_counter_d[13:2] = d3_counter[13:2];
        d3_counter_d[1:0]  = d3_counter[1:0] + 1;
    end
    if (state == S_AWAIT_WEIGHT || state == S_AWAIT_IMAGE || state != state_d) d3_counter_d = 0;

    // d9 counter
    if (d9_counter[3:0] == 8) begin
        d9_counter_d[13:4] = d9_counter[13:4] + 1;
        d9_counter_d[3:0]  = 0;
    end
    else begin
        d9_counter_d[13:4] = d9_counter[13:4];
        d9_counter_d[3:0]  = d9_counter[3:0] + 1;
    end
    if (state == S_AWAIT_WEIGHT || state == S_AWAIT_IMAGE || state != state_d) d9_counter_d = 0;
end

wire [5:0] sfmv_round_d = (state == S_CALC_SFMV && state_d != S_CALC_SFMV)? (sfmv_round + 1) : sfmv_round;

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        state      <= 0;
        counter    <= 0;
        sfmv_round <= 0;

        d3_counter <= 0;
        d9_counter <= 0;
    end
    else begin
        state      <= state_d;
        counter    <= counter_d;
        sfmv_round <= sfmv_round_d;
        
        d3_counter <= d3_counter_d;
        d9_counter <= d9_counter_d;
    end
end

//
// Data stream
//

wire t_valid = (state == S_CALC_T && (w_counter < 1028 && w_counter[1:0] == 3));

wire        n_valid     = (state == S_CALC_N && (w_counter < 3072 && (d3_counter[1:0] == 2 && d3_counter[5:2] == 1)));
wire [31:0] n_stream_in = {matmac_clip_out[127:120], matmac_clip_out[95:88], matmac_clip_out[63:56], matmac_clip_out[31:24]};

wire       iter_valid  = (state == S_ITER_OR_OUT && iter != 0 && r_counter < 256);
wire [7:0] iter_stream = s2_data[2][7:0];

always @(*) begin
    stream_d = stream;
    if (weight_valid) begin // 4b
        for (i = 0; i < 79; i = i + 1)
            for (j = 0; j < 4; j = j + 1)
                stream_d[4 * (i + 1) + j] = stream[4 * i + j];
        stream_d[3:0] = data_buf[3:0];
    end
    if (image_valid) begin // 8b
        for (i = 0; i < 39; i = i + 1)
            for (j = 0; j < 8; j = j + 1)
                stream_d[8 * (i + 1) + j] = stream[8 * i + j];
        stream_d[7:0] = data_buf[7:0];
    end
    if (t_valid) begin // 16 * 8b = 128b
        for (i = 0; i < 24; i = i + 1)
            for (j = 0; j < 8; j = j + 1)
                stream_d[8 * (i + 16) + j] = stream[8 * i + j];
        
        for (i = 0; i < 16; i = i + 1)
            for (j = 0; j < 8; j = j + 1)
                stream_d[8 * i + j] = matmac_clip_out[8 * i + j];
    end
    if (n_valid) begin // 4 * 8b
        for (i = 0; i < 36; i = i + 1)
            for (j = 0; j < 8; j = j + 1)
                stream_d[8 * (i + 4) + j] = stream[8 * i + j];
        
        stream_d[31:0] = n_stream_in[31:0];
    end
    if (iter_valid) begin
        for (i = 0; i < 39; i = i + 1)
            for (j = 0; j < 8; j = j + 1)
                stream_d[8 * (i + 1) + j] = stream[8 * i + j];
        stream_d[7:0] = iter_stream;
    end
end

always @(*) begin
    for (i = 0; i < 80; i = i + 1)
        for (j = 0; j < 4; j = j + 1)
            s4_stream[i][j] = stream[4 * i + j];
    
    for (i = 0; i < 40; i = i + 1)
        for (j = 0; j < 8; j = j + 1)
            s8_stream[i][j] = stream[8 * i + j];
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        stream <= 0;
    end
    else begin
        stream <= stream_d;
    end
end

//
// Extension lines
//

always @(*) begin
    s1_data_ext = 0;
    for (i = 0; i < 16; i = i + 1) begin
        for (j = 0; j < 4; j = j + 1) 
            s1_data_ext[8 * i + j] = s1_data[4 * i + j];
        for (j = 4; j < 8; j = j + 1)
            s1_data_ext[8 * i + j] = s1_data[4 * i + 3];
    end
end

//
// SRAM 1
//

always @(*) begin
    s1_act   = SRAM_FLOAT;
    s1_addr  = 7'b0;
    s1_write = 64'b0;

    case (state)
        S_IN_KERNEL_1: begin
            if (d9_counter[5:4] == 3 && d9_counter[3:0] == 2) begin
                s1_act   = SRAM_WRITE;
                s1_addr  = 64 + 3 * d9_counter[13:6] + 0;
                s1_write = stream_k1;
            end
            if (d9_counter[5:4] == 3 && d9_counter[3:0] == 5) begin
                s1_act   = SRAM_WRITE;
                s1_addr  = 64 + 3 * d9_counter[13:6] + 1;
                s1_write = stream_k1;
            end
            if (d9_counter[5:4] == 3 && d9_counter[3:0] == 8) begin
                s1_act   = SRAM_WRITE;
                s1_addr  = 64 + 3 * d9_counter[13:6] + 2;
                s1_write = stream_k1;
            end
        end
        S_IN_W_MATRIX: begin
            if ({counter[5:4], counter[1:0]} == 4'b1111) begin // q, k, v, r
                s1_act   = SRAM_WRITE;
                s1_addr  = {1'b0, counter[9:6], counter[3:2]};
                s1_write = stream_w_matrix;
            end
        end
        S_IN_KERNEL_2: begin //*
            if (d9_counter[5:4] == 3 && d9_counter[3:0] == 2) begin
                s1_act   = SRAM_WRITE;
                s1_addr  = 76 + 0 + d9_counter[13:6];
                s1_write = stream_k1;
            end
            if (d9_counter[5:4] == 3 && d9_counter[3:0] == 5) begin
                s1_act   = SRAM_WRITE;
                s1_addr  = 76 + 4 + d9_counter[13:6];
                s1_write = stream_k1;
            end
            if (d9_counter[5:4] == 3 && d9_counter[3:0] == 8) begin
                s1_act   = SRAM_WRITE;
                s1_addr  = 76 + 8 + d9_counter[13:6];
                s1_write = stream_k1;
            end
        end
        S_CALC_A: begin
            // Read kernel 1
            if (counter < 768) begin
                s1_act   = SRAM_READ;
                s1_addr  = 64 + d3_counter[1:0] + 3 * d3_counter[3:2];
            end
        end
        S_CALC_QKV: begin
            // Read q, k, v
            if (counter < 3072) begin
                s1_act   = SRAM_READ;
                s1_addr  = {counter[11:10], counter[1:0], counter[3:2]};
            end
        end
        S_CALC_T: begin
            // Read r
            if (counter < 1024) begin
                s1_act   = SRAM_READ;
                s1_addr  = 48 + {counter[1:0], counter[9:8]};
            end
        end
        S_CALC_N: begin
            // read kernel 2
            if (counter < 3072) begin
                s1_act   = SRAM_READ;
                s1_addr  = 76 + (d3_counter[1:0] + 3 * d3_counter[5:2]) / 4;
            end
        end
    endcase
end

//
// SRAM 2
//

always @(*) begin
    s2_act[0]   = SRAM_FLOAT;
    s2_addr[0]  = 9'b0;
    s2_write[0] = 128'b0;
    
    s2_act[1]   = SRAM_FLOAT;
    s2_addr[1]  = 9'b0;
    s2_write[1] = 128'b0;
    
    s2_act[2]   = SRAM_FLOAT;
    s2_addr[2]  = 9'b0;
    s2_write[2] = 128'b0;

    case (state)
        S_IN_IMAGE: begin
            if (counter < 4096) begin
                if (counter[3:0] == 15) begin // Store full image, 256 x 128b
                    s2_act[0]   = SRAM_WRITE;
                    s2_addr[0]  = counter[11:4];
                    s2_write[0] = stream_in_image;
                end
                // Store image strips, 192 x (96b -> 128b)
                if (0 <= counter && counter <= 3) begin
                    s2_act[1]   = SRAM_WRITE;
                    s2_addr[1]  = 3 * counter;
                    s2_write[1] = 0;
                end
                if (counter < 4032 && counter[3:0] == 13 && ((counter[7:6] + 1) % 4 != 3)) begin
                    s2_act[1]   = SRAM_WRITE;
                    s2_addr[1]  = 12 * ((counter + 64) / 256) + 3 * counter[5:4] + ((counter[7:6] + 1) % 4);
                    s2_write[1] = (counter[5:4] == 0)? 
                            {8'b0, stream_in_image_strip[119:0]} : stream_in_image_strip;
                end
            end
        end
        S_CALC_A: begin
            // Read image strip
            if (counter < 768) begin
                s2_act[1]   = SRAM_READ;
                s2_addr[1]  = 3 * d3_counter[13:4] + d3_counter[1:0];
            end
            if (w_counter < 768 && d3_counter[1:0] == 2) begin
                s2_act[0]   = SRAM_WRITE;
                s2_addr[0]  = 256 + d3_counter[13:2] - 2;
                s2_write[0] = matmac_clip_out;
            end
        end
        S_CALC_QKV: begin
            // Read A
            if (counter < 3072) begin
                s2_act[0]   = SRAM_READ;
                s2_addr[0]  = {1'b1, counter[9:4], counter[1:0]};
            end
            // Write Q, K, V
            if (w_counter < 1024 && w_counter[1:0] == 3) begin
                s2_act[2]   = SRAM_WRITE;
                s2_addr[2]  = 256 + w_counter[9:2];
                s2_write[2] = matmac_clip_out;
            end
            else if (w_counter < 2048 && w_counter[1:0] == 3) begin
                s2_act[1]   = SRAM_WRITE;
                s2_addr[1]  = 256 + w_counter[9:2];
                s2_write[1] = matmac_clip_out;
            end
            else if (w_counter < 3072 && w_counter[1:0] == 3) begin
                s2_act[2]   = SRAM_WRITE;
                s2_addr[2]  = w_counter[9:2];
                s2_write[2] = matmac_clip_out;
            end
        end
        S_CALC_SFM: begin
            // Read Q, K
            if (counter < 256) begin
                // Q
                s2_act[2]   = SRAM_READ;
                s2_addr[2]  = 256 + {sfmv_round, counter[1:0]};
                // K
                s2_act[1]   = SRAM_READ;
                s2_addr[1]  = 256 + counter[7:0];
            end
            // Write sfm(Q K^T) (row of 64)
            if (w_counter < 256 && w_counter[1:0] == 3) begin
                s2_act[0]   = SRAM_WRITE;
                s2_addr[0]  = 256 + w_counter[7:2];
                s2_write[0] = matmac_clip_out;
            end
        end
        S_CALC_SFMV: begin
            // Read sfm(Q K^T), V
            if (counter < 256) begin
                // sfm
                s2_act[0]   = SRAM_READ;
                s2_addr[0]  = 256 + counter[5:0];
                // V
                s2_act[2]   = SRAM_READ;
                s2_addr[2]  = {counter[5:0], counter[7:6]};
            end

            if (w_counter < 256 && w_counter[5:0] == 63) begin
                s2_act[1]   = SRAM_WRITE;
                s2_addr[1]  = {sfmv_round, w_counter[7:6]};
                s2_write[1] = matmac_clip_out;
            end
        end
        S_CALC_T: begin
            // Read sfmV
            if (counter < 1024) begin
                s2_act[1]   = SRAM_READ;
                s2_addr[1]  = counter[7:0];
            end

            // Write T strips
            if (s_counter < 1024 && s_counter[1] == 0) begin
                s2_act[2]   = SRAM_WRITE;
                s2_addr[2]  = {s_counter[7:2], s_counter[9:8], s_counter[0]};
                s2_write[2] = stream_T_strip_sel;
                if (s_counter[3:2] == 0) begin // front pad 0
                    s2_write[2][127:120] = 0;
                    s2_write[2][ 63: 56] = 0;
                end
                if (s_counter[3:2] == 3) begin // end pad 0
                    s2_write[2][ 79: 72] = 0;
                    s2_write[2][ 15:  8] = 0;
                end
            end
        end
        S_CALC_N: begin
            // Read T strips (48 * 4 * 16 = 3072)
            if (counter < 3072) begin
                if (!denoise_r[4]) begin
                    s2_act[2]   = SRAM_READ;
                    s2_addr[2]  = {denoise_r, denoise_c, denoise_ch[3:1]};
                end
            end
            // Write Noise
            if (w_counter < 3072 && d3_counter[7:2] == 1 && d3_counter[1:0] == 2) begin
                s2_act[0]   = SRAM_WRITE;
                s2_addr[0]  = 256 + d3_counter[13:8] - 1;
                s2_write[0] = stream_N;
            end
        end
        S_CALC_N_DIFF: begin
            // Read N
            if (mode == 1) begin
                if (counter < 32) begin
                    s2_act[0]   = SRAM_READ;
                    s2_addr[0]  = 256 + counter / 2;
                end
            end 
            if (mode == 2) begin
                if (counter < 30) begin
                    s2_act[0]   = SRAM_READ;
                    s2_addr[0]  = 256 + counter / 2 + counter % 2;
                end
                else if (counter < 32) begin
                    s2_act[0]   = SRAM_READ;
                    s2_addr[0]  = 256 + counter / 2 + counter % 2 - 1;
                end
            end
            // Write N diff
            if (w_counter < 32 && w_counter[0] == 1) begin
                s2_act[2]   = SRAM_WRITE;
                s2_addr[2]  = w_counter / 2;
                s2_write[2] = matmac_clip_out;
            end
        end
        S_CALC_INTERP: begin
            // Read N & N diff, 16 * 4 (row) * 4 (per row) * 2 (N, N_diff)
            if (counter < 512) begin
                if (!counter[0]) begin
                    // N
                    s2_act[0]   = SRAM_READ;
                    s2_addr[0]  = 256 + counter[8:5];
                end
                else begin
                    // N diff
                    s2_act[2]   = SRAM_READ;
                    s2_addr[2]  = counter[8:5];
                end
            end
            // Write Interp
            if (w_counter < 512 && w_counter[0] == 1) begin
                s2_act[1]   = SRAM_WRITE;
                s2_addr[1]  = w_counter / 2;
                s2_write[1] = matmac_clip_out;
            end
        end
        S_CALC_DENOISE: begin
            // Read original image, interp noise (256 * 3)
            if (counter < 768) begin
                if (d3_counter[1:0] == 1) begin
                    // I
                    s2_act[0]   = SRAM_READ;
                    s2_addr[0]  = d3_counter[13:2];
                end
                else if (d3_counter[1:0] == 2) begin
                    // Interp
                    s2_act[1]   = SRAM_READ;
                    s2_addr[1]  = d3_counter[13:2];
                end
            end

            if (w_counter < 768 && d3_counter[1:0] == 2) begin
                s2_act[2]   = SRAM_WRITE;
                s2_addr[2]  = d3_counter[13:2] - 2;
                s2_write[2] = matmac_clip_out;
            end
        end
        S_ITER_OR_OUT: begin
            if (iter == 0) begin // complete
                if (counter < 4096) begin
                    s2_act[2]   = SRAM_READ;
                    s2_addr[2]  = counter / 16;
                end
            end
            else begin
                if (counter < 256) begin
                    s2_act[2]   = SRAM_READ;
                    s2_addr[2]  = counter;
                end

                if (r_counter < 256) begin
                    s2_act[0]   = SRAM_WRITE;
                    s2_addr[0]  = r_counter;
                    s2_write[0] = s2_data[2];
                end

                if (r_counter < 252 && (r_counter[7:2] + 1) % 4 != 3) begin
                    s2_act[1]   = SRAM_WRITE;
                    s2_addr[1]  = 12 * ((r_counter + 4) / 16) + 3 * (r_counter % 4) + (r_counter[7:2] + 1) % 4;
                    if (r_counter[1:0] == 2'b0) begin
                        s2_write[1] = {8'b0, stream_iter[119:0]};
                    end
                    else begin
                        s2_write[1] = stream_iter;
                    end
                end
                else if (r_counter < 260) begin
                    s2_act[1]   = SRAM_WRITE;
                    s2_addr[1]  = 3 * r_counter[1:0];
                    s2_write[1] = 0;
                end
            end
        end
    endcase
end

//
// Matrix MAC
//
always @(*) begin
    matmac_unsigned_A  = 0;
    matmac_transpose_B = 0;
    matmac_valid = 0;
    matmac_A_d   = 0;
    matmac_B_d   = 0;
    case (state)
        S_CALC_A: begin
            if (r_counter < 768) begin
                matmac_unsigned_A  = 1;
                matmac_transpose_B = 1;
                matmac_valid = 1;
                matmac_A_d   = s2_data[1];
                matmac_B_d   = s1_data_ext;
            end
        end
        S_CALC_QKV: begin
            // Aq, Ak, Av
            if (r_counter < 3072) begin
                matmac_valid = 1;
                matmac_A_d   = s2_data[0];
                matmac_B_d   = s1_data_ext;
            end
        end
        S_CALC_SFM: begin
            // Read sfm(Q K^T)
            if (r_counter < 256) begin
                matmac_transpose_B = 1;
                matmac_valid = 1;
                matmac_A_d   = s2_data[2];
                matmac_B_d   = s2_data[1];
            end
        end
        S_CALC_SFMV: begin
            // Read sfm(Q K^T), V
            if (r_counter < 256) begin
                matmac_unsigned_A  = 1;
                matmac_valid = 1;
                matmac_A_d   = s2_data[0];
                matmac_B_d   = s2_data[2];
            end
        end
        S_CALC_T: begin
            // Read sfmV, r
            if (r_counter < 1024) begin
                matmac_valid = 1;
                matmac_A_d   = s2_data[1];
                matmac_B_d   = s1_data_ext;
            end
        end
        S_CALC_N: begin
            // Read T strips
            if ((r_counter < 3072) && !((r_counter <= 15) ||
                (r_counter >= 48   && r_counter <= 63) ||
                (r_counter >= 96   && r_counter <= 111) ||
                (r_counter >= 144  && r_counter <= 159) ||
                (r_counter >= 2912 && r_counter <= 2927) ||
                (r_counter >= 2960 && r_counter <= 2975) ||
                (r_counter >= 3008 && r_counter <= 3023) ||
                (r_counter >= 3056 && r_counter <= 3071))) begin
                
                matmac_unsigned_A  = 1;
                matmac_transpose_B = 1;
                matmac_valid = 1;
                if (!r_denoise_ch[0]) begin
                    matmac_A_d   = {s2_data[2][127:104],                    8'b0,
                                    s2_data[2][119:104], s2_data[2][95:88], 8'b0,
                                    s2_data[2][111:104], s2_data[2][95:80], 8'b0,
                                                         s2_data[2][95:72], 8'b0};
                end
                else begin
                    matmac_A_d   = {s2_data[2][ 63: 40],                    8'b0,
                                    s2_data[2][ 55: 40], s2_data[2][31:24], 8'b0,
                                    s2_data[2][ 47: 40], s2_data[2][31:16], 8'b0,
                                                         s2_data[2][31: 8], 8'b0};
                end
                
                case (r_denoise_ch[1:0])
                    2'b00: matmac_B_d = {s1_data_ext[127:96], 96'b0};
                    2'b01: matmac_B_d = {s1_data_ext[ 95:64], 96'b0};
                    2'b10: matmac_B_d = {s1_data_ext[ 63:32], 96'b0};
                    2'b11: matmac_B_d = {s1_data_ext[ 31: 0], 96'b0};
                endcase
            end

            //if (r_counter < 3072) begin
            //    if (!r_denoise_r[4]) begin // not row -1 or 16
            //        matmac_unsigned_A  = 1;
            //        matmac_transpose_B = 1;
            //        matmac_valid = 1;
            //        if (!r_denoise_ch[0]) begin
            //            matmac_A_d   = {s2_data[2][127:104],                    8'b0,
            //                            s2_data[2][119:104], s2_data[2][95:88], 8'b0,
            //                            s2_data[2][111:104], s2_data[2][95:80], 8'b0,
            //                                                 s2_data[2][95:72], 8'b0};
            //        end
            //        else begin
            //            matmac_A_d   = {s2_data[2][ 63: 40],                    8'b0,
            //                            s2_data[2][ 55: 40], s2_data[2][31:24], 8'b0,
            //                            s2_data[2][ 47: 40], s2_data[2][31:16], 8'b0,
            //                                                 s2_data[2][31: 8], 8'b0};
            //        end
            //        
            //        case (r_denoise_ch[1:0])
            //            2'b00: matmac_B_d = {s1_data_ext[127:96], 96'b0};
            //            2'b01: matmac_B_d = {s1_data_ext[ 95:64], 96'b0};
            //            2'b10: matmac_B_d = {s1_data_ext[ 63:32], 96'b0};
            //            2'b11: matmac_B_d = {s1_data_ext[ 31: 0], 96'b0};
            //        endcase
            //    end
            //end
        end
        S_CALC_N_DIFF: begin
            if (r_counter < 32) begin
                if (!r_counter[0]) begin
                    matmac_valid = 1;
                    matmac_A_d = (mode == 2)? 
                            s2_data[0] : {s2_data[0][127:8], s2_data[0][15:8]};
                    matmac_B_d   = matrix_n_I;
                end
                else begin
                    matmac_valid = 1;
                    matmac_A_d = (mode == 2)? 
                            s2_data[0] : {s2_data[0][119:0], s2_data[0][7:0]};
                    matmac_B_d   = matrix_I;
                end
            end
        end
        S_CALC_INTERP: begin
            // Read N & N diff, 16 * 4 (row) * 4 (per row) * 2 (N, N_diff)
            if (r_counter < 512) begin
                matmac_valid = 1;
                case (r_counter[2:0])
                    // N
                    3'b000: matmac_A_d = {{4{s2_data[0][127:120]}}, {4{s2_data[0][119:112]}}, {4{s2_data[0][111:104]}}, {4{s2_data[0][103: 96]}}};
                    3'b010: matmac_A_d = {{4{s2_data[0][ 95: 88]}}, {4{s2_data[0][ 87: 80]}}, {4{s2_data[0][ 79: 72]}}, {4{s2_data[0][ 71: 64]}}};
                    3'b100: matmac_A_d = {{4{s2_data[0][ 63: 56]}}, {4{s2_data[0][ 55: 48]}}, {4{s2_data[0][ 47: 40]}}, {4{s2_data[0][ 39: 32]}}};
                    3'b110: matmac_A_d = {{4{s2_data[0][ 31: 24]}}, {4{s2_data[0][ 23: 16]}}, {4{s2_data[0][ 15:  8]}}, {4{s2_data[0][  7:  0]}}};

                    // N diff
                    3'b001: matmac_A_d = {{4{s2_data[2][127:120]}}, {4{s2_data[2][119:112]}}, {4{s2_data[2][111:104]}}, {4{s2_data[2][103: 96]}}};
                    3'b011: matmac_A_d = {{4{s2_data[2][ 95: 88]}}, {4{s2_data[2][ 87: 80]}}, {4{s2_data[2][ 79: 72]}}, {4{s2_data[2][ 71: 64]}}};
                    3'b101: matmac_A_d = {{4{s2_data[2][ 63: 56]}}, {4{s2_data[2][ 55: 48]}}, {4{s2_data[2][ 47: 40]}}, {4{s2_data[2][ 39: 32]}}};
                    3'b111: matmac_A_d = {{4{s2_data[2][ 31: 24]}}, {4{s2_data[2][ 23: 16]}}, {4{s2_data[2][ 15:  8]}}, {4{s2_data[2][  7:  0]}}};
                endcase

                if (r_counter[0] == 0) matmac_B_d = matrix_I;
                else begin
                    case (mode)
                        0: matmac_B_d = 128'b0;
                        1: matmac_B_d = matrix_grad;
                        2: begin
                            case (r_counter[4:3])
                                2'b00: matmac_B_d = 128'b0;
                                2'b01: matmac_B_d = matrix_I;
                                2'b10: matmac_B_d = matrix_2I;
                                2'b11: matmac_B_d = matrix_3I;
                            endcase
                        end
                    endcase
                end
            end
        end
        S_CALC_DENOISE: begin
            // Read original image, interp noise (256 * 3)
            if (r_counter < 768) begin
                if (d3_counter[1:0] == 0) begin
                    matmac_valid = 1;
                    matmac_A_d   = matrix_n_f72;
                    matmac_B_d   = matrix_2I;
                end
                else if (d3_counter[1:0] == 1) begin
                    matmac_unsigned_A  = 1;
                    matmac_valid = 1;
                    matmac_A_d   = s2_data[0];
                    matmac_B_d   = matrix_I;
                end
                else begin
                    matmac_valid = 1;
                    matmac_A_d   = s2_data[1];
                    matmac_B_d   = matrix_n_I;
                end
            end
        end
    endcase
end

always @(*) begin
    matmac_reset        = 0;
    matmac_norm_mode    = NORM_R0;
    matmac_clip_and_add = 0;
    matmac_special_clip = 0;
    case (state)
        S_CALC_A: begin
            if (c_counter < 768 && d3_counter[1:0] == 2) begin
                matmac_reset        = 1;
                matmac_norm_mode    = NORM_R6;
            end
        end
        S_CALC_QKV: begin
            if (c_counter < 3072 && c_counter[1:0] == 3) begin
                matmac_reset        = 1;
                matmac_norm_mode    = NORM_R4;
            end
        end
        S_CALC_SFM: begin
            if (c_counter < 256 && c_counter[1:0] == 3) begin
                matmac_reset        = 1;
                matmac_norm_mode    = NORM_R6;
                matmac_clip_and_add = 1;
            end
        end
        S_CALC_SFMV: begin
            if (c_counter < 256 && c_counter[5:0] == 63) begin
                matmac_reset        = 1;
                matmac_norm_mode    = NORM_R16;
            end
        end
        S_CALC_T: begin
            // Read sfmV, r
            if (c_counter < 1024 && c_counter[1:0] == 3) begin
                matmac_reset        = 1;
                matmac_norm_mode    = NORM_R4;
                matmac_clip_and_add = 1;
            end
        end
        S_CALC_N: begin
            // Read T strips
            if (c_counter < 3072 && d3_counter[5:2] == 1 && d3_counter[1:0] == 2) begin
                matmac_reset        = 1;
                matmac_norm_mode    = NORM_R6;
                //matmac_clip_and_add = 1; //add 128 back later
            end
        end
        S_CALC_N_DIFF: begin
            if (c_counter < 32 && c_counter[0] == 1) begin
                matmac_reset        = 1;
                matmac_norm_mode    = NORM_R2;
            end
        end
        S_CALC_INTERP: begin
            if (c_counter < 512 && c_counter[0] == 1) begin
                matmac_reset        = 1;
                matmac_norm_mode    = NORM_R3;
                matmac_special_clip = 1;
            end
        end
        S_CALC_DENOISE: begin
            // Read original image, interp noise (256 * 3)
            if (c_counter < 768 && d3_counter[1:0] == 2) begin
                matmac_reset        = 1;
                matmac_norm_mode    = NORM_R0;
                matmac_clip_and_add = 1;
            end
        end
    endcase
end

// Submodules

Matrix_MAC u_Matrix_MAC(
    .clk                 (clk                 ),
    .rst_n               (rst_n               ),
    .matmac_unsigned_A   (matmac_unsigned_A   ),
    .matmac_transpose_B  (matmac_transpose_B  ),
    .matmac_valid        (matmac_valid        ),
    .matmac_A_d          (matmac_A_d          ),
    .matmac_B_d          (matmac_B_d          ),
    .matmac_reset        (matmac_reset        ),
    .matmac_norm_mode    (matmac_norm_mode    ),
    .matmac_clip_and_add (matmac_clip_and_add ),
    .matmac_special_clip (matmac_special_clip ),
    .matmac_clip_out     (matmac_clip_out     )
);
SRAM_88_64 u_SRAM_88_64(
    .clk             (clk           ),
    .rst_n           (rst_n         ),
    .sram_act        (s1_act        ),
    .sram_addr       (s1_addr       ),
    .sram_write      (s1_write      ),
    .sram_data_valid (s1_data_valid ),
    .sram_data       (s1_data       )
);
SRAM_512_128 u_SRAM_512_128 [2:0] (
    .clk             (clk           ),
    .rst_n           (rst_n         ),
    .sram_act        (s2_act        ),
    .sram_addr       (s2_addr       ),
    .sram_write      (s2_write      ),
    .sram_data_valid (s2_data_valid ),
    .sram_data       (s2_data       )
);



//
// Output
//

always @(*) begin
    o_valid_d = 0;
    o_data_d  = 0;
    if (state == S_ITER_OR_OUT && iter == 0 && r_counter < 4096) begin
        o_valid_d = 1;
        for (j = 0; j < 8; j = j + 1) begin
            o_data_d[j] = s2_data[2][8 * (15 - r_counter[3:0]) + j];
        end
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        o_valid <= 0;
        o_data  <= 0;
    end
    else begin
        o_valid <= o_valid_d;
        o_data  <= o_data_d;
    end
end



endmodule


module Matrix_MAC(
    input clk, rst_n,

    input matmac_unsigned_A,
    input matmac_transpose_B,

    input         matmac_valid,
    input [127:0] matmac_A_d,
    input [127:0] matmac_B_d,

    input              matmac_reset,
    input        [2:0] matmac_norm_mode,
    input              matmac_clip_and_add,
    input              matmac_special_clip,
    output reg [127:0] matmac_clip_out
);

parameter NORM_R0  = 3'd0;
parameter NORM_R2  = 3'd1;
parameter NORM_R3  = 3'd2;
parameter NORM_R4  = 3'd3;
parameter NORM_R6  = 3'd4;
parameter NORM_R16 = 3'd5;

integer i, j, k;

// input
reg signed [8:0] mult_a   [15:0];
reg signed [8:0] mult_a_d [15:0];

reg signed [7:0] mult_b   [15:0];
reg signed [7:0] mult_b_d [15:0];

// matmult
reg signed [16:0] mult_out [63:0];
reg signed [18:0] mult_sum   [15:0];
reg signed [18:0] mult_sum_d [15:0];

// mac
reg signed [23:0] mac   [15:0];
reg signed [23:0] mac_d [15:0];

// normalized
reg signed [13:0] normalized  [15:0];
reg signed  [7:0] clipped     [15:0];
reg         [7:0] clipped_add [15:0];

//
// Input
//

always @(*) begin
    for (i = 0; i < 16; i = i + 1) mult_a_d[i] = 0;
    for (i = 0; i < 16; i = i + 1) mult_b_d[i] = 0;

    if (matmac_valid) begin
        for (i = 0; i < 16; i = i + 1) begin
            mult_a_d[i][8] = !matmac_unsigned_A && matmac_A_d[i * 8 + 7];
            for (j = 0; j < 8; j = j + 1) mult_a_d[i][j] = matmac_A_d[i * 8 + j];
        end

        for (i = 0; i < 4; i = i + 1)
            for (j = 0; j < 4; j = j + 1)
                for (k = 0; k < 8; k = k + 1) begin
                    mult_b_d[4 * i + j][k] = matmac_transpose_B? 
                            matmac_B_d[8 * (4 * j + i) + k] : matmac_B_d[8 * (4 * i + j) + k];
            end
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 16; i = i + 1) mult_a[i] <= 0;
        for (i = 0; i < 16; i = i + 1) mult_b[i] <= 0;
    end
    else begin
        for (i = 0; i < 16; i = i + 1) mult_a[i] <= mult_a_d[i];
        for (i = 0; i < 16; i = i + 1) mult_b[i] <= mult_b_d[i];
    end
end

//
// Matrix mult
//

always @(*) begin
    for (i = 0; i < 4; i = i + 1)
        for (j = 0; j < 4; j = j + 1)
            for (k = 0; k < 4; k = k + 1)
                mult_out[16 * i + 4 * j + k] = mult_a[4 * i + k] * mult_b[4 * k + j];
    
    for (i = 0; i < 4; i = i + 1) begin
        for (j = 0; j < 4; j = j + 1) begin
            mult_sum_d[4 * i + j] = 0;
            for (k = 0; k < 4; k = k + 1) begin
                mult_sum_d[4 * i + j] += mult_out[16 * i + 4 * j + k];
            end
        end
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 16; i = i + 1) mult_sum[i] <= 0;
    end
    else begin
        for (i = 0; i < 16; i = i + 1) mult_sum[i] <= mult_sum_d[i];
    end
end

//
// MAC
// 

always @(*) begin
    for (i = 0; i < 16; i = i + 1) begin
        mac_d[i] = matmac_reset? mult_sum[i] : (mac[i] + mult_sum[i]);
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 16; i = i + 1) mac[i] <= 0;
    end
    else begin
        for (i = 0; i < 16; i = i + 1) mac[i] <= mac_d[i];
    end
end

//
// Normalize & Clip & Add
//

always @(*) begin
    // Default (NORM_R0)
    for (i = 0; i < 16; i = i + 1) normalized[i] = mac[i];

    case (matmac_norm_mode)
        NORM_R2:  for (i = 0; i < 16; i = i + 1) normalized[i] = mac[i] >>> 2;
        NORM_R3:  for (i = 0; i < 16; i = i + 1) normalized[i] = mac[i] >>> 3;
        NORM_R4:  for (i = 0; i < 16; i = i + 1) normalized[i] = mac[i] >>> 4;
        NORM_R6:  for (i = 0; i < 16; i = i + 1) normalized[i] = mac[i] >>> 6;
        NORM_R16: for (i = 0; i < 16; i = i + 1) normalized[i] = mac[i] >>> 16;
    endcase

    // Clip
    if (matmac_special_clip) begin
        for (i = 0; i < 16; i = i + 1) begin
            if (normalized[i] > 15)       clipped[i] = 15;
            else if (normalized[i] < -16) clipped[i] = -16;
            else                          clipped[i] = normalized[i][7:0];
        end
    end
    else begin
        for (i = 0; i < 16; i = i + 1) begin
            if (normalized[i] > 127)       clipped[i] = 127;
            else if (normalized[i] < -128) clipped[i] = -128;
            else                           clipped[i] = normalized[i][7:0];
        end
    end

    // Add
    for (i = 0; i < 16; i = i + 1) begin
        if (matmac_clip_and_add) clipped_add[i] = clipped[i] + 128;
        else                     clipped_add[i] = clipped[i];
    end

    // Output
    for (i = 0; i < 16; i = i + 1)
        for (j = 0; j < 8; j = j + 1)
            matmac_clip_out[8 * i + j] = clipped_add[i][j];
end

endmodule

module SRAM_88_64 (
    input clk, rst_n,

    input  [1:0] sram_act,
    input  [6:0] sram_addr,
    input [63:0] sram_write,

    output reg        sram_data_valid,
    output reg [63:0] sram_data
);

parameter SRAM_FLOAT = 2'd0;
parameter SRAM_STAND = 2'd1;
parameter SRAM_READ  = 2'd2;
parameter SRAM_WRITE = 2'd3;

// Input 
reg CS , CS_d ;
reg OE , OE_d ;
reg WEB, WEB_d;

reg  [6:0] A;
reg [63:0] DI;

// Sram output
wire [63:0] DO;

// Valid pipe
reg [1:0] valid;

wire        valid_d = (sram_act == SRAM_WRITE || sram_act == SRAM_READ);
wire  [6:0] A_d     = (sram_act == SRAM_WRITE || sram_act == SRAM_READ)? sram_addr : 0;
wire [63:0] DI_d    = (sram_act == SRAM_WRITE)? sram_write : 0;

wire [63:0] sram_data_d = (valid[1])? DO : 0;

always @(*) begin
    // default: Stand
    {CS_d, WEB_d, OE_d} = 3'b001;

    case (sram_act)
        SRAM_READ:  {CS_d, WEB_d, OE_d} = 3'b111;
        SRAM_WRITE: {CS_d, WEB_d, OE_d} = 3'b101;
    endcase
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        CS  <= 0;
        OE  <= 0;
        WEB <= 0;

        A  <= 0;
        DI <= 0;
        
        valid <= 0;

        sram_data_valid <= 0;
        sram_data       <= 0;
    end
    else begin
        CS  <= CS_d;
        OE  <= OE_d;
        WEB <= WEB_d;

        A  <= A_d;
        DI <= DI_d;

        valid <= {valid[0], valid_d};

        sram_data_valid <= valid[1];
        sram_data       <= sram_data_d;
    end
end

SRAM_88X64 SRAM_88X64_inst (
    .A0(A[0]), .A1(A[1]), .A2(A[2]), .A3(A[3]), .A4(A[4]), .A5(A[5]), .A6(A[6]),

    .DO0 (DO[ 0]), .DO1 (DO[ 1]), .DO2 (DO[ 2]), .DO3 (DO[ 3]), .DO4 (DO[ 4]), .DO5 (DO[ 5]), .DO6 (DO[ 6]), .DO7 (DO[ 7]), 
    .DO8 (DO[ 8]), .DO9 (DO[ 9]), .DO10(DO[10]), .DO11(DO[11]), .DO12(DO[12]), .DO13(DO[13]), .DO14(DO[14]), .DO15(DO[15]), 
    .DO16(DO[16]), .DO17(DO[17]), .DO18(DO[18]), .DO19(DO[19]), .DO20(DO[20]), .DO21(DO[21]), .DO22(DO[22]), .DO23(DO[23]), 
    .DO24(DO[24]), .DO25(DO[25]), .DO26(DO[26]), .DO27(DO[27]), .DO28(DO[28]), .DO29(DO[29]), .DO30(DO[30]), .DO31(DO[31]), 
    .DO32(DO[32]), .DO33(DO[33]), .DO34(DO[34]), .DO35(DO[35]), .DO36(DO[36]), .DO37(DO[37]), .DO38(DO[38]), .DO39(DO[39]), 
    .DO40(DO[40]), .DO41(DO[41]), .DO42(DO[42]), .DO43(DO[43]), .DO44(DO[44]), .DO45(DO[45]), .DO46(DO[46]), .DO47(DO[47]), 
    .DO48(DO[48]), .DO49(DO[49]), .DO50(DO[50]), .DO51(DO[51]), .DO52(DO[52]), .DO53(DO[53]), .DO54(DO[54]), .DO55(DO[55]), 
    .DO56(DO[56]), .DO57(DO[57]), .DO58(DO[58]), .DO59(DO[59]), .DO60(DO[60]), .DO61(DO[61]), .DO62(DO[62]), .DO63(DO[63]), 

    .DI0 (DI[ 0]), .DI1 (DI[ 1]), .DI2 (DI[ 2]), .DI3 (DI[ 3]), .DI4 (DI[ 4]), .DI5 (DI[ 5]), .DI6 (DI[ 6]), .DI7 (DI[ 7]), 
    .DI8 (DI[ 8]), .DI9 (DI[ 9]), .DI10(DI[10]), .DI11(DI[11]), .DI12(DI[12]), .DI13(DI[13]), .DI14(DI[14]), .DI15(DI[15]), 
    .DI16(DI[16]), .DI17(DI[17]), .DI18(DI[18]), .DI19(DI[19]), .DI20(DI[20]), .DI21(DI[21]), .DI22(DI[22]), .DI23(DI[23]), 
    .DI24(DI[24]), .DI25(DI[25]), .DI26(DI[26]), .DI27(DI[27]), .DI28(DI[28]), .DI29(DI[29]), .DI30(DI[30]), .DI31(DI[31]), 
    .DI32(DI[32]), .DI33(DI[33]), .DI34(DI[34]), .DI35(DI[35]), .DI36(DI[36]), .DI37(DI[37]), .DI38(DI[38]), .DI39(DI[39]), 
    .DI40(DI[40]), .DI41(DI[41]), .DI42(DI[42]), .DI43(DI[43]), .DI44(DI[44]), .DI45(DI[45]), .DI46(DI[46]), .DI47(DI[47]), 
    .DI48(DI[48]), .DI49(DI[49]), .DI50(DI[50]), .DI51(DI[51]), .DI52(DI[52]), .DI53(DI[53]), .DI54(DI[54]), .DI55(DI[55]), 
    .DI56(DI[56]), .DI57(DI[57]), .DI58(DI[58]), .DI59(DI[59]), .DI60(DI[60]), .DI61(DI[61]), .DI62(DI[62]), .DI63(DI[63]), 

    .CK(clk), 
    .WEB(WEB),
    .OE(OE),  
    .CS(CS)   
);

endmodule


module SRAM_512_128 (
    input clk, rst_n,

    input   [1:0] sram_act,
    input   [8:0] sram_addr,
    input [127:0] sram_write,

    output reg         sram_data_valid,
    output reg [127:0] sram_data
);

parameter SRAM_FLOAT = 2'd0;
parameter SRAM_STAND = 2'd1;
parameter SRAM_READ  = 2'd2;
parameter SRAM_WRITE = 2'd3;

// Input 
reg CS , CS_d ;
reg OE , OE_d ;
reg WEB, WEB_d;

reg   [8:0] A;
reg [127:0] DI;

// Sram output
wire [127:0] DO;

// Valid pipe
reg [1:0] valid;

wire         valid_d = (sram_act == SRAM_WRITE || sram_act == SRAM_READ);
wire   [8:0] A_d     = (sram_act == SRAM_WRITE || sram_act == SRAM_READ)? sram_addr : 0;
wire [127:0] DI_d    = (sram_act == SRAM_WRITE)? sram_write : 0;

wire [127:0] sram_data_d = (valid[1])? DO : 0;

always @(*) begin
    // default: Stand
    {CS_d, WEB_d, OE_d} = 3'b001;

    case (sram_act)
        SRAM_READ:  {CS_d, WEB_d, OE_d} = 3'b111;
        SRAM_WRITE: {CS_d, WEB_d, OE_d} = 3'b101;
    endcase
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        CS  <= 0;
        OE  <= 0;
        WEB <= 0;

        A  <= 0;
        DI <= 0;
        
        valid <= 0;

        sram_data_valid <= 0;
        sram_data       <= 0;
    end
    else begin
        CS  <= CS_d;
        OE  <= OE_d;
        WEB <= WEB_d;

        A  <= A_d;
        DI <= DI_d;
        
        valid <= {valid[0], valid_d};

        sram_data_valid <= valid[1];
        sram_data       <= sram_data_d;
    end
end

SRAM_512X128 SRAM_512X128_inst (
    .A0(A[0]), .A1(A[1]), .A2(A[2]), .A3(A[3]), .A4(A[4]), .A5(A[5]), .A6(A[6]), .A7(A[7]), .A8(A[8]), 

    .DO0  (DO[  0]), .DO1  (DO[  1]), .DO2  (DO[  2]), .DO3  (DO[  3]), .DO4  (DO[  4]), .DO5  (DO[  5]), .DO6  (DO[  6]), .DO7  (DO[  7]), 
    .DO8  (DO[  8]), .DO9  (DO[  9]), .DO10 (DO[ 10]), .DO11 (DO[ 11]), .DO12 (DO[ 12]), .DO13 (DO[ 13]), .DO14 (DO[ 14]), .DO15 (DO[ 15]), 
    .DO16 (DO[ 16]), .DO17 (DO[ 17]), .DO18 (DO[ 18]), .DO19 (DO[ 19]), .DO20 (DO[ 20]), .DO21 (DO[ 21]), .DO22 (DO[ 22]), .DO23 (DO[ 23]), 
    .DO24 (DO[ 24]), .DO25 (DO[ 25]), .DO26 (DO[ 26]), .DO27 (DO[ 27]), .DO28 (DO[ 28]), .DO29 (DO[ 29]), .DO30 (DO[ 30]), .DO31 (DO[ 31]), 
    .DO32 (DO[ 32]), .DO33 (DO[ 33]), .DO34 (DO[ 34]), .DO35 (DO[ 35]), .DO36 (DO[ 36]), .DO37 (DO[ 37]), .DO38 (DO[ 38]), .DO39 (DO[ 39]), 
    .DO40 (DO[ 40]), .DO41 (DO[ 41]), .DO42 (DO[ 42]), .DO43 (DO[ 43]), .DO44 (DO[ 44]), .DO45 (DO[ 45]), .DO46 (DO[ 46]), .DO47 (DO[ 47]), 
    .DO48 (DO[ 48]), .DO49 (DO[ 49]), .DO50 (DO[ 50]), .DO51 (DO[ 51]), .DO52 (DO[ 52]), .DO53 (DO[ 53]), .DO54 (DO[ 54]), .DO55 (DO[ 55]), 
    .DO56 (DO[ 56]), .DO57 (DO[ 57]), .DO58 (DO[ 58]), .DO59 (DO[ 59]), .DO60 (DO[ 60]), .DO61 (DO[ 61]), .DO62 (DO[ 62]), .DO63 (DO[ 63]), 
    .DO64 (DO[ 64]), .DO65 (DO[ 65]), .DO66 (DO[ 66]), .DO67 (DO[ 67]), .DO68 (DO[ 68]), .DO69 (DO[ 69]), .DO70 (DO[ 70]), .DO71 (DO[ 71]), 
    .DO72 (DO[ 72]), .DO73 (DO[ 73]), .DO74 (DO[ 74]), .DO75 (DO[ 75]), .DO76 (DO[ 76]), .DO77 (DO[ 77]), .DO78 (DO[ 78]), .DO79 (DO[ 79]), 
    .DO80 (DO[ 80]), .DO81 (DO[ 81]), .DO82 (DO[ 82]), .DO83 (DO[ 83]), .DO84 (DO[ 84]), .DO85 (DO[ 85]), .DO86 (DO[ 86]), .DO87 (DO[ 87]), 
    .DO88 (DO[ 88]), .DO89 (DO[ 89]), .DO90 (DO[ 90]), .DO91 (DO[ 91]), .DO92 (DO[ 92]), .DO93 (DO[ 93]), .DO94 (DO[ 94]), .DO95 (DO[ 95]), 
    .DO96 (DO[ 96]), .DO97 (DO[ 97]), .DO98 (DO[ 98]), .DO99 (DO[ 99]), .DO100(DO[100]), .DO101(DO[101]), .DO102(DO[102]), .DO103(DO[103]), 
    .DO104(DO[104]), .DO105(DO[105]), .DO106(DO[106]), .DO107(DO[107]), .DO108(DO[108]), .DO109(DO[109]), .DO110(DO[110]), .DO111(DO[111]), 
    .DO112(DO[112]), .DO113(DO[113]), .DO114(DO[114]), .DO115(DO[115]), .DO116(DO[116]), .DO117(DO[117]), .DO118(DO[118]), .DO119(DO[119]), 
    .DO120(DO[120]), .DO121(DO[121]), .DO122(DO[122]), .DO123(DO[123]), .DO124(DO[124]), .DO125(DO[125]), .DO126(DO[126]), .DO127(DO[127]), 

    .DI0  (DI[  0]), .DI1  (DI[  1]), .DI2  (DI[  2]), .DI3  (DI[  3]), .DI4  (DI[  4]), .DI5  (DI[  5]), .DI6  (DI[  6]), .DI7  (DI[  7]), 
    .DI8  (DI[  8]), .DI9  (DI[  9]), .DI10 (DI[ 10]), .DI11 (DI[ 11]), .DI12 (DI[ 12]), .DI13 (DI[ 13]), .DI14 (DI[ 14]), .DI15 (DI[ 15]), 
    .DI16 (DI[ 16]), .DI17 (DI[ 17]), .DI18 (DI[ 18]), .DI19 (DI[ 19]), .DI20 (DI[ 20]), .DI21 (DI[ 21]), .DI22 (DI[ 22]), .DI23 (DI[ 23]), 
    .DI24 (DI[ 24]), .DI25 (DI[ 25]), .DI26 (DI[ 26]), .DI27 (DI[ 27]), .DI28 (DI[ 28]), .DI29 (DI[ 29]), .DI30 (DI[ 30]), .DI31 (DI[ 31]), 
    .DI32 (DI[ 32]), .DI33 (DI[ 33]), .DI34 (DI[ 34]), .DI35 (DI[ 35]), .DI36 (DI[ 36]), .DI37 (DI[ 37]), .DI38 (DI[ 38]), .DI39 (DI[ 39]), 
    .DI40 (DI[ 40]), .DI41 (DI[ 41]), .DI42 (DI[ 42]), .DI43 (DI[ 43]), .DI44 (DI[ 44]), .DI45 (DI[ 45]), .DI46 (DI[ 46]), .DI47 (DI[ 47]), 
    .DI48 (DI[ 48]), .DI49 (DI[ 49]), .DI50 (DI[ 50]), .DI51 (DI[ 51]), .DI52 (DI[ 52]), .DI53 (DI[ 53]), .DI54 (DI[ 54]), .DI55 (DI[ 55]), 
    .DI56 (DI[ 56]), .DI57 (DI[ 57]), .DI58 (DI[ 58]), .DI59 (DI[ 59]), .DI60 (DI[ 60]), .DI61 (DI[ 61]), .DI62 (DI[ 62]), .DI63 (DI[ 63]), 
    .DI64 (DI[ 64]), .DI65 (DI[ 65]), .DI66 (DI[ 66]), .DI67 (DI[ 67]), .DI68 (DI[ 68]), .DI69 (DI[ 69]), .DI70 (DI[ 70]), .DI71 (DI[ 71]), 
    .DI72 (DI[ 72]), .DI73 (DI[ 73]), .DI74 (DI[ 74]), .DI75 (DI[ 75]), .DI76 (DI[ 76]), .DI77 (DI[ 77]), .DI78 (DI[ 78]), .DI79 (DI[ 79]), 
    .DI80 (DI[ 80]), .DI81 (DI[ 81]), .DI82 (DI[ 82]), .DI83 (DI[ 83]), .DI84 (DI[ 84]), .DI85 (DI[ 85]), .DI86 (DI[ 86]), .DI87 (DI[ 87]), 
    .DI88 (DI[ 88]), .DI89 (DI[ 89]), .DI90 (DI[ 90]), .DI91 (DI[ 91]), .DI92 (DI[ 92]), .DI93 (DI[ 93]), .DI94 (DI[ 94]), .DI95 (DI[ 95]), 
    .DI96 (DI[ 96]), .DI97 (DI[ 97]), .DI98 (DI[ 98]), .DI99 (DI[ 99]), .DI100(DI[100]), .DI101(DI[101]), .DI102(DI[102]), .DI103(DI[103]), 
    .DI104(DI[104]), .DI105(DI[105]), .DI106(DI[106]), .DI107(DI[107]), .DI108(DI[108]), .DI109(DI[109]), .DI110(DI[110]), .DI111(DI[111]), 
    .DI112(DI[112]), .DI113(DI[113]), .DI114(DI[114]), .DI115(DI[115]), .DI116(DI[116]), .DI117(DI[117]), .DI118(DI[118]), .DI119(DI[119]), 
    .DI120(DI[120]), .DI121(DI[121]), .DI122(DI[122]), .DI123(DI[123]), .DI124(DI[124]), .DI125(DI[125]), .DI126(DI[126]), .DI127(DI[127]), 

    .CK(clk), 
    .WEB(WEB),
    .OE(OE),  
    .CS(CS)   
);
endmodule



