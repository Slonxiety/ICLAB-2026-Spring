import random
from pathlib import Path
from dataclasses import dataclass
from typing import List, Tuple, Optional

@dataclass(frozen=False)
class Image:
    pixels: List[List[int]]

    @classmethod
    def Blank(cls, width: int, height: int) -> 'Image':
        return cls([[0 for _ in range(width)] for _ in range(height)])

    @classmethod
    def Create_From_List(cls, width: int, height: int, list: List[int]) -> 'Image':
        return cls([list[width * i : width * (i + 1)] for i in range(height)])

    @classmethod
    def Equal(cls, left: 'Image', right: 'Image') -> bool:
        return left.pixels == right.pixels

    def to_string_hex(self) -> str:
        lines = []
        for row in self.pixels:
            formatted_row = [f"{val:X}" for val in row]
            lines.append(" ".join(formatted_row))
            
        return "\n".join(lines)

    def to_string_decimal(self) -> str:
        lines = []
        for row in self.pixels:
            formatted_row = [f"{val}" for val in row]
            lines.append(" ".join(formatted_row))
            
        return "\n".join(lines)

def generate_random_image(width: int, height: int, min: int, max: int, extreme: bool = False) -> Image:
    small = (max - min) // 200
    def generate_num():
        if extreme:
            if random.random() < 0.5: 
                return random.randint(min, min + small)
            else:
                return random.randint(max - small, max)
        else:
            return random.randint(min, max)

    pixels = [[generate_num() for _ in range(width)] for _ in range(height)]

    return Image(pixels)

@dataclass(frozen=False)
class Testcase:
    raw_image: Image
    output_images: List[Image] # R, G, B

@dataclass(frozen=False)
class LSC_Gain:
    r_param:  Image # 6x6
    gr_param: Image # 6x6
    gb_param: Image # 6x6
    b_param:  Image # 6x6
    G: Image # 16x16

@dataclass(frozen=False)
class Testcase_Midpoints:
    blc_image: Image
    lsc_image: Image
    dpc_image: Image
    demosaicing_images: List[Image] # R, G, B

# ---------------------------------------------------------------------#
#                           Generator                                  #
# ---------------------------------------------------------------------#

def generate_lsc_gain(extreme: bool = False) -> LSC_Gain:
    params = []
    for i in range(4):
        params.append(generate_random_image(6, 6, 1024, 2048, extreme))

    return LSC_Gain(params[0], params[1], params[2], params[3], Image.Blank(16, 16))

def generate_testcase(extreme: bool = False) -> Testcase:
    raw_image = generate_random_image(16, 16, 0, 4095, extreme)
    
    return Testcase(raw_image, [Image.Blank(16, 16), Image.Blank(16, 16), Image.Blank(16, 16)])

