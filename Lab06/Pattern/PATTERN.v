`define CYCLE_TIME 20.0
`define PATNUM 10000

`define WEIGHT_LIMIT_31 0
`define HAZARD_DETECTION 1
// WEIGHT_LIMIT_31: Whether the sum of weights need to be smaller than 32
// HAZARD_DETECTION: Whether second change in a cycle from output would be considered as violation


module PATTERN(
    // Output signals
    clk,
	rst_n,
	in_valid,
    in_weight, 
	out_mode,
    // Input signals
    out_valid, 
	out_code
);

// ========================================
// Input & Output
// ========================================
output reg clk, rst_n, in_valid, out_mode;
output reg [2:0] in_weight;

input out_valid, out_code;

integer i, j, k;
integer patnum;
integer latency, total_latency;

reg mode;
reg [2:0] weights [7:0];

reg [3:0] left_child  [14:0];
reg [3:0] right_child [14:0];

reg [3:0] node_id      [7:0];
reg [5:0] node_weights [7:0];

reg [9:0] huffman_code [7:0];

reg [49:0] golden;
reg [49:0] recieve;

reg [5:0] temp;

reg [7:0] to_char [15:0];

reg [3:0] canvas [8:0] [15:0];

reg [3:0] depths  [14:0];
reg [3:0] offsets [14:0];

// Hazards

reg out_valid_changed;
reg out_code_changed;

// ========================================
// Pattern Start
// ========================================
initial	clk = 0;
real CYCLE = `CYCLE_TIME;
always #(CYCLE/2.0) clk = ~clk;

initial begin
    to_char[0] = "A";
    to_char[1] = "B";
    to_char[2] = "C";
    to_char[3] = "E";
    to_char[4] = "I";
    to_char[5] = "L";
    to_char[6] = "O";
    to_char[7] = "V";
    for (i = 8; i < 15; i = i + 1) to_char[i] = ".";
    to_char[15] = " ";

    async_reset_task;
    total_latency = 0;
    for (patnum = 0; patnum < `PATNUM; patnum += 1) begin
        generate_pattern_task;
	    await_out_valid;
        solve_pattern;
        verify_answer;

        $display("\033[32mPASS PATTERN %d, latency = %d\033[0m", patnum, latency);
        total_latency += latency;
        repeat($urandom_range(1, 3)) @(negedge clk);
    end

    YOU_PASS_task;
end

//
// HAZARD DETECTION
//

always @(*) begin
    if (in_valid === 1 && out_valid !== 0) begin
        $display("*************************************************************************");
        $display("                out_valid cannot overlapped with in_valid                ");
        $display("*************************************************************************");
        $finish;
    end
end
always @(negedge clk) begin
    if (out_valid === 0 && out_code !== 0) begin
        $display("*************************************************************************");
        $display("                out_code should be zero when out_valid = 0               ");
        $display("*************************************************************************");
        $finish;
    end
end

always @(negedge clk) begin
    out_valid_changed <= 0;
    out_code_changed  <= 0;
end

