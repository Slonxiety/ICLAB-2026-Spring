

module OT_DESIGN(
    // input signals
    clk,
    rst_n,
	
    in_valid_data,
	in_data,
	
    in_valid_cmd,
	in_cmd,    
	
    // output signals
	out_valid,	
	out_data
);

input              clk;
input              rst_n;

input              in_valid_data;
input       [7:0]  in_data;

input              in_valid_cmd;
input      [9:0]  in_cmd;

output reg         out_valid;
output reg  [7:0]  out_data;

//==================================================================
// parameter & integer
//==================================================================
parameter S_IDLE   = 3'd0;
parameter S_AVG    = 3'd1;
parameter S_SUB    = 3'd2;
parameter S_OUT    = 3'd3;
parameter S_SWAP   = 3'd4;
parameter S_SWAP_O = 3'd5;
parameter S_MAXP   = 3'd6;

integer i, j;

//==================================================================
// reg & wire
//==================================================================

reg [15:0] counter, counter_d;


reg [3:0] img_a, img_b;
reg [2:0] state, state_d;

// -----------------------------------------------------
// MEM
// -----------------------------------------------------

// MEM_0: 8-bit width, 4096 depth
wire        mem0_web;
wire [11:0] mem0_addr;
wire  [7:0] mem0_din;
wire  [7:0] mem0_dout;

reg        sram_w, sram_w_d;
reg [11:0] sram_addr, sram_addr_d;
reg  [7:0] sram_din, sram_din_d;

reg  [7:0] sram_dout, sram_dout_prev;


reg [15:0] sum_A, sum_A_d;
reg [15:0] sum_B, sum_B_d;

reg [7:0] out_buffer   [255:0];
reg [7:0] out_buffer_d [255:0];

reg [7:0] maxp_max, maxp_max_d;
reg [7:0] maxp_max_prev, maxp_max_prev_d;

reg       out_valid_d;
reg [7:0] out_data_d;

//==================================================================
// design
//==================================================================

wire reset = out_valid && !out_valid_d;

//
// Input
//
wire [3:0] img_a_d = in_valid_cmd? in_cmd[7:4] : img_a;
wire [3:0] img_b_d = in_valid_cmd? in_cmd[3:0] : img_b;

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        img_a <= 0;
        img_b <= 0;
    end
    else begin
        img_a <= img_a_d;
        img_b <= img_b_d;
    end
end


//+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
/* 
  There are eight SRAMs in your GTE. You should not change the name of those SRAMs.
  TA will check the value in each SRAMs when your GTE is not busy.
  If you change the name of SRAMs below, you must get the fail in this lab.
  
  You should finish SRAM-related signals assignments for each SRAM.
*/
//+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
// SRAM-related signals assignments
assign mem0_addr = sram_addr;
assign mem0_web  = ~sram_w;
assign mem0_din  = sram_din;


// MEM_0, MEM_1, MEM_2, MEM_3, MEM_4, MEM_5, MEM_6, MEM_7 instantiation
SUMA180_4096X8X1BM4 MEM0(
    .A0(mem0_addr[0]), .A1(mem0_addr[1]), .A2(mem0_addr[2]), .A3(mem0_addr[3]), .A4(mem0_addr[4]), .A5(mem0_addr[5]), .A6(mem0_addr[6]), .A7(mem0_addr[7]), 
    .A8(mem0_addr[8]), .A9(mem0_addr[9]), .A10(mem0_addr[10]), .A11(mem0_addr[11]),
    .DO0(mem0_dout[0]), .DO1(mem0_dout[1]), .DO2(mem0_dout[2]), .DO3(mem0_dout[3]), .DO4(mem0_dout[4]), .DO5(mem0_dout[5]), .DO6(mem0_dout[6]), .DO7(mem0_dout[7]),
    .DI0(mem0_din[0]), .DI1(mem0_din[1]), .DI2(mem0_din[2]), .DI3(mem0_din[3]), .DI4(mem0_din[4]), .DI5(mem0_din[5]), .DI6(mem0_din[6]), .DI7(mem0_din[7]),
    .CK(clk), .WEB(mem0_web), .OE(1'b1), .CS(1'b1)
);

// SRAM OPERATION
always @(*) begin
    sram_w_d    = 0;
    sram_addr_d = 0;
    sram_din_d  = 0;

    if (in_valid_data) begin
        sram_w_d    = 1;
        sram_addr_d = counter;
        sram_din_d  = in_data;
    end

    case (state)
        S_AVG, S_SUB: begin
            if (counter < 512) begin
                if (!counter[0]) begin
                    sram_w_d    = 0;
                    sram_addr_d = {img_a, counter[8:1]};
                end
                else begin
                    sram_w_d    = 0;
                    sram_addr_d = {img_b, counter[8:1]};
                end
            end
        end
        S_SWAP: begin
            if (counter < 1024) begin
                // r r r r w w w w
                sram_w_d = counter[2];

                sram_addr_d = (counter[0] ^ counter[2])? 
                        {img_b, counter[9:3], counter[1]} :
                        {img_a, counter[9:3], counter[1]};

                sram_din_d = counter[2]? sram_dout_prev : 0;
            end
        end
        S_SWAP_O: begin
            if (counter < 256) begin
                sram_w_d    = 0;
                sram_addr_d = (sum_A > sum_B)? {img_a, counter[7:0]}:
                                               {img_b, counter[7:0]};
            end // sum_A and sum_B are results of imgb sum and imga sum
        end
        S_MAXP: begin
            if (counter < 256) begin
                sram_w_d    = 0;
                sram_addr_d = {img_a, counter[7:0]};
            end
        end
    endcase
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        sram_w    <= 0;
        sram_addr <= 0;
        sram_din  <= 0;

        sram_dout      <= 0;
        sram_dout_prev <= 0;
    end
    else begin
        sram_w    <= sram_w_d;
        sram_addr <= sram_addr_d;
        sram_din  <= sram_din_d;
        
        sram_dout      <= mem0_dout;
        sram_dout_prev <= sram_dout;
    end
