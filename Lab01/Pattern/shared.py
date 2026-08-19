import random
from pathlib import Path
from dataclasses import dataclass
from typing import List, Tuple, Optional

@dataclass(frozen=True)
class Rect:
    layer: int
    x1: int
    y1: int
    x2: int
    y2: int
    
    def w(self) -> int:
        return self.x2 - self.x1

    def h(self) -> int:
        return self.y2 - self.y1

def generate_random_rect(layer: int) -> Rect:
    x1 = random.randint(0, 14)
    y1 = random.randint(0, 14)
    x2 = random.randint(x1 + 1, 15)
    y2 = random.randint(y1 + 1, 15)

    return Rect(layer, x1, y1, x2, y2)

def generate_random_thin_rect(layer: int) -> Rect:
    x = random.randint(0, 14)
    y1 = random.randint(0, 3)
    y2 = random.randint(11, 15)

    if random.random() < 0.5:
        return Rect(layer, x, y1, x + 1, y2)
    else:
        return Rect(layer, y1, x, y2, x + 1)

@dataclass(frozen=False)
class Testcase:
    golden_out: int
    drc_sel: int
    rects: List[Rect]

def generate_testcase(sel_layer_count: int = 8, thin: bool = False) -> Testcase:
    drc_sel = random.randint(0, 13)
    rects = []

    sel_layer = (drc_sel // 2 + 1)
    for i in range(16):
        layer = sel_layer
        while (i >= sel_layer_count) and (layer == sel_layer): # generate non-sel-layer
            layer = random.randint(0, 7)
        
        if thin:
            rect = generate_random_thin_rect(layer)
        else:
            rect = generate_random_rect(layer)

        while (rect.layer == 7) and (rect.w() < 2 or rect.h() < 2):
            rect = generate_random_rect(layer)

        rects.append(rect)
    
    random.shuffle(rects)
    return Testcase(-1, drc_sel, rects)

def solve_testcase(testcase: Testcase, debug: bool = False):
    sel_layer = (testcase.drc_sel // 2 + 1)

    image = [[0] * 17 for i in range(17)]
    for rect in testcase.rects:
        if rect.layer != sel_layer:
            continue

        if debug:
            print(rect)
        
        for i in range(16):
            for j in range(16):
                if (rect.x1 <= i) and (i < rect.x2) and (rect.y1 <= j) and (j < rect.y2):
                    image[i + 1][j + 1] |= 1
    
    if debug:
        for line in image:
            print(line)
    
    # Find borders
    upper_borders = []
    lower_borders = []

    for i in range(1, 17):
        run_start = None
        for j in range(17):
            if (image[i - 1][j] == 0 and image[i][j] == 1):
                if run_start is None:
                    run_start = j
            else:
                if run_start is not None:
                    upper_borders.append((i, run_start, j - 1))
                    run_start = None

    for i in range(0, 16):
        run_start = None
        for j in range(17):
            if (image[i + 1][j] == 0 and image[i][j] == 1):
                if run_start is None:
                    run_start = j
            else:
                if run_start is not None:
                    lower_borders.append((i, run_start, j - 1))
                    run_start = None

    left_borders = []
    right_borders = []

    for j in range(1, 17):
        run_start = None
        for i in range(17):
            if (image[i][j - 1] == 0 and image[i][j] == 1):
                if run_start is None:
                    run_start = i
            else:
                if run_start is not None:
                    left_borders.append((j, run_start, i - 1))
                    run_start = None

    for j in range(0, 16):
        run_start = None
        for i in range(17):
            if (image[i][j + 1] == 0 and image[i][j] == 1):
                if run_start is None:
                    run_start = i
            else:
                if run_start is not None:
                    right_borders.append((j, run_start, i - 1))
                    run_start = None
    
    if debug:
        print("Border upper / lower / left / right")
        print(upper_borders)
        print(lower_borders)
        print(left_borders)
        print(right_borders)

    # Find violations
    mode = testcase.drc_sel % 2 # 0 = Width, 1 = Spacing
    max_width = [2, 2, 3, 2, 2, 2, 3, 2, 4, 3, 4, 3, 5, 4][testcase.drc_sel]

    violations = 0
    if debug:           
        print("mode: ", mode, ", width: ", max_width)
    # horizontals
    for upper in upper_borders:
        for lower in lower_borders:
            # check intersect
            if (upper[1] <= lower[2]) and (lower[1] <= upper[2]):
                diff = (lower[0] - upper[0] + 1) if (mode == 0) else (upper[0] - lower[0] - 1)
                
                if not((0 < diff) and (diff < max_width)):
                    continue
                
                # check region is connected
                valid = False
                for j in range(max(upper[1], lower[1]), min(upper[2], lower[2]) + 1):
                    line_valid = True
                    if mode == 0: # check connect by 1s
                        for i in range(upper[0], lower[0] + 1):
                            if image[i][j] != 1:
                                line_valid = False
                    # Note: These cases are ignored by the TA pattern                    
                    else: # check connect by 0s
                        for i in range(lower[0] + 1, upper[0]):
                            if image[i][j] != 0:
                                line_valid = False
                    if line_valid:
                        valid = True
                        break
                
                if not valid:
                    continue

                violations += 1
                if debug:
                    print("hori", upper, lower)
    # verticals
    for left in left_borders:
        for right in right_borders:
            # check intersect
            if (left[1] <= right[2]) and (right[1] <= left[2]):
                diff = (right[0] - left[0] + 1) if (mode == 0) else (left[0] - right[0] - 1)
                
                if not((0 < diff) and (diff < max_width)):
                    continue

                # check region is connected
                valid = False
                for i in range(max(left[1], right[1]), min(left[2], right[2]) + 1):
                    line_valid = True
                    if mode == 0: # check connect by 1s
                        for j in range(left[0], right[0] + 1):
                            if image[i][j] != 1:
                                line_valid = False
                    # Note: These cases are ignored by the TA pattern     
                    else: # check connect by 0s
                        for j in range(right[0] + 1, left[0]):
                            if image[i][j] != 0:
                                line_valid = False
                    if line_valid:
                        valid = True
                        break
                
                if not valid:
                    continue

                violations += 1
                if debug:
                    print("vert", left, right)      

    testcase.golden_out = violations

### ---------------------------------------- Second tester ----------------------------------------

import os
import random

# 內建 DRC 規則表
rules = {
    0:  ('width', 1, 2), 1:  ('space', 1, 2),
    2:  ('width', 2, 3), 3:  ('space', 2, 2),
    4:  ('width', 3, 2), 5:  ('space', 3, 2),
    6:  ('width', 4, 3), 7:  ('space', 4, 2),
    8:  ('width', 5, 4), 9:  ('space', 5, 3),
    10: ('width', 6, 4), 11: ('space', 6, 3),
    12: ('width', 7, 5), 13: ('space', 7, 4)
}

def get_runs(arr):
    runs = []
    if not arr: return runs
    curr_val = arr[0]
    start = 0
    for i in range(1, len(arr)):
        if arr[i] != curr_val:
            runs.append((start, i, curr_val))
            start, curr_val = i, arr[i]
    runs.append((start, len(arr), curr_val))
    return runs

def calculate_drc_violations(drc_sel, rects):
    rule_info = rules.get(drc_sel)
    if not rule_info: return 0
    rule_type, target_layer, min_val = rule_info

    layer_rects = [r for r in rects if r[0] == target_layer and any(v != 0 for v in r)]
    if not layer_rects: return 0

    max_x = max(r[3] for r in layer_rects) + 2
    max_y = max(r[4] for r in layer_rects) + 2

    grid = [[False] * max_x for _ in range(max_y)]
    for _, x1, y1, x2, y2 in layer_rects:
        for y in range(y1, y2):
            for x in range(x1, x2):
                grid[y][x] = True

    def group_and_count(violating_runs):
        grouped = {}
        for start, end, cross_idx in violating_runs:
            grouped.setdefault((start, end), []).append(cross_idx)
        
        count = 0
        for indices in grouped.values():
            indices.sort()
            if not indices: continue
            segments = 1
            for i in range(1, len(indices)):
                if indices[i] != indices[i-1] + 1:
                    segments += 1
            count += segments
        return count

    total_violations = 0
    viol_x = set()
    for y in range(max_y):
        runs = get_runs(grid[y])
        for i, (start, end, val) in enumerate(runs):
            length = end - start
            if rule_type == 'width' and val and length < min_val:
                viol_x.add((start, end, y))
            elif rule_type == 'space' and not val and 0 < i < len(runs)-1 and length < min_val:
                viol_x.add((start, end, y))
    total_violations += group_and_count(viol_x)

    viol_y = set()
    for x in range(max_x):
        col = [grid[y][x] for y in range(max_y)]
        runs = get_runs(col)
        for i, (start, end, val) in enumerate(runs):
            length = end - start
            if rule_type == 'width' and val and length < min_val:
                viol_y.add((start, end, x))
            elif rule_type == 'space' and not val and 0 < i < len(runs)-1 and length < min_val:
                viol_y.add((start, end, x))
    total_violations += group_and_count(viol_y)

    return total_violations

def solve2(testcase: Testcase, debug):
    
    rects = []
    for rect in testcase.rects:
        rects.append([rect.layer, rect.x1, rect.y1, rect.x2, rect.y2])

    testcase.golden_out = calculate_drc_violations(testcase.drc_sel, rects)