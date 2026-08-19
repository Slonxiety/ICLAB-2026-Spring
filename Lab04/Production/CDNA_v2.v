module CDNA(
    // Input Port
    clk,
    rst_n,
    instruction_in_valid,
    image_in_valid,
    weight_in_valid,
    in_data,
    
    // Output Port
    out_valid,
    out_data
);

input         clk;
input         rst_n;
input         instruction_in_valid;
input         image_in_valid;
input         weight_in_valid;
input  [31:0] in_data;

output reg        out_valid;
output reg [31:0] out_data;

//==================================================================
// Parameters
//==================================================================
parameter FP_ZERO   = 32'h00000000;
parameter FP_ONE    = 32'h3f800000;
parameter FP_N_ONE  = 32'hbf800000;
parameter FP_N_TWO  = 32'hc0000000;
parameter FP_EIGHTH = 32'h3e000000;
parameter FP_N_LOW  = 32'h82000000;

// IEEE floating point parameter
parameter inst_sig_width = 23;
parameter inst_exp_width = 8;
parameter inst_ieee_compliance = 0;
parameter inst_arch_type = 0;
parameter inst_arch = 0;
parameter inst_faithful_round = 0;
parameter inst_rnd = 3'd0;

//==================================================================
// Reg
//==================================================================

integer i, j;

// Input Buffer
reg        buf_image_in_valid;
reg        buf_weight_in_valid;
reg [31:0] buf_data;

// Op
reg       pad_mode;
reg [1:0] func;

// kernels
reg [31:0] kernels   [15:0] [8:0];
reg [31:0] kernels_d [15:0] [8:0];

// Min Max Prescaling
reg [8:0] counter1, counter1_d;
reg [8:0] counter2, counter2_d;
reg [8:0] pre_counter;

wire image_1_reload;
wire image_2_reload;

wire        s1_in_valid;
wire [31:0] s1_in_data;

// S1 Conv Selector
reg [8:0] s1_counter_1; // *-11
reg [8:0] s1_counter_2;
reg [8:0] s1_counter_act;

wire        s2_in_valid;
wire        s2_in_image;
wire [31:0] s2_in_data;

wire [31:0] s1_conv_image_1_d [8:0];
wire [31:0] s1_conv_image_2_d [8:0];
wire  [3:0] s1_conv_kernel_1;
wire  [3:0] s1_conv_kernel_2;

wire [31:0] s1_act_in;

// S2 Conv Selector
reg [8:0] s2_counter;
reg [8:0] s2_counter_act;

wire [31:0] s2_conv_image_1_d [8:0];
wire [31:0] s2_conv_image_2_d [8:0];
wire  [3:0] s2_conv_kernel_1;
wire  [3:0] s2_conv_kernel_2;

wire [31:0] s2_act_in;

// S3 Conv Selector
reg [8:0] s3_counter;
reg [8:0] s3_counter_act;

wire [31:0] s3_conv_image_1_d [8:0];
wire [31:0] s3_conv_image_2_d [8:0];
wire  [3:0] s3_conv_kernel_1;
wire  [3:0] s3_conv_kernel_2;

wire [31:0] s3_act_in;

// S4 Conv Selector
reg [8:0] s4_counter;
reg [8:0] s4_counter_act;

wire [31:0] s4_conv_image_1_d [8:0];
wire [31:0] s4_conv_image_2_d [8:0];
wire  [3:0] s4_conv_kernel_1;
wire  [3:0] s4_conv_kernel_2;

wire [31:0] s4_act_in;

wire        out_valid_d;
wire [31:0] out_data_d;

// Pooling 1
reg  [8:0] up_1_out_counter;

wire        mp_1_in_valid;
wire  [4:0] mp_1_in_addr;
wire [31:0] mp_1_in       [3:0];

wire [31:0] mp_1_out;

wire        up_1_in_valid;
wire  [4:0] up_1_in_addr;
wire [31:0] up_1_in;

wire        up_1_out_valid;
wire        up_1_out_image;
wire [31:0] up_1_out;

// Pooling 2
reg  [8:0] up_2_out_counter;

wire        mp_2_in_valid;
wire  [2:0] mp_2_in_addr;
wire [31:0] mp_2_in       [3:0];

wire [31:0] mp_2_out;

wire        up_2_in_valid;
wire  [2:0] up_2_in_addr;
wire [31:0] up_2_in;

wire        up_2_out_valid;
wire        up_2_out_image;
wire [31:0] up_2_out;

// Convolution
reg [31:0] conv_image_1 [8:0];
reg [31:0] conv_image_2 [8:0];
reg [31:0] conv_kernel_1 [8:0];
reg [31:0] conv_kernel_2 [8:0];

reg [31:0] conv_image_1_d [8:0];
reg [31:0] conv_image_2_d [8:0];
reg [31:0] conv_kernel_1_d [8:0];
reg [31:0] conv_kernel_2_d [8:0];

wire [31:0] conv_out_1;
wire [31:0] conv_out_2;
wire [31:0] conv_sum;

// Activation
reg         act_in_valid;
reg  [31:0] act_in;
wire [31:0] act_out;


//==================================================================
// Design
//==================================================================

//
// Input Buffer & Op
//

wire       pad_mode_d = instruction_in_valid? in_data[2] : pad_mode;
wire [1:0] func_d     = instruction_in_valid? in_data[1:0] : func;

wire [31:0] buf_data_d = (image_in_valid || weight_in_valid) ? in_data : 0;

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        pad_mode <= 0;
        func     <= 0;

        buf_image_in_valid       <= 0;
        buf_weight_in_valid      <= 0;
        buf_data                 <= 0;
    end
    else begin
        pad_mode <= pad_mode_d;
        func     <= func_d;

        buf_image_in_valid       <= image_in_valid;
        buf_weight_in_valid      <= weight_in_valid;
        buf_data                 <= buf_data_d;
    end
end

//
// Input Kernel
//
always @(*) begin
    for (j = 0; j < 16; j = j + 1) 
        for (i = 0; i < 9; i = i + 1)
            kernels_d[j][i] = kernels[j][i];

    if (buf_weight_in_valid) begin
        for (j = 0; j < 16; j = j + 1)
            for (i = 0; i < 8; i = i + 1) 
                kernels_d[j][i] = kernels[j][i + 1];

        for (j = 0; j < 15; j = j + 1)            
                kernels_d[j][8] = kernels[j + 1][0];

        kernels_d[15][8] = buf_data;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (j = 0; j < 16; j = j + 1) 
            for (i = 0; i < 9; i = i + 1)
                kernels[j][i] = 0;
    end
    else begin
        for (j = 0; j < 16; j = j + 1) 
            for (i = 0; i < 9; i = i + 1)
                kernels[j][i] = kernels_d[j][i];
    end
end

//
// Counter controls
//

wire [7:0] act_delay = (func == 2'b00 || func == 2'b01)? 5 : 2; 

always @(*) begin
    counter1_d = counter1;
    if (counter1 != 0) counter1_d = counter1 + 1;
    if (image_1_reload) counter1_d = 1;

    counter2_d = counter2;
    if (counter2 != 0)                   counter2_d = counter2 + 1;
    if (counter1 == 65)                  counter2_d = 1;
    if (counter2 != 0 && image_2_reload) counter2_d = 1;

    // Pre
    pre_counter = (counter1 < 65)? counter1 - 1 : counter2 + 63;

    // S1
    s1_counter_1 = counter1 - 14;
    s1_counter_2 = counter2 - 14;
    s1_counter_act = counter2 - 29 - act_delay;

    // S2
    s2_counter     = counter2 - 90;
    s2_counter_act = counter2 - 105 - act_delay;

    // UP2
    up_2_out_counter = counter2 - 134;

    // S3
    s3_counter     = counter2 - 166;
    s3_counter_act = counter2 - 171 - act_delay;

    // UP1
    up_1_out_counter = counter2 - 208;

    // S4
    s4_counter     = counter2 - 336;
    s4_counter_act = counter2 - 341 - act_delay;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        counter1 <= 0;
        counter2 <= 0;
    end
    else begin
        counter1 <= counter1_d;
        counter2 <= counter2_d;
    end
end

//
// Conv control
//

reg [3:0] conv_kernel_1_index;
reg [3:0] conv_kernel_2_index;

