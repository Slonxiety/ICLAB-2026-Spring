# Lab 06

## Production & Final

### HT

Performance = Cycle * Cycle Time * Area

| Version | Cycle | CT   | Area   | Performance | Details                                 |
| ------- | ----- | ---- | ------ | ----------- | --------------------------------------- |
| v1      | 0     | 15.0 | ~55000 | -           | Bug: in_valid overlapped with out_valid |
| final   | 1     | 7.9  | 49472  | 390.8 K     |                                         |

Cycle count is per pattern.\
Note: Both version require retimed to MET.

### SORT_IP

The following changes could be made to test different ip width without changing
the files.

1. Append the parameters in 01_run_vcs_rtl
   `make vcs_rtl IP_WIDTH=${1:-8}`
   (\${1:-8} meant 1st parameter in command, with default value 8)
2. Add parameter declaration at the top of makefile
   `IP_WIDTH=8`
3. Set parameter VCS_RTL_SIM command in makefile
   `VCS_RTL_SIM =  ... -pvalue+TESTBED.IP_WIDTH=${IP_WIDTH}`

Then, different width (e.g. IP_WIDTH = 3) could be tested with
`./01_run_vcs_rtl 3`

The synthesis tcl could not be changed so easily, though.

## Pattern

- `PATTERN_IP.v`: Pattern to test SORT_IP
- `PATTERN.v`: Pattern to test HT
