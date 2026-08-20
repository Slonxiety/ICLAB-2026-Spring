
# Final Project

## Production & Final

Performance 1 = Cycle * Cycle Time * APR Area
Performance 2 = Cycle * Cycle Time * Average Power * Peak Power

| Version      | Cycle  | CT   | APR Area | Avg P.  | Peak P. | Perf 1  | Perf 2 | Details                                                   |
| ------------ | ------ | ---- | -------- | ------- | ------- | ------- | ------ | --------------------------------------------------------- |
| v0 (from MP) | 92476  | ~4.2 | ~537000  | ~30 m   | ~200 m  | -       | -      |                                                           |
| v1           | ~72000 | ~4.0 | -        | -       | -       | -       | -      | Total rebuilt                                             |
| v2           | ~74000 | ~4.0 | -        | -       | ~82m    | -       | -      | Instruction fetched early from cache to reduce peak power |
| final_wocg   | 76414  | 3.5  | -        | ~13m    | ~66m    | -       | -      | Switch to multi-cycle booth multiplier for lower CT       |
| final        | 76414  | 3.8  | 410717   | 9.218 m | 66.4 m  | 119.3 B | 177.7  | Clock gated the cpu                                       |

Cycle counts are the result of TA's pattern, which has 952 instructions on both core, and is equal to MP's pattern.

## Tool

### Memory Sim

Since this project had the demo's pattern available, we could do profiling on it. This python code simulate different cache design, and output the delay and number of accesses.

Mostly by AI.

### IO pad placer

This is the modified version of Lab12's io_pad_placer. Bit selection for signal are not necessary now. 

The code is mostly modified by AI, so it might accidentally break many thing. Anyway, at least what the code generated work.

### Copy From 09

This script copies files from an extracted submission under 09_SUBMIT into their corresponding locations in the official workflow.

Place the script in the workflow root and run `./copy_from_09 iclab127`, replacing iclab127 with the account name.
