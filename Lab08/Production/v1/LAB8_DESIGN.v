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
reg [1:0] en_op, en_op_d;

reg en_output, en_output_d;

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
            en_feed_d = (78 <= counter) && (counter < 94);
        end
        else begin
            en_feed_d = (94 <= counter) && (counter < 110);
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

wire [8:0] clk_gated_control;
GATED_OR GATED_CONTROL [8:0] (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL((cg_en && !en_control)), .CLOCK_GATED(clk_gated_control));

always @(posedge clk_gated_control[0], negedge rst_n) en_counter <= (!rst_n)? 0 : en_counter_d;
always @(posedge clk_gated_control[1], negedge rst_n) en_main    <= (!rst_n)? 0 : en_main_d;
always @(posedge clk_gated_control[2], negedge rst_n) en_feed    <= (!rst_n)? 0 : en_feed_d;
always @(posedge clk_gated_control[3], negedge rst_n) en_vice    <= (!rst_n)? 0 : en_vice_d;
always @(posedge clk_gated_control[4], negedge rst_n) en_side    <= (!rst_n)? 0 : en_side_d;
always @(posedge clk_gated_control[5], negedge rst_n) en_mux_f   <= (!rst_n)? 0 : en_mux_f_d;
always @(posedge clk_gated_control[6], negedge rst_n) en_mux_s   <= (!rst_n)? 0 : en_mux_s_d;
always @(posedge clk_gated_control[7], negedge rst_n) en_op      <= (!rst_n)? 0 : en_op_d;
always @(posedge clk_gated_control[8], negedge rst_n) en_output  <= (!rst_n)? 0 : en_output_d;


// Counter
assign mux_f_counter = (mode == 0)? (counter - 77) : (counter - 93);
assign feed_counter  = (mode == 0)? (counter - 79) : (counter - 95);
assign mux_s_counter = (counter - 111);

always @(*) begin
    counter_d = counter;
    if (en_counter) begin
        if (en_in_data || counter != 0)
            counter_d = counter + 1;
    end
end

generate
	for (gi = 0; gi < 7; gi = gi + 1) begin : CLK_GATED_COUNTER
		wire clk_gated;
		GATED_OR GATED_out (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL((cg_en && !en_counter)), .CLOCK_GATED(clk_gated));

		always @(posedge clk_gated, negedge rst_n) begin
			if (!rst_n) begin
				counter[gi] <= 0;
			end
			else begin
				counter[gi] <= counter_d[gi];
			end
		end
	end
endgenerate


// Mode
always @(*) begin
    mode_d = mode;
    if (in_valid && en_in_mode) mode_d = in_data[0];
end

wire clk_gated_mode;
GATED_OR GATED_mode (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL((cg_en && !en_in_mode)), .CLOCK_GATED(clk_gated_mode));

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

generate
	for (gi = 0; gi < 8; gi = gi + 1) begin : CLK_GATED_IN_BUF
		wire clk_gated;
		GATED_OR GATED_out (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL((cg_en && !en_in_data)), .CLOCK_GATED(clk_gated));

		always @(posedge clk_gated, negedge rst_n) begin
			if (!rst_n) begin
				in_data_buf[gi] <= 0;
			end
			else begin
				in_data_buf[gi] <= in_data_buf_d[gi];
			end
		end
	end
endgenerate


// Matrices
always @(*) begin
    for (i = 0; i < 16; i = i + 1) mat_main_d[i] = mat_main[i];
    for (i = 0; i < 16; i = i + 1) mat_vice_d[i] = mat_vice[i];
    
    for (i = 0; i < 16; i = i + 1) mat_side_d[0][i] = mat_side[0][i];
    for (i = 0; i < 16; i = i + 1) mat_side_d[1][i] = mat_side[1][i];
    for (i = 0; i < 16; i = i + 1) mat_side_d[2][i] = mat_side[2][i];
    for (i = 0; i < 16; i = i + 1) mat_side_d[3][i] = mat_side[3][i];

    if (en_main) mat_main_d[counter[3:0]] = in_data_buf;
    if (en_feed) mat_main_d[feed_counter] = op_out;
    
    if (en_vice)    mat_vice_d[counter[3:0]] = in_data_buf;
    if (en_side[0]) mat_side_d[0][counter[3:0]] = in_data_buf;
    if (en_side[1]) mat_side_d[1][counter[3:0]] = in_data_buf;
    if (en_side[2]) mat_side_d[2][counter[3:0]] = in_data_buf;
    if (en_side[3]) mat_side_d[3][counter[3:0]] = in_data_buf;
