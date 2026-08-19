`ifdef RTL
    `define CYCLE_TIME 40.0
`endif
`ifdef GATE
    `define CYCLE_TIME 40.0
`endif

module PATTERN(
    output reg      clk,
    output reg      rst_n,
    // AXI4-Lite Master
    input [31:0]    aw_addr,
    input           aw_valid,
    input           aw_ready,
    input [63:0]    w_data,
    input           w_valid,
    input           w_ready,
    input [1:0]     b_resp,
    input           b_valid,
    input           b_ready,
    
    input [31:0]    ar_addr,
    input           ar_valid,
    input           ar_ready,
    input [63:0]    r_data,
    input [1:0]     r_resp,
    input           r_valid,
    input           r_ready,

    output reg       in_mode_valid,
    output reg [1:0] in_mode,
    output reg       in_valid,
    output reg [1:0] in_bank,
    output reg [5:0] in_src_row,
    output reg [5:0] in_dst_row,
    output reg [63:0]in_data,
    
    input             out_valid,
    input [63:0]      out_data
);


// Golden Memory for Verification
reg [63:0] golden_DRAM [0:65535];
parameter DRAM_p_r = "../00_TESTBED/DRAM_init.dat";
initial $readmemh(DRAM_p_r, golden_DRAM);
//you can access psuedo_DRAM memory by u_DRAM.DRAM
//---------------------------------------------------------------------
//   PARAMETER & INTEGER DECLARATION
//---------------------------------------------------------------------
integer total_patnum = 200;

integer i, j, k, l;
integer patnum;
integer latency, total_latency;
integer output_cycle;

