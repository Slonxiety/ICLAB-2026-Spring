module DRCA (
    input [3:0]  drc_sel,
    input [18:0] shape0 ,
    input [18:0] shape1 ,
    input [18:0] shape2 ,
    input [18:0] shape3 ,
    input [18:0] shape4 ,
    input [18:0] shape5 ,
    input [18:0] shape6 ,
    input [18:0] shape7 ,
    input [18:0] shape8 ,
    input [18:0] shape9 ,
    input [18:0] shape10 ,
    input [18:0] shape11 ,
    input [18:0] shape12 ,
    input [18:0] shape13 ,
    input [18:0] shape14 ,
    input [18:0] shape15 ,
    output [4:0] drc_out
);


//**************************************************
// Parameter 
//**************************************************


//**************************************************
// Reg & Wire 
//**************************************************

integer i, j, k;

reg  [3:0] max_width;
wire [2:0] valid_layer = drc_sel[3:1] + 1;

wire [16:0] sorted_layer [7:0];
wire [224:0] images [7:0]; // 15x15

reg [288:0] image; //17x17

//**************************************************
// Design 
//**************************************************

always @(*) begin
    max_width = 0;
    case(drc_sel)
         4'd0: max_width[0] = 1;
         4'd1: max_width[0] = 1;
         4'd2: max_width[1] = 1;
         4'd3: max_width[0] = 1;
         4'd4: max_width[0] = 1;
         4'd5: max_width[0] = 1;
         4'd6: max_width[1] = 1;
         4'd7: max_width[0] = 1;
         4'd8: max_width[2] = 1;
         4'd9: max_width[1] = 1;
        4'd10: max_width[2] = 1;
        4'd11: max_width[1] = 1;
        4'd12: max_width[3] = 1;
        4'd13: max_width[2] = 1;
    endcase
end

Eight_Layers_Finder u_Eight_Layers_Finder(
    .valid_layer (valid_layer     ),
    .in_data_0   (shape0          ),
    .in_data_1   (shape1          ),
    .in_data_2   (shape2          ),
    .in_data_3   (shape3          ),
    .in_data_4   (shape4          ),
    .in_data_5   (shape5          ),
    .in_data_6   (shape6          ),
    .in_data_7   (shape7          ),
    .in_data_8   (shape8          ),
    .in_data_9   (shape9          ),
    .in_data_10  (shape10         ),
    .in_data_11  (shape11         ),
    .in_data_12  (shape12         ),
    .in_data_13  (shape13         ),
    .in_data_14  (shape14         ),
    .in_data_15  (shape15         ),
    .out_layer_0 (sorted_layer[0] ),
    .out_layer_1 (sorted_layer[1] ),
    .out_layer_2 (sorted_layer[2] ),
    .out_layer_3 (sorted_layer[3] ),
    .out_layer_4 (sorted_layer[4] ),
    .out_layer_5 (sorted_layer[5] ),
    .out_layer_6 (sorted_layer[6] ),
    .out_layer_7 (sorted_layer[7] )
);


Rect_To_Image u_Rect_To_Image_0 (.shape(sorted_layer[0][15:0]), .image(images[ 0]));
Rect_To_Image u_Rect_To_Image_1 (.shape(sorted_layer[1][15:0]), .image(images[ 1]));
Rect_To_Image u_Rect_To_Image_2 (.shape(sorted_layer[2][15:0]), .image(images[ 2]));
Rect_To_Image u_Rect_To_Image_3 (.shape(sorted_layer[3][15:0]), .image(images[ 3]));
Rect_To_Image u_Rect_To_Image_4 (.shape(sorted_layer[4][15:0]), .image(images[ 4]));
Rect_To_Image u_Rect_To_Image_5 (.shape(sorted_layer[5][15:0]), .image(images[ 5]));
Rect_To_Image u_Rect_To_Image_6 (.shape(sorted_layer[6][15:0]), .image(images[ 6]));
Rect_To_Image u_Rect_To_Image_7 (.shape(sorted_layer[7][15:0]), .image(images[ 7]));

