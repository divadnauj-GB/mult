# mult: RTL, synthesis, power and fault simulation of HyReMul

Hardware side of the HyReMul paper (self-checking radix-4 Booth multiplier with a power-of-two
shadow multiplier). Tools: Synopsys DC, VCS, PrimeTime PX (`syn/`, `lsim/`), TetraMAX scripts
from other projects (`tmax/`), and a Python stuck-at fault simulator (`fault_sim/`).

## Designs (`sources/`)

HyReMul is the `BoothMult8bitSR` module; each file is a version for a different measurement.

| file | module | purpose | checker | repair mux | registers |
|---|---|---|---|---|---|
| `BoothMult8bit.v` | `BoothMult8bit(A, B, P)` | unprotected baseline (Mult8) | none | none | none |
| `BoothMult8bitTMR.v` | `BoothMult8bitTMR` | three Mult8 copies and a bitwise voter | none | voter | none |
| `BoothMult8bitSR.v` | `BoothMult8bitSR` | 2024 HyReMul | parity comparison of a duplicated encoder | self-correcting (`MuxSelfRepairCell`) | none |
| `BoothMult8bitSR2.v` | `BoothMult8bitSR` | power of the exact datapath alone, for the operating-mode power model (Pow2 path off: `Pow2MultInst = 0`) | two-rail | plain AND-OR mux per 4-bit group (`MuxAppxRepair`), select tied to 0 | none |
| `BoothMult8bitSR3.v` | `BoothMult8bitSR` | cost of a registered select / power-gating controller | two-rail, identical duplicate inverted at the checker | self-correcting | 39 flip-flops after the datapaths |
| `BoothMult8bitSR4.v` | `BoothMult8bitSR` | **main design**: both datapaths, combinational | two-rail, complemented duplicate (`BoothEncoderCelln`) | self-correcting | none |
| `BoothMult8bitSR5.v` | `BoothMult8bitSR` | **main design** (Dec 2026), mode M1 without controller: SR4 with a plain mux; extra output `error_mux[3:0]` | two-rail, complemented duplicate (`BoothEncoderCelln`) | plain mux, checked by parity per 4-bit group against the selected input | none |
| `BoothMult8bitSR5C.v` (+ `SR5.v`) | `BoothMult8bitSRC` | SR5 with the power-gating controller; mode fixed by the `MODE` parameter (one netlist per mode: `_M1`, `_M2`, `_M3`) | as SR5 | as SR5, select from the controller | detection: 0 (M1), 1 + LW (M2, M3); pipeline: PIPE = 1: 22, PIPE = 2: 37 |
| `BoothMult8bitReg.v` | `BoothMult8bitR`, `BoothMult8bitTMRR` | Mult8 and TMR followed by the 16-bit product register (baselines for the operating modes, against SR5C with PIPE = 1) | none | as Mult8 / TMR | 16 |

SR5 keeps SR4's datapath, checker and Pow2 path and replaces the self-correcting multiplexer by 16
MUX2 cells plus one parity check per group of G = 4 bits (parameter `G`; G = 16 gives a single check):
`error_mux[g] = parity(R[4g+3:4g]) ^ (error ? parity(Pow2[4g+3:4g]) : parity(exact[4g+3:4g]))`. The
exact-product group parities are shared with the checker (`ResPar` is their XOR). A multiplexer fault
is detected but not repaired, and it raises the flag of the group of the bit it corrupts, so the
system can pass the product for low groups (error at most 2^(4g+3)) and drop it for high groups. Synthesize it with the
hierarchy kept (the script turns off boundary optimization for its modules) and simulate faults with
`--e error,error_mux`.

SR5 hierarchy (the power-model blocks): `ExactDP` (`HyReMulExact`: exact datapath, duplicated
encoder, two-rail checker, parity prediction, group parities of the exact product) = P_E;
`Pow2Mult` = P_P; `MuxParityCheck` (`MuxSel`: multiplexer and expected group parities,
`GroupCheck`: the check) = P_X. `BoothMult8bitSRC` adds `Ctrl` (`HyReMulCtrl`), the clamps
`ClampE`/`ClampP`, `ZeroGate` and the pipeline flip-flops = P_C.

`BoothMult8bitSRC` (see the header of `BoothMult8bitSR5C.v`):
- no configuration inputs: ports `clk`, `rst_n`, `A`, `B`, and outputs `R` (0 when `zero`), `Rpar`
  (the parity each group of `R` must have, for the check where the product is consumed), `error`,
  `error_mux`, `zero`, `fault` (FF0), `pwr_e`, `pwr_p` (header-switch enables);
- parameters `MODE` (1: M1, 2: M2, 3: M3), `PIPE` (0: one cycle; 1: register between the
  multiplexer and its check, which then also covers the register; 2: register before the
  multiplexer), `LW` (wake-up cycles of the Pow2 domain, 1 to 3), `ZMASK` (4'b1100: an
  `error_mux` flag in bits 8-15 drops the product);
- detection circuit (M2, M3), as in the hand sketch of the controller: `FF0 <= FF0 | error`
  (threshold T = 1) turns on the Pow2 domain (`pwr_p`); a chain of LW flip-flops (LW = 1: FF1)
  marks it ready, then the select changes over to P and E is switched off (M2) or the select
  follows the flag (M3). Only flagged products are dropped while P is not ready: unflagged
  products of a faulty exact datapath are still correct. In the sketch E is switched off at FF0,
  which would drop every product of the wake-up; here E stays on until P is ready.
