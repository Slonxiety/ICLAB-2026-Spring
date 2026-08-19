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
// Regs
//==================================================================

integer i, j, k, l;

// kernels
reg [31:0] kernels   [15:0] [8:0];
reg [31:0] kernels_d [15:0] [8:0];

reg [31:0] kernel_weight;

// instruction
reg       pad_mode;
reg [1:0] func;

// Operation counter
reg [6:0] op_counter, op_counter_d; 

// Images
reg [6:0] image_counter, image_counter_d;

reg [31:0] image_1   [63:0];
reg [31:0] image_1_d [63:0];
reg [31:0] image_2   [63:0];
reg [31:0] image_2_d [63:0];

reg [31:0] image_1_padded [99:0];
reg [31:0] image_2_padded [99:0];

// Image of Conv1
reg       in_s2_image_valid, in_s2_image_valid_d;
reg [4:0] in_s2_image_addr, in_s2_image_addr_d;

reg [31:0] s2_image_1   [15:0];
reg [31:0] s2_image_1_d [15:0];
reg [31:0] s2_image_2   [15:0];
reg [31:0] s2_image_2_d [15:0];

reg [31:0] s2_image_1_padded [35:0];
reg [31:0] s2_image_2_padded [35:0];


// Massive Convolution control signals
reg  [3:0] image_index, image_index_d;
reg  [1:0] image_index_2, image_index_2_d;
reg        layer_select, layer_select_d;
reg        kernel_out_sel, kernel_out_sel_d;

// Min Max
wire reset_min_max;

wire        min_change, max_change;
wire [31:0] min;
wire [31:0] max;

reg  [31:0] diff;
reg  [31:0] diff_recip;
wire [31:0] diff_d;
wire [31:0] diff_recip_d;

reg  [1:0] reset_min_max_pipe;
reg [31:0] prev_min, prev_min_d;
reg [31:0] prev_diff_recip, prev_diff_recip_d;

// Image select + Min Max Scaling
reg [31:0] image_1_select [15:0];
reg [31:0] image_2_select [15:0];

wire [31:0] sub_min_1 [15:0];
wire [31:0] sub_min_2 [15:0];

reg  [31:0] min_max_1   [15:0];
reg  [31:0] min_max_2   [15:0];
wire [31:0] min_max_1_d [15:0];
wire [31:0] min_max_2_d [15:0];

// Massive Convolution Machine
reg [31:0] conv_image_1  [3:0] [8:0];
reg [31:0] conv_image_2  [3:0] [8:0];
reg [31:0] conv_kernel_1 [8:0];
reg [31:0] conv_kernel_2 [8:0];

wire [31:0] conv_out [3:0];

wire  [1:0] max_pool_sel_d;

wire [31:0] max_pool_out_d;
wire [31:0] act_out_d;

// reg
reg  [1:0] max_pool_sel;
reg [31:0] max_pool_out;
reg [31:0] act_out;

// Unpooling + Deconvolution + Activation
reg        reset;
reg        s3_sel_valid;
reg  [1:0] s3_sel_addr;
reg  [1:0] s3_sel_1;
reg  [1:0] s3_sel_2;

reg        s3_data_valid;
reg  [1:0] s3_data_addr;
reg [31:0] s3_data_1;
reg [31:0] s3_data_2;

reg  [3:0] s3_conv_index_d;


reg       s4_sel_valid;
reg [3:0] s4_sel_addr;
reg [1:0] s4_sel_1;
reg [1:0] s4_sel_2;

reg       s4_data_valid;
reg [3:0] s4_data_addr;

reg [5:0] s4_conv_index_d;

wire [31:0] s4_data [1:0];
wire [31:0] s4_out_data [1:0];

// Final Output & multiplication
reg [31:0] out_2_buffer   [63:0];
reg [31:0] out_2_buffer_d [63:0];

reg        out_valid_d;
reg [31:0] out_data_d;

//==================================================================
// Design
//==================================================================

//
// Kernels & Instruction
//
wire [31:0] kernel_in;

always @(*) begin
    kernel_weight = FP_ONE;
    case (func)
        2'b00: kernel_weight = FP_N_ONE;
        2'b01: kernel_weight = FP_N_TWO;
    endcase
end

DW_fp_mult #(inst_sig_width, inst_exp_width, inst_ieee_compliance) 
        fp_mult_kernel ( .a(in_data), .b(kernel_weight), .rnd(inst_rnd), .z(kernel_in), .status() );

always @(*) begin
    for (j = 0; j < 16; j = j + 1) 
        for (i = 0; i < 9; i = i + 1)
            kernels_d[j][i] = kernels[j][i];

    if (weight_in_valid) begin
        for (j = 0; j < 16; j = j + 1)
            for (i = 0; i < 8; i = i + 1) 
                kernels_d[j][i] = kernels[j][i + 1];

        for (j = 0; j < 15; j = j + 1)            
                kernels_d[j][8] = kernels[j + 1][0];

        kernels_d[15][8] = kernel_in;
    end
end

wire pad_mode_d = instruction_in_valid? in_data[2] : pad_mode;
wire func_d     = instruction_in_valid? in_data[1:0] : func;

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (j = 0; j < 16; j = j + 1) 
            for (i = 0; i < 9; i = i + 1)
                kernels[j][i] <= 0;

        pad_mode <= 0;
        func     <= 0;
    end
    else begin
        for (j = 0; j < 16; j = j + 1) 
            for (i = 0; i < 9; i = i + 1)
                kernels[j][i] <= kernels_d[j][i];
        
        pad_mode <= pad_mode_d;
        func     <= func_d;
    end
end

//
// Images
//

always @(*) begin
    image_counter_d = image_counter;
    if (image_in_valid) image_counter_d = image_counter + 1;
end

always @(*) begin
    for (i = 0; i < 64; i = i + 1) image_1_d[i] = image_1[i];
    for (i = 0; i < 64; i = i + 1) image_2_d[i] = image_2[i];

    if (image_in_valid) begin
        if (!image_counter[6]) begin
            for (i = 0; i < 63; i = i + 1) image_1_d[i] = image_1[i + 1];
            image_1_d[63] = in_data;
        end
        else begin
            image_2_d[image_counter[5:0]] = in_data;
        end
    end  
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 64; i = i + 1) image_1[i] = 0;
        for (i = 0; i < 64; i = i + 1) image_2[i] = 0;

        image_counter <= 0;
    end
    else begin
        for (i = 0; i < 64; i = i + 1) image_1[i] = image_1_d[i];
        for (i = 0; i < 64; i = i + 1) image_2[i] = image_2_d[i];
        
        image_counter <= image_counter_d;
    end
end