always @(out_valid) begin
    if (`HAZARD_DETECTION && out_valid_changed === 1) begin
        $display("*************************************************************************");
        $display("                        out_valid hazard detected                        ");
        $display("*************************************************************************");
        $finish;
    end
    else if (out_valid_changed !== 'bx && rst_n) begin
        out_valid_changed += 1;
    end
end

always @(out_code) begin
    if (`HAZARD_DETECTION && out_code_changed === 1) begin
        $display("*************************************************************************");
        $display("                         out_code hazard detected                        ");
        $display("*************************************************************************");
        $finish;
    end
    else if (out_code_changed !== 'bx && rst_n) begin
        out_code_changed += 1;
    end
end

//
// TASKS
//

task async_reset_task; begin
    in_valid  = 0;
    in_weight = 0;

    rst_n = 1;
    force clk = 0;

    #(CYCLE * 2.0); rst_n = 0;
    #(20.0); rst_n = 1;
    if (out_valid !== 0 || out_code  !== 0) begin        
        $display("*************************************************************************");
        $display("           ALL output signals should be reset to 0 after reset           ");
        $display("*************************************************************************");
        $finish;
    end

    #(CYCLE * 2.0); release clk;
    repeat($urandom_range(5, 7)) @(negedge clk);
end endtask

task generate_pattern_task; begin
    mode = $urandom_range(1, 0);
    for (i = 0; i < 8; i = i + 1) weights[i] = $urandom_range(7, 0);

    while (`WEIGHT_LIMIT_31 && (weights[0] + weights[1] + weights[2] + weights[3] + weights[4] + weights[5] + weights[6] + weights[7] > 31)) begin
        for (i = 0; i < 8; i = i + 1) weights[i] = $urandom_range(7, 0);
    end

    in_valid  = 1;
    out_mode  = mode;
    in_weight = weights[0];
    
    @(negedge clk); 
    out_mode  = 'bx;
    for (i = 0; i < 7; i = i + 1) begin
        in_weight = weights[i + 1];
        @(negedge clk);
    end
    
    in_valid  = 0;
    in_weight = 'bx;
end endtask

task await_out_valid; begin
    latency = 0;
    while (out_valid === 0) begin
        @(negedge clk);
        latency += 1;

        if (latency >= 1200) begin
		    $display("*************************************************************************");
            $display("                       Latency exceed 1200 cycles                        ");
            $display("*************************************************************************");
            $finish;
        end
    end
end endtask

task verify_answer; begin
    recieve = -2;
    while (out_valid === 1 && recieve[49] !== 0) begin
        recieve = {recieve[48:0], out_code};
        @(negedge clk);
    end

    if (golden !== recieve) begin
        $display("\033[31m--------------- PATTERN FAIL ---------------\033[0m");

        $display("Input mode:        %d", mode);
        $write("Input characters: ");
        for (i = 0; i < 8; i = i + 1)
            $write("%2s ", to_char[i]);
        $display();
        $write("Input weights:    ");
        for (i = 0; i < 8; i = i + 1)
            $write("%2d ", weights[i]);
        $display("\n");

        $display("Huffman tree:");
        set_depth_and_offset(14, 0, 0);
        for (i = 0; i < 9; i = i + 1)
            for (j = 0; j < 16; j = j + 1)
                canvas[i][j] = 15;
        
        for (i = 0; i < 15; i = i + 1)
            canvas[depths[i]][offsets[i]] = i;
        
        for (i = 0; i < 8; i = i + 1) begin
            for (j = 0; j < 16; j = j + 1)
                $write("%s ", to_char[canvas[i][j]]);
            $display();
        end

        $display("Huffman codes:");
        for (i = 0; i < 8; i = i + 1) begin
            $write("%s: ", to_char[i]);
            j = 9;
            while (huffman_code[i][j] == 1) j -= 1;
            while (j > 0) begin
                j -= 1;
                $write("%b", huffman_code[i][j]);
            end
            $display();
        end
        $display();

        if (mode == 0) $display("-> ILOVE");
        if (mode == 1) $display("-> ICLAB");

        $write("Golden:  ");
        j = 49;
        while (golden[j] == 1) j -= 1;
        while (j > 0) begin
            j -= 1;
            $write("%b", golden[j]);
        end
        $display();

        $write("Receive: ");
        j = 49;
        while (recieve[j] == 1) j -= 1;
        while (j > 0) begin
            j -= 1;
            $write("%b", recieve[j]);
        end
        if (recieve[49] == 0) $write(" (recieved sequence length > 50)");
        $display();
        
        $display("\033[31m--------------------------------------------\033[0m");
        $finish;
    end
end endtask

task solve_pattern; begin
    for (i = 0; i < 8; i = i + 1) begin
        left_child[i]  = 0;
        right_child[i] = 0;

        node_id[i]      = i;
        node_weights[i] = weights[i];
        huffman_code[i] = 0;
    end

    for (i = 0; i < 7; i = i + 1) begin
        sort_node_weights(8 - i);

        left_child[8 + i]  = node_id[6 - i];
        right_child[8 + i] = node_id[7 - i];
        
        node_id[6 - i] = 8 + i;
        node_id[7 - i] = 0;
        
        node_weights[6 - i] += node_weights[7 - i];
        node_weights[7 - i] = 0;
    end

    // -2 = 111...1110
    traverse(4'd14, -2);

    golden = -2;
    if (mode == 0) begin
        // I L O V E -> 4, 5, 6, 7, 3
        insert_golen(4);
        insert_golen(5);
        insert_golen(6);
        insert_golen(7);
        insert_golen(3);
    end
    else begin
        // I C L A B -> 4, 2, 5, 0, 1
        insert_golen(4);
        insert_golen(2);
        insert_golen(5);
        insert_golen(0);
        insert_golen(1);
    end

end endtask

task sort_node_weights(input integer size); begin
    for (j = 0; j < size - 1; j += 1)
        for (k = 0; k < size - j - 1; k += 1)
            if (node_weights[k] < node_weights[k + 1]) begin // descend from 0 to size
                {node_id[k], node_id[k + 1]}           = {node_id[k + 1], node_id[k]};
                {node_weights[k], node_weights[k + 1]} = {node_weights[k + 1], node_weights[k]};
            end
end endtask

// worse case code: 0, 0000 0001
task automatic traverse(input [3:0] pointer, input [9:0] code); begin
    if (pointer < 8) begin
        huffman_code[pointer] = code;
    end
    else begin
        traverse(left_child[pointer], {code[8:0], 1'b0});
        traverse(right_child[pointer], {code[8:0], 1'b1});
    end
end endtask

task insert_golen(input [3:0] pointer); begin
    i = 9;
    while (huffman_code[pointer][i] == 1) i -= 1;
    while (i > 0) begin
        i -= 1;
        golden = {golden[48:0], huffman_code[pointer][i]};
    end
end endtask


function automatic [3:0] set_depth_and_offset(
    input [3:0] pointer, 
    input [3:0] depth,
    input [3:0] offset
);
    reg [3:0] left_offset; 
    begin
        //$display("%d %d %d", pointer, depth, offset);

        if (pointer < 8) begin
            depths[pointer]  = depth;
            offsets[pointer] = offset;
            set_depth_and_offset = offset;
        end
        else begin
            left_offset = set_depth_and_offset(left_child[pointer], depth + 1, offset);
            
            depths[pointer]  = depth;
            offsets[pointer] = left_offset + 1;

            set_depth_and_offset = 
                    set_depth_and_offset(right_child[pointer], depth + 1, left_offset + 2);
        end
    end 
endfunction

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

