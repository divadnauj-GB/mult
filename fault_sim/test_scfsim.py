"""Checks of scfsim.py against an independent brute-force evaluator:  python test_scfsim.py"""
import itertools, os, random, sys, tempfile
from collections import Counter
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scfsim

LIB = r'''
library (mini) {
  delay_model : table_lookup ; /* comment { with braces } */
  lu_table_template (t1) { variable_1 : input_net_transition ; index_1 ("1, 2"); }
  cell (INV_X1) { area : 1 ;
    pin (A) { direction : input ; capacitance : 1.0 ; }
    pin (ZN) { direction : output ; function : "!A" ;
      timing () { related_pin : "A" ; cell_rise (t1) { values ("0.1, 0.2", \
                  "0.3, 0.4"); } } } }
  cell (NAND2_X1) { pin (A1) { direction : input ; } pin (A2) { direction : input ; }
    pin (ZN) { direction : output ; function : "!(A1 & A2)" ; } }
  cell (AND2_X1) { pin (A1) { direction : input ; } pin (A2) { direction : input ; }
    pin (ZN) { direction : output ; function : "(A1 A2)" ; } }
  cell (OR2_X1) { pin (A1) { direction : input ; } pin (A2) { direction : input ; }
    pin (ZN) { direction : output ; function : "(A1 + A2)" ; } }
  cell (XOR2_X1) { pin (A) { direction : input ; } pin (B) { direction : input ; }
    pin (Z) { direction : output ; function : "(A ^ B)" ; } }
  cell (XNOR2_X1) { pin (A) { direction : input ; } pin (B) { direction : input ; }
    pin (ZN) { direction : output ; function : "!(A ^ B)" ; } }
  cell (AOI21_X1) { pin (A) { direction : input ; } pin (B1) { direction : input ; } pin (B2) { direction : input ; }
    pin (ZN) { direction : output ; function : "!(A | (B1 & B2))" ; } }
  cell (OAI21_X1) { pin (A) { direction : input ; } pin (B1) { direction : input ; } pin (B2) { direction : input ; }
    pin (ZN) { direction : output ; function : "(A' + (B1 + B2)')" ; } }
  cell (MUX2_X1) { pin (A) { direction : input ; } pin (B) { direction : input ; } pin (S) { direction : input ; }
    pin (Z) { direction : output ; function : "((S & B) | (A & !S))" ; } }
  cell (FA_X1) { pin (A) { direction : input ; } pin (B) { direction : input ; } pin (CI) { direction : input ; }
    pin (CO) { direction : output ; function : "((A & B) | (CI & (A | B)))" ; }
    pin (S) { direction : output ; function : "(CI ^ (A ^ B))" ; } }
  cell (HA_X1) { pin (A) { direction : input ; } pin (B) { direction : input ; }
    pin (CO) { direction : output ; function : "(A * B)" ; } pin (S) { direction : output ; function : "(A ^ B)" ; } }
  cell (DFF_X1) { ff (IQ, IQN) { next_state : "D" ; clocked_on : "CK" ; }
    pin (D) { direction : input ; } pin (CK) { direction : input ; } pin (Q) { direction : output ; function : "IQ" ; } }
}
'''

FUN = {  # independent truth functions: type -> (inputs, outputs, f(dict)->dict)
    "INV_X1": (["A"], ["ZN"], lambda v: {"ZN": 1 - v["A"]}),
    "NAND2_X1": (["A1", "A2"], ["ZN"], lambda v: {"ZN": 1 - (v["A1"] & v["A2"])}),
    "AND2_X1": (["A1", "A2"], ["ZN"], lambda v: {"ZN": v["A1"] & v["A2"]}),
    "OR2_X1": (["A1", "A2"], ["ZN"], lambda v: {"ZN": v["A1"] | v["A2"]}),
    "XOR2_X1": (["A", "B"], ["Z"], lambda v: {"Z": v["A"] ^ v["B"]}),
    "XNOR2_X1": (["A", "B"], ["ZN"], lambda v: {"ZN": 1 - (v["A"] ^ v["B"])}),
    "AOI21_X1": (["A", "B1", "B2"], ["ZN"], lambda v: {"ZN": 1 - (v["A"] | (v["B1"] & v["B2"]))}),
    "OAI21_X1": (["A", "B1", "B2"], ["ZN"], lambda v: {"ZN": 1 - (v["A"] & (v["B1"] | v["B2"]))}),
    "MUX2_X1": (["A", "B", "S"], ["Z"], lambda v: {"Z": v["B"] if v["S"] else v["A"]}),
    "FA_X1": (["A", "B", "CI"], ["CO", "S"], lambda v: {"CO": int(v["A"] + v["B"] + v["CI"] >= 2), "S": (v["A"] + v["B"] + v["CI"]) & 1}),
    "HA_X1": (["A", "B"], ["CO", "S"], lambda v: {"CO": v["A"] & v["B"], "S": v["A"] ^ v["B"]}),
}