// Image padding
always @(*) begin
    for (i = 0; i < 8; i = i + 1)
        for (j = 0; j < 8; j = j + 1) begin
            image_1_padded[(i + 1) * 10 + (j + 1)] = image_1[i * 8 + j];
            image_2_padded[(i + 1) * 10 + (j + 1)] = image_2[i * 8 + j];
        end

    image_1_padded[ 0] = (pad_mode == 0) ? 0 : image_1[8 * 0 + 0];
    image_1_padded[ 9] = (pad_mode == 0) ? 0 : image_1[8 * 0 + 7];
    image_1_padded[90] = (pad_mode == 0) ? 0 : image_1[8 * 7 + 0];
    image_1_padded[99] = (pad_mode == 0) ? 0 : image_1[8 * 7 + 7];
    
    image_2_padded[ 0] = (pad_mode == 0) ? 0 : image_2[8 * 0 + 0];
    image_2_padded[ 9] = (pad_mode == 0) ? 0 : image_2[8 * 0 + 7];
    image_2_padded[90] = (pad_mode == 0) ? 0 : image_2[8 * 7 + 0];
    image_2_padded[99] = (pad_mode == 0) ? 0 : image_2[8 * 7 + 7];

    // Pad min so (x - min) = 0
    for (i = 0; i < 8; i = i + 1) begin
            image_1_padded[(i + 1) * 10 +       0] = (pad_mode == 0) ? prev_min : image_1[i * 8 + 0];
            image_1_padded[(i + 1) * 10 +       9] = (pad_mode == 0) ? prev_min : image_1[i * 8 + 7];
            image_1_padded[      0 * 10 + (i + 1)] = (pad_mode == 0) ? prev_min : image_1[0 * 8 + i];
            image_1_padded[      9 * 10 + (i + 1)] = (pad_mode == 0) ? prev_min : image_1[7 * 8 + i];
            
            image_2_padded[(i + 1) * 10 +       0] = (pad_mode == 0) ? min : image_2[i * 8 + 0];
            image_2_padded[(i + 1) * 10 +       9] = (pad_mode == 0) ? min : image_2[i * 8 + 7];
            image_2_padded[      0 * 10 + (i + 1)] = (pad_mode == 0) ? min : image_2[0 * 8 + i];
            image_2_padded[      9 * 10 + (i + 1)] = (pad_mode == 0) ? min : image_2[7 * 8 + i];
    end
end

//
// Image of Conv1
//

always @(*) begin
    for (i = 0; i < 16; i = i + 1) s2_image_1_d[i] = s2_image_1[i];
    for (i = 0; i < 16; i = i + 1) s2_image_2_d[i] = s2_image_2[i];

    if (in_s2_image_valid) begin
        s2_image_1_d[in_s2_image_addr] = act_out;
        s2_image_2_d[in_s2_image_addr] = act_out_d;
    end  
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 16; i = i + 1) s2_image_1[i] = 0;
        for (i = 0; i < 16; i = i + 1) s2_image_2[i] = 0;
    end
    else begin
        for (i = 0; i < 16; i = i + 1) s2_image_1[i] = s2_image_1_d[i];
        for (i = 0; i < 16; i = i + 1) s2_image_2[i] = s2_image_2_d[i];
    end
end

// Image padding
always @(*) begin
    for (i = 0; i < 4; i = i + 1)
        for (j = 0; j < 4; j = j + 1) begin
            s2_image_1_padded[(i + 1) * 6 + (j + 1)] = s2_image_1[i * 4 + j];
            s2_image_2_padded[(i + 1) * 6 + (j + 1)] = s2_image_2[i * 4 + j];
        end

    s2_image_1_padded[ 0] = (pad_mode == 0) ? 0 : s2_image_1[4 * 0 + 0];
    s2_image_1_padded[ 5] = (pad_mode == 0) ? 0 : s2_image_1[4 * 0 + 3];
    s2_image_1_padded[30] = (pad_mode == 0) ? 0 : s2_image_1[4 * 3 + 0];
    s2_image_1_padded[35] = (pad_mode == 0) ? 0 : s2_image_1[4 * 3 + 3];
    
    s2_image_2_padded[ 0] = (pad_mode == 0) ? 0 : s2_image_2[4 * 0 + 0];
    s2_image_2_padded[ 5] = (pad_mode == 0) ? 0 : s2_image_2[4 * 0 + 3];
    s2_image_2_padded[30] = (pad_mode == 0) ? 0 : s2_image_2[4 * 3 + 0];
    s2_image_2_padded[35] = (pad_mode == 0) ? 0 : s2_image_2[4 * 3 + 3];

    for (i = 0; i < 4; i = i + 1) begin
        s2_image_1_padded[(i + 1) * 6 +       0] = (pad_mode == 0) ? 0 : s2_image_1[i * 4 + 0];
        s2_image_1_padded[(i + 1) * 6 +       5] = (pad_mode == 0) ? 0 : s2_image_1[i * 4 + 3];
        s2_image_1_padded[      0 * 6 + (i + 1)] = (pad_mode == 0) ? 0 : s2_image_1[0 * 4 + i];
        s2_image_1_padded[      5 * 6 + (i + 1)] = (pad_mode == 0) ? 0 : s2_image_1[3 * 4 + i];
        
        s2_image_2_padded[(i + 1) * 6 +       0] = (pad_mode == 0) ? 0 : s2_image_2[i * 4 + 0];
        s2_image_2_padded[(i + 1) * 6 +       5] = (pad_mode == 0) ? 0 : s2_image_2[i * 4 + 3];
        s2_image_2_padded[      0 * 6 + (i + 1)] = (pad_mode == 0) ? 0 : s2_image_2[0 * 4 + i];
        s2_image_2_padded[      5 * 6 + (i + 1)] = (pad_mode == 0) ? 0 : s2_image_2[3 * 4 + i];
    end
end


//
// Operator counter + Control signals
//

wire [7:0] mp_out_counter_d  = op_counter_d - 4;
wire [7:0] op_counter_d1 = (func == 2'b00 || func == 2'b01) ? op_counter_d - 8 : op_counter_d - 4;

always @(*) begin
    op_counter_d = 0;
    if (op_counter != 0) begin
        op_counter_d = op_counter + 1;
        case (func)
            2'b00, 2'b01, 2'b11, 2'b10: if (min_change || max_change) op_counter_d = 2;
            //2'b10:               if (min_change)               op_counter_d = 2;
        endcase
    end
    if (image_counter == 127)     op_counter_d = 2; //94?
    if (op_counter_d1 == 169) op_counter_d = 0;
end