always @(*) begin
    for (i = 0; i < 9; i = i + 1) conv_image_1_d[i] = 0;
    for (i = 0; i < 9; i = i + 1) conv_image_2_d[i] = 0;
    conv_kernel_1_index = 0;
    conv_kernel_2_index = 0;

    if (s1_counter_1 < 64 || s1_counter_2 < 64) begin
        for (i = 0; i < 9; i = i + 1) conv_image_1_d[i] = s1_conv_image_1_d[i];
        for (i = 0; i < 9; i = i + 1) conv_image_2_d[i] = s1_conv_image_2_d[i];
        conv_kernel_1_index = s1_conv_kernel_1;
        conv_kernel_2_index = s1_conv_kernel_2;
    end
    else if (s2_counter < 32) begin
        for (i = 0; i < 9; i = i + 1) conv_image_1_d[i] = s2_conv_image_1_d[i];
        for (i = 0; i < 9; i = i + 1) conv_image_2_d[i] = s2_conv_image_2_d[i];
        conv_kernel_1_index = s2_conv_kernel_1;
        conv_kernel_2_index = s2_conv_kernel_2;
    end
    else if (s3_counter < 32) begin
        for (i = 0; i < 9; i = i + 1) conv_image_1_d[i] = s3_conv_image_1_d[i];
        for (i = 0; i < 9; i = i + 1) conv_image_2_d[i] = s3_conv_image_2_d[i];
        conv_kernel_1_index = s3_conv_kernel_1;
        conv_kernel_2_index = s3_conv_kernel_2;
    end
    else if (s4_counter < 128) begin
        for (i = 0; i < 9; i = i + 1) conv_image_1_d[i] = s4_conv_image_1_d[i];
        for (i = 0; i < 9; i = i + 1) conv_image_2_d[i] = s4_conv_image_2_d[i];
        conv_kernel_1_index = s4_conv_kernel_1;
        conv_kernel_2_index = s4_conv_kernel_2;
    end
    
    for (i = 0; i < 9; i = i + 1) conv_kernel_1_d[i] = kernels[conv_kernel_1_index][i];
    for (i = 0; i < 9; i = i + 1) conv_kernel_2_d[i] = kernels[conv_kernel_2_index][i];
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 9; i = i + 1) conv_image_1[i] <= 0;
        for (i = 0; i < 9; i = i + 1) conv_image_2[i] <= 0;

        for (i = 0; i < 9; i = i + 1) conv_kernel_1[i] <= 0;
        for (i = 0; i < 9; i = i + 1) conv_kernel_2[i] <= 0;
    end
    else begin
        for (i = 0; i < 9; i = i + 1) conv_image_1[i] <= conv_image_1_d[i];
        for (i = 0; i < 9; i = i + 1) conv_image_2[i] <= conv_image_2_d[i];

        for (i = 0; i < 9; i = i + 1) conv_kernel_1[i] <= conv_kernel_1_d[i];
        for (i = 0; i < 9; i = i + 1) conv_kernel_2[i] <= conv_kernel_2_d[i];
    end
end

//
// ACT control
//

always @(*) begin
    act_in_valid = 0;
    act_in       = 0;
    
    if (s1_counter_2 - 7 < 64) begin
        act_in_valid = 1;
        act_in       = s1_act_in;
    end
    else if (s2_counter - 7 < 64) begin
        act_in_valid = 1;
        act_in       = s2_act_in;
    end
    else if (s3_counter - 5 < 64) begin
        act_in_valid = 1;
        act_in       = s3_act_in;
    end
    else if (s4_counter - 5 < 128) begin
        act_in_valid = 1;
        act_in       = s4_act_in;
    end
end

//
// Min Max Prescaling
//
Min_Max_Prescaling u_Min_Max_Prescaling(
    .clk                (clk                ),
    .rst_n              (rst_n              ),
    .buf_image_in_valid (buf_image_in_valid ),
    .buf_data           (buf_data           ),
    .image_1_reload     (image_1_reload     ),
    .image_2_reload     (image_2_reload     ),
    .pre_counter        (pre_counter        ),
    .s1_in_valid        (s1_in_valid        ),
    .s1_in_data         (s1_in_data         )
);

//
// S1 Conv Selector
//
S1_Conv_Selector u_S1_Conv_Selector(
    .clk               (clk               ),
    .rst_n             (rst_n             ),
    .pad_mode          (pad_mode          ),
    .s1_in_valid       (s1_in_valid       ),
    .s1_in_data        (s1_in_data        ),
    .s1_counter_1      (s1_counter_1      ),
    .s1_counter_2      (s1_counter_2      ),
    .s1_counter_act    (s1_counter_act    ),
    .s2_in_valid       (s2_in_valid       ),
    .s2_in_image       (s2_in_image       ),
    .s2_in_data        (s2_in_data        ),
    .conv_out_1        (conv_out_1        ),
    .conv_out_2        (conv_out_2        ),
    .s1_conv_image_1_d (s1_conv_image_1_d ),
    .s1_conv_image_2_d (s1_conv_image_2_d ),
    .s1_conv_kernel_1  (s1_conv_kernel_1  ),
    .s1_conv_kernel_2  (s1_conv_kernel_2  ),
    .mp_1_out          (mp_1_out          ),
    .mp_1_in_valid     (mp_1_in_valid     ),
    .mp_1_in_addr      (mp_1_in_addr      ),
    .mp_1_in           (mp_1_in           ),
    .act_out           (act_out           ),
    .s1_act_in         (s1_act_in         )
);

//
// S2 Conv Selector
// 
S2_Conv_Selector u_S2_Conv_Selector(
    .clk               (clk               ),
    .rst_n             (rst_n             ),
    .pad_mode          (pad_mode          ),
    .s2_in_valid       (s2_in_valid       ),
    .s2_in_image       (s2_in_image       ),
    .s2_in_data        (s2_in_data        ),
    .up_2_in_valid     (up_2_in_valid     ),
    .up_2_in_addr      (up_2_in_addr      ),
    .up_2_in           (up_2_in           ),
    .s2_counter        (s2_counter        ),
    .s2_counter_act    (s2_counter_act    ),
    .conv_sum          (conv_sum          ),
    .s2_conv_image_1_d (s2_conv_image_1_d ),
    .s2_conv_image_2_d (s2_conv_image_2_d ),
    .s2_conv_kernel_1  (s2_conv_kernel_1  ),
    .s2_conv_kernel_2  (s2_conv_kernel_2  ),
    .mp_2_out          (mp_2_out          ),
    .mp_2_in_valid     (mp_2_in_valid     ),
    .mp_2_in_addr      (mp_2_in_addr      ),
    .mp_2_in           (mp_2_in           ),
    .act_out           (act_out           ),
    .s2_act_in         (s2_act_in         )
);

//
// S3 Deconv Selector
//
S3_Deconv_selector u_S3_Deconv_selector(
    .clk               (clk               ),
    .rst_n             (rst_n             ),
    .pad_mode          (pad_mode          ),
    .up_2_out_valid    (up_2_out_valid    ),
    .up_2_out_image    (up_2_out_image    ),
    .up_2_out          (up_2_out          ),
    .up_1_in_valid     (up_1_in_valid     ),
    .up_1_in_addr      (up_1_in_addr      ),
    .up_1_in           (up_1_in           ),
    .s3_counter        (s3_counter        ),
    .s3_counter_act    (s3_counter_act    ),
    .conv_sum          (conv_sum          ),
    .s3_conv_image_1_d (s3_conv_image_1_d ),
    .s3_conv_image_2_d (s3_conv_image_2_d ),
    .s3_conv_kernel_1  (s3_conv_kernel_1  ),
    .s3_conv_kernel_2  (s3_conv_kernel_2  ),
    .act_out           (act_out           ),
    .s3_act_in         (s3_act_in         )
);

//
// S4 Deconv Selector
//
S4_Deconv_selector u_S4_Deconv_selector(
    .clk               (clk               ),
    .rst_n             (rst_n             ),
    .pad_mode          (pad_mode          ),
    .up_1_out_valid    (up_1_out_valid    ),
    .up_1_out_image    (up_1_out_image    ),
    .up_1_out          (up_1_out          ),
    .out_valid_d       (out_valid_d       ),
    .out_data_d        (out_data_d        ),
    .s4_counter        (s4_counter        ),
    .s4_counter_act    (s4_counter_act    ),
    .conv_sum          (conv_sum          ),
    .s4_conv_image_1_d (s4_conv_image_1_d ),
    .s4_conv_image_2_d (s4_conv_image_2_d ),
    .s4_conv_kernel_1  (s4_conv_kernel_1  ),
    .s4_conv_kernel_2  (s4_conv_kernel_2  ),
    .act_out           (act_out           ),
    .s4_act_in         (s4_act_in         )
);