def lib_file():
    p = os.path.join(tempfile.mkdtemp(), "mini.lib")
    open(p, "w").write(LIB)
    return p


def test_liberty_functions():
    lib = scfsim.read_liberty([lib_file()])
    assert set(FUN) <= set(lib) and lib["DFF_X1"].seq and not lib["FA_X1"].seq
    for name, (ins, outs, f) in FUN.items():
        for vals in itertools.product((0, 1), repeat=len(ins)):
            v = dict(zip(ins, vals))
            env = {"v_" + k: np.array([np.uint64(0xFFFFFFFFFFFFFFFF) if x else np.uint64(0)]) for k, x in v.items()}
            env.update(ZERO=np.zeros(1, np.uint64), ONE=~np.zeros(1, np.uint64))
            for o in outs:
                got = eval(scfsim.liberty_to_python(lib[name].funcs[o]), {}, env)[0] & np.uint64(1)
                assert int(got) == f(v)[o], (name, o, v)


def make_design(rng, na, nb, ncells=45):
    """Random combinational design with a submodule; returns (verilog, structure)."""
    pis = [f"A[{i}]" for i in range(na)] + [f"B[{i}]" for i in range(nb)]
    types = list(FUN)
    cells, nets = [], list(pis)
    sub_cells = []                      # inside module SUB(X[3:0] -> Y[1:0])
    sub_nets = [f"X[{i}]" for i in range(4)]
    for k in range(6):
        t = rng.choice(types); ins, outs, _ = FUN[t]
        conn = {p: rng.choice(sub_nets) for p in ins}
        o = {p: f"s{k}_{p}" for p in outs}
        sub_cells.append((t, f"S{k}", conn, o)); sub_nets += list(o.values())
    for k in range(ncells):
        if k == ncells // 3:            # instantiate SUB with a concatenation containing a constant
            x = [rng.choice(nets), rng.choice(nets), "1'b0", rng.choice(nets)]   # X[3], X[2], X[1], X[0]
            y = [f"w{k}a", f"w{k}b"]                                              # Y[1], Y[0]
            cells.append(("SUB", f"u_sub{k}", x, y)); nets += y
            continue
        t = rng.choice(types); ins, outs, _ = FUN[t]
        conn = {p: rng.choice(nets) for p in ins}
        o = {p: f"n{k}_{p}" for p in outs}
        cells.append((t, f"U{k}", conn, o)); nets += list(o.values())
    internal = [n for n in nets if n not in pis]
    po_nets = rng.sample(internal[-20:], 5)               # R[3:0], error: distinct nets
    # structure for the brute-force evaluator (flat)
    flat = []
    for c in cells:
        if c[0] == "SUB":
            _, iname, x, y = c
            xmap = {f"X[{3 - i}]": x[i] for i in range(4)}
            sm = lambda n, iname=iname, xmap=xmap: xmap.get(n, f"{iname}/{n}")
            for (t, sn, conn, o) in sub_cells:
                flat.append((t, f"{iname}/{sn}", {p: sm(n) for p, n in conn.items()}, {p: sm(n) for p, n in o.items()}))
            ymap = {f"{iname}/{sub_cells[-1][3][FUN[sub_cells[-1][0]][1][0]]}": y[0],
                    f"{iname}/{sub_cells[-2][3][FUN[sub_cells[-2][0]][1][0]]}": y[1]}
            flat.append(("ALIAS", None, ymap, None))
        else:
            flat.append(c)
    # verilog
    def decl(n): return n
    sub_v = ["module SUB ( X, Y );", "  input [3:0] X;", "  output [1:0] Y;"]
    sub_v.append("  wire " + ", ".join(sorted({n for c in sub_cells for n in c[3].values()})) + ";")
    for (t, sn, conn, o) in sub_cells:
        pins = [f".{p}({n})" for p, n in conn.items()] + [f".{p}({n})" for p, n in o.items()]
        sub_v.append(f"  {t} {sn} ( {', '.join(pins)} );")
    last, prev = sub_cells[-1], sub_cells[-2]
    sub_v.append(f"  assign Y[1] = {last[3][FUN[last[0]][1][0]]}, Y[0] = {prev[3][FUN[prev[0]][1][0]]};")
    sub_v.append("endmodule")
    top = [f"module TOP ( A, B, R, error );", f"  input [{na - 1}:0] A;", f"  input [{nb - 1}:0] B;",
           "  output [3:0] R;", "  output error;"]
    wires = sorted({n for c in cells if c[0] != "SUB" for n in c[3].values()} |
                   {n for c in cells if c[0] == "SUB" for n in c[3]})
    top.append("  wire " + ", ".join(wires) + ";")
    for c in cells:
        if c[0] == "SUB":
            _, iname, x, y = c
            top.append(f"  SUB {iname} ( .X({{{', '.join(x)}}}), .Y({{{y[0]}, {y[1]}}}) );")
        else:
            t, iname, conn, o = c
            pins = [f".{p}({n})" for p, n in conn.items()] + [f".{p}({n})" for p, n in o.items()]
            top.append(f"  {t} {iname} ( {', '.join(pins)} );")
    for i in range(4):
        top.append(f"  assign R[{i}] = {po_nets[i]};")
    top.append(f"  assign error = {po_nets[4]};")
    top.append("endmodule")
    return "\n".join(sub_v + top) + "\n", flat, pis, po_nets


