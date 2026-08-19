//###############################################################################################
//***********************************************************************************************
//    File Name   : SORT_IP.v
//    Module Name : SORT_TP
//***********************************************************************************************
//###############################################################################################

module SORT_IP #(parameter IP_WIDTH = 3)(
	//Input signals
	IN_character, IN_weight,
	//Output signalsll
	OUT_character
);

// ======================================================
// Input & Output Declaration
// ======================================================
input [IP_WIDTH*4-1:0]  IN_character;
input [IP_WIDTH*5-1:0]  IN_weight;

output [IP_WIDTH*4-1:0] OUT_character;

reg [8:0] temps [IP_WIDTH:0] [IP_WIDTH-1:0];

// ======================================================
// Design start
// ======================================================

integer i, j;
always @(*) begin
	for (i = 0; i < IP_WIDTH; i = i + 1) begin
		for (j = 0; j < 5; j = j + 1) temps[0][i][4 + j] = IN_weight[5 * i + j];
		for (j = 0; j < 4; j = j + 1) temps[0][i][j]     = IN_character[4 * i + j];
	end
end

genvar gi, gj;
generate
	for (gi = 0; gi < IP_WIDTH; gi = gi + 1) begin : LAYERS
		integer k;
		always @(*) begin
			for (k = 0; k < IP_WIDTH; k = k + 1)
				temps[gi + 1][k] = temps[gi][k];
			
			for (k = (gi % 2); k < IP_WIDTH - 1; k = k + 2) begin
				if (temps[gi][k + 1][8:4] < temps[gi][k][8:4]) begin
					temps[gi + 1][k]     = temps[gi][k + 1];
					temps[gi + 1][k + 1] = temps[gi][k];
				end
			end
		end
	end

	for (gi = 0; gi < IP_WIDTH; gi = gi + 1) begin : OUT_ASSIGNS
		assign OUT_character[4 * gi + 0] = temps[IP_WIDTH][gi][0];
		assign OUT_character[4 * gi + 1] = temps[IP_WIDTH][gi][1];
		assign OUT_character[4 * gi + 2] = temps[IP_WIDTH][gi][2];
		assign OUT_character[4 * gi + 3] = temps[IP_WIDTH][gi][3];
	end
endgenerate

endmodule