// Control signals for convolution
always @(*) begin
    // Conv 1
    image_index_d   = 0;
    image_index_2_d = 0;
    layer_select_d  = 0;
    if ( 1 <= op_counter_d[6:1] && op_counter_d[6:1] <= 16) begin
        image_index_d    = (op_counter_d[6:1] - 1);
        kernel_out_sel_d = !op_counter_d[0];
    end
    if (14 <= op_counter_d1[6:1] && op_counter_d1[6:1] <= 17) begin
        layer_select_d   = 1;
        image_index_2_d  = op_counter_d1[6:1] - 14;
        kernel_out_sel_d = op_counter_d[0];
    end
end

always @(*) begin
    // Input of s2
    in_s2_image_valid_d = 0;
    in_s2_image_addr_d  = 0;

    s4_sel_valid = 0;
    s4_sel_addr  = 0;
    s4_sel_1     = 0;
    s4_sel_2     = 0;
    
    if (2 <= op_counter_d1[6:1] && op_counter_d1[6:1] <= 17 && !op_counter_d1[0]) begin
        in_s2_image_valid_d = 1;
        in_s2_image_addr_d  = op_counter_d1[6:1] - 2;

        s4_sel_valid = 1;
        s4_sel_addr  = op_counter_d1[6:1] - 2;
        s4_sel_1     = max_pool_sel;
        s4_sel_2     = max_pool_sel_d;
    end
end

// Control signals for Unpooling + Deconvolution + Activation
always @(*) begin
    // Select
    reset = 0;

    s3_sel_valid = 0;
    s3_sel_addr  = 0;
    s3_sel_1     = 0;
    s3_sel_2     = 0;
    if (17 <= op_counter_d1[6:1] && op_counter_d1[6:1] <= 20 && op_counter_d1[0]) begin
        s3_sel_valid  = 1;
        s3_sel_addr   = op_counter_d1[6:1] - 17;
        s3_sel_1      = max_pool_sel;
        s3_sel_2      = max_pool_sel_d;
    end
    
    // Data
    s3_data_valid = 0;
    s3_data_addr  = 0;
    s3_data_1     = 0;
    s3_data_2     = 0;
    if (18 <= op_counter_d1[6:1] && op_counter_d1[6:1] <= 21 && op_counter_d1[0]) begin
        s3_data_valid  = 1;
        s3_data_addr   = op_counter_d1[6:1] - 18;
        s3_data_1      = act_out;
        s3_data_2      = act_out_d;
    end
    
    s4_data_valid = 0;
    s4_data_addr  = 0;
    if (39 <= op_counter_d1 && op_counter_d1 <= 54) begin
        s4_data_valid = 1;
        s4_data_addr  = op_counter_d1 - 39;
    end

    // Operation
    s3_conv_index_d = 0;
    if (37 <= op_counter_d1 && op_counter_d1 <= 52) begin
        s3_conv_index_d = op_counter_d1 - 37;
    end
    
    s4_conv_index_d = 0;
    if (39 <= op_counter_d1 && op_counter_d1 <= 102) begin
        s4_conv_index_d = op_counter_d1 - 39;
    end

end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        op_counter <= 0;
        
        image_index    <= 0;
        image_index_2  <= 0;
        layer_select   <= 0;
        kernel_out_sel <= 0;

        in_s2_image_valid <= 0;
        in_s2_image_addr  <= 0;
    end
    else begin
        op_counter <= op_counter_d;

        image_index    <= image_index_d;
        image_index_2  <= image_index_2_d;
        layer_select   <= layer_select_d;
        kernel_out_sel <= kernel_out_sel_d;

        in_s2_image_valid <= in_s2_image_valid_d;
        in_s2_image_addr  <= in_s2_image_addr_d;
    end
end

//
// Calculating Min Max
//

assign reset_min_max = image_in_valid && (image_counter[5:0] == 0);

Min_Max_Register u_Min_Max_Register(
    .clk             (clk             ),
    .rst_n           (rst_n           ),
    .reset_min_max   (reset_min_max   ),
    .in_valid        (image_in_valid  ),
    .in_value        (in_data         ),
    .min_change      (min_change      ),
    .max_change      (max_change      ),
    .min             (min             ),
    .max             (max             )
);

DW_fp_sub #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        U1 ( .a(max), .b(min), .rnd(inst_rnd), .z(diff_d), .status() );

DW_fp_recip #(inst_sig_width, inst_exp_width, inst_ieee_compliance, inst_faithful_round) 
        fp_recip_1 ( .a(diff), .rnd(inst_rnd), .z(diff_recip_d), .status() );

always @(*) begin
    prev_min_d = prev_min;
    if (reset_min_max) prev_min_d = min;

    prev_diff_recip_d = prev_diff_recip;
    if (reset_min_max_pipe[1]) prev_diff_recip_d = diff_recip;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        diff       <= 0;
        diff_recip <= 0;

        reset_min_max_pipe <= 0;
        prev_min           <= 0;
        prev_diff_recip    <= 0;
    end
    else begin
        diff       <= diff_d;
        diff_recip <= diff_recip_d;
        
        reset_min_max_pipe <= {reset_min_max_pipe[0], reset_min_max};
        prev_min           <= prev_min_d;
        prev_diff_recip    <= prev_diff_recip_d;
    end
end

//
// Image select + Min Max Scaling
//

always @(*) begin
    for (i = 0; i < 4; i = i + 1)
        for (j = 0; j < 4; j = j + 1) begin
            image_1_select[i * 4 + j] = image_1_padded[(i + 2 * image_index[3:2]) * 10 + (j + 2 * image_index[1:0])];
            image_2_select[i * 4 + j] = image_2_padded[(i + 2 * image_index[3:2]) * 10 + (j + 2 * image_index[1:0])];
        end
end

DW_fp_sub #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_sub_mins_1 [15:0] ( .a(image_1_select), .b(prev_min), .rnd(inst_rnd), .z(sub_min_1), .status() );

DW_fp_sub #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_sub_mins_2 [15:0] ( .a(image_2_select), .b(min), .rnd(inst_rnd), .z(sub_min_2), .status() );

DW_fp_mult #(inst_sig_width, inst_exp_width, inst_ieee_compliance) 
        fp_mult_diff_recip_1 [15:0] ( .a(sub_min_1), .b(prev_diff_recip), .rnd(inst_rnd), .z(min_max_1_d), .status() );

DW_fp_mult #(inst_sig_width, inst_exp_width, inst_ieee_compliance) 
        fp_mult_diff_recip_2 [15:0] ( .a(sub_min_2), .b(diff_recip), .rnd(inst_rnd), .z(min_max_2_d), .status() );

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 16; i = i + 1) min_max_1[i] <= 0;
        for (i = 0; i < 16; i = i + 1) min_max_2[i] <= 0;
    end
    else begin
        for (i = 0; i < 16; i = i + 1) min_max_1[i] <= min_max_1_d[i];
        for (i = 0; i < 16; i = i + 1) min_max_2[i] <= min_max_2_d[i];
    end
