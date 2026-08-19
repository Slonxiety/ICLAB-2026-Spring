
def get_cmp_swap_module_code():
    return """
module Cmp_Swap(
    input [16:0] in_pair_1,
    input [16:0] in_pair_2,

    output [16:0] out_pair_1,
    output [16:0] out_pair_2
);

assign out_pair_1[16] = in_pair_1[16] || in_pair_2[16];
assign out_pair_2[16] = in_pair_1[16] && in_pair_2[16];

assign out_pair_1[15:0] = in_pair_2[16]? in_pair_2[15:0] : in_pair_1[15:0];
assign out_pair_2[15:0] = in_pair_2[16]? in_pair_1[15:0] : in_pair_2[15:0];

endmodule
"""

def get_input_name(id):
    return f"input_pairs[{id}]"

inter_name = "inter_pairs"

def get_output_name(id):
    return f"out_layer_{id}"

cmp_swap_pairs = \
    [(0, 2), (1, 3), (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7), (0, 1), (2, 3), (4, 5), (6, 7), (2, 4), (3, 5), (1, 4), (3, 6), (1, 2), (3, 4), (5, 6),] + \
    [(8, 10), (9, 11), (12, 14), (13, 15), (8, 12), (9, 13), (10, 14), (11, 15), (8, 9), (10, 11), (12, 13), (14, 15), (10, 12), (11, 13), (9, 12), (11, 14), (9, 10), (11, 12), (13, 14)] + \
    [(0, 15), (1, 14), (2, 13), (3, 12), (4, 11), (5, 10), (6, 9), (7, 8)]

# --------------------------------- Execution ---------------------------------
def get_inter_name(id):
    return f"{inter_name}[{id}]"

n_inputs = 0
for (a, b) in cmp_swap_pairs:
    n_inputs = max(n_inputs, a, b)

def main():
    current_name = [get_input_name(i) for i in range(n_inputs + 1)]

    inter_id = 0
    inst_lines = []

    for i, (a, b) in enumerate(cmp_swap_pairs):

        in1 = current_name[a]
        in2 = current_name[b]

        future_pairs = cmp_swap_pairs[i+1:]

        # check future usage
        a_used = any(a in pair for pair in future_pairs)
        b_used = any(b in pair for pair in future_pairs)

        if a_used:
            out1 = get_inter_name(inter_id)
            inter_id += 1
        else:
            out1 = get_output_name(a)

        if b_used:
            out2 = get_inter_name(inter_id)
            inter_id += 1
        else:
            out2 = get_output_name(b)

        inst_lines.append(f"Cmp_Swap u_cmp_swap_{i} (.in_pair_1({in1}), .in_pair_2({in2}), .out_pair_1({out1}), .out_pair_2({out2}));")

        current_name[a] = out1
        current_name[b] = out2

    # wire declaration
    wire_decl = f"wire [16:0] {inter_name} [{inter_id - 1}:0];\n"

    print(get_cmp_swap_module_code())
    print(wire_decl)
    print("\n".join(inst_lines))

    return wire_decl, inst_lines

if __name__ == "__main__":
    main()