# scfsim: exhaustive stuck-at fault simulation of the self-checking multiplier

`scfsim.py` (Python 3, numpy) reads the gate-level Verilog written by Design Compiler and the
Liberty file of the same library, and simulates all 65,536 operand pairs for the fault-free
circuit and for every single stuck-at fault (bit-parallel, about 1 s for 2,700 faults). It fills
Table "Gate-level single stuck-at fault simulation" of the paper and answers the two questions a
reviewer will ask: is every fault detected (self-testing), and is any wrong product left unflagged
(fault-secure)?

## Run it on the synthesized netlists

```bash
cd fault_sim
LIB=../syn/techlib/NanGate_45nm_OCL_v2010_12/pdk_v1.3_v2010_12/NangateOpenCellLibrary_PDKv1_3_v2010_12/Front_End/Liberty/NLDM/NangateOpenCellLibrary_typical.lib
# HyReMul (SR4, combinational): R and error outputs, Pow2 shadow as the repair reference
python3 scfsim.py --netlist ../syn/out/BoothMult8bitSR_NangateOpenCellLibrary.v --liberty $LIB \
    --top BoothMult8bitSR --out out/sr4_45nm --tables 256
# unprotected baseline: output P, no error signal
python3 scfsim.py --netlist ../syn/out/BoothMult8bit_NangateOpenCellLibrary.v --liberty $LIB \
    --top BoothMult8bit --r P --e "" --shadow none --out out/mult8_45nm --tables 256
```

`run_nodes.sh` runs SR5 on the DC netlist of every node (it needs each library's `.lib` text).

For SR5 (`BoothMult8bitSR5.v`) pass both flags, `--e error,error_mux` (a bus is taken whole): a product counts as flagged
when either is 1, so a multiplexer fault caught by `error_mux` is `wrong_flagged` (detected, not
repaired) instead of silent.

For HyReMul keep the default `--shadow pow2`: the repair reference is then the netlist's own
fault-free Pow2 product (found as `MuxSelfRepair/B` or `Pow2Mult/R`, or named with `--shadow-bus`),
and `summary.json` reports in `shadow_mismatches_vs` which function it computes (0 next to
`floor(B)*A` means it matches the DNN model). `--shadow none` is only for designs without a shadow
path: on HyReMul it counts every repaired product as `wrong_flagged` and every Pow2 product with
E = 0 as silent.

Use the `.lib` text file (not the `.db`) of the library the netlist was mapped to; any of the
NLDM/CCS/ECSM variants works since only pin directions and functions are read. Inputs other than
A and B (clk, rst_n) can be tied with `--tie rst_n=1`. The tool stops on sequential cells, so run
it on the combinational variants (SR4, Mult8, TMR).

Outputs in `--out`:

| file | content |
|---|---|
| `summary.json` | totals; `golden_mismatches` must be 0 (fault-free circuit is an exact signed multiplier) and `golden_flagged` 0 |
| `blocks.csv` | per block: faults, detected, no effect, faults with silent operations, operation counts per class |
| `faults.csv` | per fault: site, stuck-at value, block, operation counts per class |
| `tab_coverage_rows.tex` | rows for the paper's coverage table |
| `tables.npy`, `tables_meta.csv` | 256x256 signed output tables of N random faults, for CustomDNNLayer mode 5 |

Operation classes: `correct`; `approx_flagged` (Pow2 product delivered with E = 1, the repair);
`approx_unflagged`; `wrong_flagged` (detected, not repaired); `silent` (wrong, E = 0). A fault is
*detected* if E = 1 for at least one pair and *fault-secure* if it causes no silent operation.
Blocks come from the hierarchical instance names (rules in `DEFAULT_BLOCKS`, override with
`--blocks rules.json`); this needs the netlist written with `-hierarchy` and no auto-ungrouping,
as `syn_nangate.tcl` does.

## Characterizing the unprotected multiplier

For the paper's application-level fault model (a stuck-at on one product bit), the same run on
the unprotected netlist tells where real internal faults sit relative to that model:

```bash
python3 scfsim.py --netlist ../syn/out/BoothMult8bit_NangateOpenCellLibrary.v --liberty $LIB \
    --top BoothMult8bit --r P --e "" --shadow none --out out/mult8_45nm \
    --trace ../sources/benchmarks/Trace_mul_operations_*.txt
```

`faults.csv` then has, per fault, `corrupt_share` (share of all 65,536 products it changes),
`corrupt_share_trace` (the same, weighted by the DNN operand traces), `err_mean_abs`,
`err_max_abs` and the leading bit of the error (`err_bit_median`, `err_bit_max`).
`summary.json` gives the share of faults that corrupt at most half of the products with errors no
larger than 2^14, i.e. within the range of the output-bit model (`within_output_bit_range`).

## Two things to watch

* **Synthesis may undo the self-checking structure.** The duplicated encoder (`BoothEncoderCelln`)
  computes the complement of the encoder outputs; if optimisation merges it with the original,
  encoder faults become undetectable. Coverage must therefore be measured on the synthesized
  netlist, not on the RTL or the PyRTL model. If faults in the encoder show up as silent, keep the
  hierarchy and switch off boundary optimisation for those designs before `compile_ultra`.
* **Operand-input faults are common-mode.** The checker computes the parity of B from B itself, so
  a stuck-at on an input line is seen identically by the datapath and the checker and escapes.
  `scfsim` reports them as the block "Operand inputs (A, B)". The paper covers them with parity
  from storage (Section 4.2); report them separately rather than inside the datapath rows.

`python3 test_scfsim.py` checks the tool against an independent brute-force simulator on random
hierarchical netlists and on a duplicated 8x8 multiplier.
