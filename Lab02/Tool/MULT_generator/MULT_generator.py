
import heapq

#
# Config
#

c_width  = 28

portion = [0.15, 0.3, 0.5, 1.0]
n_stages = len(portion)

output_code_path = "./"

# delay config
delay_fa_c  = 3.0
delay_fa_s  = 4.5
delay_ha_c  = 1.0
delay_ha_s  = 2.5

#
# Normalize portion
#

portion = [(x / max(portion)) for x in portion]
#portion.sort()
#print(portion)

#
# Class
#

class Module():

    full_name_lookup = {
        "HA": f"HA",
        "FA": f"FA",
        "DFF": f"DFF",
    }

    def __init__(self, mod_name, mod_type):
        self.name = mod_name
        self.type = mod_type
        self.inputs = []
        self.outputs = []

    def add_input(self, parameter_name, driver):
        self.inputs.append((parameter_name, driver))

    def add_output(self, parameter_name, driving):
        self.outputs.append((parameter_name, driving))

    def get_code(self):
        ports = [f".{port[0]}({port[1]})" for port in self.inputs + self.outputs]
        port_str = ", ".join(ports)
        return f"{Module.full_name_lookup[self.type]} {self.name} ( {port_str} );"

class Wire():
    def __init__(self, wire_name):
        self.name = wire_name
        self.driver = []
        self.driving = []
        self.comb_delay = 0

    def add_driver(self, module):
        self.driver.append(module)

    def add_driving(self, module):
        self.driving.append(module)

    def set_comb_delay(self, delay):
        self.comb_delay = delay

#
# Module List
#
modules = {}

def create_FA(mod_name, x, y, z, s, c):
    ret = Module(mod_name, "FA")
    ret.add_input("x", x)
    ret.add_input("y", y)
    ret.add_input("z", z)
    ret.add_output("s", s)
    ret.add_output("c", c)
    modules[mod_name] = ret
    return ret

def create_HA(mod_name, x, y, s, c):
    ret = Module(mod_name, "HA")
    ret.add_input("x", x)
    ret.add_input("y", y)
    ret.add_output("s", s)
    ret.add_output("c", c)
    modules[mod_name] = ret
    return ret

def create_DFF(mod_name, d, q):
    ret = Module(mod_name, "DFF")
    ret.add_input("clk", "clk")
    ret.add_input("rst_n", "rst_n")
    ret.add_input("d", d)
    ret.add_output("q", q)
    modules[mod_name] = ret
    return ret
#
# Signals
#

signal_code = ""

signal_delays = {}

#
# Partials Declared
#

partials = []  # format: (delay, signal_name)
for i in range(c_width):
    partials.append([])

def push_partial_normal (bit_signif, delay, signal_name):
    #if (bit_signif >= c_width): return
    if (bit_signif >= 2 * m_width): return
    heapq.heappush(partials[bit_signif], (delay, signal_name))

def push_partial_carry (bit_signif, delay, signal_name):
    if (bit_signif >= c_width): return
    heapq.heappush(partials[bit_signif], (delay, signal_name))

    if not signal_name in signal_delays:
        signal_delays[signal_name] = 0

#
# out = ((tops[0] + tops[1] + tops[2] + tops[3]) * 128 * 128 + (mid1 - neg_mid2) * 256 * 43 + (bot1[0] + bot1[1] - neg_bot2[0] - neg_bot2[1]) * 1849 + 32768) >> 16;

for i in range(12):
    push_partial_carry(14 + i, 0, f"tops[0][{i}]")
    push_partial_carry(14 + i, 0, f"tops[1][{i}]")
    push_partial_carry(14 + i, 0, f"tops[2][{i}]")
    push_partial_carry(14 + i, 0, f"tops[3][{i}]")

# 43 = 1 01011 in binary
for j in [0, 1, 3, 5]:
    for i in range(12):
        push_partial_carry(8 + i + j, 0, f"mid1[{i}]")
        push_partial_carry(8 + i + j, 0, f"neg_mid2[{i}]")

# 1849 = 1 11001 11001 in binary
for j in [0, 3, 4, 5, 8, 9, 10]:
    for i in range(12):
        push_partial_carry(i + j, 0, f"bot1[0][{i}]")
        push_partial_carry(i + j, 0, f"bot1[1][{i}]")
        push_partial_carry(i + j, 0, f"neg_bot2[0][{i}]")
        push_partial_carry(i + j, 0, f"neg_bot2[1][{i}]")