//
// Poolings
//
Pooling #(.SIDE(4), .SIDE_BIT(2)) u_Pooling_1(
    .clk            (clk              ),
    .rst_n          (rst_n            ),
    .mp_in_valid    (mp_1_in_valid    ),
    .mp_in_addr     (mp_1_in_addr     ),
    .mp_in          (mp_1_in          ),
    .mp_out         (mp_1_out         ),
    .up_in_valid    (up_1_in_valid    ),
    .up_in_addr     (up_1_in_addr     ),
    .up_in          (up_1_in          ),
    .up_out_counter (up_1_out_counter ),
    .up_out_valid   (up_1_out_valid   ),
    .up_out_image   (up_1_out_image   ),
    .up_out         (up_1_out         )
);
Pooling #(.SIDE(2), .SIDE_BIT(1)) u_Pooling_2(
    .clk            (clk              ),
    .rst_n          (rst_n            ),
    .mp_in_valid    (mp_2_in_valid    ),
    .mp_in_addr     (mp_2_in_addr     ),
    .mp_in          (mp_2_in          ),
    .mp_out         (mp_2_out         ),
    .up_in_valid    (up_2_in_valid    ),
    .up_in_addr     (up_2_in_addr     ),
    .up_in          (up_2_in          ),
    .up_out_counter (up_2_out_counter ),
    .up_out_valid   (up_2_out_valid   ),
    .up_out_image   (up_2_out_image   ),
    .up_out         (up_2_out         )
);

//
// Convolution & Activation
//
Convolution u_Convolution(
    .clk           (clk           ),
    .rst_n         (rst_n         ),
    .conv_image_1  (conv_image_1  ),
    .conv_image_2  (conv_image_2  ),
    .conv_kernel_1 (conv_kernel_1 ),
    .conv_kernel_2 (conv_kernel_2 ),
    .conv_out_1    (conv_out_1    ),
    .conv_out_2    (conv_out_2    ),
    .conv_sum      (conv_sum      )
);
Activation u_Activation(
    .clk          (clk          ),
    .rst_n        (rst_n        ),
    .func         (func         ),
    .act_in_valid (act_in_valid ),
    .act_in       (act_in       ),
    .act_out      (act_out      )
);

//
// Output
//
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




module Min_Max_Prescaling(
    input clk, rst_n,

    input        buf_image_in_valid,
    input [31:0] buf_data,

    output reg image_1_reload,
    output reg image_2_reload,

    input [8:0] pre_counter,

    output reg        s1_in_valid,
    output reg [31:0] s1_in_data
);

integer i;

parameter inst_sig_width = 23;
parameter inst_exp_width = 8;
parameter inst_ieee_compliance = 0;
parameter inst_arch_type = 0;
parameter inst_arch = 0;
parameter inst_faithful_round = 0;
parameter inst_rnd = 3'd0;

// Min Max
reg [31:0] min_1, min_1_d;
reg [31:0] max_1, max_1_d;

reg [31:0] min_2, min_2_d;
reg [31:0] max_2, max_2_d;

reg [6:0] in_image_counter, in_image_counter_d;

// Raw Image
reg [31:0] pre_table_1   [63:0];
reg [31:0] pre_table_2   [63:0];
reg [31:0] pre_table_1_d [63:0];
reg [31:0] pre_table_2_d [63:0];

// Prescaling
// p1
reg [31:0] diff;
reg [31:0] pre_data;
reg [31:0] p1_min;

// p2
reg [31:0] pre_data_minus_min;
reg [31:0] diff_recip;

// p3 (out)
reg [31:0] pre_data_out;

//
// Min Max
//

wire [31:0] cmp_min = (in_image_counter < 64) ? min_1 : min_2;
wire [31:0] cmp_max = (in_image_counter < 64) ? max_1 : max_2;

wire in_max_greater, in_min_lesser;

DW_fp_cmp #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_cmp_1 ( .a(buf_data), .b(cmp_max), .zctr(1'b0), .aeqb(), .altb(), 
                    .agtb(in_max_greater), .unordered(), .z0(), .z1(), .status0(), .status1() );

DW_fp_cmp #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_cmp_2 ( .a(buf_data), .b(cmp_min), .zctr(1'b0), .aeqb(), .altb(in_min_lesser), 
                    .agtb(), .unordered(), .z0(), .z1(), .status0(), .status1() );

always @(*) begin
    in_image_counter_d = in_image_counter;
    if (buf_image_in_valid) in_image_counter_d = in_image_counter + 1;
end

always @(*) begin
    min_1_d = min_1;
    max_1_d = max_1;
    min_2_d = min_2;
    max_2_d = max_2;

    if (buf_image_in_valid) begin
        if (in_image_counter == 0) begin
            min_1_d = buf_data;
            max_1_d = buf_data;
        end
        else if (in_image_counter == 64) begin
            min_2_d = buf_data;
            max_2_d = buf_data;
        end
        else if (in_image_counter < 64) begin
            if (in_max_greater) max_1_d = buf_data;
            if (in_min_lesser)  min_1_d = buf_data;
        end
        else begin
            if (in_max_greater) max_2_d = buf_data;
            if (in_min_lesser)  min_2_d = buf_data;
        end
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        min_1 <= 0;
        max_1 <= 0;
        min_2 <= 0;
        max_2 <= 0;
        in_image_counter <= 0;
    end
    else begin
        min_1 <= min_1_d;
        max_1 <= max_1_d;
        min_2 <= min_2_d;
        max_2 <= max_2_d;
        in_image_counter <= in_image_counter_d;
    end
end

//
// Raw Image
//

always @(*) begin
    for (i = 0; i < 64; i = i + 1) pre_table_1_d[i] = pre_table_1[i];
    for (i = 0; i < 64; i = i + 1) pre_table_2_d[i] = pre_table_2[i];

    if (buf_image_in_valid) begin
        if (in_image_counter < 64) pre_table_1_d[in_image_counter[5:0]] = buf_data;
        else                       pre_table_2_d[in_image_counter[5:0]] = buf_data;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 64; i = i + 1) pre_table_1[i] <= 0;
        for (i = 0; i < 64; i = i + 1) pre_table_2[i] <= 0;
    end
    else begin
        for (i = 0; i < 64; i = i + 1) pre_table_1[i] <= pre_table_1_d[i];
        for (i = 0; i < 64; i = i + 1) pre_table_2[i] <= pre_table_2_d[i];
    end
end

//
// Prescaling
//

// p1: diff & recip, data
wire [31:0] pre_min = (pre_counter < 64) ? min_1 : min_2;
wire [31:0] pre_max = (pre_counter < 64) ? max_1 : max_2;

wire [31:0] diff_d, diff_recip_d;

DW_fp_sub #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_sub_1 ( .a(pre_max), .b(pre_min), .rnd(inst_rnd), .z(diff_d), .status() );
    
wire [31:0] pre_data_d = (pre_counter < 64) ? pre_table_1[pre_counter[5:0]] : pre_table_2[pre_counter[5:0]];
wire [31:0] p1_min_d   = pre_min;

// p2: recip & (data - min)
wire [31:0] pre_data_minus_min_d;

DW_fp_recip #(inst_sig_width, inst_exp_width, inst_ieee_compliance, inst_faithful_round) 
        fp_recip_1 ( .a(diff), .rnd(inst_rnd), .z(diff_recip_d), .status() );

DW_fp_sub #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_sub_2 ( .a(pre_data), .b(p1_min), .rnd(inst_rnd), .z(pre_data_minus_min_d), .status() );

// p3: (data - min) * recip
wire [31:0] pre_data_out_d;

DW_fp_mult #(inst_sig_width, inst_exp_width, inst_ieee_compliance) 
        p2_mult ( .a(pre_data_minus_min), .b(diff_recip), .rnd(inst_rnd), .z(pre_data_out_d), .status() );

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        diff               <= 0;
        pre_data           <= 0;
        p1_min             <= 0;
        pre_data_minus_min <= 0;
        diff_recip         <= 0;
        pre_data_out       <= 0;
    end
    else begin
        diff               <= diff_d;
        pre_data           <= pre_data_d;
        p1_min             <= p1_min_d;
        pre_data_minus_min <= pre_data_minus_min_d;
        diff_recip         <= diff_recip_d;
        pre_data_out       <= pre_data_out_d;
    end
end

//
// Output
//
always @(*) begin
    image_1_reload = (in_image_counter < 64) && buf_image_in_valid && (in_max_greater || in_min_lesser);
    image_2_reload = (in_image_counter >= 64) && buf_image_in_valid && (in_max_greater || in_min_lesser);

    s1_in_valid = (3 <= pre_counter) && (pre_counter < 131);
    s1_in_data  = pre_data_out;
end

endmodule

