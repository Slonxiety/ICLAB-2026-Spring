
# Midterm Project

## Production & Final

### DCCPU

Performance = Cycle * Cylce Time * Area$^2$

| Version | Cycle | CT  | Area   | Performance | Details |
| ------- | ----- | --- | ------ | ----------- | ------- |
| final   | 92476 | 4.2 | 245350 | 23.38 Qi    |         |

Cycle counts are the result of TA's pattern, which has 952 instructions on both core.

### Pattern

Known issue of `PATTERN.v`:
- Arithmetic overflow might occurs (despite truncating value. The chances of value summing pass boundary still exist.)
- Address of sequential data access might be larger than 200
- This would infiniter loop in check register value ``(j = 0; j < 8; j--)``. Since it would wrongfully modified late into production, it was not caught in time.
- Since the pattern had been shift into parallel exexution check (one golden and one copy in pattern), dram data should only be checked against the copy one. Otherwise, the pattern would always fail if DUT execute the instruction in order that changes the dram write order.
- A better interface for creating instruction is proposed by not fulfilled due to time pressure. The purposal: `pc = write_inst(core, pc, r_inst(I_ADD, 3, 4, 5));
`