#  60188302 =   1 11001 01100 11001 10100 01110
# -60188302 = 110 00110 10011 00110 01011 10010
for i in [1, 4, 5, 6, 8, 11, 12, 15, 16, 19, 21, 22, 26, 27]:
    push_partial_carry(i, 0, "{1'b1}")

#
# NORMAL ADDERS
#

mult_bits = []

for i in range(c_width):
    k = 0
    while (len(partials[i]) > 1):
        y = heapq.heappop(partials[i])
        x = heapq.heappop(partials[i])

        # special case: x + x = 2x
        if (x == y): 
            if (x[0] < y[0]):
                push_partial_carry(i + 1, x[0], x[1])
            else:
                push_partial_carry(i + 1, y[0], y[1])
            continue
        
        if (len(partials[i]) == 0): # HA
            push_partial_carry(i,     delay_ha_s + max(x[0], y[0]), f"add_outs_s_{i}[{k}]")
            push_partial_carry(i + 1, delay_ha_c + max(x[0], y[0]), f"add_outs_c_{i}[{k}]")
            create_HA(f"Normal_Adder_{i}_{k}", x = x[1],
                                               y = y[1],
                                               s = f"add_outs_s_{i}[{k}]",
                                               c = f"add_outs_c_{i}[{k}]")
            
            signal_delays[f"add_outs_s_{i}[{k}]"] = delay_ha_s + max(x[0], y[0])
            signal_delays[f"add_outs_c_{i}[{k}]"] = delay_ha_c + max(x[0], y[0])

        else: #FA
            c = heapq.heappop(partials[i])
            push_partial_carry(i,     delay_fa_s + max(x[0], y[0], c[0]), f"add_outs_s_{i}[{k}]")
            push_partial_carry(i + 1, delay_fa_c + max(x[0], y[0], c[0]), f"add_outs_c_{i}[{k}]")
            create_FA(f"Normal_Adder_{i}_{k}", x = x[1],
                                               y = y[1],
                                               z = c[1],
                                               s = f"add_outs_s_{i}[{k}]",
                                               c = f"add_outs_c_{i}[{k}]")

            signal_delays[f"add_outs_s_{i}[{k}]"] = delay_fa_s + max(x[0], y[0], c[0])
            signal_delays[f"add_outs_c_{i}[{k}]"] = delay_fa_c + max(x[0], y[0], c[0])
        k += 1

    if (k > 0):
        signal_code += f"reg [{k - 1}:0] add_outs_s_{i}, add_outs_c_{i};\n"
    
    if (len(partials[i]) != 0):
        mult_bits.append(partials[i][0][1])
    else:
        mult_bits.append(mult_bits[-1])

mult_bits.reverse()
#print ("wire signed [19:0] mult_out = {" + ", ".join(mult_bits) + "};")

#
# Fill sign bits (sign extension)
#

last_bit = (0, "")
for i in range(c_width):
    if (len(partials[i]) == 0):
        partials[i].append(last_bit)
    else:
        last_bit = partials[i][0]

#
# Sequential
#

sequential_table = {} # signal_name -> (pure_name, pipe next)
seq_table_lookup = {} # signal_name -> (pure_name, pipe)
sequential_prev  = {} # signal_name -> previous_pipe_name
sequential_next  = {} # signal_name -> next_pipe_name

def Add_Pipe(signal):

    if (signal in seq_table_lookup):
        entry = seq_table_lookup[signal]
        
        new_name = f"p{entry[1] + 1}_" + entry[0]

        sequential_table[signal]   = (entry[0], entry[1] + 1)
        seq_table_lookup[new_name] = (entry[0], entry[1] + 1)
        sequential_prev[new_name] = signal
        sequential_next[signal] = new_name

        #print(signal, sequential_table[signal])
    else:
        new_name = "p1_" + signal
        new_name = new_name.replace("[", "_ind_").replace("]", "").replace("{", "_").replace("}", "_").replace("!","inv").replace("'", "d")

        signal_rep = signal.replace("[", "_ind_").replace("]", "").replace("{", "_").replace("}", "_").replace("!","inv").replace("'", "d")

        sequential_table[signal]   = (signal_rep, 1)
        seq_table_lookup[new_name] = (signal_rep, 1)
        sequential_prev[new_name] = signal
        sequential_next[signal] = new_name