def brute(flat, pis, po_nets, na, nb, nr=4):
    alias = {}
    for c in flat:
        if c[0] == "ALIAS":
            alias.update(c[2])
    A = lambda n: alias.get(n, n)
    cells = [(t, p, {k: A(v) for k, v in conn.items()}, {k: A(v) for k, v in o.items()}) for t, p, conn, o in flat if t != "ALIAS"]
    po = [A(n) for n in po_nets]
    sinks = Counter(n for c in cells for n in c[2].values())
    fan = {n: sinks[n] + (1 if n in po else 0) for n in set(sinks) | set(po) | {n for c in cells for n in c[3].values()} | set(pis)}
    faults = [("stem", n, None, v) for n in fan if fan[n] > 0 and n != "1'b0" for v in (0, 1)]
    faults += [("branch", n, (ci, p), v) for ci, c in enumerate(cells) for p, n in c[2].items()
               if fan.get(n, 0) >= 2 and n != "1'b0" for v in (0, 1)]

    def evaluate(a, b, fault):
        val = {"1'b0": 0}
        for i in range(na): val[f"A[{i}]"] = (a >> i) & 1
        for i in range(nb): val[f"B[{i}]"] = (b >> i) & 1
        if fault and fault[0] == "stem" and fault[1] in val: val[fault[1]] = fault[3]
        for ci, (t, p, conn, o) in enumerate(cells):
            v = {pin: val[n] for pin, n in conn.items()}
            if fault and fault[0] == "branch" and fault[2][0] == ci: v[fault[2][1]] = fault[3]
            out = FUN[t][2](v)
            for pin, n in o.items():
                val[n] = out[pin]
                if fault and fault[0] == "stem" and fault[1] == n: val[n] = fault[3]
        r = sum(val[po[i]] << i for i in range(nr))
        return r, val[po[4]]

    res = Counter()
    gold = {(a, b): evaluate(a, b, None) for a in range(1 << na) for b in range(1 << nb)}
    for f in faults:
        cnt = Counter()
        for a in range(1 << na):
            for b in range(1 << nb):
                sa = a - (1 << na) if a >= 1 << (na - 1) else a
                sb = b - (1 << nb) if b >= 1 << (nb - 1) else b
                p = 0 if sb == 0 else (1 if sb > 0 else -1) * (1 << int(np.floor(np.log2(abs(sb)))))
                p = (sa * p) & ((1 << nr) - 1)
                r, e = evaluate(a, b, f)
                rg = gold[(a, b)][0]
                cnt["flagged"] += e
                if r == rg: cnt["correct"] += 1
                elif r == p: cnt["approx_flagged" if e else "approx_unflagged"] += 1
                else: cnt["wrong_flagged" if e else "silent"] += 1
        res[(f[0], f[3]) + tuple(cnt[k] for k in ("flagged", "correct", "approx_flagged", "approx_unflagged", "wrong_flagged", "silent"))] += 1
    return res


