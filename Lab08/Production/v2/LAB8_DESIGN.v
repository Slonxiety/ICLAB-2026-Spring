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
genvar gi, gj, gk;

//==================================================================
// reg & wire
//==================================================================

// Enable signals
reg en_control, en_control_d;

wire en_in_mode;
reg  en_in_data, en_in_data_d;

reg       en_counter, en_counter_d;
reg       en_main, en_main_d;
reg       en_feed, en_feed_d;
reg       en_vice, en_vice_d;
reg [3:0] en_side, en_side_d; // F1, H1, F2, H2

reg       en_mux_f, en_mux_f_d;
reg       en_mux_s, en_mux_s_d; // for main only
reg [2:0] en_op, en_op_d;

reg en_output, en_output_d;

reg [15:0] en_matrix_in;

// Counter
reg  [6:0] counter, counter_d;
wire [6:0] mux_f_counter;
wire [6:0] feed_counter;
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
reg [11:0] op_A [3:0];
reg  [3:0] op_F [3:0];
reg  [3:0] op_H [3:0];
reg  [7:0] op_B;

reg [3:0] smol, smol_d;
reg [7:0] thic, thic_d;
reg [7:0] hold, hold_d;

reg [11:0] op_out, op_out_d;
reg [11:0] op_out_buf, op_out_buf_d;

// Output
reg        out_valid_d;
reg [11:0] out_data_d;

//==================================================================
// design
//==================================================================

// Enable signals
assign en_in_mode = !en_control;

always @(*) begin    
    en_control_d = en_control;
    if (in_valid)       en_control_d = 1;
    if (counter == 127) en_control_d = 0;
    
    en_in_data_d = in_valid;

    en_counter_d = en_counter;
    en_main_d    = en_main;
    en_feed_d    = en_feed;
    en_vice_d    = en_vice;
    en_side_d    = en_side;
    en_mux_f_d   = en_mux_f;
    en_mux_s_d   = en_mux_s;
    en_op_d      = en_op;
    en_output_d  = en_output;

    if (en_control) begin
        en_counter_d = (counter != 127);

        if (mode == 0) begin
            en_main_d = in_valid && (counter_d[6:4] == 1);
            en_vice_d = in_valid && (counter_d[6:4] == 0);
        end
        else begin
            en_main_d = in_valid && (counter_d[6:4] == 0);
            en_vice_d = in_valid && (counter_d[6:4] == 1);
        end

        if (mode == 0) begin
            en_feed_d = (79 <= counter) && (counter < 95);
        end
        else begin
            en_feed_d = (95 <= counter) && (counter < 111);
        end

        en_side_d[0] = in_valid && (counter_d[6:4] == 2);
        en_side_d[1] = in_valid && (counter_d[6:4] == 3);
        en_side_d[2] = in_valid && (counter_d[6:4] == 4);
        en_side_d[3] = in_valid && (counter_d[6:4] == 5);

        
        if (mode == 0) begin
            en_mux_f_d = (76 <= counter) && (counter < 108);
        end
        else begin
            en_mux_f_d = (92 <= counter) && (counter < 124);
        end
        
        en_mux_s_d = (mode == 0) && (110 <= counter) && (counter < 126);

        en_op_d[0] = en_mux_f_d;
        en_op_d[1] = en_op[0];
        en_op_d[2] = en_op[1];

        en_output_d = (94 <= counter) && (counter < 127);

		for (i = 0; i < 16; i = i + 1)
			en_matrix_in[i] = (counter[3:0] == i);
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

wire clk_gated_control;
wire sleep_control = (cg_en && !en_control);
GATED_OR GATED_CONTROL (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_control), .CLOCK_GATED(clk_gated_control));