always @(*) begin
    for (i = 0; i < 17; i++)
        for (j = 0; j < 17; j++) begin
            // drc_sel[0] == 0:
            // Width mode   -> extend 0
            // drc_sel[0] == 1:
            // Spacing mode -> extend 1, not image
            if (i == 0 || i == 16 || j == 0 || j == 16) begin
                image[i * 17 + j] = drc_sel[0];
            end
            else begin
                image[i * 17 + j] = 0;
                for (k = 0; k < 8; k++) begin
                    image[i * 17 + j] = image[i * 17 + j] || images[k][(i - 1) * 15 + (j - 1)];
                end
                if (drc_sel[0]) begin
                    image[i * 17 + j] = !image[i * 17 + j]; 
                end
            end
        end
end

Width_Checker u_Width_Checker(
    .image           (image     ),
    .max_width       (max_width ),
    .total_violation (drc_out   )
);

endmodule

module Rect_To_Image (
    input [15:0] shape,
    output reg [224:0] image //15 x 15
);

wire [3:0] lower_x = shape[15:12];
wire [3:0] lower_y = shape[11: 8];
wire [3:0] upper_x = shape[ 7: 4];
wire [3:0] upper_y = shape[ 3: 0];

integer i, j;

reg [14:0] range_x;
reg [14:0] range_y;

always @(*) begin
    for (i = 0; i < 15; i++) begin
        range_x[i] = (lower_x <= i) && (i < upper_x);
        range_y[i] = (lower_y <= i) && (i < upper_y);
    end

    image = 0;
    for (i = 0; i < 15; i++)
        for (j = 0; j < 15; j++)
            image[i * 15 + j] = range_y[i] && range_x[j];
end

endmodule

module Width_Checker (
    input [288:0] image,      // 17x17
    input   [3:0] max_width,  // bool =(5, 4, 3, 2)
    
    output reg [4:0] total_violation
);

integer i, j;

reg [288:0] image_T;

always @(*) begin
    for (i = 0; i < 17; i++)
        for (j = 0; j < 17; j++)
            image_T[i * 17 + j] = image[j * 17 + i];
end

wire [224:0] h_violations;
wire [224:0] v_violations;

Horizontal_Checker u_Horizontal_Checker(
    .image      (image        ),
    .max_width  (max_width    ),
    .violations (h_violations )
);

Horizontal_Checker u_Vertical_Checker(
    .image      (image_T      ),
    .max_width  (max_width    ),
    .violations (v_violations )
);


always @(*) begin
    total_violation = 0;
    for (i = 0; i < 225; i++)
        total_violation += h_violations[i];
    
    for (i = 0; i < 225; i++)
        total_violation += v_violations[i];
end

endmodule

module Horizontal_Checker(
    input [288:0] image,      // 17x17
    input   [3:0] max_width,  // bool =(5, 4, 3, 2)
    
    output [224:0] violations
);

integer i, j;

reg [20:0] image_lines [16:0]; // 17x21

always @(*) begin
    for (i = 0; i < 17; i++)
        image_lines[i] = 21'h1FFFFF;
    
    for (i = 0; i < 17; i++)
        for (j = 4; j < 21; j++)
            image_lines[i][j] = image[i * 17 + (j - 4)];
end

genvar gi, gj;
generate
    for (gi = 0; gi < 15; gi++) begin : CHECKER_ARRAYS // [20:14] -> [6:0]
        for (gj = 0; gj < 15; gj++) begin : CHECKERS

            wire previous_valid = (gi != 0);
            wire [6:0] previous = image_lines[gi][20 - gj:20 - gj - 6];
            wire [6:0] current  = image_lines[gi + 1][20 - gj:20 - gj - 6];

            Single_Checker u_Single_Checker(
                .previous_valid (previous_valid           ),
                .previous       (previous                 ),
                .current        (current                  ),
                .max_width      (max_width                ),
                .violation      (violations[gi * 15 + gj] )
            );
        end
    end