#
# CARRY ADDERS
#

mac_output = []

for i in range(c_width):
    out_bit = partials[i][0][1]
    for k in range(n_stages):
        Add_Pipe(out_bit)
        out_bit = sequential_next[out_bit]

    mac_output.append(out_bit)

mac_output.reverse()


#
# max delay
#

max_delay = 0
max_path_to = ""
for signal in signal_delays:
    if (signal_delays[signal] > max_delay):
        max_delay = signal_delays[signal]
        max_path_to = signal

delays = list(signal_delays.items())
delays.sort(key = lambda x : x[1])
for i in range(n_stages):
    print(i, delays[(len(delays) // n_stages) * i][1], delays[(len(delays) // n_stages) * i][1] / max_delay)
    

#
# RETIMING (Finally)
#


#print(wires["add_outs_s_15[4]"].driving, wires["add_outs_s_15[4]"].driver)

obsolete_wire = []
retime_count = [0] * (n_stages - 1)

skip_module = []

for s in range(n_stages - 1):

    for d in sequential_table:
        if (not d in signal_delays): continue
        q = f"p{sequential_table[d][1]}_" + sequential_table[d][0]
        signal_delays[q] = signal_delays[d]

    wires = {}
    for m_name in modules:
        module = modules[m_name]
        if (module.type == "Booth"): continue

        for inp in module.inputs:
            if (not inp[1] in wires): 
                wires[inp[1]] = Wire(inp[1])

                if (inp[1] in signal_delays):
                    wires[inp[1]].comb_delay = signal_delays[inp[1]]

            wires[inp[1]].driving.append(m_name)

        for out in module.outputs:
            if (not out[1] in wires): 
                wires[out[1]] = Wire(out[1])

                if (out[1] in signal_delays):
                    wires[out[1]].comb_delay = signal_delays[out[1]]

            wires[out[1]].driver.append(m_name)

    #for wire in wires:
    #    print(wire, wires[wire].driver, wires[wire].driving)

    cap_time = portion[s] * max_delay

    max_condition = False
    if (portion[s] == 0):
        max_condition = True
        print("[Retiming constrait] MAX CONSTRAIT")
    else:
        print("[Retiming constrait]", cap_time, "/", max_delay)


    retiming_ready = []
    output_depend = {}
    for m_name in modules:
        module = modules[m_name]
        if (module.type == "Booth"): continue

        #print(m_name)
        output_depend[m_name] = 0
        for output in module.outputs:
            #print(" ", m_name, output[1], wires[output[1]].driving)
            output_depend[m_name] += len(wires[output[1]].driving)

        
        #print(module.outputs, output_depend[m_name])
        #output_depend[m_name] = len(module.outputs)
        if (output_depend[m_name] == 0):
            retiming_ready.append(m_name)

    #for w_name in wires:
    #    wire = wires[w_name]
    #    if (len(wire.driving) == 0):
    #        for driver in wire.driver:
    #            output_depend[driver] -= 1
    #            if (output_depend[driver] == 0):
    #                retiming_ready.append(driver)
    #    #print(w_name, wire.driver, wire.driving)

    while (len(retiming_ready) > 0):
        #print(output_depend["Normal_Adder_15_4"])
        
        module = modules[retiming_ready[-1]]
        retiming_ready = retiming_ready[:-1]

        condition = False
        
        # Prev_overtime (prev > cap_time)
        #for inp in module.inputs:
        #    if (wires[inp[1]].comb_delay > cap_time): condition = True

        # Next_overtime (prev < cap_time)
        #for out in module.outputs:
        #    if (wires[out[1]].comb_delay > cap_time): condition = True

        max_input_delay = 0
        min_output_delay = 0
        for inp in module.inputs:
            if (wires[inp[1]].comb_delay > max_input_delay) : max_input_delay = wires[inp[1]].comb_delay
        for out in module.outputs:
            if (wires[out[1]].comb_delay > min_output_delay): min_output_delay = wires[out[1]].comb_delay    

        #print(module.name, max_input_delay, min_output_delay, cap_time)

        avg = (max_input_delay + min_output_delay) / 2
        if (avg > cap_time): condition = True

        #if (max_condition):
        #    condition = False
        #    seq_count = 0
        #    for inp in module.inputs:
        #        inp_has_seq = (inp[1] in sequential_prev and sequential_prev[inp[1]] not in obsolete_wire)
        #        if (inp_has_seq): 
        #            seq_count += 1
        #        if (not inp_has_seq):
        #            condition = True
        #            seq_count -= 1

        skip_condition = True
        for inp in module.inputs:
            is_seq = (inp[1] in sequential_prev and sequential_prev[inp[1]] not in obsolete_wire)
            if (not is_seq):
                skip_condition = False

        if (skip_condition):
            condition = False

        if (condition):
            print(f"[Retiming {s+1}]", module.name)
            retime_count[s] += 1
            for i in range(len(module.outputs)):
                # Remove one layer of sequential
                out = module.outputs[i][1]
                if (not out in sequential_table):
                    Add_Pipe(out)
                    #print(out)

                #print("  ", module.outputs[i][1], f"p{sequential_table[out][1]}_" + sequential_table[out][0])
                module.outputs[i] = (module.outputs[i][0], sequential_next[out])
                #module.outputs[i] = (module.outputs[i][0], f"p{sequential_table[out][1]}_" + sequential_table[out][0])
                obsolete_wire.append(out)
            
            flag_no_previous = True
            for i in range(len(module.inputs)):
                #print(module, module.inputs)
                inp = module.inputs[i][1]
                # Remove dependency
                for driver in wires[inp].driver:
                    #print("  ", inp, wires[inp].driver)
                    #print(driver)
                    flag_no_previous = False
                    output_depend[driver] -= 1
                    if (output_depend[driver] == 0):
                        retiming_ready.append(driver)
                # Add one layer of sequential
                
                Add_Pipe(inp)
                new_name = sequential_next[inp]
                #new_name = f"p{sequential_table[inp][1]}_" + sequential_table[inp][0]
                # Move all signals to its sequential
                #for driving in wires[inp].driving:
                #    for j in range(len(modules[driving].outputs)):
                #        if (modules[driving].outputs[j][1] == inp):
                #            modules[driving].outputs[j][1] = new_name
                #print("  ", module.inputs[i][1], new_name)
                module.inputs[i] = (module.inputs[i][0], new_name)

            if (flag_no_previous):
                skip_module.append(module)

    #print(retiming_ready)
    #print(output_depend)

#print(sequential_table)

#
# Create DFFs
#

#print(obsolete_wire)

i = 0
for seq in sequential_table:
    if (seq in obsolete_wire): continue

    create_DFF(f"DFF_{i}", d = seq,
                           q = sequential_next[seq])
                           #q = f"p{sequential_table[seq][1]}_" + sequential_table[seq][0])
    i += 1

stage_dff = [0] * max(c_width, n_stages)
for seq in sequential_table:
    if (seq in obsolete_wire): continue

    stage = 0
    #while (seq in seq_table_lookup and seq not in obsolete_wire):
    #    seq = f"p{seq_table_lookup[seq][1] - 1}_" + seq_table_lookup[seq][0]
    #    stage += 1

    while (seq in sequential_prev):
        seq = sequential_prev[seq]
        stage += 1

    #print(stage)
    stage_dff[stage] += 1


#
# Module Code generation
#

module_code = ""
for module in modules:
    module_code += modules[module].get_code() + "\n"

retime_report = ""
for i in range(n_stages - 1):
    retime_report += f"//  Stage {i + 1}\n"
    retime_report += f"//      Time require   ={portion[i] * max_delay : .4}\n"
    retime_report += f"//      Retiming Count = {retime_count[i]}\n"
    retime_report += f"//      DFFs Count     = {stage_dff[i]}\n"
retime_report += f"//  Output\n"
retime_report += f"//      DFFs Count     = {stage_dff[n_stages - 1]}\n"

module_counts = {}
for module in modules:
    types = modules[module].type
    
    if (types not in module_counts):
        module_counts[types] = 0
    module_counts[types] += 1

module_report = f"//  Sub-Modules List:\n"
for types in module_counts:
    module_report += f"//      {types :15} : {module_counts[types]}\n"

all_wire = []
for module in modules:
    for output in modules[module].outputs:
        if not ("[" in output[1] and "]" in output[1]):
            all_wire.append(output[1])

signal_code += "\n"
if len(all_wire) > 0:
    signal_code += "wire " + ", ".join(all_wire) + ";"


#
# Code generation
#

description = \
f"""
//==================================================================
//========================== Description ===========================
//
//  Config:
//      Cumulator bits    = {c_width}
//      Stage cut portion = {portion}
//
//  Delay model:
//      fa_c  = {delay_fa_c}
//      fa_s  = {delay_fa_s}
//      ha_c  = {delay_ha_c}
//      ha_s  = {delay_ha_s}
//
//==================================================================
"""


ha_code = \
"""
module HA (input x, input y, output s, output c);
    assign s = x ^ y;
    assign c = x && y;
endmodule
"""

fa_code = \
"""
module FA (input x, input y, input z, output s, output c);
    assign s = x ^ y ^ z;
    assign c = (x && y) || (y && z) || (z && x);
endmodule
"""

dff_code = \
"""
module DFF (input clk, input rst_n, input d, output reg q);
    always @(posedge clk, negedge rst_n) begin
        if (!rst_n) q <= 0;
        else        q <= d;
    end
endmodule
"""

reset_gate_code = \
"""
module Reset_Gate (input in, input reset, output out);
    //assign out = reset? 0 : in;
    assign out = (!reset) && in; //Why EDA is this faster?
endmodule
"""

full_module_code = \
f"""
module Custom_Multiplier(
    input clk, rst_n,

    input [11:0] a,
    input [11:0] b,
    input [11:0] c,
    input [11:0] d,
    input  [1:0] x_0, y_0,

    output [11:0] out
);

reg [11:0] tops [3:0];
reg [11:0] mid1;
reg [11:0] mid2; // neg

reg [11:0] bot1 [1:0];
reg [11:0] bot2 [1:0]; // neg

wire [11:0] neg_mid2;
wire [11:0] neg_bot2 [1:0];

wire [27:0] cout;

assign neg_mid2    = ~mid2;
assign neg_bot2[0] = ~bot2[0];
assign neg_bot2[1] = ~bot2[1];

always @(*) begin
    tops[0] = a;
    tops[1] = (x_0 == 0)? a : b;
    tops[2] = (y_0 == 0)? a : c;
    tops[3] = (y_0 == 0)? ((x_0 == 0)? a : b):
                          ((x_0 == 0)? c : d);
    
    mid1 = 0;
    case ({"{2'b0, y_0, 2'b0, x_0}"})
        8'h01: mid1 = a;
        8'h02: mid1 = b;
        8'h10: mid1 = a;
        8'h11: mid1 = a;
        8'h12: mid1 = b;
        8'h20: mid1 = c;
        8'h21: mid1 = c;
        8'h22: mid1 = d;
    endcase
    
    mid2 = 0;
    case ({"{2'b0, y_0, 2'b0, x_0}"})
        8'h01: mid2 = b;
        8'h02: mid2 = a;
        8'h10: mid2 = c;
        8'h11: mid2 = d;
        8'h12: mid2 = c;
        8'h20: mid2 = a;
        8'h21: mid2 = b;
        8'h22: mid2 = a;
    endcase

    if (x_0 == 0 || y_0 == 0) begin
        bot1[0] = 0;
        bot1[1] = 0;

        bot2[0] = 0;
        bot2[1] = 0;
    end
    else begin
        bot1[0] = (x_0 == y_0)? a : b;
        bot1[1] = (x_0 == y_0)? d : c;

        bot2[0] = (x_0 == y_0)? b : a;
        bot2[1] = (x_0 == y_0)? c : d;
    end
end

//==================================================================
// Signals (Generated)
//==================================================================
{signal_code}

//==================================================================
// Submodules (Generated)
//==================================================================
{module_code}

//==================================================================
// Output
//==================================================================
assign cout = { "{" + ", ".join(mac_output) + "}" };
assign out = cout >> 16;

endmodule
"""

seperation_lines = \
"""
//=========================== Submodules ===========================//
"""

generation_report = \
f"""
//==================================================================
//============================= Report =============================
//
//  Combinational data:
//      Max Delay         = {max_delay}
//      Path to           = {max_path_to}
//
{module_report}//
{retime_report}//  
//==================================================================
"""

#
# Export to file
#

with open(output_code_path + f"Custom_Multiplier_pipe{n_stages}.v", "w") as f:
    f.write(description)
    f.write(full_module_code)
    f.write(seperation_lines) #----
    f.write(ha_code)
    f.write(fa_code)
    f.write(dff_code)
    f.write(reset_gate_code)
    f.write(generation_report)

print(generation_report)
