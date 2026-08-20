
# Lab 11

## Final

Performance = Cycle * (APR Cycle Time * APR Area)

| Version | Cycle | SYN CT | APR CT | SYN Area | APR Area | Performance | Details |
| ------- | ----- | ------ | ------ | -------- | -------- | ----------- | ------- |
| final   | 17959 | 10.6   | 11.2   | 1635640  | 4447965  | 894.7 B     |         |

## Pattern

The TA already provided the demo's pattern. This python pattern is copied from lab 02, but add two feature: loading lsc gain map and output lsc multiply coefficient in `output ext/lsc_G.txt`, which could be built into constant table lookup in verilog.
