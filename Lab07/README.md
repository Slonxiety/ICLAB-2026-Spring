# Lab 07

## Regarding JG formal verification

**Notice: This section consists of my thoughts after this lab. They are not
guaranteed to be correct or valid.**

The goal of formal verification is to prove the system behaves correctly under
any circumstance. This is usually done:

1. Intellects (AI or human) could prove that, if a system abides a set of rules,
   the system would function correctly under any circumstances.
2. This ruleset could be translated into properties such as assertions, covers,
   etc.
3. Formal verification would prove that the design mathmatically (or logically)
   passes these properties, thus proving the design is correct under any
   circumstances.

However, in this lab, we'll only go through the third section. Therefore, even
if the design abide another ruleset that could be proven correct, it won't pass
this lab's formal verification.

### Functional Analysis

Originally, I designed both synchronizers with the idea that, the data is only
correctly passes in if the control signal handshake, e.g.

- sready && sidle 
- rinc && !rempty
- winc && !wfull

However, the ruleset in this lab is that, valid signal could only be pulled up
when ready is on.\
I suppose both ruleset could be proven functionally correct, but the former one
could not passes the later assertions.

### Convergence Issue

The convergence issue occurs if the EDA found out that a signal relied on
synchronized signal coming from different synchronizer (i.e. relied on two or
more independently synchronized signals).

Synchronized signals are ones that pass time boundary by N-DFF. For example:

| Synchronizer    | Synchronized signals                                |
| --------------- | --------------------------------------------------- |
| Handshake sync. | sreq => dreq -> dvalid<br>dreq => sack -> sidle     |
| FIFO sync.      | wptr => r_wptr -> rempty<br>rptr => w_rptr -> wfull |

=> meant synchronization by N-DFF.\
-> meant logically reliance.

In my design, every data passing down requires its data controlling signal to
handshake with its downstream's controlling signal. Therefore, even though it
should be functionally correct (as no data would be loss, regardless of the
uncertainty delay by the synchronizer), the convergence issue would occur in
clk3_module.

In the end, I hide this issue by adder stages buffer in clk3_module, so the
chain from two handshakes (rinc && !rempty and winc && !wfull) would be long
enough, and the EDA wouldn't raise this issue (by default, the EDA would only
raise if the chain is smaller than 5 dff stages).

This is probably not a good solution, but whatever - it was Sunday and I
couldn't come up with a better solution.

## Production & Final

### Handshake_syn

This synchronizer uses two phase design.

### DESIGN_module

Goal:

- Cycle <= 8,000 (counted by clk1)
- Area <= 1,200,00 um$^2$

| Version | Cycle   | Area     | Goal | Details                                      |
| ------- | ------- | -------- | ---- | -------------------------------------------- |
| v1      | -       | -        | X    | JG failed                                    |
| v2      | -       | -        | X    | Solve JG functionality assertions            |
| v3      | ~900000 | ~1120000 | X    | Solve JG convergence issue by adding buffers |
| v4      | ~900000 | ~1000000 | X    | Let Calc and Gaussian share multiplier       |
| final   | 696590  | 1259683  | X    | Create four parallel Calc machine            |

Cycle count is the result of TA's pattern, which has 100 cases.