module S1_Conv_Selector (
    input clk, rst_n,

    input pad_mode,

    input        s1_in_valid,
    input [31:0] s1_in_data,

    input [8:0] s1_counter_1, // *-11
    input [8:0] s1_counter_2,
    input [8:0] s1_counter_act,

    output reg        s2_in_valid,
    output reg        s2_in_image,
    output reg [31:0] s2_in_data,

    // Conv
    input [31:0] conv_out_1,
    input [31:0] conv_out_2,

    output reg [31:0] s1_conv_image_1_d [8:0],
    output reg [31:0] s1_conv_image_2_d [8:0],
    output reg  [3:0] s1_conv_kernel_1,
    output reg  [3:0] s1_conv_kernel_2,

    // MP
    input [31:0] mp_1_out,

    output reg        mp_1_in_valid,
    output reg  [4:0] mp_1_in_addr,
    output reg [31:0] mp_1_in       [3:0],

    // Act
    input      [31:0] act_out,
    output reg [31:0] s1_act_in
);

integer i, j, k, l;

parameter FP_ZERO   = 32'h00000000;

parameter inst_sig_width = 23;
parameter inst_exp_width = 8;
parameter inst_ieee_compliance = 0;
parameter inst_arch_type = 0;
parameter inst_arch = 0;
parameter inst_faithful_round = 0;
parameter inst_rnd = 3'd0;

// Image
reg [31:0] image_pipe   [18:0];
reg [31:0] image_pipe_d [18:0];

// Conv partials register
reg [31:0] partials_1   [63:0];
reg [31:0] partials_1_d [63:0];
reg [31:0] partials_2   [63:0];
reg [31:0] partials_2_d [63:0];

// Sum
reg [31:0] partial_select_1;
reg [31:0] partial_select_2;

reg [31:0] sum_1_pipe [9:0];
reg [31:0] sum_2_pipe [10:0];

reg [31:0] sum_1_pipe_d [9:0];
reg [31:0] sum_2_pipe_d [10:0];

//
// Image
//
always @(*) begin
    for (i = 0; i < 19; i = i + 1) image_pipe_d[i] = image_pipe[i];

    if (s1_in_valid) begin
        for (i = 0; i < 18; i = i + 1) image_pipe_d[i + 1] = image_pipe[i];
        image_pipe_d[0] = s1_in_data;
    end
    else if (s1_counter_2 < 64) begin
        for (i = 0; i < 18; i = i + 1) image_pipe_d[i + 1] = image_pipe[i];
        image_pipe_d[0] = 0;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 19; i = i + 1) image_pipe[i] <= 0;
    end
    else begin
        for (i = 0; i < 19; i = i + 1) image_pipe[i] <= image_pipe_d[i];
    end
end

//
// Convolution selection
//
wire [5:0] select_index = (s1_counter_1 < 64) ? s1_counter_1[5:0] : s1_counter_2[5:0];

reg  [31:0] selected_image [8:0];
wire [31:0] padded_image   [8:0];

always @(*) begin
    for (i = 0; i < 3; i = i + 1)
        for (j = 0; j < 3; j = j + 1)
            selected_image[i * 3 + j] = image_pipe[18 - (i * 8 + j)];
end

Padder u_Padder(
    .pad_mode     (pad_mode       ),
    .index        (select_index   ),
    .raw_image    (selected_image ),
    .padded_image (padded_image   )
);

always @(*) begin
    for (i = 0; i < 9; i = i + 1) s1_conv_image_1_d[i] = padded_image[i];
    for (i = 0; i < 9; i = i + 1) s1_conv_image_2_d[i] = padded_image[i];
    
    if (s1_counter_1 < 64) begin
        s1_conv_kernel_1 = 4'b0000;
        s1_conv_kernel_2 = 4'b0010;
    end
    else begin
        s1_conv_kernel_1 = 4'b0001;
        s1_conv_kernel_2 = 4'b0011;
    end
end

//
// Partials Register
//
always @(*) begin
    for (i = 0; i < 64; i = i + 1) partials_1_d[i] = partials_1[i];
    for (i = 0; i < 64; i = i + 1) partials_2_d[i] = partials_2[i];

    if (4 <= s1_counter_1 && s1_counter_1 < 68) begin
        for (i = 0; i < 63; i = i + 1) partials_1_d[i] = partials_1[i + 1];
        for (i = 0; i < 63; i = i + 1) partials_2_d[i] = partials_2[i + 1];
        partials_1_d[63] = conv_out_1;
        partials_2_d[63] = conv_out_2;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 64; i = i + 1) partials_1[i] <= 0;
        for (i = 0; i < 64; i = i + 1) partials_2[i] <= 0;
    end
    else begin
        for (i = 0; i < 64; i = i + 1) partials_1[i] <= partials_1_d[i];
        for (i = 0; i < 64; i = i + 1) partials_2[i] <= partials_2_d[i];
    end
end

//
// Sum
//
wire [31:0] partial_select_1_d = (3 <= s1_counter_2 && s1_counter_2 < 67) ? partials_1[(s1_counter_2 - 3) % 64] : FP_ZERO;
wire [31:0] partial_select_2_d = (3 <= s1_counter_2 && s1_counter_2 < 67) ? partials_2[(s1_counter_2 - 3) % 64] : FP_ZERO;

DW_fp_add #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
    fp_add1 ( .a(partial_select_1), .b(conv_out_1), .rnd(inst_rnd), .z(sum_1_pipe_d[0]), .status() );
    
DW_fp_add #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
    fp_add2 ( .a(partial_select_2), .b(conv_out_2), .rnd(inst_rnd), .z(sum_2_pipe_d[0]), .status() );

always @(*) begin
    for (i = 0; i < 9; i = i + 1)  sum_1_pipe_d[i + 1] = sum_1_pipe[i];
    for (i = 0; i < 10; i = i + 1) sum_2_pipe_d[i + 1] = sum_2_pipe[i];
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        partial_select_1 <= 0;
        partial_select_2 <= 0;

        for (i = 0; i < 10; i = i + 1) sum_1_pipe[i] <= 0;
        for (i = 0; i < 11; i = i + 1) sum_2_pipe[i] <= 0;
    end
    else begin
        partial_select_1 <= partial_select_1_d;
        partial_select_2 <= partial_select_2_d;

        for (i = 0; i < 10; i = i + 1) sum_1_pipe[i] <= sum_1_pipe_d[i];
        for (i = 0; i < 11; i = i + 1) sum_2_pipe[i] <= sum_2_pipe_d[i];
    end
end

//
// MP
//
wire [7:0] s1_counter_2_mp1 = s1_counter_2 - 5;
wire [7:0] s1_counter_2_mp2 = s1_counter_2 - 6;

