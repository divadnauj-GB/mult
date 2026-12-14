#!/usr/bin/env python3
"""Turn a PrimeTime `report_power -hierarchy` report into CSV rows, one per instance.

Run from syn/run like create_report.py:
    python ../../lsim/hier_power.py -top BoothMult8bitSRC -tech NanGate_15nm_OCL -bench resnet18 -mode M2post

Appends to lsim/power_hier.csv (created with a header if missing):
    bench, tech, top, mode, instance, level, internal, switching, leakage, total, unit
`level` is the indentation depth (0 = top). Blocks of the power model (Eq. 9 of the paper):
    P_E  ExactDP          exact domain: datapath, duplicated encoder, two-rail checker, parity prediction
    P_P  Pow2Mult         Pow2 domain
    P_X  MuxParityCheck   multiplexer and group-parity check (BoothMult8bitSR), or MuxSel + GroupCheck (SRC)
    P_C  Ctrl, ClampE, ClampP, ZeroGate and the flip-flops of the top level (SRC: top minus the blocks above)
Rows of the report that do not parse (headers, separators) are skipped; check the first run by eye.
"""
import argparse
import csv
import os
import re

NUM = r"([-+]?\d+(?:\.\d*)?(?:[eE][-+]?\d+)?|N/A)"
ROW = re.compile(r"^(\s*)(\S+)(?:\s+\(([^)]*)\))?\s+" + r"\s+".join([NUM] * 4) + r"(?:\s+([-+]?\d+(?:\.\d*)?))?\s*$")
UNIT = re.compile(r"(?:Power|power)\s+(?:unit|Units?)\s*[:=]?\s*(\S+)", re.I)


def parse(path):
    rows, unit, indent0 = [], "", None
    for line in open(path, errors="replace"):
        u = UNIT.search(line)
        if u and not unit:
            unit = u.group(1)
        m = ROW.match(line.rstrip("\n"))
        if not m or m.group(2) in ("Hierarchy", "Total"):
            continue
        ind = len(m.group(1).expandtabs())
        if indent0 is None:
            indent0 = ind
        vals = [None if v == "N/A" else float(v) for v in m.group(4, 5, 6, 7)]
        rows.append(dict(instance=m.group(2), design=m.group(3) or "", level=(ind - indent0) // 2,
                         internal=vals[0], switching=vals[1], leakage=vals[2], total=vals[3]))
    return rows, unit


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("-top", required=True)
    ap.add_argument("-tech", required=True)
    ap.add_argument("-bench", default="")
    ap.add_argument("-mode", default="")
    ap.add_argument("-report", help="default: ../log/<top>_<tech>_power_hier.rpt")
    ap.add_argument("-out", default=os.path.join("..", "..", "lsim", "power_hier.csv"))
    a = ap.parse_args()
    rpt = a.report or os.path.join("..", "log", f"{a.top}_{a.tech}_power_hier.rpt")
    rows, unit = parse(rpt)
    if not rows:
        raise SystemExit(f"[hier_power] no rows parsed from {rpt}")
    new = not os.path.exists(a.out)
    with open(a.out, "a", newline="") as f:
        w = csv.writer(f)
        if new:
            w.writerow(["bench", "tech", "top", "mode", "instance", "design", "level", "internal", "switching", "leakage", "total", "unit"])
        for r in rows:
            w.writerow([a.bench, a.tech, a.top, a.mode, r["instance"], r["design"], r["level"],
                        r["internal"], r["switching"], r["leakage"], r["total"], unit])
    print(f"[hier_power] {len(rows)} rows from {rpt} -> {a.out}")


if __name__ == "__main__":
    main()