end

generate
	for (gi = 0; gi < 16; gi = gi + 1) begin : CLK_GATED_MATRIX
		for (gj = 0; gj < 12; gj = gj + 1) begin : MAT_MAIN
			wire clk_gated;
			GATED_OR GATED_out (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL((cg_en && !(en_main || en_feed))), .CLOCK_GATED(clk_gated));

			always @(posedge clk_gated, negedge rst_n) begin
				if (!rst_n) begin
					mat_main[gi][gj] <= 0;
				end
				else begin
					mat_main[gi][gj] <= mat_main_d[gi][gj];
				end
			end
		end
		
		for (gj = 0; gj < 8; gj = gj + 1) begin : MAT_VICE
			wire clk_gated;
			GATED_OR GATED_out (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL((cg_en && !en_vice)), .CLOCK_GATED(clk_gated));

			always @(posedge clk_gated, negedge rst_n) begin
				if (!rst_n) begin
					mat_vice[gi][gj] <= 0;
				end
				else begin
					mat_vice[gi][gj] <= mat_vice_d[gi][gj];
				end
			end
		end
		for (gk = 0; gk < 4; gk = gk + 1) begin : MAT_SIDES
			for (gj = 0; gj < 4; gj = gj + 1) begin : VECTOR
				wire clk_gated;
				GATED_OR GATED_out (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL((cg_en && !en_side[gk])), .CLOCK_GATED(clk_gated));

				always @(posedge clk_gated, negedge rst_n) begin
					if (!rst_n) begin
						mat_side[gk][gi][gj] <= 0;
					end
					else begin
						mat_side[gk][gi][gj] <= mat_side_d[gk][gi][gj];
					end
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
end

generate
	for (gi = 0; gi < 4; gi = gi + 1) begin : CLK_GATED_SMOL
		wire clk_gated;
		GATED_OR GATED_out (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL((cg_en && !en_op[0])), .CLOCK_GATED(clk_gated));

		always @(posedge clk_gated, negedge rst_n) begin
			if (!rst_n) begin
				smol[gi] <= 0;
			end
			else begin
				smol[gi] <= smol_d[gi];
			end
		end
	end
	
	for (gi = 0; gi < 8; gi = gi + 1) begin : CLK_GATED_THIC
		wire clk_gated;
		GATED_OR GATED_out (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL((cg_en && !en_op[0])), .CLOCK_GATED(clk_gated));

		always @(posedge clk_gated, negedge rst_n) begin
			if (!rst_n) begin
				thic[gi] <= 0;
			end
			else begin
				thic[gi] <= thic_d[gi];
			end
		end
	end
	
	for (gi = 0; gi < 8; gi = gi + 1) begin : CLK_GATED_HOLD
		wire clk_gated;
		GATED_OR GATED_out (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL((cg_en && !en_op[0])), .CLOCK_GATED(clk_gated));

		always @(posedge clk_gated, negedge rst_n) begin
			if (!rst_n) begin
				hold[gi] <= 0;
			end
			else begin
				hold[gi] <= hold_d[gi];
			end
		end
	end
	
	for (gi = 0; gi < 12; gi = gi + 1) begin : CLK_GATED_OP_OUT
		wire clk_gated;
		GATED_OR GATED_out (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL((cg_en && !en_op[1])), .CLOCK_GATED(clk_gated));

		always @(posedge clk_gated, negedge rst_n) begin
			if (!rst_n) begin
				op_out[gi] <= 0;
			end
			else begin
				op_out[gi] <= op_out_d[gi];
			end
		end
	end
endgenerate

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

wire clk_gated_out_valid;
GATED_OR GATED_out_valid (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL((cg_en && !en_output)), .CLOCK_GATED(clk_gated_out_valid));

always @(posedge clk_gated_out_valid, negedge rst_n) begin
	if (!rst_n) begin
		out_valid <= 0;
	end
	else begin
		out_valid <= out_valid_d;
	end
end

generate
	for (gi = 0; gi < 12; gi = gi + 1) begin : CLK_GATED_OUT_DATA
		wire clk_gated;
		GATED_OR GATED_out (.CLOCK(clk), .RST_N(rst_n), .SLEEP_CTRL((cg_en && !en_output)), .CLOCK_GATED(clk_gated));

		always @(posedge clk_gated, negedge rst_n) begin
			if (!rst_n) begin
				out_data[gi] <= 0;
			end
			else begin
				out_data[gi] <= out_data_d[gi];
			end
		end
	end
endgenerate

endmodule