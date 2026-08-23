# Lab 01

## Production & Final

Performance = Cycle Time * Area

| Version    | CT   | Area   | Performance | Details                        |
| ---------- | ---- | ------ | ----------- | ------------------------------ |
| v1         | 10.5 | 204481 | 2.147 M     |                                |
| v2 (final) | 9.8  | 178420 | 1.7486 M    | v1 + gate level optimize       |
| v2-1       | 9.8  | 176754 | 1.7322 M    | v2 + sum constraint optimize   |
| v3         | 12.5 | 167842 | 2.098 M     | sorting network implementation |
| v4         | 12   | 182273 | 2.1873 M    | balance sort implementation    |

## Pattern

- `shared.py`: shared utility
- `verify.py`: verify pattern correctness
- `generate.py`: generate pattern

## Tool: Sorting Network Generator

Generate cmp_and_swap submodule lists according to the given sorting network 

More about sorting network:\
https://bertdobbelaere.github.io/sorting_networks.html