always @(*) begin
    mp_1_in_valid = 0;
    mp_1_in_addr  = 0;
    mp_1_in[0]    = 0;
    mp_1_in[1]    = 0;
    mp_1_in[2]    = 0;
    mp_1_in[3]    = 0;
    if (s1_counter_2_mp1 < 64 && ({s1_counter_2_mp1[3], s1_counter_2_mp1[0]} == 2'b11)) begin 
        mp_1_in_valid = 1;
        mp_1_in_addr  = {1'b0, s1_counter_2_mp1[5:4], s1_counter_2_mp1[2:1]};
        mp_1_in[0]    = sum_1_pipe[9];
        mp_1_in[1]    = sum_1_pipe[8];
        mp_1_in[2]    = sum_1_pipe[1];
        mp_1_in[3]    = sum_1_pipe[0];
    end
    if (s1_counter_2_mp2 < 64 && ({s1_counter_2_mp2[3], s1_counter_2_mp2[0]} == 2'b11)) begin
        mp_1_in_valid = 1;
        mp_1_in_addr  = {1'b1, s1_counter_2_mp2[5:4], s1_counter_2_mp2[2:1]};
        mp_1_in[0]    = sum_2_pipe[10];
        mp_1_in[1]    = sum_2_pipe[9];
        mp_1_in[2]    = sum_2_pipe[2];
        mp_1_in[3]    = sum_2_pipe[1];
    end
end

//
// Act
//

always @(*) begin
    s1_act_in = mp_1_out;
end

//
// Output
//

always @(*) begin
    s2_in_valid = 0;
    s2_in_image = 0;
    s2_in_data  = 0;
    if (s1_counter_act < 64 && s1_counter_act[3] == 0) begin
        s2_in_valid = 1;
        s2_in_image = s1_counter_act[0];
        s2_in_data  = act_out;
    end
end

endmodule

module S2_Conv_Selector (
    input clk, rst_n,
    
    input pad_mode,

    input        s2_in_valid,
    input        s2_in_image,
    input [31:0] s2_in_data,

    output reg        up_2_in_valid,
    output reg  [2:0] up_2_in_addr,
    output reg [31:0] up_2_in,

    input [8:0] s2_counter,
    input [8:0] s2_counter_act,

    // Conv
    input [31:0] conv_sum,

    output reg [31:0] s2_conv_image_1_d [8:0],
    output reg [31:0] s2_conv_image_2_d [8:0],
    output reg  [3:0] s2_conv_kernel_1,
    output reg  [3:0] s2_conv_kernel_2,

    // MP
    input [31:0] mp_2_out,

    output reg        mp_2_in_valid,
    output reg  [2:0] mp_2_in_addr,
    output reg [31:0] mp_2_in       [3:0],

    // Act
    input  [31:0] act_out,

    output reg [31:0] s2_act_in
);

integer i;

// Image
reg [31:0] image_pipe_1   [15:0];
reg [31:0] image_pipe_1_d [15:0];
reg [31:0] image_pipe_2   [15:0];
reg [31:0] image_pipe_2_d [15:0];

// MP pipe
reg [31:0] m_pipe_1   [5:0];
reg [31:0] m_pipe_2   [5:0];
reg [31:0] m_pipe_1_d [5:0];
reg [31:0] m_pipe_2_d [5:0];

always @(*) begin
    for (i = 0; i < 16; i = i + 1) image_pipe_1_d[i] = image_pipe_1[i];
    for (i = 0; i < 16; i = i + 1) image_pipe_2_d[i] = image_pipe_2[i];

    if (s2_in_valid) begin
        if (!s2_in_image) begin
            for (i = 0; i < 15; i = i + 1) image_pipe_1_d[i + 1] = image_pipe_1[i];
            image_pipe_1_d[0] = s2_in_data;
        end
        else begin
            for (i = 0; i < 15; i = i + 1) image_pipe_2_d[i + 1] = image_pipe_2[i];
            image_pipe_2_d[0] = s2_in_data;
        end
    end

    if (s2_counter < 32) begin
        if (s2_counter[0]) begin
            for (i = 0; i < 15; i = i + 1) image_pipe_1_d[i + 1] = image_pipe_1[i];
            image_pipe_1_d[0] = image_pipe_1[15];

            for (i = 0; i < 15; i = i + 1) image_pipe_2_d[i + 1] = image_pipe_2[i];
            image_pipe_2_d[0] = image_pipe_2[15];
        end
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 16; i = i + 1) image_pipe_1[i] <= 0;
        for (i = 0; i < 16; i = i + 1) image_pipe_2[i] <= 0;
    end
    else begin
        for (i = 0; i < 16; i = i + 1) image_pipe_1[i] <= image_pipe_1_d[i];
        for (i = 0; i < 16; i = i + 1) image_pipe_2[i] <= image_pipe_2_d[i];
    end
end

//
// Pad image
//

reg [31:0] raw_image_1 [8:0];
reg [31:0] raw_image_2 [8:0];

wire [31:0] padded_image_1 [8:0];
wire [31:0] padded_image_2 [8:0];

always @(*) begin
    raw_image_1[0] = image_pipe_1[4];  raw_image_2[0] = image_pipe_2[4]; 
    raw_image_1[1] = image_pipe_1[3];  raw_image_2[1] = image_pipe_2[3]; 
    raw_image_1[2] = image_pipe_1[2];  raw_image_2[2] = image_pipe_2[2]; 
    raw_image_1[3] = image_pipe_1[0];  raw_image_2[3] = image_pipe_2[0]; 
    raw_image_1[4] = image_pipe_1[15]; raw_image_2[4] = image_pipe_2[15];
    raw_image_1[5] = image_pipe_1[14]; raw_image_2[5] = image_pipe_2[14];
    raw_image_1[6] = image_pipe_1[12]; raw_image_2[6] = image_pipe_2[12];
    raw_image_1[7] = image_pipe_1[11]; raw_image_2[7] = image_pipe_2[11];
    raw_image_1[8] = image_pipe_1[10]; raw_image_2[8] = image_pipe_2[10];
end

Padder #(.SIDE(4), .SIDE_BIT(2)) u_Padder1(
    .pad_mode     (pad_mode        ),
    .index        (s2_counter[4:1] ),
    .raw_image    (raw_image_1     ),
    .padded_image (padded_image_1  )
);
Padder #(.SIDE(4), .SIDE_BIT(2)) u_Padder2(
    .pad_mode     (pad_mode        ),
    .index        (s2_counter[4:1] ),
    .raw_image    (raw_image_2     ),
    .padded_image (padded_image_2  )
);

// Conv
always @(*) begin
    for (i = 0; i < 9; i = i + 1) s2_conv_image_1_d[i] = padded_image_1[i];
    for (i = 0; i < 9; i = i + 1) s2_conv_image_2_d[i] = padded_image_2[i];

    if (!s2_counter[0]) begin
        s2_conv_kernel_1 = 4'b0100;
        s2_conv_kernel_2 = 4'b0101;
    end
    else begin
        s2_conv_kernel_1 = 4'b0110;
        s2_conv_kernel_2 = 4'b0111;
    end
end

// MP
wire [7:0] s2_counter_conv = s2_counter - 5;

always @(*) begin
    for (i = 0; i < 6; i = i + 1) m_pipe_1_d[i] = m_pipe_1[i];
    for (i = 0; i < 6; i = i + 1) m_pipe_2_d[i] = m_pipe_2[i];

    if (s2_counter_conv < 32) begin
        if (!s2_counter_conv[0]) begin
            for (i = 0; i < 5; i = i + 1) m_pipe_1_d[i + 1] = m_pipe_1[i];
            m_pipe_1_d[0] = conv_sum;
        end
        else begin
            for (i = 0; i < 5; i = i + 1) m_pipe_2_d[i + 1] = m_pipe_2[i];
            m_pipe_2_d[0] = conv_sum;
        end
    end
end

wire [7:0] s2_counter_mp1 = s2_counter - 6;
wire [7:0] s2_counter_mp2 = s2_counter - 7;

always @(*) begin
    mp_2_in_valid = 0;
    mp_2_in_addr  = 0;
    mp_2_in[0]    = 0;
    mp_2_in[1]    = 0;
    mp_2_in[2]    = 0;
    mp_2_in[3]    = 0;
    if (s2_counter_mp1 < 32 && ({s2_counter_mp1[3], s2_counter_mp1[1:0]} == 3'b110)) begin 
        mp_2_in_valid = 1;
        mp_2_in_addr  = {1'b0, s2_counter_mp1[4], s2_counter_mp1[2]};
        mp_2_in[0]    = m_pipe_1[5];
        mp_2_in[1]    = m_pipe_1[4];
        mp_2_in[2]    = m_pipe_1[1];
        mp_2_in[3]    = m_pipe_1[0];
    end
    if (s2_counter_mp2 < 32 && ({s2_counter_mp2[3], s2_counter_mp2[1:0]} == 3'b110)) begin
        mp_2_in_valid = 1;
        mp_2_in_addr  = {1'b1, s2_counter_mp2[4], s2_counter_mp2[2]};
        mp_2_in[0]    = m_pipe_2[5];
        mp_2_in[1]    = m_pipe_2[4];
        mp_2_in[2]    = m_pipe_2[1];
        mp_2_in[3]    = m_pipe_2[0];
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 6; i = i + 1) m_pipe_1[i] <= 0;
        for (i = 0; i < 6; i = i + 1) m_pipe_2[i] <= 0;
    end
    else begin
        for (i = 0; i < 6; i = i + 1) m_pipe_1[i] <= m_pipe_1_d[i];
        for (i = 0; i < 6; i = i + 1) m_pipe_2[i] <= m_pipe_2_d[i];
    end
end


// Act
always @(*) begin
    s2_act_in = mp_2_out;
end

// Output
always @(*) begin
    up_2_in_valid = 0;
    up_2_in_addr  = 0;
    up_2_in  = 0;
    if (s2_counter_act < 32 && ({s2_counter_act[3], s2_counter_act[1]} == 2'b01)) begin
        up_2_in_valid = 1;
        up_2_in_addr  = {s2_counter_act[0], s2_counter_act[4], s2_counter_act[2]};
        up_2_in       = act_out;
    end
end

endmodule

module S3_Deconv_selector (
    input clk, rst_n,
    
    input pad_mode,

    input        up_2_out_valid,
    input        up_2_out_image,
    input [31:0] up_2_out,
    
    output reg        up_1_in_valid,
    output reg  [4:0] up_1_in_addr,
    output reg [31:0] up_1_in,
    
    input [8:0] s3_counter,
    input [8:0] s3_counter_act,
    
    // Conv
    input [31:0] conv_sum,

    output reg [31:0] s3_conv_image_1_d [8:0],
    output reg [31:0] s3_conv_image_2_d [8:0],
    output reg  [3:0] s3_conv_kernel_1,
    output reg  [3:0] s3_conv_kernel_2,

    // Act
    input  [31:0] act_out,

    output reg [31:0] s3_act_in
);

integer i;

// Image
reg [31:0] image_pipe_1   [15:0];
reg [31:0] image_pipe_1_d [15:0];
reg [31:0] image_pipe_2   [15:0];
reg [31:0] image_pipe_2_d [15:0];

always @(*) begin
    for (i = 0; i < 16; i = i + 1) image_pipe_1_d[i] = image_pipe_1[i];
    for (i = 0; i < 16; i = i + 1) image_pipe_2_d[i] = image_pipe_2[i];

    if (up_2_out_valid) begin
        if (!up_2_out_image) begin
            for (i = 0; i < 15; i = i + 1) image_pipe_1_d[i + 1] = image_pipe_1[i];
            image_pipe_1_d[0] = up_2_out;
        end
        else begin
            for (i = 0; i < 15; i = i + 1) image_pipe_2_d[i + 1] = image_pipe_2[i];
            image_pipe_2_d[0] = up_2_out;
        end
    end

    if (s3_counter < 32) begin
        if (s3_counter[0]) begin
            for (i = 0; i < 15; i = i + 1) image_pipe_1_d[i + 1] = image_pipe_1[i];
            image_pipe_1_d[0] = image_pipe_1[15];

            for (i = 0; i < 15; i = i + 1) image_pipe_2_d[i + 1] = image_pipe_2[i];
            image_pipe_2_d[0] = image_pipe_2[15];
        end
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 16; i = i + 1) image_pipe_1[i] <= 0;
        for (i = 0; i < 16; i = i + 1) image_pipe_2[i] <= 0;
    end
    else begin
        for (i = 0; i < 16; i = i + 1) image_pipe_1[i] <= image_pipe_1_d[i];
        for (i = 0; i < 16; i = i + 1) image_pipe_2[i] <= image_pipe_2_d[i];
    end
end

//
// Pad image
//

reg [31:0] raw_image_1 [8:0];
reg [31:0] raw_image_2 [8:0];

wire [31:0] padded_image_1 [8:0];
wire [31:0] padded_image_2 [8:0];

always @(*) begin
    raw_image_1[0] = image_pipe_1[4];  raw_image_2[0] = image_pipe_2[4]; 
    raw_image_1[1] = image_pipe_1[3];  raw_image_2[1] = image_pipe_2[3]; 
    raw_image_1[2] = image_pipe_1[2];  raw_image_2[2] = image_pipe_2[2]; 
    raw_image_1[3] = image_pipe_1[0];  raw_image_2[3] = image_pipe_2[0]; 
    raw_image_1[4] = image_pipe_1[15]; raw_image_2[4] = image_pipe_2[15];
    raw_image_1[5] = image_pipe_1[14]; raw_image_2[5] = image_pipe_2[14];
    raw_image_1[6] = image_pipe_1[12]; raw_image_2[6] = image_pipe_2[12];
    raw_image_1[7] = image_pipe_1[11]; raw_image_2[7] = image_pipe_2[11];
    raw_image_1[8] = image_pipe_1[10]; raw_image_2[8] = image_pipe_2[10];
end

Padder #(.SIDE(4), .SIDE_BIT(2)) u_Padder1(
    .pad_mode     (pad_mode        ),
    .index        (s3_counter[4:1] ),
    .raw_image    (raw_image_1     ),
    .padded_image (padded_image_1  )
);
Padder #(.SIDE(4), .SIDE_BIT(2)) u_Padder2(
    .pad_mode     (pad_mode        ),
    .index        (s3_counter[4:1] ),
    .raw_image    (raw_image_2     ),
    .padded_image (padded_image_2  )
);

// Conv
always @(*) begin
    for (i = 0; i < 9; i = i + 1) s3_conv_image_1_d[i] = padded_image_1[i];
    for (i = 0; i < 9; i = i + 1) s3_conv_image_2_d[i] = padded_image_2[i];
    
    if (!s3_counter[0]) begin
        s3_conv_kernel_1 = 4'b1000;
        s3_conv_kernel_2 = 4'b1001;
    end
    else begin
        s3_conv_kernel_1 = 4'b1010;
        s3_conv_kernel_2 = 4'b1011;
    end
end

// Act
always @(*) begin
    s3_act_in = conv_sum;
end

// Output
always @(*) begin
    up_1_in_valid = 0;
    up_1_in_addr  = 0;
    up_1_in  = 0;
    if (s3_counter_act < 32) begin
        up_1_in_valid = 1;
        up_1_in_addr  = {s3_counter_act[0], s3_counter_act[4:1]};
        up_1_in       = act_out;
    end
end

endmodule


module S4_Deconv_selector (
    input clk, rst_n,
    
    input pad_mode,

    input        up_1_out_valid,
    input        up_1_out_image,
    input [31:0] up_1_out,
    
    output reg        out_valid_d,
    output reg [31:0] out_data_d,
    
    input [8:0] s4_counter,
    input [8:0] s4_counter_act,
    
    // Conv
    input [31:0] conv_sum,

    output reg [31:0] s4_conv_image_1_d [8:0],
    output reg [31:0] s4_conv_image_2_d [8:0],
    output reg  [3:0] s4_conv_kernel_1,
    output reg  [3:0] s4_conv_kernel_2,

    // Act
    input  [31:0] act_out,

    output reg [31:0] s4_act_in
);

integer i;

// Image
reg [31:0] image_pipe_1   [63:0];
reg [31:0] image_pipe_1_d [63:0];
reg [31:0] image_pipe_2   [63:0];
reg [31:0] image_pipe_2_d [63:0];

always @(*) begin
    for (i = 0; i < 64; i = i + 1) image_pipe_1_d[i] = image_pipe_1[i];
    for (i = 0; i < 64; i = i + 1) image_pipe_2_d[i] = image_pipe_2[i];

    if (up_1_out_valid) begin
        if (!up_1_out_image) begin
            for (i = 0; i < 63; i = i + 1) image_pipe_1_d[i + 1] = image_pipe_1[i];
            image_pipe_1_d[0] = up_1_out;
        end
        else begin
            for (i = 0; i < 63; i = i + 1) image_pipe_2_d[i + 1] = image_pipe_2[i];
            image_pipe_2_d[0] = up_1_out;
        end
    end

    if (s4_counter < 128) begin
        for (i = 0; i < 63; i = i + 1) image_pipe_1_d[i + 1] = image_pipe_1[i];
        image_pipe_1_d[0] = image_pipe_1[63];

        for (i = 0; i < 63; i = i + 1) image_pipe_2_d[i + 1] = image_pipe_2[i];
        image_pipe_2_d[0] = image_pipe_2[63];
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 64; i = i + 1) image_pipe_1[i] <= 0;
        for (i = 0; i < 64; i = i + 1) image_pipe_2[i] <= 0;
    end
    else begin
        for (i = 0; i < 64; i = i + 1) image_pipe_1[i] <= image_pipe_1_d[i];
        for (i = 0; i < 64; i = i + 1) image_pipe_2[i] <= image_pipe_2_d[i];
    end
end

//
// Pad image
//

reg [31:0] raw_image_1 [8:0];
reg [31:0] raw_image_2 [8:0];

wire [31:0] padded_image_1 [8:0];
wire [31:0] padded_image_2 [8:0];

always @(*) begin
    raw_image_1[0] = image_pipe_1[8];  raw_image_2[0] = image_pipe_2[8]; 
    raw_image_1[1] = image_pipe_1[7];  raw_image_2[1] = image_pipe_2[7]; 
    raw_image_1[2] = image_pipe_1[6];  raw_image_2[2] = image_pipe_2[6]; 
    raw_image_1[3] = image_pipe_1[0];  raw_image_2[3] = image_pipe_2[0]; 
    raw_image_1[4] = image_pipe_1[63]; raw_image_2[4] = image_pipe_2[63];
    raw_image_1[5] = image_pipe_1[62]; raw_image_2[5] = image_pipe_2[62];
    raw_image_1[6] = image_pipe_1[56]; raw_image_2[6] = image_pipe_2[56];
    raw_image_1[7] = image_pipe_1[55]; raw_image_2[7] = image_pipe_2[55];
    raw_image_1[8] = image_pipe_1[54]; raw_image_2[8] = image_pipe_2[54];
end

Padder #(.SIDE(8), .SIDE_BIT(3)) u_Padder1(
    .pad_mode     (pad_mode        ),
    .index        (s4_counter[5:0] ),
    .raw_image    (raw_image_1     ),
    .padded_image (padded_image_1  )
);
Padder #(.SIDE(8), .SIDE_BIT(3)) u_Padder2(
    .pad_mode     (pad_mode        ),
    .index        (s4_counter[5:0] ),
    .raw_image    (raw_image_2     ),
    .padded_image (padded_image_2  )
);

// Conv
always @(*) begin
    for (i = 0; i < 9; i = i + 1) s4_conv_image_1_d[i] = padded_image_1[i];
    for (i = 0; i < 9; i = i + 1) s4_conv_image_2_d[i] = padded_image_2[i];
    
    if (s4_counter < 64) begin
        s4_conv_kernel_1 = 4'b1100;
        s4_conv_kernel_2 = 4'b1101;
    end
    else begin
        s4_conv_kernel_1 = 4'b1110;
        s4_conv_kernel_2 = 4'b1111;
    end
end

// Act
always @(*) begin
    s4_act_in = conv_sum;
end

// Output
always @(*) begin
    out_valid_d = 0;
    out_data_d  = 0;
    if (s4_counter_act < 128) begin
        out_valid_d = 1;
        out_data_d  = act_out;
    end
end

endmodule


module Convolution (
    input clk, rst_n,

    input [31:0] conv_image_1 [8:0],
    input [31:0] conv_image_2 [8:0],
    input [31:0] conv_kernel_1 [8:0],
    input [31:0] conv_kernel_2 [8:0],

    output reg [31:0] conv_out_1,
    output reg [31:0] conv_out_2,
    output reg [31:0] conv_sum
);

integer i;

parameter inst_sig_width = 23;
parameter inst_exp_width = 8;
parameter inst_ieee_compliance = 0;
parameter inst_arch_type = 0;
parameter inst_rnd = 3'd0;

// p1
reg  [31:0] mult_outs_1   [8:0];
reg  [31:0] mult_outs_2   [8:0];
wire [31:0] mult_outs_1_d [8:0];
wire [31:0] mult_outs_2_d [8:0];

// p2
reg  [31:0] partial_sums_1   [2:0];
reg  [31:0] partial_sums_2   [2:0];
wire [31:0] partial_sums_1_d [2:0];
wire [31:0] partial_sums_2_d [2:0];

// p3
wire [31:0] conv_out_1_d;
wire [31:0] conv_out_2_d;

// p4
wire [31:0] conv_sum_d;

genvar gi;
generate
    // p1
    for (gi = 0; gi < 9; gi = gi + 1) begin : MULT_ARRAY_1
        DW_fp_mult #(inst_sig_width, inst_exp_width, inst_ieee_compliance) fp_mult (
            .a      (conv_image_1[gi]  ), 
            .b      (conv_kernel_1[gi] ), 
            .rnd    (inst_rnd          ), 
            .z      (mult_outs_1_d[gi] ), 
            .status () 
        );
    end
    for (gi = 0; gi < 9; gi = gi + 1) begin : MULT_ARRAY_2
        DW_fp_mult #(inst_sig_width, inst_exp_width, inst_ieee_compliance) fp_mult (
            .a      (conv_image_2[gi]  ), 
            .b      (conv_kernel_2[gi] ), 
            .rnd    (inst_rnd          ), 
            .z      (mult_outs_2_d[gi] ), 
            .status () 
        );
    end
    // p2
    for (gi = 0; gi < 3; gi = gi + 1) begin : MULT_SUM_1_P1
        DW_fp_sum3 #(inst_sig_width, inst_exp_width, inst_ieee_compliance, inst_arch_type) fp_sum3 (
            .a      (mult_outs_1[3 * gi + 0] ),
            .b      (mult_outs_1[3 * gi + 1] ),
            .c      (mult_outs_1[3 * gi + 2] ),
            .rnd    (inst_rnd                ),
            .z      (partial_sums_1_d[gi]    ),
            .status () 
        );
    end
    for (gi = 0; gi < 3; gi = gi + 1) begin : MULT_SUM_2_P1
        DW_fp_sum3 #(inst_sig_width, inst_exp_width, inst_ieee_compliance, inst_arch_type) fp_sum3 (
            .a      (mult_outs_2[3 * gi + 0] ),
            .b      (mult_outs_2[3 * gi + 1] ),
            .c      (mult_outs_2[3 * gi + 2] ),
            .rnd    (inst_rnd                ),
            .z      (partial_sums_2_d[gi]    ),
            .status () 
        );
    end
