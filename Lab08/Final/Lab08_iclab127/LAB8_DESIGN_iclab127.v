// synopsys translate_off
`ifdef RTL
	`include "GATED_OR.v"
`else
	`include "Netlist/GATED_OR_SYN.v"
`endif
// synopsys translate_on

module LAB8_DESIGN(
    // input signals
    clk,
    rst_n,
	
    in_valid,
	in_data,

	cg_en,
	  
    // output signals
	out_valid,	
	out_data
);

input              clk;
input              rst_n;

input              in_valid;
input       [7:0]  in_data;

input              cg_en;

output reg         out_valid;
output reg  [11:0]  out_data;

//==================================================================
// parameter & integer
//==================================================================

integer i, j;
genvar gi, gj;

//==================================================================
// reg & wire
//==================================================================

// Enable signals
reg en_control, en_control_d;

wire en_in_mode;
reg  en_in_data, en_in_data_d;

reg       en_counter, en_counter_d;
reg       en_main;
reg       en_feed;
reg       en_vice;
reg [3:0] en_side; // F1, H1, F2, H2

reg       en_mux_f, en_mux_f_d;
reg       en_mux_s, en_mux_s_d; // for main only
reg [3:0] en_op, en_op_d;

reg en_output, en_output_d;

reg [15:0] en_matrix_in;

// Counter
reg  [6:0] counter, counter_d;
wire [6:0] mux_f_counter;
wire [6:0] mux_s_counter;

// Mode
reg mode, mode_d;

// Input
reg [7:0] in_data_buf, in_data_buf_d;

// Main matrix
reg [11:0] mat_main   [15:0];
reg [11:0] mat_main_d [15:0];
reg  [7:0] mat_vice   [15:0];
reg  [7:0] mat_vice_d [15:0];

reg [3:0] mat_side   [3:0] [15:0];
reg [3:0] mat_side_d [3:0] [15:0];

// Mux
reg [4:0] mux_index;
reg [4:0] mux_main_index;

reg [11:0] main_col [3:0];
reg [11:0] main_select;
reg  [7:0] vice_col [3:0];
reg  [7:0] vice_select;

// Op
reg [11:0] op_A   [3:0];
reg [11:0] op_A_d [3:0];
reg  [3:0] op_F   [3:0];
reg  [3:0] op_F_d [3:0];
reg  [3:0] op_H   [3:0];
reg  [3:0] op_H_d [3:0];
reg  [7:0] op_B;
reg  [7:0] op_B_d;

reg [3:0] mult_smol, mult_smol_d;
reg [7:0] mult_thic, mult_thic_d;
reg [7:0] mult_hold, mult_hold_d;

reg [3:0] div_smol, div_smol_d;
reg [7:0] div_thic, div_thic_d;

reg [11:0] op_out, op_out_d;

// Output
reg        out_valid_d;
reg [11:0] out_data_d;

//==================================================================
// Sleep signals & clk gated signals
//==================================================================

// Control & Counter
wire sleep_control = (cg_en && !en_control);
wire clk_gated_control;
GATED_OR GATED_CONTROL (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_control), .CLOCK_GATED(clk_gated_control));

wire sleep_counter = (cg_en && !en_counter);
wire clk_gated_counter;
GATED_OR GATED_counter (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_counter), .CLOCK_GATED(clk_gated_counter));

// In mode
wire sleep_mode = (cg_en && !en_in_mode);
wire clk_gated_in_mode;
GATED_OR GATED_in_mode (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_mode), .CLOCK_GATED(clk_gated_in_mode));

// In data
wire sleep_in_data = (cg_en && !en_in_data);
wire clk_gated_in_data;
GATED_OR GATED_in_data (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_in_data), .CLOCK_GATED(clk_gated_in_data));

// Matrices
wire [15:0] sleep_main;
wire [15:0] sleep_vice;
wire [15:0] sleep_side [3:0];

wire [15:0] clk_gated_main;
wire [15:0] clk_gated_vice;
wire [15:0] clk_gated_side [3:0];

generate
    for (gi = 0; gi < 16; gi = gi + 1) begin : SLEEP_MAT
		assign sleep_main[gi] = cg_en && !((en_main && en_matrix_in[gi]) || (en_feed && ((counter[3:0] + 1) % 16 == gi)));
        assign sleep_vice[gi] = cg_en && !(en_vice && en_matrix_in[gi]);
        
        for (gj = 0; gj < 4; gj = gj + 1) begin : MAT_SIDES
            assign sleep_side[gj][gi] = cg_en && !(en_side[gj] && en_matrix_in[gi]);
        end
    end
endgenerate

GATED_OR GATED_main   [15:0] (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_main), .CLOCK_GATED(clk_gated_main));
GATED_OR GATED_vice   [15:0] (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_vice), .CLOCK_GATED(clk_gated_vice));
GATED_OR GATED_side_0 [15:0] (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_side[0]), .CLOCK_GATED(clk_gated_side[0]));
GATED_OR GATED_side_1 [15:0] (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_side[1]), .CLOCK_GATED(clk_gated_side[1]));
GATED_OR GATED_side_2 [15:0] (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_side[2]), .CLOCK_GATED(clk_gated_side[2]));
GATED_OR GATED_side_3 [15:0] (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_side[3]), .CLOCK_GATED(clk_gated_side[3]));

// OP
wire sleep_op_in   = cg_en && !en_op[0];
wire sleep_op_mult = cg_en && !(en_op[1] && !mode);
wire sleep_op_div  = cg_en && !(en_op[1] && mode);
wire sleep_op_out  = cg_en && !en_op[2];

wire [12:0] clk_gated_op_in;
wire  [2:0] clk_gated_op_mult;
wire  [1:0] clk_gated_op_div;
wire        clk_gated_op_out;

GATED_OR GATED_OP_IN   [12:0] (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_op_in),   .CLOCK_GATED(clk_gated_op_in));
GATED_OR GATED_OP_MULT  [2:0] (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_op_mult), .CLOCK_GATED(clk_gated_op_mult));
GATED_OR GATED_OP_DIV   [1:0] (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_op_div),  .CLOCK_GATED(clk_gated_op_div));
GATED_OR GATED_OP_OUT         (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_op_out),  .CLOCK_GATED(clk_gated_op_out));

// Output
wire sleep_output = (cg_en && !en_output);
wire clk_gated_output;
GATED_OR GATED_out_valid (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_output), .CLOCK_GATED(clk_gated_output));


//==================================================================
// design
//==================================================================

// Enable signals
assign en_in_mode = !en_control;

always @(*) begin
    // always on
    en_control_d = en_control;
    if (in_valid)       en_control_d = 1;
    if (counter == 127) en_control_d = 0;
    
    en_in_data_d = in_valid;

    // Combs    
    for (i = 0; i < 16; i = i + 1) en_matrix_in[i] = (counter[3:0] == i);


    if (mode == 0) begin
        en_main = en_counter && (counter[6:4] == 1);
        en_vice = en_counter && (counter[6:4] == 0);
    end
    else begin
        en_main = en_counter && (counter[6:4] == 0);
        en_vice = en_counter && (counter[6:4] == 1);
    end
    
    if (mode == 0) begin
        en_feed = (79 <= counter) && (counter < 95);
    end
    else begin
        en_feed = (95 <= counter) && (counter < 111);
    end
    
    en_side[0] = (counter[6:4] == 2);
    en_side[1] = (counter[6:4] == 3);
    en_side[2] = (counter[6:4] == 4);
    en_side[3] = (counter[6:4] == 5);
    
    // controls
    en_counter_d = en_counter;
    en_mux_f_d   = en_mux_f;
    en_mux_s_d   = en_mux_s;
    en_op_d      = en_op;
    en_output_d  = en_output;


    if (en_control) begin
        en_counter_d = (counter != 127);
        
        if (mode == 0) begin
            en_mux_f_d = (75 <= counter) && (counter < 107);
        end
        else begin
            en_mux_f_d = (91 <= counter) && (counter < 123);
        end
        
        en_mux_s_d = (mode == 0) && (110 <= counter) && (counter < 126);

        en_op_d[0] = en_mux_f_d;
        en_op_d[1] = en_op[0];
        en_op_d[2] = en_op[1];
        en_op_d[3] = en_op[2];

        en_output_d = (94 <= counter) && (counter < 127);
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        en_in_data <= 0;
        en_control <= 0;
    end
    else begin
        en_in_data <= en_in_data_d;
        en_control <= en_control_d;
    end
end

always @(posedge clk_gated_control, negedge rst_n) begin
    if (!rst_n) begin
        en_counter <= 0;
        en_mux_f   <= 0;
        en_mux_s   <= 0;
        en_op      <= 0;
        en_output  <= 0;
    end
    else begin
        en_counter <= en_counter_d;
        en_mux_f   <= en_mux_f_d;
        en_mux_s   <= en_mux_s_d;
        en_op      <= en_op_d;
        en_output  <= en_output_d;
    end
end

// Counter

always @(*) begin
    counter_d = counter;
    if (en_counter) begin
        if (en_in_data || counter != 0)
            counter_d = counter + 1;
    end
end

always @(posedge clk_gated_counter, negedge rst_n) begin
	if (!rst_n) begin
		counter <= 0;
	end
	else begin
		counter <= counter_d;
	end
end

// Mode
always @(*) begin
    mode_d = mode;
    if (en_in_mode && in_valid) begin
        mode_d = in_data[0];
    end
end

always @(posedge clk_gated_in_mode, negedge rst_n) begin
	if (!rst_n) begin
		mode <= 0;
	end
	else begin
		mode <= mode_d;
	end
end

// Input
always @(*) begin
    in_data_buf_d = 0;
    if (en_in_data && in_valid) begin
        in_data_buf_d = in_data;
    end
end

always @(posedge clk_gated_in_data, negedge rst_n) begin
	if (!rst_n) begin
		in_data_buf <= 0;
	end
	else begin
		in_data_buf <= in_data_buf_d;
	end
end

// Matrices
always @(*) begin
    for (i = 0; i < 16; i = i + 1) mat_main_d[i] = mat_main[i];
    for (i = 0; i < 16; i = i + 1) mat_vice_d[i] = mat_vice[i];
    
    for (i = 0; i < 16; i = i + 1) mat_side_d[0][i] = mat_side[0][i];
    for (i = 0; i < 16; i = i + 1) mat_side_d[1][i] = mat_side[1][i];
    for (i = 0; i < 16; i = i + 1) mat_side_d[2][i] = mat_side[2][i];
    for (i = 0; i < 16; i = i + 1) mat_side_d[3][i] = mat_side[3][i];

    if (cg_en || en_main) mat_main_d[counter[3:0]] = in_data_buf;
    if (cg_en || en_feed) mat_main_d[counter[3:0] + 1'b1] = op_out;
    
    if (cg_en || en_vice)    mat_vice_d[counter[3:0]] = in_data_buf;
    if (cg_en || en_side[0]) mat_side_d[0][counter[3:0]] = in_data_buf;
    if (cg_en || en_side[1]) mat_side_d[1][counter[3:0]] = in_data_buf;
    if (cg_en || en_side[2]) mat_side_d[2][counter[3:0]] = in_data_buf;
    if (cg_en || en_side[3]) mat_side_d[3][counter[3:0]] = in_data_buf;
end

generate
	for (gi = 0; gi < 16; gi = gi + 1) begin : SEQ_MAT
		always @(posedge clk_gated_main[gi], negedge rst_n) begin
			if (!rst_n) begin
				mat_main[gi] <= 0;
			end
			else begin
				mat_main[gi] <= mat_main_d[gi];
			end
		end
		always @(posedge clk_gated_vice[gi], negedge rst_n) begin
			if (!rst_n) begin
				mat_vice[gi] <= 0;
			end
			else begin
				mat_vice[gi] <= mat_vice_d[gi];
			end
		end		
		for (gj = 0; gj < 4; gj = gj + 1) begin : MAT_SIDES
			always @(posedge clk_gated_side[gj][gi], negedge rst_n) begin
				if (!rst_n) begin
					mat_side[gj][gi] <= 0;
				end
				else begin
					mat_side[gj][gi] <= mat_side_d[gj][gi];
				end
			end
		end
		
	end
endgenerate

// Mux
assign mux_f_counter = (mode == 0)? (counter - 76) : (counter - 92);
assign mux_s_counter = (counter - 111);

always @(*) begin
    mux_index = 0;
    if (en_mux_f) mux_index = mux_f_counter[4:0];

    mux_main_index = 0;
    if (en_mux_f)      mux_main_index = mux_f_counter[4:0];
    else if (en_mux_s) mux_main_index = mux_s_counter[4:0];

    for (i = 0; i < 4; i = i + 1) begin
        main_col[i] = mat_main[4 * i + mux_main_index[1:0]];
        vice_col[i] = mat_vice[4 * i + mux_index[1:0]];
    end

    main_select = main_col[mux_main_index[3:2]];
    vice_select = vice_col[mux_index[3:2]];
end

//
// Op s0
//
always @(*) begin
    for (i = 0; i < 4; i = i + 1) op_A_d[i] = op_A[i];
    for (i = 0; i < 4; i = i + 1) op_F_d[i] = op_F[i];
    for (i = 0; i < 4; i = i + 1) op_H_d[i] = op_H[i];
    op_B_d = op_B;
    
    if (en_op[0]) begin
        for (i = 0; i < 4; i = i + 1) begin
            op_A_d[i] = (mux_index[4] == 0)? vice_col[i] : main_col[i];
            
            op_F_d[i] = (mux_index[4] == mode)?
                    mat_side[0][4 * mux_index[3:2] + i] :
                    mat_side[2][4 * mux_index[3:2] + i];
                
            op_H_d[i] = (mux_index[4] == mode)?
                    mat_side[1][4 * mux_index[3:2] + i] :
                    mat_side[3][4 * mux_index[3:2] + i];
        end
        op_B_d = (mux_index[4] == 0)? main_select : vice_select;
    end
end

generate
    for (gi = 0; gi < 13; gi = gi + 1) begin : SEQ_OP_IN
        if (gi < 4) begin
            always @(posedge clk_gated_op_in[gi], negedge rst_n) begin
                if (!rst_n) begin
                    op_A[gi] <= 0;
                end
                else begin
                    op_A[gi] <= op_A_d[gi];
                end
            end
        end
        else if (gi < 8) begin
            always @(posedge clk_gated_op_in[gi], negedge rst_n) begin
                if (!rst_n) begin
                    op_F[gi - 4] <= 0;
                end
                else begin
                    op_F[gi - 4] <= op_F_d[gi - 4];
                end
            end
        end
        else if (gi < 12) begin
            always @(posedge clk_gated_op_in[gi], negedge rst_n) begin
                if (!rst_n) begin
                    op_H[gi - 8] <= 0;
                end
                else begin
                    op_H[gi - 8] <= op_H_d[gi - 8];
                end
            end
        end
        else if (gi < 13) begin
            always @(posedge clk_gated_op_in[gi], negedge rst_n) begin
                if (!rst_n) begin
                    op_B <= 0;
                end
                else begin
                    op_B <= op_B_d;
                end
            end
        end
    end
endgenerate

//
// Op s1
//
wire [3:0] smol = ((op_A[0] % 15) * op_F[0] +
                   (op_A[1] % 15) * op_F[1] +
                   (op_A[2] % 15) * op_F[2] +
                   (op_A[3] % 15) * op_F[3]) % 15 + 1;

wire [7:0] thic = ((op_A[0] % 256) * (op_H[0]) + 
                   (op_A[1] % 256) * (op_H[1]) + 
                   (op_A[2] % 256) * (op_H[2]) + 
                   (op_A[3] % 256) * (op_H[3])) % 256;

always @(*) begin
    mult_smol_d = mult_smol;
    mult_thic_d = mult_thic;
    mult_hold_d = mult_hold;

    if (en_op[1]) begin
        if (mode == 0) begin
            mult_smol_d = smol;
            mult_thic_d = thic;
            mult_hold_d = op_B;
        end
    end

    div_smol_d = div_smol;
    div_thic_d = div_thic;

    if (en_op[1]) begin
        if (mode == 1) begin
            div_smol_d = smol;
            div_thic_d = thic ^ op_B;
        end
    end
end

always @(posedge clk_gated_op_mult[0], negedge rst_n) begin
	if (!rst_n) begin
		mult_smol <= 0;
	end
	else begin
		mult_smol <= mult_smol_d;
	end
end

always @(posedge clk_gated_op_mult[1], negedge rst_n) begin
	if (!rst_n) begin
		mult_thic <= 0;
	end
	else begin
		mult_thic <= mult_thic_d;
	end
end

always @(posedge clk_gated_op_mult[2], negedge rst_n) begin
	if (!rst_n) begin
		mult_hold <= 0;
	end
	else begin
		mult_hold <= mult_hold_d;
	end
end

always @(posedge clk_gated_op_div[0], negedge rst_n) begin
	if (!rst_n) begin
		div_smol <= 0;
	end
	else begin
		div_smol <= div_smol_d;
	end
end

always @(posedge clk_gated_op_div[1], negedge rst_n) begin
	if (!rst_n) begin
		div_thic <= 0;
	end
	else begin
		div_thic <= div_thic_d;
	end
end

//
// Op s2
//

always @(*) begin
    op_out_d = op_out;

    if (en_op[2]) begin
        if (mode == 0) begin
            op_out_d = (mult_smol * mult_hold) ^ mult_thic;
        end
        else begin
            op_out_d = div_thic / div_smol;
        end
    end
end

always @(posedge clk_gated_op_out, negedge rst_n) begin
	if (!rst_n) begin
		op_out <= 0;
	end
	else begin
		op_out <= op_out_d;
	end
end

//
// Output
//
always @(*) begin
    out_valid_d = out_valid;
    out_data_d  = out_data;
    if (en_output) begin
        if (counter == 127) begin
            out_valid_d = 0;
            out_data_d  = 0;
        end
        else begin
            out_valid_d = 1;
            if (mode == 0 && 111 <= counter) begin
                out_data_d = main_select;
            end
            else begin
                out_data_d = op_out;
            end
        end
    end
end

always @(posedge clk_gated_output, negedge rst_n) begin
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