always @(posedge clk_gated_control, negedge rst_n) begin
    if (!rst_n) begin
        en_counter <= 0;
        en_main    <= 0;
        en_feed    <= 0;
        en_vice    <= 0;
        en_side    <= 0;
        en_mux_f   <= 0;
        en_mux_s   <= 0;
        en_op      <= 0;
        en_output  <= 0;
    end
    else begin
        en_counter <= en_counter_d;
        en_main    <= en_main_d;
        en_feed    <= en_feed_d;
        en_vice    <= en_vice_d;
        en_side    <= en_side_d;
        en_mux_f   <= en_mux_f_d;
        en_mux_s   <= en_mux_s_d;
        en_op      <= en_op_d;
        en_output  <= en_output_d;
    end
end

// Counter
assign mux_f_counter = (mode == 0)? (counter - 77) : (counter - 93);
assign feed_counter  = (mode == 0)? (counter - 80) : (counter - 96);
assign mux_s_counter = (counter - 111);

always @(*) begin
    counter_d = counter;
    if (en_counter) begin
        if (en_in_data || counter != 0)
            counter_d = counter + 1;
    end
end

wire sleep_counter = (cg_en && !en_counter);
wire clk_gated_counter;

GATED_OR GATED_counter (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_counter), .CLOCK_GATED(clk_gated_counter));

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
    if (in_valid && en_in_mode) mode_d = in_data[0];
end

wire clk_gated_mode;
wire sleep_mode = (cg_en && !en_in_mode);
GATED_OR GATED_mode (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_mode), .CLOCK_GATED(clk_gated_mode));

always @(posedge clk_gated_mode, negedge rst_n) begin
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
    if (in_valid && en_in_data) in_data_buf_d = in_data;
end

wire sleep_in_data = (cg_en && !en_in_data);
wire clk_gated_in_buf;
GATED_OR GATED_in_buf (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_in_data), .CLOCK_GATED(clk_gated_in_buf));

always @(posedge clk_gated_in_buf, negedge rst_n) begin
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

    if (en_main) mat_main_d[counter[3:0]] = in_data_buf;
    if (en_feed) mat_main_d[feed_counter] = op_out_buf;
    
    if (en_vice)    mat_vice_d[counter[3:0]] = in_data_buf;
    if (en_side[0]) mat_side_d[0][counter[3:0]] = in_data_buf;
    if (en_side[1]) mat_side_d[1][counter[3:0]] = in_data_buf;
    if (en_side[2]) mat_side_d[2][counter[3:0]] = in_data_buf;
    if (en_side[3]) mat_side_d[3][counter[3:0]] = in_data_buf;
end

generate
	for (gi = 0; gi < 16; gi = gi + 1) begin : CLK_GATED_MATRIX

		wire sleep_main = cg_en && !((en_main || en_feed) && en_matrix_in[gi]);
		wire clk_gated_main;
		GATED_OR GATED_main (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_main), .CLOCK_GATED(clk_gated_main));

		always @(posedge clk_gated_main, negedge rst_n) begin
			if (!rst_n) begin
				mat_main[gi] <= 0;
			end
			else begin
				mat_main[gi] <= mat_main_d[gi];
			end
		end

		wire sleep_vice = cg_en && !(en_vice && en_matrix_in[gi]);
		wire clk_gated_vice;
		GATED_OR GATED_vice (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_vice), .CLOCK_GATED(clk_gated_vice));

		always @(posedge clk_gated_vice, negedge rst_n) begin
			if (!rst_n) begin
				mat_vice[gi] <= 0;
			end
			else begin
				mat_vice[gi] <= mat_vice_d[gi];
			end
		end
		
		
		for (gk = 0; gk < 4; gk = gk + 1) begin : MAT_SIDES
			wire sleep_side = cg_en && !(en_side[gk] && en_matrix_in[gi]);
			wire clk_gated_side;
			GATED_OR GATED_out (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_side), .CLOCK_GATED(clk_gated_side));

			always @(posedge clk_gated_side, negedge rst_n) begin
				if (!rst_n) begin
					mat_side[gk][gi] <= 0;
				end
				else begin
					mat_side[gk][gi] <= mat_side_d[gk][gi];
				end
			end
		end
		
	end