end

//
// Convolutions
//
always @(*) begin
    if (!layer_select) begin // Conv 1
        for (i = 0; i < 2; i = i + 1)
            for (j = 0; j < 2; j = j + 1)
                for (k = 0; k < 3; k = k + 1)
                    for (l = 0; l < 3; l = l + 1) begin
                        conv_image_1[2 * i + j][3 * k + l] = min_max_1[4 * (k + i) + (l + j)];
                        conv_image_2[2 * i + j][3 * k + l] = min_max_2[4 * (k + i) + (l + j)];
                    end
    end
    else begin // Conv 2
        for (i = 0; i < 2; i = i + 1)
            for (j = 0; j < 2; j = j + 1)
                for (k = 0; k < 3; k = k + 1)
                    for (l = 0; l < 3; l = l + 1) begin
                        conv_image_1[2 * i + j][3 * k + l] = s2_image_1_padded[6 * (k + i + 2 * image_index_2[1]) + (l + j + 2 * image_index_2[0])];
                        conv_image_2[2 * i + j][3 * k + l] = s2_image_2_padded[6 * (k + i + 2 * image_index_2[1]) + (l + j + 2 * image_index_2[0])];
                    end
    end

    for (k = 0; k < 3; k = k + 1)
        for (l = 0; l < 3; l = l + 1) begin
            conv_kernel_1 = kernels[layer_select * 4 + 2 * kernel_out_sel + 0];
            conv_kernel_2 = kernels[layer_select * 4 + 2 * kernel_out_sel + 1];
        end
end

Convolution u_Convolution [3:0] (
    .clk      (clk           ),
    .rst_n    (rst_n         ),
    .image_1  (conv_image_1  ),
    .kernel_1 (conv_kernel_1 ),
    .image_2  (conv_image_2  ),
    .kernel_2 (conv_kernel_2 ),
    .conv_out (conv_out      )
);

wire pool_mode  = (func == 2'b00) || (func == 2'b01);

Pooling u_Pooling(
    .clk           (clk             ),
    .rst_n         (rst_n           ),
    .mode          (pool_mode       ),
    .in_valid      (1'b1            ),
    .in_data_0     (conv_out[0]     ),
    .in_data_1     (conv_out[1]     ),
    .in_data_2     (conv_out[2]     ),
    .in_data_3     (conv_out[3]     ),
    .out_valid     (                ),
    .out_selection (max_pool_sel_d  ),
    .out_data      (max_pool_out_d  )
);
Activation u_Activation(
    .clk       (clk            ),
    .rst_n     (rst_n          ),
    .func      (func           ),
    .in_valid  (1'b1           ),
    .in_data   (max_pool_out_d ),
    .out_valid (               ),
    .out_data  (act_out_d      )
);

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        act_out      <= 0;
        max_pool_sel <= 0;
        max_pool_out <= 0;
    end
    else begin
        act_out      <= act_out_d;
        max_pool_sel <= max_pool_sel_d;
        max_pool_out <= max_pool_out_d;
    end    
end


//
// Unpooling + Deconvolution + Activation
//

Unpool_Convolution_Activation_4x4 u_Unpool_Convolution_Activation_4x4(
    .clk             (clk                ),
    .rst_n           (rst_n              ),
    .pad_mode        (pad_mode           ),
    .func            (func               ),
    .kernel_11       (kernels[2 * 4 + 0] ),
    .kernel_12       (kernels[2 * 4 + 1] ),
    .kernel_21       (kernels[2 * 4 + 2] ),
    .kernel_22       (kernels[2 * 4 + 3] ),
    .reset           (reset              ),
    .s3_sel_valid    (s3_sel_valid       ),
    .s3_sel_addr     (s3_sel_addr        ),
    .s3_sel_1        (s3_sel_1           ),
    .s3_sel_2        (s3_sel_2           ),
    .s3_data_valid   (s3_data_valid      ),
    .s3_data_addr    (s3_data_addr       ),
    .s3_data_1       (s3_data_1          ),
    .s3_data_2       (s3_data_2          ),
    .s3_conv_index_d (s3_conv_index_d    ),
    .s4_data         (s4_data            )
);
Unpool_Convolution_Activation_8x8 u_Unpool_Convolution_Activation_8x8(
    .clk             (clk                ),
    .rst_n           (rst_n              ),
    .pad_mode        (pad_mode           ),
    .func            (func               ),
    .kernel_11       (kernels[3 * 4 + 0] ),
    .kernel_12       (kernels[3 * 4 + 1] ),
    .kernel_21       (kernels[3 * 4 + 2] ),
    .kernel_22       (kernels[3 * 4 + 3] ),
    .reset           (reset              ),
    .s4_sel_valid    (s4_sel_valid       ),
    .s4_sel_addr     (s4_sel_addr        ),
    .s4_sel_1        (s4_sel_1           ),
    .s4_sel_2        (s4_sel_2           ),
    .s4_data_valid   (s4_data_valid      ),
    .s4_data_addr    (s4_data_addr       ),
    .s4_data_1       (s4_data[0]         ),
    .s4_data_2       (s4_data[1]         ),
    .s4_conv_index_d (s4_conv_index_d    ),
    .s4_out_data     (s4_out_data        )
);

//
// Output
//

always @(*) begin
    for (i = 0; i < 64; i = i + 1) out_2_buffer_d[i] = out_2_buffer[i];
    
    if (41 <= op_counter_d1) begin
        for (i = 0; i < 63; i = i + 1) out_2_buffer_d[i + 1] = out_2_buffer[i];
        out_2_buffer_d[0] = s4_out_data[1];
    end
end

always @(*) begin
    out_valid_d = 0;
    out_data_d  = 0;
    if (41 <= op_counter_d1 && op_counter_d1 <= 104) begin
        out_valid_d = 1;
        out_data_d  = s4_out_data[0];
    end
    else if (105 <= op_counter_d1 && op_counter_d1 <= 168) begin
        out_valid_d = 1;
        out_data_d  = out_2_buffer[63];
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        out_valid <= 0;
        out_data  <= 0;

        for (i = 0; i < 64; i = i + 1) out_2_buffer[i] <= 0;
    end
    else begin
        out_valid <= out_valid_d;
        out_data  <= out_data_d;
        
        for (i = 0; i < 64; i = i + 1) out_2_buffer[i] <= out_2_buffer_d[i];
    end
end

endmodule


module Min_Max_Register(
    input clk, rst_n,

    input        reset_min_max,
    input        in_valid,
    input [31:0] in_value,

    output            min_change,
    output            max_change,
    output reg [31:0] min,
    output reg [31:0] max
);

parameter inst_sig_width = 23;
parameter inst_exp_width = 8;
parameter inst_ieee_compliance = 0;
parameter inst_arch_type = 0;
parameter inst_arch = 0;
parameter inst_faithful_round = 0;

reg [31:0] min_d;
reg [31:0] max_d;

// Compare
wire in_max_greater, in_min_lesser;

DW_fp_cmp #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_cmp_1 ( .a(in_value), .b(max), .zctr(1'b0), .aeqb(), .altb(), 
                    .agtb(in_max_greater), .unordered(), .z0(), .z1(), .status0(), .status1() );

DW_fp_cmp #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_cmp_2 ( .a(in_value), .b(min), .zctr(1'b0), .aeqb(), .altb(in_min_lesser), 
                    .agtb(), .unordered(), .z0(), .z1(), .status0(), .status1() );

