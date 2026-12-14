#!/usr/bin/env python3
"""Shortest clock period met by each design at each node, from a sweep of constrained syntheses.

Run run_syn.sh once per clock scale, each into its own folder, then this script from syn/bin:
    for s in 1.0 0.9 0.8 0.7 0.6; do CLOCKS=../../lsim/clocks.env CLK_SCALE=$s SYN_OUT=out_clk_s$s ./run_syn.sh; done
    python3 fmax_summary.py                 # reads ../out_clk_s*/ and writes fmax_summary.csv
For each node and design it reports the shortest period with non-negative slack, the delay of that
netlist, its maximum frequency and its area, next to the area at the reference clock (scale 1.0).
Periods and delays are converted to ps (ns libraries: IHP 130 nm, NanGate 45 nm).
"""
import argparse
import csv
import glob
import os
import re

NODES = {"asap7": ("asap7sc7p5t_RVT_TT", 1), "130": ("sg13g2_stdcell_typ_1p20V_25C", 1000),
         "45": ("NangateOpenCellLibrary", 1000), "15": ("NanGate_15nm_OCL", 1),
         "7": ("CORE_TypTyp_0p4_25_7nm", 1), "5": ("CORE_TypTyp_0p4_25_5nm", 1)}
DESIGNS = ["BoothMult8bit", "BoothMult8bitTMR", "BoothMult8bitSR",
           "BoothMult8bitSRC_M1", "BoothMult8bitSRC_M2", "BoothMult8bitSRC_M3"]
NUM = r"(-?\d+(?:\.\d+)?)"


def timing(path):
    """(arrival, required, slack) of the worst path in a DC timing report, None when absent."""
    if not os.path.exists(path):
        return None
    t = open(path, errors="replace").read()
    arr = re.findall(r"data arrival time\s+" + NUM, t)
    req = re.findall(r"data required time\s+" + NUM, t)
    slk = re.findall(r"slack \((?:MET|VIOLATED)[^)]*\)\s+" + NUM, t)
    if not arr or not req or not slk:
        return None
    return float(arr[0]), float(req[0]), float(slk[0])


def area(path):
    if not os.path.exists(path):
        return None
    m = re.search(r"Total cell area:\s+" + NUM, open(path, errors="replace").read())
    return float(m.group(1)) if m else None


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--glob", default=os.path.join("..", "out_clk_s*"))
    ap.add_argument("--csv", default="fmax_summary.csv")
    a = ap.parse_args()
    dirs = sorted(glob.glob(a.glob))
    if not dirs:
        raise SystemExit(f"no folders match {a.glob}")
    rows = []
    for node, (lib, unit) in NODES.items():
        for d in DESIGNS:
            runs = []
            for folder in dirs:
                t = timing(os.path.join(folder, f"{d}_{lib}_timing.txt"))
                if t:
                    runs.append(dict(folder=os.path.basename(folder), arrival=abs(t[0]) * unit, period=t[1] * unit,
                                     slack=t[2] * unit, area=area(os.path.join(folder, f"{d}_{lib}_area.txt"))))
            if not runs:
                continue
            met = [r for r in runs if r["slack"] >= 0]
            ref = next((r for r in runs if r["folder"].endswith("s1.0")), None)
            best = min(met, key=lambda r: r["period"]) if met else None
            rows.append(dict(node=node, design=d.replace("BoothMult8bit", "") or "Mult8",
                             best_period_ps=round(best["period"]) if best else "",
                             delay_ps=round(best["arrival"]) if best else "",
                             fmax_mhz=round(1e6 / best["arrival"]) if best else "",
                             area_at_best=best["area"] if best else "",
                             area_at_reference=ref["area"] if ref else "",
                             runs=len(runs), met=len(met)))
    cols = list(rows[0].keys()) if rows else []
    print(("{:>19}" * len(cols)).format(*cols))
    for r in rows:
        print(("{:>19}" * len(cols)).format(*[str(v) for v in r.values()]))
    with open(a.csv, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=cols)
        w.writeheader()
        w.writerows(rows)
    print(f"\nwrote {a.csv}; a design that met every period in the sweep may go faster: extend the sweep")


if __name__ == "__main__":
    main()
