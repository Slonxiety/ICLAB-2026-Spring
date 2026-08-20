# Lab 08

## Production & Final

Performance = Cycle * Area * Power$^2$ 
Cycle Time = 20ns

| Version | Cycle | Power   | Area    | Performance | Details                                                        |
| ------- | ----- | ------- | ------- | ----------- | -------------------------------------------------------------- |
| v1      | 100   | ~5.0 m  | ~150000 | -           |                                                                |
| v2      | 100   | ~7.0 m  | ~110000 | -           | Clock gate fanout change from 1 to 8-10                        |
| final   | 100   | 2.705 m | 114774  | 83.98       | Add register between mux to multiplier to reduce glitch power |

Cycle counts are the result of TA's pattern, which contains 100 cases.