always @(*) begin
    min_d = min;
    max_d = max;
    if (in_valid) begin
        if (in_max_greater) max_d = in_value;
        if (in_min_lesser)  min_d = in_value;
    end
    if (reset_min_max) begin
        min_d = in_value;
        max_d = in_value;
    end
end

assign min_change = reset_min_max || (in_valid && in_min_lesser);
assign max_change = reset_min_max || (in_valid && in_max_greater);

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        min <= 0;
        max <= 0;
    end
    else begin
        min <= min_d;
        max <= max_d;
    end
end

endmodule

module Pooling (
    input clk, rst_n,

    input        mode, // 0 -> max, 1 -> min
    input        in_valid,
    input [31:0] in_data_0,
    input [31:0] in_data_1,
    input [31:0] in_data_2,
    input [31:0] in_data_3,

    output reg        out_valid,
    output reg  [1:0] out_selection,
    output reg [31:0] out_data
);

parameter inst_sig_width = 23;
parameter inst_exp_width = 8;
parameter inst_ieee_compliance = 0;
parameter inst_arch_type = 0;
parameter inst_arch = 0;
parameter inst_faithful_round = 0;

reg   [1:0] out_selection_d;
wire [31:0] out_data_d;

// Compares
wire  [2:0] greaters;
wire [31:0] temp [1:0];

DW_fp_cmp #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_cmp_1 ( .a(in_data_1), .b(in_data_0), .zctr(mode), .aeqb(), .altb(), 
                    .agtb(greaters[0]), .unordered(), .z0(), .z1(temp[0]), .status0(), .status1() );

DW_fp_cmp #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_cmp_2 ( .a(in_data_3), .b(in_data_2), .zctr(mode), .aeqb(), .altb(), 
                    .agtb(greaters[1]), .unordered(), .z0(), .z1(temp[1]), .status0(), .status1() );

DW_fp_cmp #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        fp_cmp_3 ( .a(temp[1]), .b(temp[0]), .zctr(mode), .aeqb(), .altb(), 
                    .agtb(greaters[2]), .unordered(), .z0(), .z1(out_data_d), .status0(), .status1() );

always @(*) begin
    out_selection_d = 0;
    if (!mode) begin // finding max
        out_selection_d = greaters[2]? {1'b1, greaters[1]} : {1'b0, greaters[0]};
    end
    else begin
        out_selection_d = greaters[2]? {1'b0, !greaters[0]} : {1'b1, !greaters[1]};
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        out_valid     <= 0;
        out_selection <= 0;
        out_data      <= 0;
    end
    else begin
        out_valid     <= in_valid;
        out_selection <= out_selection_d;
        out_data      <= out_data_d;
    end
end

endmodule


module Unpool_Convolution_Activation_4x4 (
    input clk, rst_n,

    input        pad_mode,
    input  [1:0] func,
    input [31:0] kernel_11 [8:0],
    input [31:0] kernel_12 [8:0],
    input [31:0] kernel_21 [8:0],
    input [31:0] kernel_22 [8:0],
    
    input reset,

    input        s3_sel_valid,
    input  [1:0] s3_sel_addr,
    input  [1:0] s3_sel_1,
    input  [1:0] s3_sel_2,

    input        s3_data_valid,
    input  [1:0] s3_data_addr,
    input [31:0] s3_data_1,
    input [31:0] s3_data_2,

    input   [3:0] s3_conv_index_d,
    output [31:0] s4_data [1:0]
);

integer i, j;

// Input
reg  [1:0] sel_1    [3:0];
reg  [1:0] sel_1_d  [3:0];
reg  [1:0] sel_2    [3:0];
reg  [1:0] sel_2_d  [3:0];

reg [31:0] data_1   [15:0];
reg [31:0] data_1_d [15:0];
reg [31:0] data_2   [15:0];
reg [31:0] data_2_d [15:0];

// Padding
reg [31:0] data_1_d_padded [35:0];
reg [31:0] data_2_d_padded [35:0];

// Convolution
reg [31:0] conv_image_1   [8:0];
reg [31:0] conv_image_2   [8:0];
reg [31:0] conv_image_1_d [8:0];
reg [31:0] conv_image_2_d [8:0];

wire [31:0] conv_out [1:0];