endgenerate

endmodule


module Single_Checker (
    input       previous_valid,
    input [6:0] previous,
    input [6:0] current,
    input [3:0] max_width,
    
    output violation
);

wire [6:0] prev = previous_valid? previous : ~current;

assign violation = !current[6] && current[5] && 
        !(current[4] && 
          (current[3] || max_width[0]) &&
          (current[2] || |(max_width[1:0])) &&
          (current[1] || |(max_width[2:0]))) &&
        (((prev[6])) ||
         ((!prev[5])) ||
         ((current[4] ^ prev[4])) ||
         ((current[3] ^ prev[3]) && current[4]) ||
         ((current[2] ^ prev[2]) && (current[4] && current[3])) ||
         ((current[1] ^ prev[1]) && (current[4] && current[3] && current[2])));

endmodule

module Cmp_Swap(
    input [16:0] in_pair_1,
    input [16:0] in_pair_2,

    output [16:0] out_pair_1,
    output [16:0] out_pair_2
);

assign out_pair_1[16] = in_pair_1[16] || in_pair_2[16];
assign out_pair_2[16] = in_pair_1[16] && in_pair_2[16];

assign out_pair_1[15:0] = in_pair_2[16]? in_pair_2[15:0] : in_pair_1[15:0];
assign out_pair_2[15:0] = in_pair_2[16]? in_pair_1[15:0] : in_pair_2[15:0];

endmodule

module Eight_Layers_Finder(
    input  [2:0] valid_layer,

    input [18:0] in_data_0  ,
    input [18:0] in_data_1  ,
    input [18:0] in_data_2  ,
    input [18:0] in_data_3  ,
    input [18:0] in_data_4  ,
    input [18:0] in_data_5  ,
    input [18:0] in_data_6  ,
    input [18:0] in_data_7  ,
    input [18:0] in_data_8  ,
    input [18:0] in_data_9  ,
    input [18:0] in_data_10 ,
    input [18:0] in_data_11 ,
    input [18:0] in_data_12 ,
    input [18:0] in_data_13 ,
    input [18:0] in_data_14 ,
    input [18:0] in_data_15 ,

    output [16:0] out_layer_0 ,
    output [16:0] out_layer_1 ,
    output [16:0] out_layer_2 ,
    output [16:0] out_layer_3 ,
    output [16:0] out_layer_4 ,
    output [16:0] out_layer_5 ,
    output [16:0] out_layer_6 ,
    output [16:0] out_layer_7
);

reg  [16:0] input_pairs [15:0];
wire [16:0] inter_pairs [75:0];
wire [16:0] out_layer_8, out_layer_9, out_layer_10, out_layer_11, out_layer_12, out_layer_13, out_layer_14, out_layer_15;