def test_against_brute_force():
    libp = lib_file()
    for seed, (na, nb) in enumerate([(2, 2), (3, 3), (4, 3), (2, 3)]):
        rng = random.Random(seed)
        v, flat, pis, po = make_design(rng, na, nb)
        d = tempfile.mkdtemp(); vp = os.path.join(d, "top.v"); open(vp, "w").write(v)
        summ, rows = scfsim.main(["--netlist", vp, "--liberty", libp, "--top", "TOP", "--out", d, "--progress", "0",
                                  "--tables", "3"])
        got = Counter((r["kind"], r["stuck_at"]) + tuple(r[k] for k in ("flagged", "correct", "approx_flagged",
                      "approx_unflagged", "wrong_flagged", "silent")) for r in rows)
        want = brute(flat, pis, po, na, nb)
        assert got == want, (seed, sum(got.values()), sum(want.values()), list((got - want).items())[:3], list((want - got).items())[:3])
        t = np.load(os.path.join(d, "tables.npy"))
        assert t.shape == (3, 1 << na, 1 << nb) and t.min() >= -8 and t.max() <= 7
        print(f"  seed {seed}: {na}x{nb} bits, {len(rows)} faults match")


def mult_module(name):
    L = [f"module {name} ( A, B, P );", "  input [7:0] A;", "  input [7:0] B;", "  output [15:0] P;"]
    cells, wires = [], set()
    ax = [f"A[{min(i,7)}]" for i in range(16)]   # sign-extended operands
    bx = [f"B[{min(i,7)}]" for i in range(16)]
    acc = None
    for j in range(16):
        row = []
        for i in range(16 - j):
            n = f"pp{j}_{i}"; wires.add(n); cells.append(f"  AND2_X1 a{j}_{i} ( .A1({ax[i]}), .A2({bx[j]}), .ZN({n}) );"); row.append(n)
        row = ["1'b0"] * j + row                     # shifted row, bits 0..15
        if acc is None: acc = row; continue
        new, c = [], None
        for k in range(16):
            x, y = acc[k], row[k]
            if y == "1'b0" and c is None: new.append(x); continue
            s = f"s{j}_{k}"; co = f"c{j}_{k}"; wires |= {s, co}
            if c is None: cells.append(f"  HA_X1 h{j}_{k} ( .A({x}), .B({y}), .S({s}), .CO({co}) );")
            else: cells.append(f"  FA_X1 f{j}_{k} ( .A({x}), .B({y}), .CI({c}), .S({s}), .CO({co}) );")
            new.append(s); c = co
        acc = new
    L.append("  wire " + ", ".join(sorted(wires)) + ";"); L += cells
    L += [f"  assign P[{k}] = {acc[k]};" for k in range(16)]; L.append("endmodule"); return L

def dup_design():
    v = mult_module("MULT") + ["module TOP ( A, B, R, error );", "  input [7:0] A;", "  input [7:0] B;", "  output [15:0] R;", "  output error;",
         "  wire [15:0] P2; wire [15:0] d; wire [14:0] o;",
         "  MULT m1 ( .A(A), .B(B), .P(R) );", "  MULT m2 ( .A(A), .B(B), .P(P2) );"]
    v += [f"  XOR2_X1 x{k} ( .A(R[{k}]), .B(P2[{k}]), .Z(d[{k}]) );" for k in range(16)]
    v += ["  OR2_X1 o0 ( .A1(d[0]), .A2(d[1]), .ZN(o[0]) );"] + [f"  OR2_X1 o{k} ( .A1(o[{k-1}]), .A2(d[{k+1}]), .ZN(o[{k}]) );" for k in range(1, 15)]
    v += ["  assign error = o[14];", "endmodule"]
    return "\n".join(v) + "\n"


