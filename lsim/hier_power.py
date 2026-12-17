#!/usr/bin/env python3
"""Turn a PrimeTime `report_power -hierarchy` report into CSV rows, one per instance.

Run from syn/run like create_report.py:
    python ../../lsim/hier_power.py -top BoothMult8bitSRC -tech NanGate_15nm_OCL -bench resnet18 -mode M2post

Writes lsim/power_hier.csv (a rerun replaces the rows of the same bench, tech, top and mode):
    bench, tech, top, mode, instance, level, internal, switching, leakage, total, unit
`level` is the indentation depth (0 = top). Blocks of the power model (Eq. 9 of the paper):
    P_E  ExactDP          exact domain: datapath, duplicated encoder, two-rail checker, parity prediction
    P_P  Pow2Mult         Pow2 domain
    P_X  MuxParityCheck   multiplexer and group-parity check (BoothMult8bitSR), or MuxSel + GroupCheck (SRC)
    P_C  Ctrl, ClampE, ClampP, ZeroGate and the flip-flops of the top level (SRC: top minus the blocks above)
Reads time-based reports (nine values per row, as PrimeTime PX writes them with -hierarchy -nosplit) and
averaged ones; checks int + switch + leak against total, and the top row against the flat report (_power3.rpt).
Unit: the report's power unit if it states one, else W (PrimeTime's default).
"""
import argparse
import csv
import os
import re

NUMTOK = re.compile(r"^(?:[-+]?\d+(?:\.\d*)?(?:[eE][-+]?\d+)?|N/A)$")
RANGE = re.compile(r"^[-+]?\d+(?:\.\d*)?-[-+]?\d+(?:\.\d*)?$")      # peak time, e.g. 199873.449-199873.450
UNIT = re.compile(r"(?:Power|power)\s+(?:unit|Units?)\s*[:=]?\s*(\S+)", re.I)


def parse(path):
    """Rows after the dashed line under the header. Each row: instance, optional (design), then the values.
    Time-based reports (power_analysis_mode time_based) have nine values per row:
        Int, Switch, Leak, Peak Power, Peak Time (a range), Glitch, X-tran, Total, %
    averaged reports four or five: Int, Switch, Leak, Total[, %]. Internal, switching and leakage are the
    first three values; total is the last but one when the header has a % column, else the last."""
    rows, unit, indent0, started, has_pct = [], "", None, False, False
    for line in open(path, errors="replace"):
        line = line.rstrip("\n").expandtabs()
        u = UNIT.search(line)
        if u and not unit:
            unit = u.group(1)
        if not started:
            if re.match(r"^\s*Hierarchy\b", line):
                has_pct = line.split()[-1] == "%"
            if line.strip() and set(line.strip()) == {"-"}:
                started = True
            continue
        tok = line.split()
        if len(tok) < 5:
            continue                                   # blank lines, the trailing "1" of pt_shell
        name, i, design = tok[0], 1, ""
        if tok[1].startswith("("):                     # (design), possibly with spaces
            j = 1
            while j < len(tok) and not tok[j].endswith(")"):
                j += 1
            design, i = " ".join(tok[1:j + 1])[1:-1], j + 1
        vals = tok[i:]
        if len(vals) < 4 or not all(NUMTOK.match(v) or RANGE.match(v) for v in vals):
            continue
        num = [None if (v == "N/A" or RANGE.match(v)) else float(v) for v in vals]
        total = num[-2] if has_pct else num[-1]
        ind = len(line) - len(line.lstrip(" "))
        if indent0 is None:
            indent0 = ind
        rows.append(dict(instance=name, design=design, level=(ind - indent0) // 2,
                         internal=num[0], switching=num[1], leakage=num[2], total=total))
    for r in rows:                                     # catch a wrong column mapping
        parts = [r["internal"], r["switching"], r["leakage"]]
        if None not in parts and r["total"] and abs(sum(parts) - r["total"]) > 0.02 * r["total"] + 1e-12:
            print(f"[hier_power] warning: {r['instance']}: int + switch + leak = {sum(parts):.3e} "
                  f"but total = {r['total']:.3e}; check the column order of {path}")
            break
    return rows, unit or "W"


def check_total(rows, rpt):
    """Compare the top row with 'Total Power' of the flat report written next to it (<...>_power3.rpt)."""
    flat = rpt.replace("_power_hier.rpt", "_power3.rpt")
    if not rows or not os.path.exists(flat):
        return
    m = re.search(r"Total Power\s*=\s*([-+]?\d+(?:\.\d*)?(?:[eE][-+]?\d+)?)", open(flat, errors="replace").read())
    if m and rows[0]["total"]:
        t = float(m.group(1))
        if abs(t - rows[0]["total"]) > 0.01 * t:
            print(f"[hier_power] warning: top total {rows[0]['total']:.3e} differs from {flat} ({t:.3e})")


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
    check_total(rows, rpt)
    if not rows:
        raise SystemExit(f"[hier_power] no rows parsed from {rpt}")
    header = ["bench", "tech", "top", "mode", "instance", "design", "level", "internal", "switching", "leakage", "total", "unit"]
    key = [a.bench, a.tech, a.top, a.mode]
    keep = []
    if os.path.exists(a.out):                      # a rerun replaces the rows of the same bench, tech, top and mode
        with open(a.out, newline="") as f:
            keep = [r for r in list(csv.reader(f))[1:] if r[:4] != key]
    with open(a.out, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(keep)
        for r in rows:
            w.writerow(key + [r["instance"], r["design"], r["level"],
                              r["internal"], r["switching"], r["leakage"], r["total"], unit])
    print(f"[hier_power] {len(rows)} rows from {rpt} -> {a.out}")


if __name__ == "__main__":
    main()
