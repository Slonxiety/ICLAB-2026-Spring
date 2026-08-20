from shared import *
from collections import defaultdict

def main(total_case: int, folder_path: Path, lsc_extreme: bool = False):
    testcases = []

    lsc_gain = generate_lsc_gain(lsc_extreme)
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