def test_duplicated_multiplier():
    """8x8 signed array multiplier, duplicated and compared: exact fault-free, all copy faults
    detected, and the only silent faults are the shared operand inputs (common mode)."""
    d = tempfile.mkdtemp(); vp = os.path.join(d, "dup.v"); open(vp, "w").write(dup_design())
    summ, rows = scfsim.main(["--netlist", vp, "--liberty", lib_file(), "--top", "TOP", "--out", d,
                              "--shadow", "none", "--progress", "0"])
    assert summ["operations"] == 65536 and summ["golden_mismatches"] == 0 and summ["golden_flagged"] == 0
    silent = {r["block"] for r in rows if not r["fault_secure"]}
    assert silent == {"Operand inputs (A, B)"}, silent
    assert all(r["detected"] for r in rows if r["path"].startswith(("m1/", "m2/")))


def test_output_bit_faults_and_error_stats():
    """A stuck-at on product bit j must corrupt exactly the products whose bit j differs, by 2^j."""
    d = tempfile.mkdtemp(); vp = os.path.join(d, "mult.v")
    open(vp, "w").write("\n".join(mult_module("MULT")) + "\n")
    tr = os.path.join(d, "trace.txt"); open(tr, "w").write("3,5\n-7,2\n3,5\n")
    summ, rows = scfsim.main(["--netlist", vp, "--liberty", lib_file(), "--top", "MULT", "--out", d, "--r", "P",
                              "--e", "", "--shadow", "none", "--faults", "stem", "--progress", "0", "--trace", tr])
    a = np.arange(65536) >> 8; b = np.arange(65536) & 255
    p = ((np.where(a > 127, a - 256, a) * np.where(b > 127, b - 256, b)) & 0xFFFF)
    for j in (0, 5, 14):
        for v in (0, 1):
            r = next(x for x in rows if x["site"] == f"P[{j}]" and x["stuck_at"] == v)
            assert abs(r["corrupt_share"] - np.mean(((p >> j) & 1) != v)) < 1e-6
            assert r["err_max_abs"] == 2 ** j and r["err_bit_median"] == j == r["err_bit_max"]
            w = np.mean([((3 * 5 >> j) & 1) != v, ((3 * 5 >> j) & 1) != v, (((-7 * 2) & 0xFFFF) >> j & 1) != v])
            assert abs(r["corrupt_share_trace"] - w) < 1e-6
    assert 0 < summ["within_output_bit_range"] <= 1 and summ["faults_changing_product"] > 0


def test_missing_ports_stop_the_run():
    """Wrong port names must stop the run, not report every fault as harmless."""
    d = tempfile.mkdtemp(); vp = os.path.join(d, "mult.v")
    open(vp, "w").write("\n".join(mult_module("BoothMult8bit")) + "\n")
    try:
        scfsim.main(["--netlist", vp, "--liberty", lib_file(), "--top", "BoothMult8bit", "--out", d, "--progress", "0"])
    except SystemExit as e:
        msg = str(e)
        assert "no output bus 'R'" in msg and "outputs: P[15:0]" in msg and "--r P" in msg, msg
    else:
        raise AssertionError("run with missing output bus did not stop")


# ---- a HyReMul-like design: duplicated multiplier (checker), gate-level copy of the RTL Pow2 path, repair mux
class _G:
    def __init__(s): s.lines = []; s.wires = set(); s.k = 0
    def new(s): s.k += 1; n = f"w{s.k}"; s.wires.add(n); return n
    def g(s, cell, pins, outp="ZN"):
        o = s.new(); s.lines.append(f"  {cell} u{s.k} ( {', '.join(f'.{p}({n})' for p, n in pins.items())}, .{outp}({o}) );"); return o
    def AND(s, a, b): return s.g("AND2_X1", {"A1": a, "A2": b})
    def OR(s, a, b): return s.g("OR2_X1", {"A1": a, "A2": b})
    def NOT(s, a): return s.g("INV_X1", {"A": a})
    def XOR(s, a, b): return s.g("XOR2_X1", {"A": a, "B": b}, "Z")
    def MUX(s, a, b, sel): return s.g("MUX2_X1", {"A": a, "B": b, "S": sel}, "Z")