endgenerate

// p3
DW_fp_sum3 #(inst_sig_width, inst_exp_width, inst_ieee_compliance, inst_arch_type) fp_sum3_1_p2 (
    .a      (partial_sums_1[0] ),
    .b      (partial_sums_1[1] ),
    .c      (partial_sums_1[2] ),
    .rnd    (inst_rnd          ),
    .z      (conv_out_1_d      ),
    .status () 
);
DW_fp_sum3 #(inst_sig_width, inst_exp_width, inst_ieee_compliance, inst_arch_type) fp_sum3_2_p2 (
    .a      (partial_sums_2[0] ),
    .b      (partial_sums_2[1] ),
    .c      (partial_sums_2[2] ),
    .rnd    (inst_rnd          ),
    .z      (conv_out_2_d      ),
    .status () 
);

// p4
DW_fp_add #(inst_sig_width, inst_exp_width, inst_ieee_compliance) fp_add_p3 (
    .a      (conv_out_1       ), 
    .b      (conv_out_2       ), 
    .rnd    (inst_rnd          ), 
    .z      (conv_sum_d        ), 
    .status () 
);

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 9; i = i + 1) begin
            mult_outs_1[i] <= 0;
            mult_outs_2[i] <= 0;
        end
        
        for (i = 0; i < 4; i = i + 1) begin
            partial_sums_1[i] <= 0;
            partial_sums_2[i] <= 0;
        end

        conv_out_1 <= 0;
        conv_out_2 <= 0;
        conv_sum   <= 0;
    end
    else begin
        for (i = 0; i < 9; i = i + 1) begin
            mult_outs_1[i] <= mult_outs_1_d[i];
            mult_outs_2[i] <= mult_outs_2_d[i];
        end

        for (i = 0; i < 4; i = i + 1) begin
            partial_sums_1[i] <= partial_sums_1_d[i];
            partial_sums_2[i] <= partial_sums_2_d[i];
        end

        conv_out_1 <= conv_out_1_d;
        conv_out_2 <= conv_out_2_d;
        conv_sum   <= conv_sum_d;
    end
