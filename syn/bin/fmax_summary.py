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

# nodes of the paper; NODES="..." in the environment selects others (15 and 7 are still defined)
PAPER_NODES = ["130", "45", "asap7", "5"]

NODES = {"asap7": ("asap7sc7p5t_RVT_TT", 1), "130": ("sg13g2_stdcell_typ_1p20V_25C", 1000),
         "45": ("NangateOpenCellLibrary", 1000), "15": ("NanGate_15nm_OCL", 1),
         "7": ("CORE_TypTyp_0p4_25_7nm", 1), "5": ("CORE_TypTyp_0p4_25_5nm", 1)}
DESIGNS = ["BoothMult8bit", "BoothMult8bitTMR", "BoothMult8bitSR",
           "BoothMult8bitSRC_M1", "BoothMult8bitSRC_M2", "BoothMult8bitSRC_M3"]
NUM = r"(-?\d+(?:\.\d+)?)"


def timing(path):
    """(delay, period, slack) of the worst path from a DC QoR report (<design>_<lib>_qor.txt), None when absent.
    The timing reports are path-only (no required time, no slack), so the QoR report is used; a design
    counts as met when its constraint report (<design>_<lib>_violators.txt) lists no VIOLATED endpoint."""
    qor = path.replace("_timing.txt", "_qor.txt")
    if not os.path.exists(qor):
        return None
    t = open(qor, errors="replace").read()
    get = lambda key: re.search(key + r":\s+" + NUM, t)
    m = [get("Critical Path Length"), get("Critical Path Clk Period"), get("Critical Path Slack")]
    if not all(m):
        return None
    viol = path.replace("_timing.txt", "_violators.txt")
    violated = os.path.exists(viol) and setup_violated(open(viol, errors="replace").read())
    return float(m[0].group(1)), float(m[1].group(1)), float(m[2].group(1)), violated


def setup_violated(text):
    """True when the max_delay/setup section of report_constraint -all_violators lists a VIOLATED endpoint.
    Other sections are ignored: the synthesis script sets a max leakage power of 0, always 'violated'."""
    inside = False
    for line in text.splitlines():
        head = line.strip()
        if re.fullmatch(r"[a-z_]+(/[a-z_]+)?( \(.*\))?", head):       # a section header, e.g. max_leakage_power
            inside = head.startswith("max_delay/setup")
        elif inside and "VIOLATED" in line:
            return True
    return False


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
    for node, (lib, unit) in ((n, NODES[n]) for n in os.environ.get("NODES", " ".join(PAPER_NODES)).split()):
        for d in DESIGNS:
            runs = []
            for folder in dirs:
                t = timing(os.path.join(folder, f"{d}_{lib}_timing.txt"))
                if t:
                    runs.append(dict(folder=os.path.basename(folder), arrival=abs(t[0]) * unit, period=t[1] * unit,
                                     slack=t[2] * unit, violated=t[3], area=area(os.path.join(folder, f"{d}_{lib}_area.txt"))))
            if not runs:
                continue
            met = [r for r in runs if r["slack"] >= 0 and not r["violated"]]
            ref = next((r for r in runs if r["folder"].endswith("s1.0")), None)
            best = min(met, key=lambda r: r["period"]) if met else None
            rows.append(dict(node=node, design=d.replace("BoothMult8bit", "") or "Mult8",
                             best_period_ps=round(best["period"]) if best else "",
                             delay_ps=round(best["arrival"]) if best else "",
                             fmax_mhz=round(1e6 / best["arrival"]) if best else "",
                             area_at_best=best["area"] if best else "",
                             area_at_reference=ref["area"] if ref else "",
                             runs=len(runs), met=len(met),
                             # 'yes' when a shorter period of the sweep failed, so best_period_ps is the limit;
                             # 'no' when every shorter period passed too: the design may go faster
                             limit_found=("yes" if best and any(r["period"] < best["period"] and r not in met
                                                               for r in runs) else "no")))
    cols = list(rows[0].keys()) if rows else []
    print(("{:>19}" * len(cols)).format(*cols))
    for r in rows:
        print(("{:>19}" * len(cols)).format(*[str(v) for v in r.values()]))
    with open(a.csv, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=cols)
        w.writeheader()
        w.writerows(rows)
    print(f"\nwrote {a.csv}; limit_found = no: the design met every period of the sweep and may go faster "
          "(add smaller CLK_SCALE values)")


if __name__ == "__main__":
    main()