def pow2_module():
    """Gate-level copy of Pow2Mult in BoothMult8bitSR4.v: sign(B) * 2^floor(log2|B|) * A."""
    g = _G(); B = [f"B[{i}]" for i in range(8)]; X = [f"A[{i}]" for i in range(8)]
    xa = [g.XOR(B[i], B[7]) for i in range(7)]; hsc = [B[7]]; ab = []
    for i in range(7):
        ab.append(g.XOR(xa[i], hsc[i])); hsc.append(g.AND(xa[i], hsc[i]))
    nor = lambda a, b: g.NOT(g.OR(a, b))
    Aa = nor(ab[6], ab[5]); Bb = nor(ab[4], ab[3]); Cc = nor(ab[2], ab[1]); AB = g.AND(Aa, Bb)
    br2 = g.OR(g.AND(Aa, ab[4]), ab[6]); br1 = g.OR(g.AND(Cc, ab[0]), ab[2]); Z = g.AND(g.AND(Cc, g.NOT(ab[0])), AB)
    Zero = g.AND(Z, g.NOT(B[7])); m128 = g.NOT(g.AND(Z, B[7])); smi = g.AND(m128, g.OR(br2, g.AND(br1, AB)))
    s2mi = g.NOT(g.OR(smi, Zero)); add1 = B[7]; g1 = g.OR(Z, ab[6])
    sh1 = g.OR(g1, g.OR(ab[5], ab[4])); sh0 = g.OR(g1, g.AND(g.OR(ab[3], ab[2]), g.NOT(g.OR(ab[5], ab[4]))))
    pp = []
    for j in range(8):
        t = g.AND(X[j], smi)
        if j > 0:
            t = g.OR(t, g.AND(X[j - 1], s2mi))
        pp.append(g.XOR(t, add1))
    pp.append(g.XOR(g.OR(g.AND(X[7], smi), g.AND(X[7], s2mi)), add1))
    xs = pp + [pp[8]]; s = [g.XOR(xs[0], add1)]; c = g.AND(xs[0], add1)
    for i in range(1, 10):
        s.append(g.XOR(xs[i], c)); c = g.AND(xs[i], c)
    ext = s + [s[9]] * 6
    lvl1 = [g.MUX(ext[i], ext[i - 2] if i >= 2 else "1'b0", sh0) for i in range(16)]
    out = [g.MUX(lvl1[i], lvl1[i - 4] if i >= 4 else "1'b0", sh1) for i in range(16)]
    L = ["module POW2 ( A, B, R );", "  input [7:0] A;", "  input [7:0] B;", "  output [15:0] R;",
         "  wire " + ", ".join(sorted(g.wires)) + ";"] + g.lines
    return L + [f"  assign R[{i}] = {out[i]};" for i in range(16)] + ["endmodule"]


def hyre_design(swap=False):
    pw = "POW2 Pow2Mult ( .A(B), .B(A), .R(PS) );" if swap else "POW2 Pow2Mult ( .A(A), .B(B), .R(PS) );"
    v = mult_module("MULT") + pow2_module() + ["module TOP ( A, B, R, error );", "  input [7:0] A;", "  input [7:0] B;",
         "  output [15:0] R;", "  output error;", "  wire [15:0] P1; wire [15:0] P2; wire [15:0] PS; wire [15:0] d; wire [14:0] o;",
         "  MULT m1 ( .A(A), .B(B), .P(P1) );", "  MULT m2 ( .A(A), .B(B), .P(P2) );", "  " + pw]
    v += [f"  XOR2_X1 x{k} ( .A(P1[{k}]), .B(P2[{k}]), .Z(d[{k}]) );" for k in range(16)]
    v += ["  OR2_X1 o0 ( .A1(d[0]), .A2(d[1]), .ZN(o[0]) );"] + [f"  OR2_X1 o{k} ( .A1(o[{k-1}]), .A2(d[{k+1}]), .ZN(o[{k}]) );" for k in range(1, 15)]
    v += ["  assign error = o[14];"] + [f"  MUX2_X1 mx{k} ( .A(P1[{k}]), .B(PS[{k}]), .S(error), .Z(R[{k}]) );" for k in range(16)] + ["endmodule"]
    return "\n".join(v) + "\n"