//
// Input
//
always @(*) begin
    for (i = 0; i < 4; i = i + 1)  sel_1_d[i]  = sel_1[i];
    for (i = 0; i < 4; i = i + 1)  sel_2_d[i]  = sel_2[i];
    for (i = 0; i < 16; i = i + 1) data_1_d[i] = data_1[i];
    for (i = 0; i < 16; i = i + 1) data_2_d[i] = data_2[i];

    if (s3_sel_valid) begin
        sel_1_d[s3_sel_addr] = s3_sel_1;
        sel_2_d[s3_sel_addr] = s3_sel_2;
    end

    if (s3_data_valid) begin
        data_1_d[s3_data_addr[1] * 8 + s3_data_addr[0] * 2 + 0] = (sel_1[s3_data_addr] == 0)? s3_data_1 : 0;
        data_1_d[s3_data_addr[1] * 8 + s3_data_addr[0] * 2 + 1] = (sel_1[s3_data_addr] == 1)? s3_data_1 : 0;
        data_1_d[s3_data_addr[1] * 8 + s3_data_addr[0] * 2 + 4] = (sel_1[s3_data_addr] == 2)? s3_data_1 : 0;
        data_1_d[s3_data_addr[1] * 8 + s3_data_addr[0] * 2 + 5] = (sel_1[s3_data_addr] == 3)? s3_data_1 : 0;
        
        data_2_d[s3_data_addr[1] * 8 + s3_data_addr[0] * 2 + 0] = (sel_2[s3_data_addr] == 0)? s3_data_2 : 0;
        data_2_d[s3_data_addr[1] * 8 + s3_data_addr[0] * 2 + 1] = (sel_2[s3_data_addr] == 1)? s3_data_2 : 0;
        data_2_d[s3_data_addr[1] * 8 + s3_data_addr[0] * 2 + 4] = (sel_2[s3_data_addr] == 2)? s3_data_2 : 0;
        data_2_d[s3_data_addr[1] * 8 + s3_data_addr[0] * 2 + 5] = (sel_2[s3_data_addr] == 3)? s3_data_2 : 0;
    end

    if (reset) begin
        for (i = 0; i < 4; i = i + 1)  sel_1_d[i]  = 0;
        for (i = 0; i < 4; i = i + 1)  sel_2_d[i]  = 0;
        for (i = 0; i < 16; i = i + 1) data_1_d[i] = 0;
        for (i = 0; i < 16; i = i + 1) data_2_d[i] = 0;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 4; i = i + 1)  sel_1[i]  <= 0;
        for (i = 0; i < 4; i = i + 1)  sel_2[i]  <= 0;
        for (i = 0; i < 16; i = i + 1) data_1[i] <= 0;
        for (i = 0; i < 16; i = i + 1) data_2[i] <= 0;
    end
    else begin
        for (i = 0; i < 4; i = i + 1)  sel_1[i]  <= sel_1_d[i];
        for (i = 0; i < 4; i = i + 1)  sel_2[i]  <= sel_2_d[i];
        for (i = 0; i < 16; i = i + 1) data_1[i] <= data_1_d[i];
        for (i = 0; i < 16; i = i + 1) data_2[i] <= data_2_d[i];
    end
end

//
// Padding
//

always @(*) begin
    for (i = 0; i < 4; i = i + 1)
        for (j = 0; j < 4; j = j + 1) begin
            data_1_d_padded[(i + 1) * 6 + (j + 1)] = pad_mode? data_1_d[i * 4 + j] : 0;
            data_2_d_padded[(i + 1) * 6 + (j + 1)] = pad_mode? data_2_d[i * 4 + j] : 0;
        end
    
    data_1_d_padded[0]  = pad_mode? data_1_d[0]  : 0;
    data_1_d_padded[5]  = pad_mode? data_1_d[3]  : 0;
    data_1_d_padded[30] = pad_mode? data_1_d[12] : 0;
    data_1_d_padded[35] = pad_mode? data_1_d[15] : 0;

    data_2_d_padded[0]  = pad_mode? data_2_d[0]  : 0;
    data_2_d_padded[5]  = pad_mode? data_2_d[3]  : 0;
    data_2_d_padded[30] = pad_mode? data_2_d[12] : 0;
    data_2_d_padded[35] = pad_mode? data_2_d[15] : 0;

    for (i = 0; i < 4; i = i + 1) begin
        data_1_d_padded[     i + 1] = pad_mode? data_1_d[     i] : 0;
        data_1_d_padded[30 + i + 1] = pad_mode? data_1_d[12 + i] : 0;
        data_2_d_padded[     i + 1] = pad_mode? data_2_d[     i] : 0;
        data_2_d_padded[30 + i + 1] = pad_mode? data_2_d[12 + i] : 0;
    end
    for (j = 0; j < 4; j = j + 1) begin
        data_1_d_padded[(j + 1) * 6    ] = pad_mode? data_1_d[j * 4 + 0] : 0;
        data_1_d_padded[(j + 1) * 6 + 5] = pad_mode? data_1_d[j * 4 + 3] : 0;
        data_2_d_padded[(j + 1) * 6    ] = pad_mode? data_2_d[j * 4 + 0] : 0;
        data_2_d_padded[(j + 1) * 6 + 5] = pad_mode? data_2_d[j * 4 + 3] : 0;
    end
end

//
// Convolution + Activation
//

always @(*) begin
    for (i = 0; i < 3; i = i + 1)
        for (j = 0; j < 3; j = j + 1) begin
            conv_image_1[3 * i + j] = data_1_d_padded[(i + s3_conv_index_d[3:2]) * 4 + (j + s3_conv_index_d[1:0])];
            conv_image_2[3 * i + j] = data_2_d_padded[(i + s3_conv_index_d[3:2]) * 4 + (j + s3_conv_index_d[1:0])];
        end
end

Convolution u_Convolution_1(
    .clk      (clk            ),
    .rst_n    (rst_n          ),
    .image_1  (conv_image_1   ),
    .kernel_1 (kernel_11      ),
    .image_2  (conv_image_2   ),
    .kernel_2 (kernel_21      ),
    .conv_out (conv_out[0]    )
);

Convolution u_Convolution_2(
    .clk      (clk            ),
    .rst_n    (rst_n          ),
    .image_1  (conv_image_1   ),
    .kernel_1 (kernel_12      ),
    .image_2  (conv_image_2   ),
    .kernel_2 (kernel_22      ),
    .conv_out (conv_out[1]    )
);

