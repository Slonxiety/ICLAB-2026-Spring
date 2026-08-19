from shared import *

def read_hex_file(filepath: Path) -> List[int]:
    with open(filepath, "r") as f:
        lines = [line.strip() for line in f if line.strip()]

    lines = filter(None, lines)
    lines = filter(lambda line: ("//" not in line), lines)
    
    ret = []
    for line in lines:
        for hex in line.split():
            ret.append(int(hex, 16))
    
    return ret

def main(folder_path: Path):
    gain_arr = read_hex_file(folder_path / "lsc_gain_map.txt")
    lsc_gain = LSC_Gain(Image.Create_From_List(6, 6, gain_arr[  0: 36]),
                        Image.Create_From_List(6, 6, gain_arr[ 36: 72]),
                        Image.Create_From_List(6, 6, gain_arr[ 72:108]),
                        Image.Create_From_List(6, 6, gain_arr[108:144]),
                        Image.Blank(16, 16))
    solve_G(lsc_gain)

    input_arr = read_hex_file(folder_path / "input.txt")
    out_r_arr = read_hex_file(folder_path / "output_r_ccm.txt")
    out_g_arr = read_hex_file(folder_path / "output_g_ccm.txt")
    out_b_arr = read_hex_file(folder_path / "output_b_ccm.txt")
    for i in range(len(input_arr) // 256):
        testcase = Testcase(Image.Create_From_List(16, 16, input_arr[256 * i : 256 * (i + 1)]), 
                            [Image.Blank(16, 16), Image.Blank(16, 16), Image.Blank(16, 16)])
        midpoint = solve_testcase(testcase, lsc_gain)
        
        ans_r = Image.Create_From_List(16, 16, out_r_arr[256 * i : 256 * (i + 1)])
        ans_g = Image.Create_From_List(16, 16, out_g_arr[256 * i : 256 * (i + 1)])
        ans_b = Image.Create_From_List(16, 16, out_b_arr[256 * i : 256 * (i + 1)])


        if Image.Equal(testcase.output_images[0], ans_r) and \
           Image.Equal(testcase.output_images[1], ans_g) and \
           Image.Equal(testcase.output_images[2], ans_b):
            print(f"Pass testcase {i}")
        else:
            print(f"Fail testcase {i}")
            print("Gain Equivalent:")
            print(lsc_gain.G.to_string_decimal())
            print("Raw Image:")
            print(testcase.raw_image.to_string_decimal())
            print("BLC Image:")
            print(midpoint.blc_image.to_string_decimal())
            print("LSC Image:")
            print(midpoint.lsc_image.to_string_decimal())
            print("DPC Image:")
            print(midpoint.dpc_image.to_string_decimal())

            print("Demosaicing Image(R):")
            print(midpoint.demosaicing_images[0].to_string_decimal())
            print("Demosaicing Image(G):")
            print(midpoint.demosaicing_images[1].to_string_decimal())
            print("Demosaicing Image(B):")
            print(midpoint.demosaicing_images[2].to_string_decimal())

            print("Output Image (R, From solver):")
            print(testcase.output_images[0].to_string_decimal())
            print("Output Image (R, From file):")
            print(ans_r.to_string_decimal())

            print("Output Image (G, From solver):")
            print(testcase.output_images[1].to_string_decimal())
            print("Output Image (G, From file):")
            print(ans_g.to_string_decimal())

            print("Output Image (B, From solver):")
            print(testcase.output_images[2].to_string_decimal())
            print("Output Image (B, From file):")
            print(ans_b.to_string_decimal())

            break


if __name__ == "__main__":
    main(
        folder_path = Path("from cs group 2/")
    )