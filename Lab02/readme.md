
# Lab 02

## Production & Final

Performance = Cycle * Cycle Time * Area$^2$

| Version | Cycle | CT  | Area   | Performance | Details                            |
| ------- | ----- | --- | ------ | ----------- | ---------------------------------- |
| v1      | 256   | 7.0 | 634794 | 722.109 T   |                                    |
| v2      | 256   | 5.0 | 686210 | 602.731 T   | v1 + deeper pipeline               |
| v3      | 256   | 5.0 | 686396 | 603.059 T   | v2 but table flipping for padding  |
| final   | 256   | 4.0 | 672860 | 463.608 T   | v3 + weighted multiplier pipelined |

Cycle count is per pattern.

## Pattern

- `shared.py`: shared utility
- `verify.py`: verify pattern correctness
- `generate.py`: generate pattern
    - lsc_extreme could be toggled on for edge case lsc generation

## Tool: Mult Generator

This tool was used to generate smaller and deeper pipelined weighted multiplier.

It was originally a tool for MAC generation. The general multiplier was replaced with weighted multiplier, and the accumulator part removed, so it could be used for this lab.

`ISP_retime_v1.v` and `ISP_retime_v2.v` are the process of converting LSC's bilinear interpolation process into weighted multiplier that has smaller area and could be retimed.

I had planned to release the mac generator as an independent repo, but I had been lazy for the past months. 