endgenerate

// Mux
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

    for (i = 0; i < 4; i = i + 1) begin
        op_A[i] = (mux_index[4] == 0)? vice_col[i] : main_col[i];
    
        op_F[i] = (mux_index[4] == mode)?
                mat_side[0][4 * mux_index[3:2] + i] :
                mat_side[2][4 * mux_index[3:2] + i];
        
        op_H[i] = (mux_index[4] == mode)?
                mat_side[1][4 * mux_index[3:2] + i] :
                mat_side[3][4 * mux_index[3:2] + i];
    end
    op_B = (mux_index[4] == 0)? main_select : vice_select;
end

// Op
always @(*) begin
    smol_d = smol;
    thic_d = thic;
    hold_d = hold;

    if (en_op[0]) begin
        smol_d = ((op_A[0] % 15) * op_F[0] +
                  (op_A[1] % 15) * op_F[1] +
                  (op_A[2] % 15) * op_F[2] +
                  (op_A[3] % 15) * op_F[3]) % 15 + 1;
        
        thic_d = ((op_A[0] % 256) * (op_H[0]) + 
                  (op_A[1] % 256) * (op_H[1]) + 
                  (op_A[2] % 256) * (op_H[2]) + 
                  (op_A[3] % 256) * (op_H[3])) % 256;
        hold_d = op_B;
    end

    op_out_d = op_out;

    if (en_op[1]) begin
        if (mode == 0) begin
            op_out_d = (smol * hold) ^ thic;
        end
        else begin
            op_out_d = (thic ^ hold) / smol;
        end
    end

	op_out_buf_d = op_out_buf;
	if (en_op[2]) begin
		op_out_buf_d = op_out;
	end
end

wire sleep_op0 = (cg_en && !en_op[0]);
wire sleep_op1 = (cg_en && !en_op[1]);
wire sleep_op2 = (cg_en && !en_op[2]);

wire clk_gated_smol;
GATED_OR GATED_smol (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_op0), .CLOCK_GATED(clk_gated_smol));

always @(posedge clk_gated_smol, negedge rst_n) begin
	if (!rst_n) begin
		smol <= 0;
	end
	else begin
		smol <= smol_d;
	end
end

wire clk_gated_thic;
GATED_OR GATED_thic (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_op0), .CLOCK_GATED(clk_gated_thic));

always @(posedge clk_gated_thic, negedge rst_n) begin
	if (!rst_n) begin
		thic <= 0;
	end
	else begin
		thic <= thic_d;
	end
end

wire clk_gated_hold;
GATED_OR GATED_hold (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_op0), .CLOCK_GATED(clk_gated_hold));

always @(posedge clk_gated_hold, negedge rst_n) begin
	if (!rst_n) begin
		hold <= 0;
	end
	else begin
		hold <= hold_d;
	end
end

wire clk_gated_op_out;
GATED_OR GATED_op_out (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_op1), .CLOCK_GATED(clk_gated_op_out));

always @(posedge clk_gated_op_out, negedge rst_n) begin
	if (!rst_n) begin
		op_out <= 0;
	end
	else begin
		op_out <= op_out_d;
	end
end


wire clk_gated_op_out_buf;
GATED_OR GATED_op_out_buf (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_op2), .CLOCK_GATED(clk_gated_op_out_buf));

always @(posedge clk_gated_op_out_buf, negedge rst_n) begin
	if (!rst_n) begin
		op_out_buf <= 0;
	end
	else begin
		op_out_buf <= op_out_buf_d;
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

wire sleep_output = (cg_en && !en_output);

wire clk_gated_out;
GATED_OR GATED_out_valid (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL(sleep_output), .CLOCK_GATED(clk_gated_out));

always @(posedge clk_gated_out, negedge rst_n) begin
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