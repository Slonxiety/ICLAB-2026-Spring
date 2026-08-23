# Lab 05

## Production & Final

Performance = (Cycle * Cycle Time) * Area * Non-Comb Area

| Version    | Cycle | CT   | Area    | Non-Comb | Performance | Details                             |
| ---------- | ----- | ---- | ------- | -------- | ----------- | ----------------------------------- |
| v1         | -     | ~8.5 | -       | -        | -           | Bug: Overflow at Interpolation edge |
| v2         | -     | ~8.5 | -       | -        | -           | v1 bug fixed                        |
| v3 (final) | 42998 | 6.7  | 2863516 | 137251   | 113.2 Qi    | remove div 3 div 9 for lower CT     |

Cycle counts are the result of TA's pattern, which is per diffusion iteration.\
I forgot to record the data for v1 and v2, but it should be roughly the same
with v3 except for CT.

## PATTERN

I thank my allies' for the patterns! :D
