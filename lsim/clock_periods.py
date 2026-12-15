#!/usr/bin/env python3
"""Clock period of each node for the power simulations (lsim/power_modes.sh), from the DC timing reports.

All designs of a node are simulated at one clock (iso-frequency): the critical path of the slowest
HyReMul netlist (SR5 without controller and the controller version in each mode), plus a margin for
the flip-flop setup time and the SDF delays, rounded up. The reports are syn/out/<design>_<lib>_timing.txt
("data arrival time"), in the library's time unit: ns for IHP 130 nm and NanGate 45 nm, ps for the others.

Run from lsim/ on the machine that holds syn/out:
    python3 clock_periods.py              # prints the table and writes clocks.env
    source clocks.env && ./power_modes.sh
Options: --margin 0.05 (5 %), --step 10 (round up to 10 ps), --unit 45=1000 to override a unit (ps per unit).
"""
import argparse
import math
import os
import re

# nodes of the paper; NODES="..." in the environment selects others (15 and 7 are still defined)
PAPER_NODES = ["130", "45", "asap7", "5"]

NODES = {   # node: (library tag in the file names, ps per library time unit)
    "asap7": ("asap7sc7p5t_RVT_TT", 1),
    "130": ("sg13g2_stdcell_typ_1p20V_25C", 1000),
    "45": ("NangateOpenCellLibrary", 1000),
    "15": ("NanGate_15nm_OCL", 1),
    "7": ("CORE_TypTyp_0p4_25_7nm", 1),
    "5": ("CORE_TypTyp_0p4_25_5nm", 1),
}
DESIGNS = ["BoothMult8bit", "BoothMult8bitTMR", "BoothMult8bitSR",
           "BoothMult8bitSRC_M1", "BoothMult8bitSRC_M2", "BoothMult8bitSRC_M3"]
CLOCK_FROM = ["BoothMult8bitSR", "BoothMult8bitSRC_M1", "BoothMult8bitSRC_M2", "BoothMult8bitSRC_M3"]
ARRIVAL = re.compile(r"data arrival time\s+(-?\d+(?:\.\d+)?)")


def arrival(path):
    """Largest data arrival time in a DC timing report, or None."""
    if not os.path.exists(path):
        return None
    vals = [float(m.group(1)) for m in ARRIVAL.finditer(open(path, errors="replace").read())]
    return max(vals) if vals else None


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out-dir", default=os.path.join("..", "syn", os.environ.get("SYN_OUT", "out")))
    ap.add_argument("--margin", type=float, default=0.05)
    ap.add_argument("--step", type=int, default=10)
    ap.add_argument("--unit", action="append", default=[], help="node=ps_per_unit, e.g. 45=1000")
    ap.add_argument("--env", default="clocks.env")
    a = ap.parse_args()
    units = {n: f for n, (_, f) in NODES.items()}
    for u in a.unit:
        n, f = u.split("=")
        units[n] = float(f)
    lines, header = [], ["node"] + [d.replace("BoothMult8bit", "") or "Mult8" for d in DESIGNS] + ["clock_ps", "MHz"]
    print(("{:>9}" * len(header)).format(*header))
    for node, (lib, _) in ((n, NODES[n]) for n in os.environ.get("NODES", " ".join(PAPER_NODES)).split()):
        ps = {d: arrival(os.path.join(a.out_dir, f"{d}_{lib}_timing.txt")) for d in DESIGNS}
        ps = {d: (v * units[node] if v is not None else None) for d, v in ps.items()}
        hy = [ps[d] for d in CLOCK_FROM if ps[d] is not None]
        if not hy:
            print(f"{node:>9}  no HyReMul timing report in {a.out_dir}")
            continue
        clk = int(math.ceil(max(hy) * (1 + a.margin) / a.step) * a.step)
        row = [node] + [("-" if v is None else f"{v:.0f}") for v in ps.values()] + [clk, f"{1e6 / clk:.0f}"]
        print(("{:>9}" * len(row)).format(*row))
        lines.append(f"export CLK_{node}={clk}")
    with open(a.env, "w") as f:
        f.write("# clock periods in ps for lsim/power_modes.sh, written by clock_periods.py\n" + "\n".join(lines) + "\n")
    print(f"\nwrote {a.env}: " + "; ".join(lines))


if __name__ == "__main__":
    main()