end

//
// Counter
//
wire [15:0] r_counter = counter - 3;

always @(*) begin
    counter_d = counter;
    if (in_valid_data) begin
        if (counter == 4095) counter_d = 0;
        else                 counter_d = counter + 1;
    end

    if (state != S_IDLE) begin
        counter_d = counter + 1;
    end

    if (state != state_d) begin
        counter_d = 0;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        counter <= 0;
    end
    else begin
        counter <= counter_d;
    end
end

//
// State
//
always @(*) begin
    state_d = state;
    case (state)
        S_IDLE: if (in_valid_cmd) begin
            case (in_cmd[9:8])
                2'b00: state_d = S_AVG;
                2'b01: state_d = S_SUB;
                2'b10: state_d = S_SWAP;
                2'b11: state_d = S_MAXP;
            endcase
        end 
        S_AVG, S_SUB: if (r_counter == 511) state_d = S_OUT;
        S_OUT:        if (r_counter == 255) state_d = S_IDLE; 
        S_SWAP:       if (counter == 1023)  state_d = S_SWAP_O;
        S_SWAP_O:     if (r_counter == 255) state_d = S_IDLE;
        S_MAXP:       if (r_counter == 272) state_d = S_IDLE;
    endcase
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        state <= 0;
    end
    else begin
        state <= state_d;
    end
end

//
// Calculation
//
always @(*) begin
    sum_A_d = sum_A;
    sum_B_d = sum_B;
    if (reset) begin
        sum_A_d = 0;
        sum_B_d = 0;
    end

    if (state == S_SWAP) begin
        if (r_counter[2] == 0 && r_counter < 1024) begin
            if (r_counter[0]) sum_A_d = sum_A + sram_dout;
            else              sum_B_d = sum_B + sram_dout;
        end
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        sum_A <= 0;
        sum_B <= 0;
    end
    else begin
        sum_A <= sum_A_d;
        sum_B <= sum_B_d;
    end
end

// Max pooling
always @(*) begin
    maxp_max_d = maxp_max;
    maxp_max_prev_d = maxp_max_prev;

    if (reset) begin
        maxp_max_d = 0;
        maxp_max_prev_d = 0;
    end

    if (state == S_MAXP) begin
        if (r_counter % 16 == 0) begin
            maxp_max_d = sram_dout;
            maxp_max_prev_d = maxp_max;
        end
        else begin
            if (maxp_max < sram_dout) maxp_max_d = sram_dout;
        end
    end

end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        maxp_max <= 0;
        maxp_max_prev <= 0;
    end
    else begin
        maxp_max <= maxp_max_d;
        maxp_max_prev <= maxp_max_prev_d;
    end
end

// output buffers
always @(*) begin
    for (i = 0; i < 256; i = i + 1) out_buffer_d[i] = out_buffer[i];

    if (state == S_AVG) begin
        if (r_counter[0] && r_counter < 512) begin
            for (i = 0; i < 255; i = i + 1) out_buffer_d[i + 1] = out_buffer[i];
            out_buffer_d[0] = (sram_dout + sram_dout_prev) / 2;
        end
    end
    if (state == S_SUB) begin
        if (r_counter[0] && r_counter < 512) begin
            for (i = 0; i < 255; i = i + 1) out_buffer_d[i + 1] = out_buffer[i];
            out_buffer_d[0] = (sram_dout > sram_dout_prev)?
                    (sram_dout - sram_dout_prev) : (sram_dout_prev - sram_dout);
        end
    end
    if (state == S_OUT) begin
        for (i = 0; i < 255; i = i + 1) out_buffer_d[i + 1] = out_buffer[i];
        out_buffer_d[0] = 0;
    end
end

always @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < 256; i = i + 1) out_buffer[i] <= 0;
    end
    else begin
        for (i = 0; i < 256; i = i + 1) out_buffer[i] <= out_buffer_d[i];
    end
end



//
// Output
//

always @(*) begin
    out_valid_d = 0;
    out_data_d  = 0;
    case (state)
        S_OUT: begin
            if (counter < 256) begin
                out_valid_d = 1;
                out_data_d  = out_buffer[255];
            end
        end
        S_SWAP_O: begin
            if (r_counter < 256) begin
                out_valid_d = 1;
                out_data_d  = sram_dout;
            end
        end
        S_MAXP: begin
            if (17 <= r_counter && r_counter < 273) begin
                out_valid_d = 1;
                out_data_d  = maxp_max_prev;
            end
        end
    endcase
end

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