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

wire [2:0] valid_layer = drc_sel[3:1] + 1;
wire [224:0] images [15:0]; // 15x15

reg [3:0] max_width;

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

Rect_To_Image u_Rect_To_Image_0 (.shape( shape0), .valid_layer(valid_layer), .image(images[ 0]));
Rect_To_Image u_Rect_To_Image_1 (.shape( shape1), .valid_layer(valid_layer), .image(images[ 1]));
Rect_To_Image u_Rect_To_Image_2 (.shape( shape2), .valid_layer(valid_layer), .image(images[ 2]));
Rect_To_Image u_Rect_To_Image_3 (.shape( shape3), .valid_layer(valid_layer), .image(images[ 3]));
Rect_To_Image u_Rect_To_Image_4 (.shape( shape4), .valid_layer(valid_layer), .image(images[ 4]));
Rect_To_Image u_Rect_To_Image_5 (.shape( shape5), .valid_layer(valid_layer), .image(images[ 5]));
Rect_To_Image u_Rect_To_Image_6 (.shape( shape6), .valid_layer(valid_layer), .image(images[ 6]));
Rect_To_Image u_Rect_To_Image_7 (.shape( shape7), .valid_layer(valid_layer), .image(images[ 7]));
Rect_To_Image u_Rect_To_Image_8 (.shape( shape8), .valid_layer(valid_layer), .image(images[ 8]));
Rect_To_Image u_Rect_To_Image_9 (.shape( shape9), .valid_layer(valid_layer), .image(images[ 9]));
Rect_To_Image u_Rect_To_Image_10(.shape(shape10), .valid_layer(valid_layer), .image(images[10]));
Rect_To_Image u_Rect_To_Image_11(.shape(shape11), .valid_layer(valid_layer), .image(images[11]));
Rect_To_Image u_Rect_To_Image_12(.shape(shape12), .valid_layer(valid_layer), .image(images[12]));
Rect_To_Image u_Rect_To_Image_13(.shape(shape13), .valid_layer(valid_layer), .image(images[13]));
Rect_To_Image u_Rect_To_Image_14(.shape(shape14), .valid_layer(valid_layer), .image(images[14]));
Rect_To_Image u_Rect_To_Image_15(.shape(shape15), .valid_layer(valid_layer), .image(images[15]));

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
                for (k = 0; k < 16; k++) begin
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
    input [18:0] shape,
    input  [2:0] valid_layer,

    output reg [224:0] image //15 x 15
);

wire [2:0] layer   = shape[18:16];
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
            image[i * 15 + j] = (valid_layer == layer) && range_y[i] && range_x[j];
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
    
    output reg violation
);

wire pulse_1 = (current[6:4] == 3'b010);
wire pulse_2 = (current[6:3] == 4'b0110);
wire pulse_3 = (current[6:2] == 5'b01110);
wire pulse_4 = (current[6:1] == 6'b011110);
wire pulse_5 = (current[6:0] == 7'b0111110);

wire match_1 = (current[6:4] != previous[6:4]) && pulse_1;
wire match_2 = (current[6:3] != previous[6:3]) && pulse_2;
wire match_3 = (current[6:2] != previous[6:2]) && pulse_3;
wire match_4 = (current[6:1] != previous[6:1]) && pulse_4;
wire match_5 = (current[6:0] != previous[6:0]) && pulse_5;

always @(*) begin
    violation = 0;
    if (previous_valid) begin
        case (max_width)
            4'b0001: violation = match_1;
            4'b0010: violation = match_1 || match_2;
            4'b0100: violation = match_1 || match_2 || match_3;
            4'b1000: violation = match_1 || match_2 || match_3 || match_4;
        endcase
    end
    else begin
        case (max_width)
            4'b0001: violation = pulse_1;
            4'b0010: violation = pulse_1 || pulse_2;
            4'b0100: violation = pulse_1 || pulse_2 || pulse_3;
            4'b1000: violation = pulse_1 || pulse_2 || pulse_3 || pulse_4;
        endcase
    end
end

endmodule