Activation u_Activation [1:0] (
    .clk       (clk       ),
    .rst_n     (rst_n     ),
    .func      (func      ),
    .in_valid  (1'b1      ),
    .in_data   (conv_out  ),
    .out_valid (          ),
    .out_data  (s4_data   )
);

endmodule

module Unpool_Convolution_Activation_8x8 (
    input clk, rst_n,

    input        pad_mode,
    input  [1:0] func,
    input [31:0] kernel_11 [8:0],
    input [31:0] kernel_12 [8:0],
    input [31:0] kernel_21 [8:0],
    input [31:0] kernel_22 [8:0],
    
    input reset,

    input        s4_sel_valid,
    input  [3:0] s4_sel_addr,
    input  [1:0] s4_sel_1,
    input  [1:0] s4_sel_2,

    input        s4_data_valid,
    input  [3:0] s4_data_addr,
    input [31:0] s4_data_1,
    input [31:0] s4_data_2,

    input   [5:0] s4_conv_index_d,
    output [31:0] s4_out_data [1:0]
);

integer i, j;

// Input
reg  [1:0] sel_1    [15:0];
reg  [1:0] sel_1_d  [15:0];
reg  [1:0] sel_2    [15:0];
reg  [1:0] sel_2_d  [15:0];

reg [31:0] data_1   [63:0];
reg [31:0] data_1_d [63:0];
reg [31:0] data_2   [63:0];
reg [31:0] data_2_d [63:0];

// Padding
reg [31:0] data_1_d_padded [99:0];
reg [31:0] data_2_d_padded [99:0];

// Convolution
reg [31:0] conv_image_1   [8:0];
reg [31:0] conv_image_2   [8:0];
reg [31:0] conv_image_1_d [8:0];
reg [31:0] conv_image_2_d [8:0];

wire [31:0] conv_out [1:0];

//
// Input
//
always @(*) begin
    for (i = 0; i < 16; i = i + 1) sel_1_d[i]  = sel_2[i];
    for (i = 0; i < 16; i = i + 1) sel_1_d[i]  = sel_2[i];
    for (i = 0; i < 64; i = i + 1) data_1_d[i] = data_1[i];
    for (i = 0; i < 64; i = i + 1) data_2_d[i] = data_2[i];

    if (s4_sel_valid) begin
        sel_1_d[s4_sel_addr] = s4_sel_1;
        sel_2_d[s4_sel_addr] = s4_sel_2;
    end

    if (s4_data_valid) begin
        data_1_d[s4_data_addr[3:2] * 16 + s4_data_addr[1:0] * 2 + 0] = (sel_1[s4_data_addr] == 0)? s4_data_1 : 0;
        data_1_d[s4_data_addr[3:2] * 16 + s4_data_addr[1:0] * 2 + 1] = (sel_1[s4_data_addr] == 1)? s4_data_1 : 0;
        data_1_d[s4_data_addr[3:2] * 16 + s4_data_addr[1:0] * 2 + 4] = (sel_1[s4_data_addr] == 2)? s4_data_1 : 0;
        data_1_d[s4_data_addr[3:2] * 16 + s4_data_addr[1:0] * 2 + 5] = (sel_1[s4_data_addr] == 3)? s4_data_1 : 0;
        
        data_2_d[s4_data_addr[3:2] * 16 + s4_data_addr[1:0] * 2 + 0] = (sel_2[s4_data_addr] == 0)? s4_data_2 : 0;
        data_2_d[s4_data_addr[3:2] * 16 + s4_data_addr[1:0] * 2 + 1] = (sel_2[s4_data_addr] == 1)? s4_data_2 : 0;
        data_2_d[s4_data_addr[3:2] * 16 + s4_data_addr[1:0] * 2 + 4] = (sel_2[s4_data_addr] == 2)? s4_data_2 : 0;
        data_2_d[s4_data_addr[3:2] * 16 + s4_data_addr[1:0] * 2 + 5] = (sel_2[s4_data_addr] == 3)? s4_data_2 : 0;
    end

    if (reset) begin
        for (i = 0; i < 16; i = i + 1) sel_1_d[i]  = 0;
        for (i = 0; i < 16; i = i + 1) sel_2_d[i]  = 0;
        for (i = 0; i < 64; i = i + 1) data_1_d[i] = 0;
        for (i = 0; i < 64; i = i + 1) data_2_d[i] = 0;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 16; i = i + 1) sel_1[i]  <= 0;
        for (i = 0; i < 16; i = i + 1) sel_2[i]  <= 0;
        for (i = 0; i < 64; i = i + 1) data_1[i] <= 0;
        for (i = 0; i < 64; i = i + 1) data_2[i] <= 0;
    end
    else begin
        for (i = 0; i < 16; i = i + 1) sel_1[i]  <= sel_1_d[i];
        for (i = 0; i < 16; i = i + 1) sel_2[i]  <= sel_2_d[i];
        for (i = 0; i < 64; i = i + 1) data_1[i] <= data_1_d[i];
        for (i = 0; i < 64; i = i + 1) data_2[i] <= data_2_d[i];
    end
end

//
// Padding
//

always @(*) begin
    for (i = 0; i < 8; i = i + 1)
        for (j = 0; j < 8; j = j + 1) begin
            data_1_d_padded[(i + 1) * 10 + (j + 1)] = pad_mode? data_1_d[i * 8 + j] : 0;
            data_2_d_padded[(i + 1) * 10 + (j + 1)] = pad_mode? data_2_d[i * 8 + j] : 0;
        end
    
    data_1_d_padded[0]  = pad_mode? data_1_d[0]  : 0;
    data_1_d_padded[9]  = pad_mode? data_1_d[7]  : 0;
    data_1_d_padded[90] = pad_mode? data_1_d[56] : 0;
    data_1_d_padded[99] = pad_mode? data_1_d[63] : 0;

    data_2_d_padded[0]  = pad_mode? data_2_d[0]  : 0;
    data_2_d_padded[9]  = pad_mode? data_2_d[7]  : 0;
    data_2_d_padded[90] = pad_mode? data_2_d[56] : 0;
    data_2_d_padded[99] = pad_mode? data_2_d[63] : 0;
    
    for (i = 0; i < 8; i = i + 1) begin
        data_1_d_padded[     i + 1] = pad_mode? data_1_d[     i] : 0;
        data_1_d_padded[90 + i + 1] = pad_mode? data_1_d[56 + i] : 0;
        data_2_d_padded[     i + 1] = pad_mode? data_2_d[     i] : 0;
        data_2_d_padded[90 + i + 1] = pad_mode? data_2_d[56 + i] : 0;
    end
    for (j = 0; j < 8; j = j + 1) begin
        data_1_d_padded[(j + 1) * 10    ] = pad_mode? data_1_d[j * 4 + 0] : 0;
        data_1_d_padded[(j + 1) * 10 + 9] = pad_mode? data_1_d[j * 4 + 7] : 0;
        data_2_d_padded[(j + 1) * 10    ] = pad_mode? data_2_d[j * 4 + 0] : 0;
        data_2_d_padded[(j + 1) * 10 + 9] = pad_mode? data_2_d[j * 4 + 7] : 0;
    end
end

//
// Convolution + Activation
//

always @(*) begin
    for (i = 0; i < 3; i = i + 1)
        for (j = 0; j < 3; j = j + 1) begin
            conv_image_1[3 * i + j] = data_1_d_padded[(i + s4_conv_index_d[5:3]) * 10 + (j + s4_conv_index_d[2:0])];
            conv_image_2[3 * i + j] = data_2_d_padded[(i + s4_conv_index_d[5:3]) * 10 + (j + s4_conv_index_d[2:0])];
        end
end

Convolution u_Convolution_1(
    .clk      (clk            ),
    .rst_n    (rst_n          ),
    .image_1  (conv_image_1   ),
    .kernel_1 (kernel_11      ),
    .image_2  (conv_image_2   ),
    .kernel_2 (kernel_21      ),
    .conv_out (conv_out[0]    )
);

Convolution u_Convolution_2(
    .clk      (clk            ),
    .rst_n    (rst_n          ),
    .image_1  (conv_image_1   ),
    .kernel_1 (kernel_12      ),
    .image_2  (conv_image_2   ),
    .kernel_2 (kernel_22      ),
    .conv_out (conv_out[1]    )
);