always @(*) begin
    input_pairs[ 0] = ( in_data_0[18:16] == valid_layer)? {1'b1,  in_data_0[15:0]} : 17'b0;
    input_pairs[ 1] = ( in_data_1[18:16] == valid_layer)? {1'b1,  in_data_1[15:0]} : 17'b0;
    input_pairs[ 2] = ( in_data_2[18:16] == valid_layer)? {1'b1,  in_data_2[15:0]} : 17'b0;
    input_pairs[ 3] = ( in_data_3[18:16] == valid_layer)? {1'b1,  in_data_3[15:0]} : 17'b0;
    input_pairs[ 4] = ( in_data_4[18:16] == valid_layer)? {1'b1,  in_data_4[15:0]} : 17'b0;
    input_pairs[ 5] = ( in_data_5[18:16] == valid_layer)? {1'b1,  in_data_5[15:0]} : 17'b0;
    input_pairs[ 6] = ( in_data_6[18:16] == valid_layer)? {1'b1,  in_data_6[15:0]} : 17'b0;
    input_pairs[ 7] = ( in_data_7[18:16] == valid_layer)? {1'b1,  in_data_7[15:0]} : 17'b0;
    input_pairs[ 8] = ( in_data_8[18:16] == valid_layer)? {1'b1,  in_data_8[15:0]} : 17'b0;
    input_pairs[ 9] = ( in_data_9[18:16] == valid_layer)? {1'b1,  in_data_9[15:0]} : 17'b0;
    input_pairs[10] = (in_data_10[18:16] == valid_layer)? {1'b1, in_data_10[15:0]} : 17'b0;
    input_pairs[11] = (in_data_11[18:16] == valid_layer)? {1'b1, in_data_11[15:0]} : 17'b0;
    input_pairs[12] = (in_data_12[18:16] == valid_layer)? {1'b1, in_data_12[15:0]} : 17'b0;
    input_pairs[13] = (in_data_13[18:16] == valid_layer)? {1'b1, in_data_13[15:0]} : 17'b0;
    input_pairs[14] = (in_data_14[18:16] == valid_layer)? {1'b1, in_data_14[15:0]} : 17'b0;
    input_pairs[15] = (in_data_15[18:16] == valid_layer)? {1'b1, in_data_15[15:0]} : 17'b0;
end

Cmp_Swap u_cmp_swap_0 (.in_pair_1(input_pairs[0]), .in_pair_2(input_pairs[2]), .out_pair_1(inter_pairs[0]), .out_pair_2(inter_pairs[1]));
Cmp_Swap u_cmp_swap_1 (.in_pair_1(input_pairs[1]), .in_pair_2(input_pairs[3]), .out_pair_1(inter_pairs[2]), .out_pair_2(inter_pairs[3]));
Cmp_Swap u_cmp_swap_2 (.in_pair_1(input_pairs[4]), .in_pair_2(input_pairs[6]), .out_pair_1(inter_pairs[4]), .out_pair_2(inter_pairs[5]));
Cmp_Swap u_cmp_swap_3 (.in_pair_1(input_pairs[5]), .in_pair_2(input_pairs[7]), .out_pair_1(inter_pairs[6]), .out_pair_2(inter_pairs[7]));
Cmp_Swap u_cmp_swap_4 (.in_pair_1(inter_pairs[0]), .in_pair_2(inter_pairs[4]), .out_pair_1(inter_pairs[8]), .out_pair_2(inter_pairs[9]));
Cmp_Swap u_cmp_swap_5 (.in_pair_1(inter_pairs[2]), .in_pair_2(inter_pairs[6]), .out_pair_1(inter_pairs[10]), .out_pair_2(inter_pairs[11]));
Cmp_Swap u_cmp_swap_6 (.in_pair_1(inter_pairs[1]), .in_pair_2(inter_pairs[5]), .out_pair_1(inter_pairs[12]), .out_pair_2(inter_pairs[13]));
Cmp_Swap u_cmp_swap_7 (.in_pair_1(inter_pairs[3]), .in_pair_2(inter_pairs[7]), .out_pair_1(inter_pairs[14]), .out_pair_2(inter_pairs[15]));
Cmp_Swap u_cmp_swap_8 (.in_pair_1(inter_pairs[8]), .in_pair_2(inter_pairs[10]), .out_pair_1(inter_pairs[16]), .out_pair_2(inter_pairs[17]));
Cmp_Swap u_cmp_swap_9 (.in_pair_1(inter_pairs[12]), .in_pair_2(inter_pairs[14]), .out_pair_1(inter_pairs[18]), .out_pair_2(inter_pairs[19]));
Cmp_Swap u_cmp_swap_10 (.in_pair_1(inter_pairs[9]), .in_pair_2(inter_pairs[11]), .out_pair_1(inter_pairs[20]), .out_pair_2(inter_pairs[21]));
Cmp_Swap u_cmp_swap_11 (.in_pair_1(inter_pairs[13]), .in_pair_2(inter_pairs[15]), .out_pair_1(inter_pairs[22]), .out_pair_2(inter_pairs[23]));
Cmp_Swap u_cmp_swap_12 (.in_pair_1(inter_pairs[18]), .in_pair_2(inter_pairs[20]), .out_pair_1(inter_pairs[24]), .out_pair_2(inter_pairs[25]));
Cmp_Swap u_cmp_swap_13 (.in_pair_1(inter_pairs[19]), .in_pair_2(inter_pairs[21]), .out_pair_1(inter_pairs[26]), .out_pair_2(inter_pairs[27]));
Cmp_Swap u_cmp_swap_14 (.in_pair_1(inter_pairs[17]), .in_pair_2(inter_pairs[25]), .out_pair_1(inter_pairs[28]), .out_pair_2(inter_pairs[29]));
Cmp_Swap u_cmp_swap_15 (.in_pair_1(inter_pairs[26]), .in_pair_2(inter_pairs[22]), .out_pair_1(inter_pairs[30]), .out_pair_2(inter_pairs[31]));
Cmp_Swap u_cmp_swap_16 (.in_pair_1(inter_pairs[28]), .in_pair_2(inter_pairs[24]), .out_pair_1(inter_pairs[32]), .out_pair_2(inter_pairs[33]));
Cmp_Swap u_cmp_swap_17 (.in_pair_1(inter_pairs[30]), .in_pair_2(inter_pairs[29]), .out_pair_1(inter_pairs[34]), .out_pair_2(inter_pairs[35]));
Cmp_Swap u_cmp_swap_18 (.in_pair_1(inter_pairs[27]), .in_pair_2(inter_pairs[31]), .out_pair_1(inter_pairs[36]), .out_pair_2(inter_pairs[37]));
Cmp_Swap u_cmp_swap_19 (.in_pair_1(input_pairs[8]), .in_pair_2(input_pairs[10]), .out_pair_1(inter_pairs[38]), .out_pair_2(inter_pairs[39]));
Cmp_Swap u_cmp_swap_20 (.in_pair_1(input_pairs[9]), .in_pair_2(input_pairs[11]), .out_pair_1(inter_pairs[40]), .out_pair_2(inter_pairs[41]));
Cmp_Swap u_cmp_swap_21 (.in_pair_1(input_pairs[12]), .in_pair_2(input_pairs[14]), .out_pair_1(inter_pairs[42]), .out_pair_2(inter_pairs[43]));
Cmp_Swap u_cmp_swap_22 (.in_pair_1(input_pairs[13]), .in_pair_2(input_pairs[15]), .out_pair_1(inter_pairs[44]), .out_pair_2(inter_pairs[45]));
Cmp_Swap u_cmp_swap_23 (.in_pair_1(inter_pairs[38]), .in_pair_2(inter_pairs[42]), .out_pair_1(inter_pairs[46]), .out_pair_2(inter_pairs[47]));
Cmp_Swap u_cmp_swap_24 (.in_pair_1(inter_pairs[40]), .in_pair_2(inter_pairs[44]), .out_pair_1(inter_pairs[48]), .out_pair_2(inter_pairs[49]));
Cmp_Swap u_cmp_swap_25 (.in_pair_1(inter_pairs[39]), .in_pair_2(inter_pairs[43]), .out_pair_1(inter_pairs[50]), .out_pair_2(inter_pairs[51]));
Cmp_Swap u_cmp_swap_26 (.in_pair_1(inter_pairs[41]), .in_pair_2(inter_pairs[45]), .out_pair_1(inter_pairs[52]), .out_pair_2(inter_pairs[53]));
Cmp_Swap u_cmp_swap_27 (.in_pair_1(inter_pairs[46]), .in_pair_2(inter_pairs[48]), .out_pair_1(inter_pairs[54]), .out_pair_2(inter_pairs[55]));
Cmp_Swap u_cmp_swap_28 (.in_pair_1(inter_pairs[50]), .in_pair_2(inter_pairs[52]), .out_pair_1(inter_pairs[56]), .out_pair_2(inter_pairs[57]));
Cmp_Swap u_cmp_swap_29 (.in_pair_1(inter_pairs[47]), .in_pair_2(inter_pairs[49]), .out_pair_1(inter_pairs[58]), .out_pair_2(inter_pairs[59]));
Cmp_Swap u_cmp_swap_30 (.in_pair_1(inter_pairs[51]), .in_pair_2(inter_pairs[53]), .out_pair_1(inter_pairs[60]), .out_pair_2(inter_pairs[61]));
Cmp_Swap u_cmp_swap_31 (.in_pair_1(inter_pairs[56]), .in_pair_2(inter_pairs[58]), .out_pair_1(inter_pairs[62]), .out_pair_2(inter_pairs[63]));
Cmp_Swap u_cmp_swap_32 (.in_pair_1(inter_pairs[57]), .in_pair_2(inter_pairs[59]), .out_pair_1(inter_pairs[64]), .out_pair_2(inter_pairs[65]));
Cmp_Swap u_cmp_swap_33 (.in_pair_1(inter_pairs[55]), .in_pair_2(inter_pairs[63]), .out_pair_1(inter_pairs[66]), .out_pair_2(inter_pairs[67]));
Cmp_Swap u_cmp_swap_34 (.in_pair_1(inter_pairs[64]), .in_pair_2(inter_pairs[60]), .out_pair_1(inter_pairs[68]), .out_pair_2(inter_pairs[69]));
Cmp_Swap u_cmp_swap_35 (.in_pair_1(inter_pairs[66]), .in_pair_2(inter_pairs[62]), .out_pair_1(inter_pairs[70]), .out_pair_2(inter_pairs[71]));
Cmp_Swap u_cmp_swap_36 (.in_pair_1(inter_pairs[68]), .in_pair_2(inter_pairs[67]), .out_pair_1(inter_pairs[72]), .out_pair_2(inter_pairs[73]));
Cmp_Swap u_cmp_swap_37 (.in_pair_1(inter_pairs[65]), .in_pair_2(inter_pairs[69]), .out_pair_1(inter_pairs[74]), .out_pair_2(inter_pairs[75]));
Cmp_Swap u_cmp_swap_38 (.in_pair_1(inter_pairs[16]), .in_pair_2(inter_pairs[61]), .out_pair_1(out_layer_0), .out_pair_2(out_layer_15));
Cmp_Swap u_cmp_swap_39 (.in_pair_1(inter_pairs[32]), .in_pair_2(inter_pairs[75]), .out_pair_1(out_layer_1), .out_pair_2(out_layer_14));
Cmp_Swap u_cmp_swap_40 (.in_pair_1(inter_pairs[33]), .in_pair_2(inter_pairs[74]), .out_pair_1(out_layer_2), .out_pair_2(out_layer_13));
Cmp_Swap u_cmp_swap_41 (.in_pair_1(inter_pairs[34]), .in_pair_2(inter_pairs[73]), .out_pair_1(out_layer_3), .out_pair_2(out_layer_12));
Cmp_Swap u_cmp_swap_42 (.in_pair_1(inter_pairs[35]), .in_pair_2(inter_pairs[72]), .out_pair_1(out_layer_4), .out_pair_2(out_layer_11));
Cmp_Swap u_cmp_swap_43 (.in_pair_1(inter_pairs[36]), .in_pair_2(inter_pairs[71]), .out_pair_1(out_layer_5), .out_pair_2(out_layer_10));
Cmp_Swap u_cmp_swap_44 (.in_pair_1(inter_pairs[37]), .in_pair_2(inter_pairs[70]), .out_pair_1(out_layer_6), .out_pair_2(out_layer_9));
Cmp_Swap u_cmp_swap_45 (.in_pair_1(inter_pairs[23]), .in_pair_2(inter_pairs[54]), .out_pair_1(out_layer_7), .out_pair_2(out_layer_8));

endmodule