end

endmodule

module Activation (
    input clk, rst_n,
    input [1:0] func,

    input        act_in_valid,
    input [31:0] act_in,

    output reg [31:0] act_out
); 

// Mode -> Output:
// 0 -> 1 / (e ^ a + 1)
// 1 -> (e ^ a - 1) / (e ^ a + 1)
// 2 -> max (0, a)
// 3 -> 
// a in (-inf, -2^-123): 0.125 * a
// a in (-2^-123, 0)   : 0
// a in (0, inf)       : a

parameter FP_ZERO   = 32'h00000000;
parameter FP_ONE    = 32'h3f800000;
parameter FP_N_ONE  = 32'hbf800000;
parameter FP_TWO    = 32'h40000000;
parameter FP_EIGHTH = 32'h3e000000;
parameter FP_N_LOW  = 32'h82000000;

parameter inst_sig_width = 23;
parameter inst_exp_width = 8;
parameter inst_ieee_compliance = 0;
parameter inst_arch = 0;
parameter inst_faithful_round = 0;
parameter inst_rnd = 3'd0;

// Valid pipe + Input (Pipe 0)
reg  [4:0] valid_pipe;
reg [31:0] a;
reg [31:0] k, k_d;

// Pipe 1
reg [31:0] ka;

// Pipe 2
reg [31:0] e_ka;
reg [31:0] relu_a, relu_a_d;

// Pipe 3
reg [31:0] nonlinear_numer; // e_a - 1 or 1
reg [31:0] nonlinear_denom; // e_a + 1

// Pipe 4
reg [31:0] sigmoid_or_tanh;

//
// Valid pipe + Input
//

wire [31:0] a_d = act_in_valid? act_in : 0;

always @(*) begin
    k_d = FP_ZERO;
    if (func == 2'b00)      k_d = FP_N_ONE;
    else if (func == 2'b01) k_d = FP_TWO;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        a          <= 0;
        k          <= 0;
    end
    else begin
        a          <= a_d;
        k          <= k_d;
    end
end

//
// Pipe 1
//

// EXP
wire [31:0] ka_d;
DW_fp_mult #(inst_sig_width, inst_exp_width, inst_ieee_compliance) 
        p1_mult ( .a(k), .b(a), .rnd(inst_rnd), .z(ka_d), .status() );

// Relu
wire [31:0] a_eighth;
wire a_greater_0;
wire a_greater_n_low;

DW_fp_mult #(inst_sig_width, inst_exp_width, inst_ieee_compliance) 
        p2_mult ( .a(a), .b(FP_EIGHTH), .rnd(inst_rnd), .z(a_eighth), .status() );

DW_fp_cmp #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_cmp_1 ( .a(a), .b(FP_ZERO), .zctr(1'b0), .aeqb(), .altb(), 
                    .agtb(a_greater_0), .unordered(), .z0(), .z1(), .status0(), .status1() );

DW_fp_cmp #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_cmp_2 ( .a(a), .b(FP_N_LOW), .zctr(1'b0), .aeqb(), .altb(), 
                    .agtb(a_greater_n_low), .unordered(), .z0(), .z1(), .status0(), .status1() );