Activation u_Activation [1:0] (
    .clk       (clk         ),
    .rst_n     (rst_n       ),
    .func      (func        ),
    .in_valid  (1'b1        ),
    .in_data   (conv_out    ),
    .out_valid (            ),
    .out_data  (s4_out_data )
);

endmodule



//==================================================================
// Convolution & Activation
//==================================================================

module Convolution (
    input clk, rst_n,
    input [31:0] image_1  [8:0],
    input [31:0] kernel_1 [8:0],

    input [31:0] image_2  [8:0],
    input [31:0] kernel_2 [8:0],

    output [31:0] conv_out
);

integer i;

parameter inst_sig_width = 23;
parameter inst_exp_width = 8;
parameter inst_ieee_compliance = 0;
parameter inst_arch_type = 0;
parameter inst_arch = 0;
parameter inst_faithful_round = 0;
parameter inst_rnd = 3'd0;

reg  [31:0] p1_sums   [5:0];
reg  [31:0] p2_sum;

//
// Multiplys
//
wire [31:0] p1_sums_d [5:0];

genvar gi;
generate
    for (gi = 0; gi < 3; gi = gi + 1) begin : MULTS_ARRAY_1
        DW_fp_dp3 #(inst_sig_width, inst_exp_width, inst_ieee_compliance, inst_arch_type) U1 ( 
            .a      ( image_1[gi * 3]     ),
            .b      (kernel_1[gi * 3]     ),
            .c      ( image_1[gi * 3 + 1] ),
            .d      (kernel_1[gi * 3 + 1] ),
            .e      ( image_1[gi * 3 + 2] ),
            .f      (kernel_1[gi * 3 + 2] ),
            .rnd    (inst_rnd             ),
            .z      (p1_sums_d[gi]        ),
            .status ()
        );
    end

    for (gi = 0; gi < 3; gi = gi + 1) begin : MULTS_ARRAY_2
        DW_fp_dp3 #(inst_sig_width, inst_exp_width, inst_ieee_compliance, inst_arch_type) U1 ( 
            .a      ( image_2[gi * 3]     ),
            .b      (kernel_2[gi * 3]     ),
            .c      ( image_2[gi * 3 + 1] ),
            .d      (kernel_2[gi * 3 + 1] ),
            .e      ( image_2[gi * 3 + 2] ),
            .f      (kernel_2[gi * 3 + 2] ),
            .rnd    (inst_rnd             ),
            .z      (p1_sums_d[gi + 3]    ),
            .status ()
        );
    end
endgenerate

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 6; i = i + 1) p1_sums[i] = 0;
    end
    else begin
        for (i = 0; i < 6; i = i + 1) p1_sums[i] = p1_sums_d[i];
    end
end

//
// Sum
//
wire [31:0] p2_partials [1:0];
wire [31:0] p2_sum_d;

DW_fp_sum3 #(inst_sig_width, inst_exp_width, inst_ieee_compliance, inst_arch_type) fp_sum3_1 (
    .a      (p1_sums[0]     ),
    .b      (p1_sums[1]     ),
    .c      (p1_sums[2]     ),
    .rnd    (inst_rnd       ),
    .z      (p2_partials[0] ),
    .status () 
);

DW_fp_sum3 #(inst_sig_width, inst_exp_width, inst_ieee_compliance, inst_arch_type) fp_sum3_2 (
    .a      (p1_sums[3]     ),
    .b      (p1_sums[4]     ),
    .c      (p1_sums[5]     ),
    .rnd    (inst_rnd       ),
    .z      (p2_partials[1] ),
    .status () 
);

DW_fp_add #(inst_sig_width, inst_exp_width, inst_ieee_compliance) p4_add1 ( 
    .a      (p2_partials[0] ), 
    .b      (p2_partials[1] ), 
    .rnd    (inst_rnd       ), 
    .z      (p2_sum_d       ),
    .status ()
);

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        p2_sum <= 0;
    end
    else begin
        p2_sum <= p2_sum_d;
    end
end

assign conv_out = p2_sum;

endmodule


module Activation (
    input clk, rst_n,
    input [1:0] func,

    input        in_valid,
    input [31:0] in_data,

    output reg        out_valid,
    output reg [31:0] out_data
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
parameter FP_EIGHTH = 32'h3e000000;
parameter FP_N_LOW  = 32'h82000000;

parameter inst_sig_width = 23;
parameter inst_exp_width = 8;
parameter inst_ieee_compliance = 0;
parameter inst_arch_type = 0;
parameter inst_arch = 0;
parameter inst_faithful_round = 0;
parameter inst_rnd = 3'd0;

// Valid pipe + Input (Pipe 0)
reg  [3:0] valid_pipe;
reg [31:0] a;

// Pipe 1
reg [31:0] e_a;
reg [31:0] relu_a, relu_a_d;

// Pipe 2
reg [31:0] nonlinear_numer; // e_a - 1 or 1
reg [31:0] nonlinear_denom; // e_a + 1

// Pipe 3
reg [31:0] sigmoid_or_tanh;

//
// Valid pipe + Input
//

wire [31:0] a_d = in_valid? in_data : 0;

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        a          <= 0;
        valid_pipe <= 0;
    end
    else begin
        a          <= a_d;
        valid_pipe <= {valid_pipe[2:0], in_valid};
    end
end

//
// PIPE 1
//

// EXP
wire [31:0] e_a_d;

DW_fp_exp #(inst_sig_width, inst_exp_width, inst_ieee_compliance, inst_arch) 
        fp_exp_1 ( .a(a), .z(e_a_d), .status() );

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
        e_a    <= 0;
        relu_a <= 0;
    end
    else begin
        e_a    <= e_a_d;
        relu_a <= relu_a_d;
    end
end

//
// Pipe 2
//

wire [31:0] nonlinear_numer_d;
wire [31:0] nonlinear_denom_d;

wire [31:0] e_a_add_1;
wire [31:0] e_a_sub_1;

DW_fp_add #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        p4_add1 ( .a(e_a), .b(FP_ONE), .rnd(inst_rnd), .z(e_a_add_1), .status () );

DW_fp_add #(inst_sig_width, inst_exp_width, inst_ieee_compliance)
        p4_add2 ( .a(e_a), .b(FP_N_ONE), .rnd(inst_rnd), .z(e_a_sub_1), .status () );

assign nonlinear_numer_d = (func == 2'b00)? FP_ONE : e_a_sub_1;
assign nonlinear_denom_d = e_a_add_1;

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
// PIPE 3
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
            out_valid = valid_pipe[3];
            out_data  = sigmoid_or_tanh;
        end
        2'b10, 2'b11: begin
            out_valid = valid_pipe[1];
            out_data  = relu_a;
        end
    endcase    
end

endmodule








