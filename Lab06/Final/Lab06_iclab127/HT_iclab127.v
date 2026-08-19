
//synopsys translate_off  
`include "SORT_IP.v"
//synopsys translate_on

module HT(
    // Input signals
    clk,
	rst_n,
	in_valid,
    in_weight, 
	out_mode,
    // Output signals
    out_valid, 
	out_code
);

// ===============================================================
// Input & Output Declaration
// ===============================================================
input clk, rst_n, in_valid, out_mode;
input [2:0] in_weight;

output reg out_valid, out_code;

// ===============================================================
// Reg & Wire Declaration
// ===============================================================

integer i, j;

parameter S_IDLE    = 4'd0;

parameter S_M0_IDLE = 4'd1;
parameter S_M0_OUT1 = 4'd2; // I 4 / 3
parameter S_M0_OUT2 = 4'd3; // L 5 / 2
parameter S_M0_OUT3 = 4'd4; // O 6 / 1
parameter S_M0_OUT4 = 4'd5; // V 7 / 0
parameter S_M0_OUT5 = 4'd6; // E 3 / 4

parameter S_M1_IDLE = 4'd7; 
parameter S_M1_OUT1 = 4'd8;  // I 4 / 3
parameter S_M1_OUT2 = 4'd9;  // C 2 / 5
parameter S_M1_OUT3 = 4'd10; // L 5 / 2
parameter S_M1_OUT4 = 4'd11; // A 0 / 7
parameter S_M1_OUT5 = 4'd12; // B 1 / 6

reg [3:0] state, state_d;
reg [3:0] counter, counter_d;

reg [2:0] weights   [7:0];
reg [2:0] weights_d [7:0];

reg [3:0] loaded_weights   [7:0];
reg [3:0] loaded_weights_d [7:0];

reg [27:0] IN_character;
reg [34:0] IN_weight;


// Submodules
wire [3:0] bias [5:0];

reg  [3:0] list_0 [7:0];
wire [3:0] list_1 [6:0]; // and transposed
wire [3:0] list_2 [5:0];
wire [3:0] list_3 [4:0];
wire [3:0] list_4 [3:0];

reg  [4:0] list_4_ext [3:0];

wire [4:0] list_5 [2:0];
wire [4:0] list_6 [1:0];

wire [1:0] merge_bits [6:0];

// Output Queue
reg q_out_valid;

wire [6:0] q_out_code_valids;
wire [6:0] q_out_codes;

reg [2:0] q_out_count, q_out_count_d;
reg [6:0] q_out_queue, q_out_queue_d;

// Output
reg out_valid_d;
reg out_code_d;

// ===============================================================
// Design
// ===============================================================

wire next_character = (q_out_count == 1);

//
// State
//
always @(*) begin
    state_d = state;
    case (state)
        S_IDLE: if (in_valid) state_d = out_mode? S_M1_IDLE : S_M0_IDLE;

        S_M0_IDLE: if (counter == 5)   state_d = S_M0_OUT1;
        S_M0_OUT1:                     state_d = S_M0_OUT2;
        S_M0_OUT2: if (next_character) state_d = S_M0_OUT3;
        S_M0_OUT3: if (next_character) state_d = S_M0_OUT4;
        S_M0_OUT4: if (next_character) state_d = S_M0_OUT5;
        S_M0_OUT5: if (next_character) state_d = S_IDLE;

        S_M1_IDLE: if (counter == 5)   state_d = S_M1_OUT1;
        S_M1_OUT1:                     state_d = S_M1_OUT2;
        S_M1_OUT2: if (next_character) state_d = S_M1_OUT3;
        S_M1_OUT3: if (next_character) state_d = S_M1_OUT4;
        S_M1_OUT4: if (next_character) state_d = S_M1_OUT5;
        S_M1_OUT5: if (next_character) state_d = S_IDLE;
    endcase
end

always @(*) begin
    counter_d = 0;
    if (in_valid)         counter_d = counter + 1;
    if (state != S_IDLE)  counter_d = counter + 1;
    if (state != state_d) counter_d = 0;
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        state   <= 0;
        counter <= 0;
    end
    else begin
        state   <= state_d;
        counter <= counter_d;
    end
end

//
// Input
//

always @(*) begin
    for (i = 0; i < 8; i = i + 1) weights_d[i] = weights[i];
    if (in_valid) begin
        if ((state == S_M0_OUT1 || state == S_M1_OUT1) && counter == 0) begin
            weights_d[0] = in_weight;
        end
        else begin
            for (i = 1; i < 7; i = i + 1) weights_d[i + 1] = weights[i];
            weights_d[1] = in_weight;
        end
    end

end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 8; i = i + 1) weights[i] <= 0;
    end
    else begin
        for (i = 0; i < 8; i = i + 1) weights[i] <= weights_d[i];
    end
end

//
// Submodules
//

always @(*) begin
    for (i = 0; i < 7; i = i + 1) begin
        loaded_weights_d[i + 1] = weights[i + 1];
    end
    if ((state == S_M0_OUT1 || state == S_M1_OUT1) && counter == 0)
        loaded_weights_d[0] = in_weight;
    else
        loaded_weights_d[0] = weights[0];

    if (!next_character) begin
        case (state)
            S_M0_OUT1: loaded_weights_d[3][3] = 1;
            S_M0_OUT2: loaded_weights_d[2][3] = 1;
            S_M0_OUT3: loaded_weights_d[1][3] = 1;
            S_M0_OUT4: loaded_weights_d[0][3] = 1;
            S_M0_OUT5: loaded_weights_d[4][3] = 1;

            S_M1_OUT1: loaded_weights_d[3][3] = 1;
            S_M1_OUT2: loaded_weights_d[5][3] = 1;
            S_M1_OUT3: loaded_weights_d[2][3] = 1;
            S_M1_OUT4: loaded_weights_d[7][3] = 1;
            S_M1_OUT5: loaded_weights_d[6][3] = 1;
        endcase
    end
    else begin
        case (state)
            S_M0_OUT2: loaded_weights_d[1][3] = 1;
            S_M0_OUT3: loaded_weights_d[0][3] = 1;
            S_M0_OUT4: loaded_weights_d[4][3] = 1;

            S_M1_OUT2: loaded_weights_d[2][3] = 1;
            S_M1_OUT3: loaded_weights_d[7][3] = 1;
            S_M1_OUT4: loaded_weights_d[6][3] = 1;
        endcase
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 8; i = i + 1) loaded_weights[i] <= 0;
    end
    else begin
        for (i = 0; i < 8; i = i + 1) loaded_weights[i] <= loaded_weights_d[i];
    end
end


// Stage 1
wire [27:0] OUT_character;

always @(*) begin
    for (i = 0; i < 7; i = i + 1) begin
        IN_character[4 * i +: 4] = loaded_weights[i + 1];
        IN_weight[5 * i +: 5]    = loaded_weights[i + 1][2:0];
    end
end

SORT_IP #(.IP_WIDTH(7)) u_SORT_IP(
    .IN_character  (IN_character  ),
    .IN_weight     (IN_weight     ),
    .OUT_character (OUT_character )
);

always @(*) begin
    for (i = 0; i < 7; i = i + 1) begin
        list_0[6 - i] = OUT_character[4 * i +: 4];
    end
    list_0[7] = loaded_weights[0];
end

Insert_Merge_Layer #(.SIZE(8), .WIDTH(3)) u_Insert_Merge_Layer_0(
    .in_list   (list_0         ),
    .out_list  (list_1         ),
    .in_bias   (3'b0           ),
    .out_bias  (bias[0][2:0]   ),
    .merge_bit (merge_bits[6]  )
);

// Stage 2
assign bias[0][3] = 0;
Insert_Merge_Layer #(.SIZE(7), .WIDTH(3)) u_Insert_Merge_Layer_1(
    .in_list   (list_1         ),
    .out_list  (list_2         ),
    .in_bias   (bias[0][2:0]   ),
    .out_bias  (bias[1][2:0]   ),
    .merge_bit (merge_bits[5]  )
);

assign bias[1][3] = 0;
Insert_Merge_Layer #(.SIZE(6), .WIDTH(3)) u_Insert_Merge_Layer_2(
    .in_list   (list_2         ),
    .out_list  (list_3         ),
    .in_bias   (bias[1][2:0]   ),
    .out_bias  (bias[2][2:0]   ),
    .merge_bit (merge_bits[4]  )
);

assign bias[2][3] = 0;
Insert_Merge_Layer #(.SIZE(5), .WIDTH(3)) u_Insert_Merge_Layer_3(
    .in_list   (list_3         ),
    .out_list  (list_4         ),
    .in_bias   (bias[2][2:0]   ),
    .out_bias  (bias[3][2:0]   ),
    .merge_bit (merge_bits[3]  )
);

always @(*) begin
    for (i = 0; i < 4; i = i + 1) 
        list_4_ext[i] = {list_4[i][3], 1'b0, list_4[i][2:0]};
end

assign bias[3][3] = 0;
Insert_Merge_Layer #(.SIZE(4), .WIDTH(4)) u_Insert_Merge_Layer_4(
    .in_list   (list_4_ext    ),
    .out_list  (list_5        ),
    .in_bias   (bias[3]       ),
    .out_bias  (bias[4]       ),
    .merge_bit (merge_bits[2] )
);
Insert_Merge_Layer #(.SIZE(3), .WIDTH(4)) u_Insert_Merge_Layer_5(
    .in_list   (list_5         ),
    .out_list  (list_6         ),
    .in_bias   (bias[4]        ),
    .out_bias  (bias[5]        ),
    .merge_bit (merge_bits[1]  )
);

assign merge_bits[0][1] = 1;
assign merge_bits[0][0] = (list_6[0][3:0] < list_6[1][3:0]) ? list_6[0][4] : list_6[1][4];


wire [23:0] sort_merge_in_data = {2'b0, merge_bits[1], 2'b0, merge_bits[2], 2'b0, merge_bits[3],
        2'b0, merge_bits[4], 2'b0, merge_bits[5], 2'b0, merge_bits[6]};

wire [29:0] sort_merge_in_key  = {4'b0, merge_bits[1][1], 4'b0, merge_bits[2][1], 4'b0, merge_bits[3][1],
        4'b0, merge_bits[4][1], 4'b0, merge_bits[5][1], 4'b0, merge_bits[6][1]};

wire [23:0] sort_merge_out_data;

SORT_IP #(.IP_WIDTH(6)) u_SORT_IP_merge_bits(
    .IN_character  (sort_merge_in_data  ),
    .IN_weight     (sort_merge_in_key   ),
    .OUT_character (sort_merge_out_data )
);

assign q_out_code_valids = {sort_merge_out_data[1], sort_merge_out_data[5], sort_merge_out_data[9],
        sort_merge_out_data[13], sort_merge_out_data[17], sort_merge_out_data[21], merge_bits[0][1]};

assign q_out_codes = {sort_merge_out_data[0], sort_merge_out_data[4], sort_merge_out_data[8],
        sort_merge_out_data[12], sort_merge_out_data[16], sort_merge_out_data[20], merge_bits[0][0]};

//
// Output Queue
//

always @(*) begin
    q_out_valid = 0;
    if (q_out_count <= 1) begin
        case (state)
            S_M0_OUT2, S_M0_OUT3, S_M0_OUT4, S_M0_OUT5,
            S_M1_OUT2, S_M1_OUT3, S_M1_OUT4, S_M1_OUT5: begin
                q_out_valid = 1;
            end
        endcase
    end
end

always @(*) begin
    q_out_count_d = q_out_count;
    q_out_queue_d = q_out_queue;
    out_valid_d = 0;
    out_code_d  = 0;
    if (q_out_valid) begin
        q_out_count_d = q_out_code_valids[0] + q_out_code_valids[1] + q_out_code_valids[2] +
                        q_out_code_valids[3] + q_out_code_valids[4] + q_out_code_valids[5] +
                        q_out_code_valids[6];
        q_out_queue_d = q_out_codes[6:1];
        out_valid_d = 1;
        out_code_d  = q_out_codes[0];
    end
    else if (q_out_count > 1) begin
        q_out_count_d = q_out_count - 1;
        q_out_queue_d = {1'b0, q_out_queue[5:1]};
        out_valid_d = 1;
        out_code_d  = q_out_queue[0];
    end
    else begin
        q_out_count_d = 0;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        q_out_count <= 0;
        q_out_queue <= 0;

        out_valid <= 0;
        out_code  <= 0;
    end
    else begin
        q_out_count <= q_out_count_d;
        q_out_queue <= q_out_queue_d;

        out_valid <= out_valid_d;
        out_code  <= out_code_d;
    end
end


endmodule

module Insert_Merge_Layer #(parameter SIZE  = 7,
                            parameter WIDTH = 3) (
    input   [WIDTH:0] in_list [SIZE-1:0],
    input [WIDTH-1:0] in_bias,

    output reg   [WIDTH:0] out_list [SIZE-2:0],
    output reg [WIDTH-1:0] out_bias,
    output reg       [1:0] merge_bit
);


integer i;
reg [SIZE-2:0] cmp;
reg  [WIDTH:0] inserted_list [SIZE-1:0];

wire [WIDTH:0] insert = in_list[SIZE-1];

always @(*) begin
    for (i = 0; i < SIZE-1; i = i + 1) begin
        cmp[i] = (in_list[i][WIDTH-1:0] < insert[WIDTH-1:0]);
    end

    // Insertion
    inserted_list[0] = cmp[0]? insert : in_list[0];
    for (i = 1; i < SIZE-1; i = i + 1) begin
        inserted_list[i] = in_list[i];
        case({cmp[i - 1], cmp[i]})
            2'b01: inserted_list[i] = insert;
            2'b11: inserted_list[i] = in_list[i - 1];
        endcase
    end
    inserted_list[SIZE-1] = cmp[SIZE-2]? in_list[SIZE-2] : insert;

    // Output
    for (i = 0; i < SIZE-2; i = i + 1) begin
        out_list[i][WIDTH]     = inserted_list[i][WIDTH];
        out_list[i][WIDTH-1:0] = inserted_list[i][WIDTH-1:0] - inserted_list[SIZE-2][WIDTH-1:0];
    end
    out_list[SIZE-2][WIDTH]     = inserted_list[SIZE-2][WIDTH] || inserted_list[SIZE-1][WIDTH];
    out_list[SIZE-2][WIDTH-1:0] = inserted_list[SIZE-1][WIDTH-1:0] + in_bias;

    out_bias = inserted_list[SIZE-2][WIDTH-1:0] + in_bias;

    merge_bit = {out_list[SIZE-2][WIDTH], inserted_list[SIZE-1][WIDTH]};
end

endmodule