# ------------------------------------------------------------------#
#                           Solver                                  #
# ------------------------------------------------------------------#
def solve_G(lsc_gain: LSC_Gain, debug: bool = False):    
    for y in range(16):
        for x in range(16):
            x0 = min(x // 3, 4)
            y0 = min(y // 3, 4)
            rx = min(x - 3 * x0, 2)
            ry = min(y - 3 * y0, 2)
            dx = (rx * 256 + 1) // 3
            dy = (ry * 256 + 1) // 3
            ix = 256 - dx
            iy = 256 - dy
            
            if (y % 2 == 0 and x % 2 == 0):   param = lsc_gain.r_param
            elif (y % 2 == 0 and x % 2 == 1): param = lsc_gain.gr_param
            elif (y % 2 == 1 and x % 2 == 0): param = lsc_gain.gb_param
            else:                             param = lsc_gain.b_param

            gain_arr = [param.pixels[y0][x0], param.pixels[y0][x0 + 1], 
                        param.pixels[y0 + 1][x0], param.pixels[y0 + 1][x0 + 1]]
            weight_arr = [ix * iy, dx * iy, ix * dy, dx * dy]
            G = (gain_arr[0] * weight_arr[0] + gain_arr[1] * weight_arr[1] + 
                 gain_arr[2] * weight_arr[2] + gain_arr[3] * weight_arr[3] + 32768) // 65536

            lsc_gain.G.pixels[y][x] = G

            if debug:
                print(f"G({y:2}, {x:2}) = {G} = {gain_arr} * {weight_arr}")

def solve_testcase(testcase: Testcase, lsc_gain: LSC_Gain) -> Testcase_Midpoints:
    midpoint = Testcase_Midpoints(Image.Blank(16, 16), Image.Blank(16, 16), Image.Blank(16, 16),
                                  [Image.Blank(16, 16), Image.Blank(16, 16), Image.Blank(16, 16)])

    apply_blc(testcase.raw_image, midpoint.blc_image)

    lsc_multiply(midpoint.blc_image, lsc_gain.G, midpoint.lsc_image)

    apply_dpc(midpoint.lsc_image, midpoint.dpc_image)

    apply_demosaicing(midpoint.dpc_image, midpoint.demosaicing_images)

    apply_cmm(midpoint.demosaicing_images, testcase.output_images)

    return midpoint

def apply_blc(in_image: Image, out_image: Image):
    for y in range(16):
        for x in range(16):
            if (y % 2 == 0 and x % 2 == 0):   B = 64
            elif (y % 2 == 0 and x % 2 == 1): B = 48
            elif (y % 2 == 1 and x % 2 == 0): B = 52
            else:                             B = 72
            out_image.pixels[y][x] = max(in_image.pixels[y][x] - B, 0)

def lsc_multiply(in_image: Image, gain_image: Image, out_image: Image):
    for y in range(16):
        for x in range(16):
            out_image.pixels[y][x] = min((in_image.pixels[y][x] * gain_image.pixels[y][x] + 512) // 1024, 4095)

def apply_dpc(in_image: Image, out_image: Image):
    def get_median_and_sad(list: List[int]) -> Tuple[int, int]:
        list.sort()

        if len(list) % 2 == 1:
            median = list[len(list) // 2]
        else:
            median = (list[len(list) // 2 - 1] + list[len(list) // 2]) // 2

        sad = 0
        for val in list:
            sad += abs(val - median)

        return median, sad

    for y in range(16):
        for x in range(16):
            # Get window
            window = Image.Blank(5, 5)
            for j in range(5):
                for i in range(5):
                    wy = y + (j - 2)
                    wx = x + (i - 2)
                    if wy < 0: wy = -wy
                    if wx < 0: wx = -wx
                    if wy >= 16: wy = 30 - wy
                    if wx >= 16: wx = 30 - wx

                    window.pixels[j][i] = in_image.pixels[wy][wx]

            # Find median & SAD
            tuples = []
            # H
            med, sad = get_median_and_sad([window.pixels[2][0], window.pixels[2][1], window.pixels[2][3], window.pixels[2][4]])
            tuples.append((sad, 0, med))
            
            # V
            med, sad = get_median_and_sad([window.pixels[0][2], window.pixels[1][2], window.pixels[3][2], window.pixels[4][2]])
            tuples.append((sad, 1, med))
            
            # D1
            med, sad = get_median_and_sad([window.pixels[0][0], window.pixels[1][1], window.pixels[3][3], window.pixels[4][4]])
            tuples.append((sad, 2, med))
            
            # D2
            med, sad = get_median_and_sad([window.pixels[4][0], window.pixels[3][1], window.pixels[1][3], window.pixels[0][4]])
            tuples.append((sad, 3, med))

            tuples.sort()
            P = in_image.pixels[y][x]
            target = tuples[0][2]
            
            if (abs(P - target) > 320):
                out_image.pixels[y][x] = target
            else:
                out_image.pixels[y][x] = P

def apply_demosaicing(in_image: Image, out_images: List[Image]):
    r_out_image = out_images[0]
    g_out_image = out_images[1]
    b_out_image = out_images[2]

    for y in range(16):
        for x in range(16):
            # Get window
            window = Image.Blank(3, 3)
            for j in range(3):
                for i in range(3):
                    wy = y + (j - 1)
                    wx = x + (i - 1)
                    if wy < 0: wy = -wy
                    if wx < 0: wx = -wx
                    if wy >= 16: wy = 30 - wy
                    if wx >= 16: wx = 30 - wx

                    window.pixels[j][i] = in_image.pixels[wy][wx]
            # R
            if (y % 2 == 0 and x % 2 == 0):
                r_out_image.pixels[y][x] = window.pixels[1][1]
                g_out_image.pixels[y][x] = (window.pixels[0][1] + window.pixels[2][1] + window.pixels[1][0] + window.pixels[1][2]) // 4
                b_out_image.pixels[y][x] = (window.pixels[0][0] + window.pixels[0][2] + window.pixels[2][0] + window.pixels[2][2]) // 4

            # GR
            elif (y % 2 == 0 and x % 2 == 1):
                r_out_image.pixels[y][x] = (window.pixels[1][0] + window.pixels[1][2]) // 2
                g_out_image.pixels[y][x] = window.pixels[1][1]
                b_out_image.pixels[y][x] = (window.pixels[0][1] + window.pixels[2][1]) // 2
            
            # GB
            elif (y % 2 == 1 and x % 2 == 0):
                r_out_image.pixels[y][x] = (window.pixels[0][1] + window.pixels[2][1]) // 2
                g_out_image.pixels[y][x] = window.pixels[1][1]
                b_out_image.pixels[y][x] = (window.pixels[1][0] + window.pixels[1][2]) // 2
            
            # B
            else:
                r_out_image.pixels[y][x] = (window.pixels[0][0] + window.pixels[0][2] + window.pixels[2][0] + window.pixels[2][2]) // 4
                g_out_image.pixels[y][x] = (window.pixels[0][1] + window.pixels[2][1] + window.pixels[1][0] + window.pixels[1][2]) // 4
                b_out_image.pixels[y][x] = window.pixels[1][1]

def apply_cmm(in_images: List[Image], out_images: List[Image]):
    r_in_image = in_images[0]
    g_in_image = in_images[1]
    b_in_image = in_images[2]
    for y in range(16):
        for x in range(16):
            r = (1100 * r_in_image.pixels[y][x] +  -50 * g_in_image.pixels[y][x] +  -50 * b_in_image.pixels[y][x] + 512) // 1024
            g = ( -50 * r_in_image.pixels[y][x] + 1100 * g_in_image.pixels[y][x] +  -50 * b_in_image.pixels[y][x] + 512) // 1024
            b = ( -50 * r_in_image.pixels[y][x] +  -50 * g_in_image.pixels[y][x] + 1100 * b_in_image.pixels[y][x] + 512) // 1024

            out_images[0].pixels[y][x] = max(0, min(r, 4095))
            out_images[1].pixels[y][x] = max(0, min(g, 4095))
            out_images[2].pixels[y][x] = max(0, min(b, 4095))