always @(*) begin
    relu_a_d = 0;
    if (func == 2'b10) relu_a_d = a_greater_0? a : FP_ZERO;
    if (func == 2'b11) relu_a_d = a_greater_0? a : (a_greater_n_low? 0 : a_eighth);
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        ka     <= 0;
        relu_a <= 0;
    end
    else begin
        ka     <= ka_d;
        relu_a <= relu_a_d;
    end
end

//
// PIPE 2
//

// EXP
wire [31:0] e_ka_d;

DW_fp_exp #(inst_sig_width, inst_exp_width, inst_ieee_compliance, inst_arch) 
        fp_exp_1 ( .a(ka), .z(e_ka_d), .status() );

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        e_ka <= 0;
    end
    else begin
        e_ka <= e_ka_d;
    end
end

//
// Pipe 3
//

wire [31:0] nonlinear_numer_d;
wire [31:0] nonlinear_denom_d;

wire [31:0] e_ka_add_1;
wire [31:0] e_ka_sub_1;

DW_fp_add #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        p4_add1 ( .a(e_ka), .b(FP_ONE), .rnd(inst_rnd), .z(e_ka_add_1), .status() );

DW_fp_add #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        p4_add2 ( .a(e_ka), .b(FP_N_ONE), .rnd(inst_rnd), .z(e_ka_sub_1), .status() );

assign nonlinear_numer_d = (func == 2'b00)? FP_ONE : e_ka_sub_1;
assign nonlinear_denom_d = e_ka_add_1;

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        nonlinear_numer <= 0;
        nonlinear_denom <= 0;
    end
    else begin
        nonlinear_numer <= nonlinear_numer_d;
        nonlinear_denom <= nonlinear_denom_d;
    end
end

//
// PIPE 4
//

wire [31:0] sigmoid_or_tanh_d;

DW_fp_div #(inst_sig_width, inst_exp_width, inst_ieee_compliance, inst_faithful_round) 
        U1 ( .a(nonlinear_numer), .b(nonlinear_denom), .rnd(inst_rnd), .z(sigmoid_or_tanh_d), .status() );

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        sigmoid_or_tanh <= 0;
    end
    else begin
        sigmoid_or_tanh <= sigmoid_or_tanh_d;
    end
end

//
// Output
// 

always @(*) begin
    case (func)
        2'b00, 2'b01: begin
            act_out  = sigmoid_or_tanh;
        end
        2'b10, 2'b11: begin
            act_out  = relu_a;
        end
    endcase    
end

endmodule

module Padder #(parameter SIDE     = 8,
                parameter SIDE_BIT = 3) (
    input pad_mode,
    input [2*SIDE_BIT-1:0] index,
    
    input      [31:0] raw_image    [8:0],
    output reg [31:0] padded_image [8:0]
);

parameter FP_ZERO = 32'h00000000;

integer i;

reg [31:0] h_padded_image    [8:0];

always @(*) begin
    for (i = 0; i < 3; i = i + 1) begin
        h_padded_image[i * 3 + 0] = (index[SIDE_BIT-1:0] ==        0)? (pad_mode ? raw_image[i * 3 + 1] : FP_ZERO) : raw_image[i * 3 + 0];
        h_padded_image[i * 3 + 1] = raw_image[i * 3 + 1];
        h_padded_image[i * 3 + 2] = (index[SIDE_BIT-1:0] == SIDE - 1)? (pad_mode ? raw_image[i * 3 + 1] : FP_ZERO) : raw_image[i * 3 + 2];
    end
    
    for (i = 0; i < 3; i = i + 1) begin
        padded_image[0 * 3 + i] = (index[2*SIDE_BIT-1:SIDE_BIT] ==        0)? (pad_mode ? h_padded_image[1 * 3 + i] : FP_ZERO) : h_padded_image[0 * 3 + i];
        padded_image[1 * 3 + i] = h_padded_image[1 * 3 + i];
        padded_image[2 * 3 + i] = (index[2*SIDE_BIT-1:SIDE_BIT] == SIDE - 1)? (pad_mode ? h_padded_image[1 * 3 + i] : FP_ZERO) : h_padded_image[2 * 3 + i];
    end
end

endmodule

module Pooling #(parameter SIDE     = 4,
                 parameter SIDE_BIT = 2) (
    input clk, rst_n,

    input                  mp_in_valid,
    input   [2*SIDE_BIT:0] mp_in_addr,
    input           [31:0] mp_in       [3:0],

    output reg [31:0] mp_out,

    input                  up_in_valid,
    input   [2*SIDE_BIT:0] up_in_addr,
    input           [31:0] up_in,

    input   [8:0] up_out_counter,

    output reg        up_out_valid,
    output reg        up_out_image,
    output reg [31:0] up_out
);

integer i;

parameter inst_sig_width = 23;
parameter inst_exp_width = 8;
parameter inst_ieee_compliance = 0;

reg [1:0] mp_select   [2*SIDE*SIDE-1:0];
reg [1:0] mp_select_d [2*SIDE*SIDE-1:0];

reg [31:0] up_table   [8*SIDE*SIDE-1:0];
reg [31:0] up_table_d [8*SIDE*SIDE-1:0];


// Compares
wire  [2:0] greaters;
wire [31:0] temp [1:0];
wire [31:0] mp_out_d;

DW_fp_cmp #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_cmp_2 ( .a(mp_in[1]), .b(mp_in[0]), .zctr(1'b0), .aeqb(), .altb(), 
                    .agtb(greaters[1]), .unordered(), .z0(), .z1(temp[0]), .status0(), .status1() );

DW_fp_cmp #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_cmp_1 ( .a(mp_in[3]), .b(mp_in[2]), .zctr(1'b0), .aeqb(), .altb(), 
                    .agtb(greaters[0]), .unordered(), .z0(), .z1(temp[1]), .status0(), .status1() );

DW_fp_cmp #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_cmp_3 ( .a(temp[1]), .b(temp[0]), .zctr(1'b0), .aeqb(), .altb(), 
                    .agtb(greaters[2]), .unordered(), .z0(), .z1(mp_out_d), .status0(), .status1() );

wire [1:0] mp_select_in = greaters[2]? {1'b1, greaters[0]} : {1'b0, greaters[1]};

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        mp_out <= 0;
    end
    else begin
        mp_out <= mp_out_d;
    end
end

// Record sel
always @(*) begin
    for (i = 0; i < 2 * SIDE * SIDE; i = i + 1) mp_select_d[i] = mp_select[i];

    if (mp_in_valid) begin
        mp_select_d[mp_in_addr] = mp_select_in;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 2 * SIDE * SIDE; i = i + 1) mp_select[i] <= 0;
    end
    else begin
        for (i = 0; i < 2 * SIDE * SIDE; i = i + 1) mp_select[i] <= mp_select_d[i];
    end
end


// Unpooling
wire [1:0] up_sel = mp_select[up_in_addr];

always @(*) begin
    for (i = 0; i < 8 * SIDE * SIDE; i = i + 1) up_table_d[i] = up_table[i];

    if (up_in_valid) begin
        up_table_d[{up_in_addr[2*SIDE_BIT:SIDE_BIT],      1'b0, up_in_addr[SIDE_BIT-1:0],      1'b0}] = 0;
        up_table_d[{up_in_addr[2*SIDE_BIT:SIDE_BIT],      1'b0, up_in_addr[SIDE_BIT-1:0],      1'b1}] = 0;
        up_table_d[{up_in_addr[2*SIDE_BIT:SIDE_BIT],      1'b1, up_in_addr[SIDE_BIT-1:0],      1'b0}] = 0;
        up_table_d[{up_in_addr[2*SIDE_BIT:SIDE_BIT],      1'b1, up_in_addr[SIDE_BIT-1:0],      1'b1}] = 0;

        up_table_d[{up_in_addr[2*SIDE_BIT:SIDE_BIT], up_sel[1], up_in_addr[SIDE_BIT-1:0], up_sel[0]}] = up_in;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 8 * SIDE * SIDE; i = i + 1) up_table[i] <= 0;
    end
    else begin
        for (i = 0; i < 8 * SIDE * SIDE; i = i + 1) up_table[i] <= up_table_d[i];
    end
end

// Output
always @(*) begin
    up_out_valid = 0;
    up_out_image = 0;
    up_out       = 0;
    if (up_out_counter < 8 * SIDE * SIDE) begin
        up_out_valid = 1;
        up_out_image = up_out_counter[0];
        up_out       = up_table[{up_out_counter[0], up_out_counter[2*SIDE_BIT+2:1]}];
    end
end

endmodule
