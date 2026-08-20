from shared import *
from collections import defaultdict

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

def main(total_case: int, folder_path: Path, lsc_extreme: bool = False):
    testcases = []

    #lsc_gain = generate_lsc_gain(lsc_extreme)
    gain_arr = read_hex_file("lsc_gain_map.txt")
    lsc_gain = LSC_Gain(Image.Create_From_List(6, 6, gain_arr[  0: 36]),
                        Image.Create_From_List(6, 6, gain_arr[ 36: 72]),
                        Image.Create_From_List(6, 6, gain_arr[ 72:108]),
                        Image.Create_From_List(6, 6, gain_arr[108:144]),
                        Image.Blank(16, 16))
    solve_G(lsc_gain, False)

    for i in range(total_case):
        testcase_extreme = (random.random() < 0.2)
        testcase = generate_testcase(testcase_extreme)

        solve_testcase(testcase, lsc_gain)

        testcases.append(testcase)

    folder_path.mkdir(parents = True, exist_ok = True)

    # LSC Gain
    with open(folder_path / "lsc_gain_map.txt", "w", encoding="utf-8") as f:
        f.write(lsc_gain.r_param.to_string_hex() + "\n")
        f.write(lsc_gain.gr_param.to_string_hex() + "\n")
        f.write(lsc_gain.gb_param.to_string_hex() + "\n")
        f.write(lsc_gain.b_param.to_string_hex() + "\n")
        
        print("generate file: " + f.name)

    # LSC G value
    with open(folder_path / "lsc_G.txt", "w", encoding="utf-8") as f:
        f.write(lsc_gain.G.to_string_hex())
        
        print("generate file: " + f.name)

    # Input
    with open(folder_path / "input.txt", "w", encoding="utf-8") as f:
        f.write(f"// DPC Input (RAW 12-bit HEX) [Sensor RAW = shaded + BLC offset + Defects]" + "\n")
        
        for i in range(total_case):
            f.write(f"// Pattern {i}" + "\n")
            f.write(testcases[i].raw_image.to_string_hex() + "\n")
        
        print("generate file: " + f.name)

    # R output
    with open(folder_path / "output_r_ccm.txt", "w", encoding="utf-8") as f:
        f.write("// After DPC + Demosaic + CCM - R" + "\n")
        
        for i in range(total_case):
            f.write(f"// Pattern {i}" + "\n")
            f.write(testcases[i].output_images[0].to_string_hex() + "\n")
    
        print("generate file: " + f.name)
    
    # G output
    with open(folder_path / "output_g_ccm.txt", "w", encoding="utf-8") as f:
        f.write("// After DPC + Demosaic + CCM - G" + "\n")
        
        for i in range(total_case):
            f.write(f"// Pattern {i}" + "\n")
            f.write(testcases[i].output_images[1].to_string_hex() + "\n")
    
        print("generate file: " + f.name)
    
    # B output
    with open(folder_path / "output_b_ccm.txt", "w", encoding="utf-8") as f:
        f.write("// After DPC + Demosaic + CCM - B" + "\n")
        
        for i in range(total_case):
            f.write(f"// Pattern {i}" + "\n")
            f.write(testcases[i].output_images[2].to_string_hex() + "\n")
    
        print("generate file: " + f.name)

if __name__ == "__main__":
    main(
        total_case = 1000,
        folder_path = Path("output ext/"),
        lsc_extreme = True
    )