
# Midterm Project

## Production & Final

### DCCPU

Performance = Cycle * Cylce Time * Area$^2$

| Version | Cycle | CT  | Area   | Performance | Details |
| ------- | ----- | --- | ------ | ----------- | ------- |
| final   | 92476 | 4.2 | 245350 | 23.38 Qi    |         |

Cycle counts are the result of TA's pattern, which has 952 instructions on both core.

### Pattern

Known issues in the submitted
`Final/Midterm_Project_iclab127/PATTERN_iclab127.v`:

- Arithmetic overflow is still possible. Although intermediate values are
  truncated, a sum can cross the representable boundary before truncation.
- Sequential data accesses can generate addresses beyond the intended range of
  200 words.
- If register verification detects a mismatch, its four diagnostic loops never
  terminate. In `verify_registers`, the loops use `j = j - 1` while testing
  `j < 8` or `j < 16`; they should have incremented `j`. The mistake was
  introduced late and was not caught before submission.
- The pattern contains both the original golden model and a copied model used for
  parallel-execution checking. DRAM results should be compared with the copied
  model only. Comparing against the original model can falsely fail when the DUT
  executes independent instructions in a different order and therefore changes
  the order of DRAM writes.
- A cleaner instruction-generation interface was proposed but not completed due
  to time pressure. The intended form was
  `pc = write_inst(core, pc, r_inst(I_ADD, 3, 4, 5));`.

The submitted pattern is preserved unchanged for archival accuracy; this section
records the known defects instead of correcting the submitted file.