- RTL checks (any Verilog-2005 simulator, here Icarus):
  `iverilog -g2005 -s tb_SR_exh BoothMult8bitSR5.v tb_SR_exh.v` (exhaustive, M1 top) and
  `iverilog -g2005 -s tb_SRC_check -Ptb_SRC_check.MODE=2 -Ptb_SRC_check.PIPE=1 -Ptb_SRC_check.LW=1 BoothMult8bitSR5.v BoothMult8bitSR5C.v tb_SRC_check.v`
  then `vvp a.out +ERR_AT=100` (see the plusargs in the testbench).

SR2-SR4 error signal: `E = (P_pred ^ P_result) | ~(trc ^ trc_n) | (P(m_i) ^ B[7] ^ P(B))`, i.e.
parity prediction of the product, a two-rail checker tree over (m_i, 2m_i, add1_i) and their
duplicates, and the parity of B against the encoder's m_i signals.

`MuxSelfRepairCell` computes `mux = S ? B : A`, then `mux2 = S ? (B ^ mux) : (A ^ mux)` and
`Y = mux ^ mux2`: if a fault makes the first mux disagree with the selected input, the second
stage flips it back. In the fault-free circuit `mux2` is always 0, so logic optimisation can reduce
the cell to a plain mux. **Check the netlist** (cells per `MuxSelfRepairCell` instance, and the
`BoothEncoderCelln` and fault-secure adder instances) before claiming these properties; `scfsim`
shows it directly as faults in the mux or encoder that are not repaired or not detected.

For the power model (paper Eq. 9), take the blocks from the hierarchical power report of SR5 and
SR5C (`lsim/power_hier.csv`) instead of differences between SR2, SR3 and SR4.

## Flows and where their results go in the paper

| flow | entry point | paper |
|---|---|---|
| synthesis at 130 nm (IHP SG13G2, 1.2 V), 45 nm (NanGate45), 7 nm (ASAP7 FinFET, 0.7 V; set up as in `syn/techlib/ASAP7/README.md`) and 5 nm (CNFET open cell library, 0.4 V), with the CCS Liberty views at every node but 130 nm (IHP ships NLDM only; ASAP7 view set by `ASAP7_MODEL`, default `ccsa`); NanGate15 (`15`) and CNFET 7 nm (`7`) are still defined but left out of the paper; `NODES`, `SRC_MODES`, `SRC_COMMON` select what runs | `syn/bin/run_syn.sh` -> `syn_nangate.tcl` | Table PPA (area, cells), area breakdown (`*_area_hier.txt`) |
| gate-level simulation with SDF of 65,536 operand pairs sampled from each DNN's multiplications (`sources/benchmarks/Trace_mul_operations_*.txt`), PrimeTime PX time-based power, for Mult8, TMR, SR5, SR5C in each mode (before and after the switch) and the registered baselines Mult8R and TMRR | `lsim/power_modes.sh` -> `pt_pow_sim_vcd.tcl`, `create_report.py` (totals) and `hier_power.py` (per block, `lsim/power_hier.csv`); `logic_sim.sh` is the older per-node script | Table PPA (power), power of the operating modes (Eq. 9) |
| stuck-at fault coverage | `fault_sim/scfsim.py` (see its README); every node: `fault_sim/run_nodes.sh` | coverage table, gate-level tables for the DNN campaigns |

## Synthesis with a timing constraint

`run_syn.sh` synthesizes area-driven into `syn/out` by default. With `CLOCKS` it constrains every
design of a node to one period (iso-frequency): `CLK_SCALE` x the reference clock of that node in
`lsim/clocks.env` (written by `lsim/clock_periods.py` from the area-driven run: HyReMul's critical
path + 5%), converted to the library's time unit (ns for IHP 130 and NanGate 45, ps for the others).
Combinational designs get a virtual clock (every input-to-output path within the period), the
controller versions a clock on `clk`; inputs and outputs have zero delay, `rst_n` is a false path.
Results go to `syn/out_clk` (or `SYN_OUT`), with `*_qor.txt` and `*_violators.txt` next to the usual
reports; `power_modes.sh`, `create_report.py`, `clock_periods.py` and `run_nodes.sh` read the same
`SYN_OUT`.

```
cd syn/bin
CLOCKS=../../lsim/clocks.env ./run_syn.sh                     # reference clocks, into syn/out_clk
for s in 1.0 0.9 0.8 0.7 0.6; do CLOCKS=../../lsim/clocks.env CLK_SCALE=$s SYN_OUT=out_clk_s$s ./run_syn.sh; done
python3 fmax_summary.py                                       # shortest period met per design and node, with its area
cd ../../lsim && source clocks.env && SYN_OUT=out_clk ./power_modes.sh   # power at the same clocks the netlists were built for
```

## Known issues (December 2026)

1. `syn_nangate.tcl` synthesized SR2 (Pow2 off), the last power experiment. It now uses
   `BoothMult8bitSR5.v` (`run_syn.sh` exports `SR_RTL`) unless `$SR_RTL` names another file. In `results.xlsx`, the FMAX sheet's
   HyReMul area exceeds FMAX_v1's by 39 reset flip-flops at 45 nm (SR3 vs SR4), and FMAX_v1's
   power rows are a copy of the FMAX sheet's, i.e. SR3 power next to SR4 area.
2. No clock constraint is set in `syn_nangate.tcl` (area-driven `compile_ultra`). "Fmax" is the
   inverse of the reported critical path of that netlist (`M_PATH_DELAY` in `logic_sim.sh`).
3. `logic_sim.sh` simulates all designs at one period per node (`MAX_PATH_DELAY`: 400 ps at 15/7/5 nm,
   6.67 ns at 45/130 nm); the results sheet uses other clocks, and 4 GHz at 15 nm is above the
   HyReMul critical path (356 ps, 2.81 GHz). Re-run the power with one period per node equal to
   the HyReMul critical path and record the period and benchmark in the CSV.
4. Run synthesis, power and `scfsim` on the same RTL variant, and keep the netlists of the run that
   the paper reports.