integer fail_flag;
real CYCLE = `CYCLE_TIME;
			
//---------------------------------------------------------------------
//   REG & WIRE DECLARATION
//---------------------------------------------------------------------

reg  [1:0] current_mode;

reg  [1:0] bank;
reg  [5:0] src_row;
reg  [5:0] dst_row;
reg [63:0] data [255:0];

reg [63:0] golden_out_data [255:0];

reg [63:0] recieved;

reg axi_fail_valid;

reg stable_aw_valid;
reg stable_w_valid;
reg stable_b_valid;
reg stable_ar_valid;
reg stable_r_valid;

reg [31:0] prev_aw_addr;
reg [63:0] prev_w_data;
reg  [1:0] prev_b_resp;
reg [31:0] prev_ar_addr;
reg [63:0] prev_r_data;
reg  [1:0] prev_r_resp;

reg [9:0] aw_asserted_dependency;

reg [9:0] ar_valid_standing;
reg [9:0] aw_valid_standing;
reg [9:0] r_valid_standing;
reg [9:0] w_valid_standing;
reg [9:0] b_valid_standing;

reg [9:0] post_aw_handshake; //aw -> w
reg [9:0] post_w_handshake;  //w -> b
reg [9:0] post_ar_handshake; //ar -> r

// Support
integer ACT_count;

//---------------------------------------------------------------------
//  CLOCK
//---------------------------------------------------------------------
initial	clk = 0;
always #(CYCLE/2.0) clk = ~clk;

//---------------------------------------------------------------------
//  AXI fails
//---------------------------------------------------------------------

always @(negedge clk) begin
    stable_aw_valid <= !(aw_valid && aw_ready) && aw_valid;
    stable_w_valid  <= !( w_valid &&  w_ready) && w_valid;
    stable_b_valid  <= !( b_valid &&  b_ready) && b_valid;
    stable_ar_valid <= !(ar_valid && ar_ready) && ar_valid;
    stable_r_valid  <= !( r_valid &&  r_ready) && r_valid;

    prev_aw_addr <= aw_addr;
    prev_w_data  <= w_data;
    prev_b_resp  <= b_resp;
    prev_ar_addr <= ar_addr;
    prev_r_data  <= r_data;
    prev_r_resp  <= r_resp;

    aw_asserted_dependency <= aw_asserted_dependency + (aw_valid && aw_ready) - (w_valid && w_ready);

    ar_valid_standing <= (ar_valid && !ar_ready)? (ar_valid_standing + 1) : 0;
    aw_valid_standing <= (aw_valid && !aw_ready)? (aw_valid_standing + 1) : 0;
    r_valid_standing  <= ( r_valid && !r_ready )? (r_valid_standing + 1) : 0;
    w_valid_standing  <= ( w_valid && !w_ready )? (w_valid_standing + 1) : 0;
    b_valid_standing  <= ( b_valid && !b_ready )? (b_valid_standing + 1) : 0;

    post_aw_handshake <= ((w_valid && w_ready) || (post_aw_handshake === 0 && !(aw_valid && aw_ready)))? 0 : (post_aw_handshake + 1);
    post_w_handshake  <= ((b_valid && b_ready) || ( post_w_handshake === 0 && !( w_valid &&  w_ready)))? 0 : (post_w_handshake + 1);
    post_ar_handshake <= ((r_valid && r_ready) || (post_ar_handshake === 0 && !(ar_valid && ar_ready)))? 0 : (post_ar_handshake + 1);
end

always @(negedge clk) begin
    if (axi_fail_valid === 1) begin
        if ((aw_valid === 0 && aw_addr !== 0) ||
            ( w_valid === 0 &&  w_data !== 0) ||
            ( b_valid === 0 &&  b_resp !== 0) ||
            (ar_valid === 0 && ar_addr !== 0) ||
            ( r_valid === 0 && (r_resp !== 0 || r_data !== 0))) begin
            YOU_FAIL_task(5'h11);
        end
        if ((stable_aw_valid === 1 && (aw_valid === 0 || prev_aw_addr !== aw_addr )) ||
            ( stable_w_valid === 1 && (w_valid  === 0 || prev_w_data  !== w_data  )) ||
            ( stable_b_valid === 1 && (b_valid  === 0 || prev_b_resp  !== b_resp  )) ||
            (stable_ar_valid === 1 && (ar_valid === 0 || prev_ar_addr !== ar_addr )) ||
            ( stable_r_valid === 1 && (r_valid  === 0 || prev_r_data  !== r_data  || prev_r_resp !== r_resp))) begin
            YOU_FAIL_task(5'h12);
        end
        if (w_valid === 1 && aw_asserted_dependency === 0 && aw_valid === 0) begin
            YOU_FAIL_task(5'h13);
        end
        if (ar_addr > 65535 || aw_addr > 65535) begin
            YOU_FAIL_task(5'h14);
        end
        //$display(ar_valid_standing, aw_valid_standing, r_valid_standing, w_valid_standing, b_valid_standing);
        if (ar_valid_standing >= 50 || aw_valid_standing >= 50 || r_valid_standing >= 100 || w_valid_standing >= 100 || b_valid_standing >= 150) begin
            YOU_FAIL_task(5'h15);
        end
        if (post_aw_handshake >= 150 || post_w_handshake >= 150 || post_ar_handshake >= 150) begin
            YOU_FAIL_task(5'h16);
        end
	
	if (u_DRAM.dram_cmd === 4'b0011) begin
	    ACT_count += 1;
	end
    end 
end

always @(negedge clk) begin
	if (aw_valid && aw_ready) begin
		//$display("handshake_W: ba = %1d, r, c = %4h, data = %h (key = %h)", aw_addr[15:14], aw_addr[13:0], w_data, w_data[62:32]);
	end
	if (r_valid && r_ready) begin
		//$display("handshake_R: at lat = %d, data = %h", latency, r_data);
	end
end

//---------------------------------------------------------------------
//  SIMULATION
//---------------------------------------------------------------------

initial begin
    async_reset_task;
    reset_axi_monitor_task;
    total_latency = 0;
    for (patnum = 0; patnum < total_patnum; patnum += 1) begin
        generate_pattern_task;
        print_pattern_task;
        ACT_count = 0;
	await_out_valid;
        verify_out_data;
        verify_dram_data;

        $display("\033[32m--- PASS PATTERN %d, latency = %d, ACT = %d ---\033[0m", patnum, latency, ACT_count);
        total_latency += latency;
    end

    YOU_PASS_task;
end

task async_reset_task; begin
    in_mode_valid = 0;
    in_valid      = 0;

    rst_n = 1;
    force clk = 0;

    #(CYCLE * 3.0); rst_n = 0;
    #(200.0); rst_n = 1;
    if (aw_addr   !== 0 || 
        aw_valid  !== 0 || 
        aw_ready  !== 0 || 
        w_data    !== 0 || 
        w_valid   !== 0 || 
        w_ready   !== 0 || 
        b_resp    !== 0 || 
        b_valid   !== 0 || 
        b_ready   !== 0 || 
        ar_addr   !== 0 || 
        ar_valid  !== 0 || 
        ar_ready  !== 0 || 
        r_data    !== 0 || 
        r_resp    !== 0 || 
        r_valid   !== 0 || 
        r_ready   !== 0 || 
        out_valid !== 0 || 
        out_data  !== 0)
        
        YOU_FAIL_task(5'h01);

    #(CYCLE * 3.0); release clk;
end endtask

task reset_axi_monitor_task; begin
    axi_fail_valid  = 1;

    stable_aw_valid = 0;
    stable_w_valid  = 0;
    stable_b_valid  = 0;
    stable_ar_valid = 0;
    stable_r_valid  = 0;

    prev_aw_addr    = 0;
    prev_w_data     = 0;
    prev_b_resp     = 0;
    prev_ar_addr    = 0;
    prev_r_data     = 0;
    prev_r_resp     = 0;

    aw_asserted_dependency = 0;
    ar_valid_standing      = 0;
    aw_valid_standing      = 0;
    r_valid_standing       = 0;
    w_valid_standing       = 0;
    b_valid_standing       = 0;

    post_aw_handshake = 0;
    post_w_handshake  = 0;
    post_ar_handshake = 0;
end endtask

task generate_pattern_task; begin
    // Clear golden out
    for (i = 0; i < 256; i += 1) golden_out_data[i] = 0;

    // Decide pattern mode
    i = $urandom_range(7, 0);
    if (i <= 0)      current_mode = 2'b00;
    else if (i <= 1) current_mode = 2'b01;
    else if (i <= 4) current_mode = 2'b10;
    else if (i <= 7) current_mode = 2'b11;

    // Generate random pattern values
    bank    = 'bx;
    src_row = 'bx;
    dst_row = 'bx;
    for (i = 0; i < 256; i += 1) data[i] = 'bx;

    case (current_mode)
        2'b00: begin
            bank    = $urandom_range(3, 0);
            src_row = $urandom_range(62, 0);
        end
        2'b01: begin
            bank    = $urandom_range(3, 0);
            dst_row = $urandom_range(62, 32);
            for (i = 0; i < 256; i += 1) data[i] = {$urandom(), $urandom()};
            //for (i = 0; i < 256; i += 1) data[i] = ($urandom_range(127, 0) + (256 - i) * 128) << 32;
        end
        2'b10: begin
            src_row = $urandom_range(31, 0);
        end
        2'b11: begin
            src_row = $urandom_range(62, 0);
            dst_row = $urandom_range(62, 32);
        end
    endcase

    @(negedge clk);
    in_mode_valid = 1;
    in_mode       = current_mode;

    @(negedge clk);
    in_mode_valid = 0;
    in_mode       = 'bx;
    
    in_valid      = 1;
    in_bank       = bank;
    in_src_row    = src_row;
    in_dst_row    = dst_row;
    in_data       = data[0];

    @(negedge clk);
    in_bank       = 'bx;
    in_src_row    = 'bx;
    in_dst_row    = 'bx;

    if (current_mode == 2'b01) begin
        for (i = 1; i < 256; i += 1) begin
            in_data       = data[i];
            @(negedge clk);
        end
    end

    in_valid      = 0;
    in_data       = 'bx;

    // Calculate golden
    case (current_mode)
        2'b00: begin
            for (i = 0; i < 256; i += 1) 
                golden_out_data[i] = golden_DRAM[{bank, src_row} * 256 + i];
        end
        2'b01: begin
            for (i = 0; i < 256; i += 1)
                golden_DRAM[{bank, dst_row} * 256 + i] = data[i];
        end
        2'b10: begin
            golden_out_data[0] = eval_expression_tree({2'b00, src_row, 8'b0});
            golden_out_data[1] = eval_expression_tree({2'b01, src_row, 8'b0});
            golden_out_data[2] = eval_expression_tree({2'b10, src_row, 8'b0});
            golden_out_data[3] = eval_expression_tree({2'b11, src_row, 8'b0});
        end
        2'b11: begin
            for (i = 0; i < 256; i += 1) begin
                golden_DRAM[0 * 16384 + dst_row * 256 + i] = golden_DRAM[0 * 16384 + src_row * 256 + i];
                golden_DRAM[1 * 16384 + dst_row * 256 + i] = golden_DRAM[1 * 16384 + src_row * 256 + i];
                golden_DRAM[2 * 16384 + dst_row * 256 + i] = golden_DRAM[2 * 16384 + src_row * 256 + i];
                golden_DRAM[3 * 16384 + dst_row * 256 + i] = golden_DRAM[3 * 16384 + src_row * 256 + i];
            end
            sort_task(dst_row);
        end
    endcase
end endtask

task print_pattern_task; begin
    $display("mode = %d, bank = %d, src_row = %d, dst_row = %d", current_mode, bank, src_row, dst_row);
end endtask

task await_out_valid; begin
    latency = 0;
    while (out_valid === 0) begin
        @(negedge clk);
        latency += 1;

        if (latency >= 10000) begin
           //verify_dram_data;
		YOU_FAIL_task(5'h02);
        end
    end
end endtask

task verify_out_data; begin
    case (current_mode)
        2'b00: output_cycle = 256;
        2'b01: output_cycle = 1;
        2'b10: output_cycle = 4;
        2'b11: output_cycle = 1;
    endcase

    for (i = 0; i < output_cycle; i += 1) begin
        if (out_valid === 0 || out_data === 'bx) begin
            YOU_FAIL_task(5'h03);
        end

        if ((current_mode == 2'b00 || current_mode == 2'b10) && golden_out_data[i] !== out_data) begin
            $display("**********************************************************************************************************");
            $display("*                                              WRONG ANSWER                                              *");
            $display("**********************************************************************************************************");
            // display wrong answer
            for (j = 0; j < output_cycle; j += 1) begin
                if (j < i) begin
                    recieved = golden_out_data[j];
                end
                else begin
                    recieved = out_data;
                    @(negedge clk);
                end

                if (golden_out_data[j] == recieved) $write("\033[32m");
                else                                $write("\033[31m");

                $display("Output %4d: golden = %d, recieved = %d, delta = %d", j, golden_out_data[j], recieved, (recieved - golden_out_data[j]));
                $display("\033[0m");
            end

            YOU_FAIL_task(5'h04);
        end
        @(negedge clk);
    end

    if (out_valid === 1) begin
        YOU_FAIL_task(5'h03);
    end
end endtask

task verify_dram_data; begin
    fail_flag = 0;
    for (i = 0; i < 65536; i += 1) begin
        if (((i / 256) % 64 !== 63) && golden_DRAM[i] !== u_DRAM.DRAM[i]) begin
            $display("DRAM ERROR at %d, %d, %d: golden = %16h, recieved = %16h", i[15:14], i[13:8], i[7:0], golden_DRAM[i], u_DRAM.DRAM[i]);
            fail_flag = 1;
        end
    end
    if (fail_flag) begin
        YOU_FAIL_task(5'h05);
    end

end endtask

//---------------------------------------------------------------------
//  Solver
//---------------------------------------------------------------------

function automatic signed [63:0] eval_expression_tree(
    input [15:0] node_addr
);
reg        [63:0] node_data;
reg signed [63:0] left;
reg signed [63:0] right;

begin
    node_data = golden_DRAM[node_addr];
    
    if (!node_data[63])
        eval_expression_tree = {{33{node_data[62]}}, node_data[62:32]};
    else begin
        left  = eval_expression_tree(node_data[31:16]);
        right = eval_expression_tree(node_data[15: 0]);

        case (node_data[33:32])
            2'b00: eval_expression_tree = left + right;
            2'b01: eval_expression_tree = left - right;
            2'b10: eval_expression_tree = left * right;
            2'b11: eval_expression_tree = left >>> right[5:0];
        endcase
    end
end

endfunction

task sort_task(input [5:0] row); begin
    for (i = 0; i < 1023; i += 1)
        for (j = 0; j < 1023 - i; j += 1) begin
            k = (j / 256) * 16384 + row * 256 + (j % 256);
            l = ((j + 1) / 256) * 16384 + row * 256 + ((j + 1) % 256);

            if ({1'b0, golden_DRAM[k][62:32]} > {1'b0, golden_DRAM[l][62:32]}) begin
                {golden_DRAM[k], golden_DRAM[l]} = {golden_DRAM[l], golden_DRAM[k]};
            end
        end        
end endtask
    
// =======================================
// helper
// =======================================
task YOU_FAIL_task(
    input [4:0] err_type
); begin

    $display("*************************************************************************");
    $display("*                              FAIL!                                    *");

    case (err_type)
        5'h01: $display("*                           SPEC MAIN-1 FAIL                            *");
        5'h02: $display("*                           SPEC MAIN-2 FAIL                            *");
        5'h03: $display("*                           SPEC MAIN-3 FAIL                            *");
        5'h04: $display("*                           SPEC MAIN-4 FAIL                            *");
        5'h05: $display("*                           SPEC MAIN-5 FAIL                            *");

        5'h11: $display("*                          SPEC AXI-1 FAIL                              *");
        5'h12: $display("*                          SPEC AXI-2 FAIL                              *");
        5'h13: $display("*                          SPEC AXI-3 FAIL                              *");
        5'h14: $display("*                          SPEC AXI-4 FAIL                              *");
        5'h15: $display("*                          SPEC AXI-5 FAIL                              *");
        5'h16: $display("*                          SPEC AXI-6 FAIL                              *");
    endcase

    $display("*************************************************************************");

    case (err_type)
        5'h01: $display("\033[31m>> Fail reason: All output signals including AXI signals should be reset after the reset signal is asserted.");
        5'h02: $display("\033[31m>> Fail reason: The execution latency is limited in 10000 cycles.");
        5'h03: $display("\033[31m>> Fail reason: The out_valid and out_data must be asserted in relative cycles. ");
        5'h04: $display("\033[31m>> Fail reason: The out_data should be correct when out_valid is high. ");
        5'h05: $display("\033[31m>> Fail reason: The data in the DRAM should be correct when out_valid is high. ");

        5'h11: $display("\033[31m>> Fail reason: Data, address and response should be reset when valid is low.");
        5'h12: $display("\033[31m>> Fail reason: The signal of AW W B AR R channel should be stable before receive response. (Stability Check)");
        5'h13: $display("\033[31m>> Fail reason: The w_valid signal asserted without corresponding aw_vlaid is not allowed. (Dependency Check) ");
        5'h14: $display("\033[31m>> Fail reason: The address should be within the legal range (0 ~ 65535). ");
        5'h15: $display("\033[31m>> Fail reason: The ready signal should be asserted within 50/100 cycles after vaild. (Timeout Check1) ");
        5'h16: $display("\033[31m>> Fail reason: The response channel W/B/R should be asserted within 150 cycles after AW/W/AR handsake done. (Timeout Check2)");
    endcase

    $display("\033[0m");

    $finish;
end endtask

task YOU_PASS_task; begin
    $display("*************************************************************************");
    $display("*                         Congratulations!                              *");
    $display("*                Your execution cycles = %5d cycles          *", total_latency);
    $display("*                Your clock period = %.1f ns          *", CYCLE);
    $display("*                Total Latency = %.1f ns          *", total_latency*CYCLE);
    $display("*************************************************************************");
    $finish;
end endtask

endmodule

/*
task YOU_FAIL_task; begin
    $display("*                              FAIL!                                    *");
    $display("*                    Error message from PATTERN.v                       *");
end endtask
// $display("*************************************************************************");
// $display("*                           SPEC MAIN-1 FAIL                            *");
// $display("*                           SPEC MAIN-2 FAIL                            *");
// $display("*                           SPEC MAIN-3 FAIL                            *");
// $display("*                           SPEC MAIN-4 FAIL                            *");
// $display("*                           SPEC MAIN-5 FAIL                            *");
// $display("*************************************************************************");

// $display("*************************************************************************");
// $display("*                          SPEC AXI-1 FAIL                              *");
// $display("*                          SPEC AXI-2 FAIL                              *");
// $display("*                          SPEC AXI-3 FAIL                              *");
// $display("*                          SPEC AXI-4 FAIL                              *");
// $display("*                          SPEC AXI-5 FAIL                              *");
// $display("*                          SPEC AXI-6 FAIL                              *");
// $display("*************************************************************************");
*/