def test_shadow_reference_from_netlist():
    """Repaired products are recognised against the netlist's own Pow2 output, found automatically;
    a Pow2 path that differs from floor(B)*A (here: operands swapped) is reported; --shadow none
    counts repairs as wrong and products equal to Pow2 with E = 0 as silent."""
    for swap, want in [(False, "floor(B)*A"), (True, "floor(A)*B")]:
        d = tempfile.mkdtemp(); vp = os.path.join(d, "h.v"); open(vp, "w").write(hyre_design(swap))
        summ, rows = scfsim.main(["--netlist", vp, "--liberty", lib_file(), "--top", "TOP", "--out", d, "--progress", "0"])
        assert summ["shadow_reference"] == "netlist Pow2Mult/R"
        assert summ["shadow_mismatches_vs"][want] == 0
        m1 = [r for r in rows if r["path"].startswith("m1/")]
        assert all(r["detected"] and r["fault_secure"] for r in m1)
        assert sum(r["approx_flagged"] for r in m1) > 0 and sum(r["wrong_flagged"] for r in m1) == 0
        if not swap:
            s0, r0 = scfsim.main(["--netlist", vp, "--liberty", lib_file(), "--top", "TOP", "--out", d, "--progress", "0",
                                  "--shadow", "none"])
            assert sum(r["approx_flagged"] for r in r0) == 0
            assert s0["silent_ops"] - summ["silent_ops"] == sum(r["approx_unflagged"] for r in rows)


def sr5_design():
    """hyre_design with the SR5 output check: plain MUX2 cells and error_mux = parity(R) xor
    (error ? parity(Pow2) : parity(exact))."""
    g = _G()
    def tree(bits):
        x = bits[0]
        for b in bits[1:]:
            x = g.XOR(x, b)
        return x
    pa = tree([f"P1[{k}]" for k in range(16)]); pb = tree([f"PS[{k}]" for k in range(16)])
    py = tree([f"R[{k}]" for k in range(16)]); em = g.XOR(py, g.MUX(pa, pb, "error"))
    v = hyre_design().replace("module TOP ( A, B, R, error );", "module TOP ( A, B, R, error, error_mux );")
    v = v.replace("  output error;", "  output error;\n  output error_mux;\n  wire " + ", ".join(sorted(g.wires)) + ";", 1)
    v = v.rstrip().rsplit("endmodule", 1)[0] + "\n".join(g.lines) + f"\n  assign error_mux = {em};\nendmodule\n"
    return v


def test_output_parity_check_on_plain_mux():
    """SR5: with error alone some multiplexer faults are silent; with --e error,error_mux every
    multiplexer fault is fault-secure, repairs stay Pow2 products, and the fault-free design never flags."""
    d = tempfile.mkdtemp(); vp = os.path.join(d, "sr5.v"); open(vp, "w").write(sr5_design())
    base = ["--netlist", vp, "--liberty", lib_file(), "--top", "TOP", "--out", d, "--progress", "0"]
    s1, r1 = scfsim.main(base + ["--e", "error"])
    assert any(not r["fault_secure"] for r in r1 if r["path"].startswith("mx"))
    s2, r2 = scfsim.main(base + ["--e", "error,error_mux"])
    assert s2["golden_mismatches"] == 0 and s2["golden_flagged"] == 0
    mx = [r for r in r2 if r["path"].startswith("mx")]
    assert mx and all(r["fault_secure"] for r in mx)
    assert {r["block"] for r in r2 if not r["fault_secure"]} == {"Operand inputs (A, B)"}
    m1 = [r for r in r2 if r["path"].startswith("m1/")]
    assert sum(r["approx_flagged"] for r in m1) > 0 and sum(r["wrong_flagged"] for r in m1) == 0


if __name__ == "__main__":
    import contextlib, io
    test_liberty_functions(); print("pass test_liberty_functions")
    with contextlib.redirect_stdout(io.StringIO()) as buf:
        test_against_brute_force()
    print("\n".join(l for l in buf.getvalue().splitlines() if l.startswith("  seed")))
    print("pass test_against_brute_force")
    with contextlib.redirect_stdout(io.StringIO()):
        test_duplicated_multiplier()
    print("pass test_duplicated_multiplier")
    with contextlib.redirect_stdout(io.StringIO()):
        test_output_bit_faults_and_error_stats()
    print("pass test_output_bit_faults_and_error_stats")
    test_missing_ports_stop_the_run(); print("pass test_missing_ports_stop_the_run")
    with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
        test_shadow_reference_from_netlist()
    print("pass test_shadow_reference_from_netlist")
    with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
        test_output_parity_check_on_plain_mux()
    print("pass test_output_parity_check_on_plain_mux")
