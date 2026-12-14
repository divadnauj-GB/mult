#!/usr/bin/env python3
"""Exhaustive single stuck-at fault simulation of a (self-checking) multiplier netlist.

Reads the gate-level Verilog written by Design Compiler (flat or hierarchical) and the Liberty
file of the same library, simulates every operand pair (65,536 for 8x8 bits) bit-parallel for the
fault-free circuit and for every single stuck-at fault, and classifies each operation:

  correct           R equals the fault-free result
  approx_flagged    R is the Pow2 shadow product and E = 1 (repaired, bounded error)
  approx_unflagged  R is the Pow2 shadow product and E = 0
  wrong_flagged     R is neither, E = 1 (detected, not repaired)
  silent            R is neither, E = 0 (undetected corruption: breaks the fault-secure property)

Per fault it reports whether E is ever raised (self-testing) and whether any operation is silent
(fault-secure), grouped by block from the hierarchical instance names. Optionally it writes the
faulty unit's 256x256 output tables for the DNN campaigns (CustomDNNLayer mode 5).

Fault universe: stuck-at-0/1 on every driven net (stem) plus, with --faults pin, on every cell
input pin whose net fans out to two or more sinks (branch); single-fanout branches are
equivalent to their stem and are not repeated.

  python scfsim.py --netlist ../syn/out/BoothMult8bitSR_NangateOpenCellLibrary.v \
      --liberty <path>/NangateOpenCellLibrary_typical.lib --top BoothMult8bitSR --out out/sr_45nm
"""
import argparse, csv, heapq, json, os, re, sys, time
from collections import defaultdict

import numpy as np

# ----------------------------------------------------------------------------- Liberty


class LibCell:
    def __init__(self, name):
        self.name, self.pins, self.funcs, self.seq = name, {}, {}, False


_LTOK = re.compile(r'"(?:[^"\\]|\\.)*"|[^\s{}();:,"]+|[{}();:,]')


def read_liberty(paths):
    """Cell name -> LibCell(pins: {pin: direction}, funcs: {out_pin: liberty expression}, seq).
    Token-based, independent of line layout; tables inside quoted strings are skipped cheaply."""
    cells = {}
    for path in paths:
        text = open(path, errors="replace").read().replace("\\\r\n", " ").replace("\\\n", " ")
        text = re.sub(r"/\*.*?\*/", " ", text, flags=re.S)
        stack, cell, pins, pending = [], None, [], []

        def attribute():
            if len(pending) >= 3 and pending[1] == ":" and cell is not None and pins and len(stack) == 3:
                key, val = pending[0], " ".join(pending[2:]).strip('"')
                for pn in pins:
                    if key == "direction":
                        cell.pins[pn] = val
                    elif key == "function":
                        cell.funcs[pn] = val

        for m in _LTOK.finditer(text):
            t = m.group(0)
            if t == "{":
                name = pending[0] if pending else ""
                args = [x.strip('"') for x in pending[2:-1] if x != ","] if len(pending) > 2 else []
                stack.append(name)
                if name == "cell" and len(stack) == 2:
                    cell = LibCell(args[0])
                elif name == "pin" and cell is not None and len(stack) == 3:
                    pins = args
                    for pn in pins:
                        cell.pins.setdefault(pn, "input")
                elif cell is not None and name in ("ff", "latch", "ff_bank", "latch_bank", "statetable"):
                    cell.seq = True
                pending = []
            elif t == "}":
                attribute()
                name = stack.pop() if stack else ""
                if name == "cell" and cell is not None and len(stack) == 1:
                    cells[cell.name], cell = cell, None
                elif name == "pin" and len(stack) == 2:
                    pins = []
                pending = []
            elif t == ";":
                attribute()
                pending = []
            else:
                pending.append(t)
    return cells


def liberty_to_python(expr):
    """Liberty boolean function -> Python expression over names v_<pin> (numpy uint64 safe).
    Precedence: ! and ' (not) > ^ > & * juxtaposition > | +."""
    toks = re.findall(r"[A-Za-z_][\w\[\]\.]*|[01]|[!'&*|+^()]", expr)
    pos = [0]

    def peek():
        return toks[pos[0]] if pos[0] < len(toks) else None

    def take():
        pos[0] += 1
        return toks[pos[0] - 1]

    def p_or():
        x = p_and()
        while peek() in ("|", "+"):
            take()
            x = f"({x} | {p_and()})"
        return x

    def p_and():
        x = p_xor()
        while True:
            t = peek()
            if t in ("&", "*"):
                take()
                x = f"({x} & {p_xor()})"
            elif t is not None and (t in ("!", "(", "0", "1") or re.match(r"[A-Za-z_]", t)):
                x = f"({x} & {p_xor()})"           # juxtaposition means AND
            else:
                return x

    def p_xor():
        x = p_unary()
        while peek() == "^":
            take()
            x = f"({x} ^ {p_unary()})"
        return x

    def p_unary():
        if peek() == "!":
            take()
            return f"(~{p_unary()})"
        t = take()
        if t == "(":
            x = p_or()
            assert take() == ")", expr
        elif t == "0":
            x = "ZERO"
        elif t == "1":
            x = "ONE"
        else:
            x = "v_" + re.sub(r"\W", "_", t)
        while peek() == "'":
            take()
            x = f"(~{x})"
        return x

    out = p_or()
    if pos[0] != len(toks):
        raise ValueError(f"cannot parse Liberty function {expr!r}")
    return out


# ----------------------------------------------------------------------------- Verilog

_TOK = re.compile(r"\\\S+\s|[A-Za-z_][\w$]*|\d+'[sS]?[bBhHdDoO][0-9a-fA-FxXzZ_]+|\d+|[\[\]:,;(){}.=#]")


def _tokens(text):
    text = re.sub(r"/\*.*?\*/", " ", text, flags=re.S)
    text = re.sub(r"//[^\n]*", " ", text)
    return [t.strip() if t.startswith("\\") else t for t in _TOK.findall(text)]


def _const_bits(tok):
    m = re.match(r"(\d+)'[sS]?([bBhHdDoO])(.+)", tok)
    width, base, digits = int(m.group(1)), m.group(2).lower(), m.group(3).replace("_", "")
    val = int(digits, {"b": 2, "h": 16, "d": 10, "o": 8}[base]) if not re.search("[xXzZ]", digits) else 0
    return ["1'b1" if (val >> i) & 1 else "1'b0" for i in reversed(range(width))]


class Module:
    def __init__(self, name):
        self.name, self.ports, self.ranges, self.dirs = name, [], {}, {}
        self.assigns, self.insts = [], []          # assigns: (lhs_expr, rhs_expr); insts: (type, name, conns)


def parse_verilog(path):
    toks = _tokens(open(path, errors="replace").read())
    mods, i = {}, 0

    def expr(j):
        """Parse a connection expression from toks[j]; return (node, next index)."""
        t = toks[j]
        if t == "{":
            items, j = [], j + 1
            while True:
                if toks[j] == "}":
                    return ("cat", items), j + 1
                if re.fullmatch(r"\d+", toks[j]) and toks[j + 1] == "{":     # replication {n{..}}
                    n = int(toks[j]); sub, j = expr(j + 1)
                    items.append(("rep", n, sub))
                else:
                    sub, j = expr(j)
                    items.append(sub)
                if toks[j] == ",":
                    j += 1
        if "'" in t:
            return ("const", _const_bits(t)), j + 1
        if re.fullmatch(r"\d+", t):
            return ("const", _const_bits(f"32'd{t}")), j + 1
        if j + 1 < len(toks) and toks[j + 1] == "[":
            hi = int(toks[j + 2])
            if toks[j + 3] == ":":
                return ("slice", t, hi, int(toks[j + 4])), j + 6
            return ("bit", t, hi), j + 4
        return ("net", t), j + 1

    while i < len(toks):
        if toks[i] != "module":
            i += 1
            continue
        mod = Module(toks[i + 1])
        i += 2
        if toks[i] == "(":
            i += 1
            while toks[i] != ")":
                if toks[i] in ("input", "output", "inout"):
                    i += 1
                    continue
                if toks[i] != ",":
                    mod.ports.append(toks[i])
                i += 1
            i += 1
        assert toks[i] == ";", f"{path}: ANSI-style or parameterised module headers are not supported"
        i += 1
        while toks[i] != "endmodule":
            t = toks[i]
            if t in ("input", "output", "inout", "wire", "tri", "supply0", "supply1", "wand", "wor"):
                i += 1
                rng = None
                if toks[i] == "[":
                    rng = (int(toks[i + 1]), int(toks[i + 3]))
                    i += 5
                while toks[i] != ";":
                    if toks[i] != ",":
                        mod.ranges.setdefault(toks[i], rng)
                        if t in ("input", "output", "inout"):
                            mod.dirs[toks[i]] = t
                            mod.ranges[toks[i]] = rng
                        if t in ("supply0", "supply1"):
                            mod.assigns.append((("net", toks[i]), ("const", ["1'b1" if t == "supply1" else "1'b0"])))
                    i += 1
                i += 1
            elif t == "assign":
                i += 1
                while True:
                    lhs, i = expr(i)
                    assert toks[i] == "=", toks[i - 3:i + 3]
                    rhs, i = expr(i + 1)
                    mod.assigns.append((lhs, rhs))
                    if toks[i] == ",":
                        i += 1
                        continue
                    break
                i += 1
            else:                                     # instance: TYPE NAME ( .PIN(expr), ... ) ;
                ctype, i = t, i + 1
                if toks[i] == "#":
                    depth, i = 0, i + 1
                    while True:
                        depth += {"(": 1, ")": -1}.get(toks[i], 0)
                        i += 1
                        if depth == 0:
                            break
                iname = toks[i]
                i += 1
                if toks[i] == "[":
                    iname += f"[{toks[i + 1]}]"
                    i += 3
                assert toks[i] == "(", (ctype, iname, toks[i])
                i += 1
                conns, pos_args = {}, []
                while toks[i] != ")":
                    if toks[i] == ".":
                        pin = toks[i + 1]
                        assert toks[i + 2] == "("
                        if toks[i + 3] == ")":
                            conns[pin], i = None, i + 4
                        else:
                            e, i = expr(i + 3)
                            assert toks[i] == ")"
                            conns[pin], i = e, i + 1
                    elif toks[i] == ",":
                        i += 1
                    else:
                        e, i = expr(i)
                        pos_args.append(e)
                if pos_args:
                    conns["__positional__"] = pos_args
                mod.insts.append((ctype, iname, conns))
                i += 2
        mods[mod.name] = mod
        i += 1
    return mods


# ----------------------------------------------------------------------------- flattening


class Netlist:
    """Flat netlist: nets (union-find of names), cells (type, path, {pin: net})."""

    def __init__(self):
        self.parent, self.cells = {}, []

    def find(self, x):
        p = self.parent.setdefault(x, x)
        while p != self.parent[p]:
            self.parent[p] = self.parent[self.parent[p]]
            p = self.parent[p]
        self.parent[x] = p
        return p

    def union(self, a, b):
        consts = ("1'b0", "1'b1")
        ra, rb = self.find(a), self.find(b)
        if ra == rb:
            return
        if ra in consts and rb in consts:
            raise ValueError("constant 0 tied to constant 1")
        if rb in consts:                          # keep a constant as the root of its class
            ra, rb = rb, ra
        self.parent[rb] = ra


def _bits(mod, node, prefix):
    """Expand an expression to net names, MSB first."""
    kind = node[0]
    if kind == "const":
        return list(node[1])
    if kind == "cat":
        out = []
        for item in node[1]:
            out += _bits(mod, item, prefix)
        return out
    if kind == "rep":
        return _bits(mod, node[2], prefix) * node[1]
    name = node[1]
    if kind == "bit":
        return [f"{prefix}{name}[{node[2]}]"]
    rng = mod.ranges.get(name)
    if kind == "slice":
        hi, lo = node[2], node[3]
    elif rng is None:
        return [f"{prefix}{name}"]
    else:
        hi, lo = rng
    step = -1 if hi >= lo else 1
    return [f"{prefix}{name}[{b}]" for b in range(hi, lo + step, step)]


def flatten(mods, lib, top):
    nl = Netlist()
    tm = mods[top]
    pis, pos = [], []
    for p in tm.ports:
        bits = _bits(tm, ("net", p), "")
        (pis if tm.dirs.get(p) == "input" else pos).extend(bits)

    def walk(mod, prefix):
        for lhs, rhs in mod.assigns:
            lb, rb = _bits(mod, lhs, prefix), _bits(mod, rhs, prefix)
            rb = rb[-len(lb):] if len(rb) >= len(lb) else ["1'b0"] * (len(lb) - len(rb)) + rb
            for a, b in zip(lb, rb):
                nl.union(a, b)
        for ctype, iname, conns in mod.insts:
            ipath = f"{prefix}{iname}"
            if ctype in mods:
                child = mods[ctype]
                cprefix = ipath + "/"
                items = conns.items()
                if "__positional__" in conns:
                    items = list(zip(child.ports, conns["__positional__"]))
                for pin, e in items:
                    if e is None:
                        continue
                    cb = _bits(child, ("net", pin), cprefix)
                    pb = _bits(mod, e, prefix)
                    if len(pb) < len(cb):
                        pb = ["1'b0"] * (len(cb) - len(pb)) + pb
                    for a, b in zip(cb, pb[-len(cb):]):
                        nl.union(a, b)
                walk(child, cprefix)
            elif ctype in lib:
                lc = lib[ctype]
                if lc.seq:
                    raise ValueError(f"sequential cell {ctype} ({ipath}): only combinational netlists")
                pins = {}
                for pin, e in conns.items():
                    if pin == "__positional__":
                        raise ValueError(f"positional connections on library cell {ipath}")
                    if e is None:
                        pins[pin] = f"{ipath}/{pin}__open"
                        continue
                    b = _bits(mod, e, prefix)
                    assert len(b) == 1, (ipath, pin, b)
                    pins[pin] = b[0]
                for pin, d in lc.pins.items():
                    if d == "input" and pin not in pins:
                        raise ValueError(f"unconnected input {ipath}/{pin}")
                    if d == "output" and pin not in pins:
                        pins[pin] = f"{ipath}/{pin}__open"
                nl.cells.append((ctype, ipath, pins))
            else:
                raise ValueError(f"cell {ctype} ({ipath}) is neither a module nor in the Liberty files")

    walk(tm, "")
    return nl, pis, pos


# ----------------------------------------------------------------------------- simulation


class Circuit:
    def __init__(self, nl, lib, pis, pos):
        find = nl.find
        names = {}
        for x in list(nl.parent):
            r = find(x)
            if r not in names or (x.count("/") < names[r].count("/")):
                names[r] = x                      # display name: the least hierarchical alias
        ids = {}

        def nid(x):
            r = find(x)
            if r not in ids:
                ids[r] = len(ids)
            return ids[r]

        self.const = {nid("1'b0"): 0, nid("1'b1"): 1}
        self.pi = {p: nid(p) for p in pis}
        self.po = {p: nid(p) for p in pos}
        self.cells, driver, sinks = [], {}, defaultdict(list)
        fn_cache = {}
        for ctype, ipath, pins in nl.cells:
            lc = lib[ctype]
            ins = [p for p, d in lc.pins.items() if d == "input"]
            outs = [p for p, d in lc.pins.items() if d == "output"]
            if ctype not in fn_cache:
                args = ", ".join("v_" + re.sub(r"\W", "_", p) for p in ins)
                body = ", ".join(liberty_to_python(lc.funcs[p]) for p in outs)
                src = f"def f({args}):\n    return ({body},)\n"
                env = {}
                exec(src, _ENV, env)              # ZERO / ONE are filled in by run()
                fn_cache[ctype] = env["f"]
            ci = len(self.cells)
            in_ids = [nid(pins[p]) for p in ins]
            out_ids = [nid(pins[p]) for p in outs]
            for o in out_ids:
                if o in driver or o in self.pi.values() or o in self.const:
                    raise ValueError(f"net {names[find(pins[outs[0]])]} has more than one driver")
                driver[o] = ci
            for k, n in enumerate(in_ids):
                sinks[n].append((ci, k))
            self.cells.append(dict(type=ctype, path=ipath, fn=fn_cache[ctype], ins=in_ids, outs=out_ids,
                                   in_pins=ins))
        self.n = len(ids)
        self.name = {v: names.get(r, r) for r, v in ids.items()}
        self.lookup = lambda x: ids.get(find(x)) if x in nl.parent else None   # any alias -> net id
        self.driver, self.sinks = driver, sinks
        # topological order
        indeg = [0] * len(self.cells)
        for ci, c in enumerate(self.cells):
            indeg[ci] = sum(1 for n in c["ins"] if n in driver)
        ready = [ci for ci in range(len(self.cells)) if indeg[ci] == 0]
        order = []
        while ready:
            ci = ready.pop()
            order.append(ci)
            for o in self.cells[ci]["outs"]:
                for (cj, _) in sinks[o]:
                    indeg[cj] -= 1
                    if indeg[cj] == 0:
                        ready.append(cj)
        if len(order) != len(self.cells):
            raise ValueError("combinational loop in the netlist")
        self.cells = [self.cells[ci] for ci in order]
        remap = {old: new for new, old in enumerate(order)}
        self.driver = {n: remap[c] for n, c in driver.items()}
        self.sinks = {n: [(remap[c], k) for c, k in v] for n, v in sinks.items()}
        undriven = [self.name[n] for c in self.cells for n in c["ins"]
                    if n not in self.driver and n not in self.pi.values() and n not in self.const]
        if undriven:
            raise ValueError(f"undriven nets: {sorted(set(undriven))[:10]}")


_ENV = {"np": np, "ZERO": None, "ONE": None}


def popcount(x):
    return int(np.bitwise_count(x).sum()) if hasattr(np, "bitwise_count") else int(np.unpackbits(x.view(np.uint8)).sum())


def bus(names, base):
    """Bit names base[i] -> list indexed by bit (LSB first)."""
    bits = {}
    for n in names:
        m = re.fullmatch(re.escape(base) + r"\[(\d+)\]", n)
        if m:
            bits[int(m.group(1))] = n
        elif n == base:
            bits[0] = n
    return [bits[i] for i in range(len(bits))]


def pow2_variants(a, b, nr):
    """Candidate shadow products, used to tell which one the netlist's Pow2 path computes."""
    mask = (1 << nr) - 1

    def p2(x, how):
        mag = np.abs(x)
        lo = np.where(mag > 0, np.floor(np.log2(np.maximum(mag, 1))), 0).astype(np.int64)
        e = {"floor": lo, "ceil": np.where((1 << lo) == mag, lo, lo + 1),
             "nearest": np.where(mag - (1 << lo) < (1 << (lo + 1)) - mag, lo, lo + 1)}[how]
        return np.where(x == 0, 0, np.sign(x) * (1 << e))
    return {"floor(B)*A": (a * p2(b, "floor")) & mask, "floor(A)*B": (b * p2(a, "floor")) & mask,
            "nearest(B)*A": (a * p2(b, "nearest")) & mask, "ceil(B)*A": (a * p2(b, "ceil")) & mask}


def pow2_reference(a, b, nr):
    """HyReMul shadow product: A * sign(B) * 2^floor(log2|B|) (0 for B = 0), as in the RTL testbench."""
    mag = np.abs(b)
    e = np.where(mag > 0, np.floor(np.log2(np.maximum(mag, 1))), 0).astype(np.int64)
    p = np.where(b == 0, 0, np.sign(b) * (1 << e))
    return (a * p) & ((1 << nr) - 1)


def run(args):
    t0 = time.time()
    lib = read_liberty(args.liberty)
    mods = parse_verilog(args.netlist)
    top = args.top or list(mods)[-1]
    nl, pis, pos = flatten(mods, lib, top)
    C = Circuit(nl, lib, pis, pos)
    A = bus(pis, args.a)
    B = bus(pis, args.b)
    R = bus(pos, args.r)
    e_names = [x.strip() for x in args.e.split(",") if x.strip()]      # several flags: E = their OR
    E = [n for x in e_names for n in bus(pos, x)]
    e_missing = [x for x in e_names if not bus(pos, x)]

    def ports(names):
        groups = defaultdict(list)
        for n in names:
            m = re.fullmatch(r"(.+)\[(\d+)\]", n)
            groups[m.group(1) if m else n].append(int(m.group(2)) if m else 0)
        return ", ".join(f"{k}[{max(v)}:0]" if len(v) > 1 else k for k, v in groups.items())

    missing = [f"input bus '{args.a}' (--a)" for _ in [0] if not A] + [f"input bus '{args.b}' (--b)" for _ in [0] if not B] \
        + [f"output bus '{args.r}' (--r)" for _ in [0] if not R] + [f"output '{x}' (--e)" for x in e_missing]
    if missing:
        hint = " For the unprotected BoothMult8bit use: --r P --e \"\" --shadow none." if args.r == "R" and not R else ""
        raise SystemExit(f"[scfsim] {top}: no {', no '.join(missing)}. Inputs: {ports(pis)}; outputs: {ports(pos)}.{hint}")
    if not E and args.shadow == "pow2":
        raise SystemExit("[scfsim] --shadow pow2 needs an error output; use --shadow none for a design without one")
    na, nb, nr = len(A), len(B), len(R)
    nops = 1 << (na + nb)
    words = -(-nops // 64)
    valid = np.full(words, np.uint64(0xFFFFFFFFFFFFFFFF))
    if nops % 64:
        valid[-1] = np.uint64((1 << (nops % 64)) - 1)
    ZERO_HOLDER = np.zeros(words, np.uint64)
    ONE_HOLDER = ~ZERO_HOLDER
    _ENV["ZERO"], _ENV["ONE"] = ZERO_HOLDER, ONE_HOLDER
    idx = np.arange(words * 64, dtype=np.int64)

    def plane(bitvals):                                      # bool per op -> packed uint64 words
        return np.packbits(bitvals.astype(np.uint8), bitorder="little").view(np.uint64)

    gold = np.zeros((C.n, words), np.uint64)
    for n, v in C.const.items():
        gold[n] = ONE_HOLDER if v else ZERO_HOLDER
    a_u = (idx >> nb) & ((1 << na) - 1)
    b_u = idx & ((1 << nb) - 1)
    for i, name in enumerate(A):
        gold[C.pi[name]] = plane((a_u >> i) & 1)
    for i, name in enumerate(B):
        gold[C.pi[name]] = plane((b_u >> i) & 1)
    for tie in args.tie:
        name, v = tie.split("=")
        gold[C.pi[name]] = ONE_HOLDER if int(v) else ZERO_HOLDER
    for c in C.cells:
        outs = c["fn"](*[gold[n] for n in c["ins"]])
        for o, val in zip(c["outs"], outs):
            gold[o] = val
    r_ids = [C.po[x] for x in R]
    e_ids = [C.po[x] for x in E]
    e_id = e_ids[0] if e_ids else None
    if len(e_ids) > 1:                                       # OR of the flags as one plane per op
        def flag_of(get):
            v = ZERO_HOLDER.copy()
            for n in e_ids:
                v |= get(n)
            return v
    else:
        def flag_of(get):
            return get(e_id) if e_id is not None else ZERO_HOLDER
    weights = None
    if args.trace:                                           # operand distribution of DNN workloads
        hist = np.zeros(nops)
        for path in args.trace:
            ab = np.loadtxt(path, delimiter=",", dtype=np.int64, usecols=(0, 1), ndmin=2)
            hist += np.bincount(((ab[:, 0] & ((1 << na) - 1)) << nb) | (ab[:, 1] & ((1 << nb) - 1)), minlength=nops)
        weights = hist / hist.sum()

    def to_int(planes):
        v = np.zeros(words * 64, np.int64)
        for i, p in enumerate(planes):
            v |= np.unpackbits(p.view(np.uint8), bitorder="little").astype(np.int64) << i
        return v[:nops]

    a_s = np.where(a_u >= 1 << (na - 1), a_u - (1 << na), a_u)[:nops]
    b_s = np.where(b_u >= 1 << (nb - 1), b_u - (1 << nb), b_u)[:nops]
    exact = (a_s * b_s) & ((1 << nr) - 1)
    r_gold = to_int([gold[n] for n in r_ids])
    mism = int((r_gold != exact).sum())
    e_gold = popcount(flag_of(lambda n: gold[n]) & valid)
    print(f"[scfsim] {len(C.cells)} cells, {C.n} nets, {nops} operations; fault-free: "
          f"{mism} products differ from A*B, E=1 in {e_gold} operations", flush=True)
    if mism or e_gold:
        print("[scfsim] WARNING: the fault-free circuit is not an exact multiplier with E=0; "
              "check --a/--b/--r/--e and --tie", file=sys.stderr)
    p_planes, shadow_info = None, {}
    if args.shadow == "pow2":
        sb_ids, sb_name = None, None
        for cand in ([args.shadow_bus] if args.shadow_bus else ["MuxSelfRepair/B", "Pow2Mult/R"]):
            ids_ = [C.lookup(f"{cand}[{i}]") for i in range(nr)]
            if all(x is not None for x in ids_):
                sb_ids, sb_name = ids_, cand
                break
        variants = pow2_variants(a_s, b_s, nr)
        if sb_ids is not None:                    # the design's own fault-free shadow product
            pref = to_int([gold[n] for n in sb_ids])
            shadow_info = {"shadow_reference": f"netlist {sb_name}",
                           "shadow_mismatches_vs": {k: int((v != pref).sum()) for k, v in variants.items()}}
            if shadow_info["shadow_mismatches_vs"]["floor(B)*A"]:
                bad = np.nonzero(variants["floor(B)*A"] != pref)[0][:5]
                shadow_info["shadow_examples"] = [dict(A=int(a_s[i]), B=int(b_s[i]), netlist=int(pref[i]),
                                                       floor_B_times_A=int(variants["floor(B)*A"][i])) for i in bad]
                print("[scfsim] WARNING: the netlist's shadow product differs from sign(B)*2^floor(log2|B|)*A "
                      f"in {shadow_info['shadow_mismatches_vs']['floor(B)*A']} pairs; see summary.json", file=sys.stderr)
        else:
            if args.shadow_bus:
                raise SystemExit(f"[scfsim] shadow bus {args.shadow_bus}[0..{nr - 1}] not found in the netlist")
            pref = variants["floor(B)*A"]
            shadow_info = {"shadow_reference": "formula sign(B)*2^floor(log2|B|)*A (shadow bus not found; "
                                               "pass --shadow-bus <instance>/<port>)"}
            print("[scfsim] WARNING: shadow output not found in the netlist; using the floor(B)*A formula",
                  file=sys.stderr)
        p_planes = [plane(np.concatenate([(pref >> i) & 1, np.zeros(words * 64 - nops, np.int64)]))
                    for i in range(nr)]

    # fault list
    faults = []
    pi_ids = set(C.pi.values())
    tied = {C.pi[t.split("=")[0]] for t in args.tie}
    po_ids = set(C.po.values())
    fanout = {n: len(C.sinks.get(n, [])) + (1 if n in po_ids else 0) for n in range(C.n)}
    for n in range(C.n):
        if n in C.const or n in tied or fanout[n] == 0:
            continue
        if n in pi_ids or n in C.driver:
            block_path = C.cells[C.driver[n]]["path"] if n in C.driver else "(inputs)"
            for v in (0, 1):
                faults.append(("stem", n, None, v, C.name[n], block_path))
    if args.faults == "pin":
        for ci, c in enumerate(C.cells):
            for k, n in enumerate(c["ins"]):
                if fanout.get(n, 0) >= 2 and n not in C.const:
                    for v in (0, 1):
                        faults.append(("branch", n, (ci, k), v, f"{c['path']}/{c['in_pins'][k]}", c["path"]))
    rules = [(re.compile(p), b) for p, b in (json.load(open(args.blocks)) if args.blocks else DEFAULT_BLOCKS)]

    def block_of(path):
        for rx, b in rules:
            if rx.search(path):
                return b
        return "Top level (parity trees, error logic)"

    sample_tables = set()
    if args.tables:
        rng = np.random.default_rng(args.seed)
        sample_tables = set(rng.choice(len(faults), size=min(args.tables, len(faults)), replace=False).tolist())
    tables, table_meta = [], []

    rows = []
    for fi, (kind, net, pin, v, site, bpath) in enumerate(faults):
        const = ONE_HOLDER if v else ZERO_HOLDER
        fv, heap, queued = {}, [], set()

        def push_sinks(n):
            for (cj, _) in C.sinks.get(n, []):
                if cj not in queued:
                    queued.add(cj)
                    heapq.heappush(heap, cj)

        if kind == "stem":
            if not np.array_equal(gold[net], const):
                fv[net] = const
                push_sinks(net)
        else:
            ci, k = pin
            c = C.cells[ci]
            ins = [gold[n] for n in c["ins"]]
            ins[k] = const
            for o, val in zip(c["outs"], c["fn"](*ins)):
                if not np.array_equal(val, gold[o]):
                    fv[o] = val
                    push_sinks(o)
        while heap:
            ci = heapq.heappop(heap)
            c = C.cells[ci]
            outs = c["fn"](*[fv.get(n, gold[n]) for n in c["ins"]])
            for o, val in zip(c["outs"], outs):
                if not np.array_equal(val, gold[o]):
                    fv[o] = val
                    push_sinks(o)
                elif o in fv:
                    del fv[o]
        rf = [fv.get(n, gold[n]) for n in r_ids]
        ef = flag_of(lambda n: fv.get(n, gold[n]))
        diff_r = ZERO_HOLDER.copy()
        for x, y in zip(rf, (gold[n] for n in r_ids)):
            diff_r |= x ^ y
        if p_planes is not None:
            diff_p = ZERO_HOLDER.copy()
            for x, y in zip(rf, p_planes):
                diff_p |= x ^ y
        else:
            diff_p = ONE_HOLDER
        cnt = dict(
            flagged=popcount(ef & valid),
            correct=popcount(~diff_r & valid),
            approx_flagged=popcount(diff_r & ~diff_p & ef & valid),
            approx_unflagged=popcount(diff_r & ~diff_p & ~ef & valid),
            wrong_flagged=popcount(diff_r & diff_p & ef & valid),
            silent=popcount(diff_r & diff_p & ~ef & valid))
        effect = cnt["flagged"] > 0 or cnt["correct"] < nops
        # size of the errors at the output R (delivered product minus fault-free product)
        stats = dict(corrupt_share=round((nops - cnt["correct"]) / nops, 6), err_mean_abs=0.0, err_max_abs=0,
                     err_bit_median=-1, err_bit_max=-1)
        if cnt["correct"] < nops:
            wrong = np.unpackbits(diff_r.view(np.uint8), bitorder="little")[:nops].astype(bool)
            e = (to_int(rf) - r_gold) & ((1 << nr) - 1)
            e = np.abs(np.where(e >= 1 << (nr - 1), e - (1 << nr), e))[wrong]
            bits = np.floor(np.log2(e)).astype(int)
            stats.update(err_mean_abs=round(float(e.mean()), 2), err_max_abs=int(e.max()),
                         err_bit_median=int(np.median(bits)), err_bit_max=int(bits.max()))
            if weights is not None:
                stats["corrupt_share_trace"] = round(float(weights[wrong].sum()), 6)
        elif weights is not None:
            stats["corrupt_share_trace"] = 0.0
        rows.append(dict(fault=fi, kind=kind, site=site, stuck_at=v, block=block_of(bpath), path=bpath,
                         detected=int(cnt["flagged"] > 0), fault_secure=int(cnt["silent"] == 0),
                         no_effect=int(not effect), **cnt, **stats))
        if fi in sample_tables:
            u = to_int(rf)
            tables.append(np.where(u >= 1 << (nr - 1), u - (1 << nr), u).reshape(1 << na, 1 << nb))
            table_meta.append(rows[-1])
        if args.progress and fi % args.progress == 0:
            print(f"[scfsim] {fi}/{len(faults)} faults, {time.time() - t0:.0f} s", flush=True)

    os.makedirs(args.out, exist_ok=True)
    with open(os.path.join(args.out, "faults.csv"), "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)
    blocks = defaultdict(lambda: defaultdict(int))
    order = []
    for r in rows:
        b = blocks[r["block"]]
        if r["block"] not in order:
            order.append(r["block"])
        b["faults"] += 1
        b["detected"] += r["detected"]
        b["no_effect"] += r["no_effect"]
        b["silent_faults"] += 1 - r["fault_secure"]
        for k in ("silent", "approx_flagged", "approx_unflagged", "wrong_flagged", "flagged"):
            b[k + "_ops"] += r[k]
    with open(os.path.join(args.out, "blocks.csv"), "w", newline="") as f:
        cols = ["block", "faults", "detected", "no_effect", "silent_faults", "silent_ops", "approx_flagged_ops",
                "approx_unflagged_ops", "wrong_flagged_ops", "flagged_ops"]
        w = csv.writer(f)
        w.writerow(cols)
        for name in order + ["Total"]:
            b = blocks[name] if name != "Total" else {k: sum(blocks[x][k] for x in order) for k in cols[1:]}
            w.writerow([name] + [b[k] for k in cols[1:]])
    with open(os.path.join(args.out, "tab_coverage_rows.tex"), "w") as f:
        f.write(f"% scfsim {os.path.basename(args.netlist)}: block & faults & detected (E=1 for >=1 pair) "
                f"& silent operations & flagged operations\n")
        for name in order + ["Total"]:
            b = blocks[name] if name != "Total" else {k: sum(blocks[x][k] for x in order) for k in
                                                      ("faults", "detected", "silent_ops", "approx_flagged_ops", "flagged_ops")}
            det = 100.0 * b["detected"] / max(b["faults"], 1)
            f.write(f"{name} & {b['faults']:,} & {det:.1f}\\% & {b['silent_ops']:,} & {b['flagged_ops']:,} \\\\\n")
    summary = dict(netlist=args.netlist, top=top, cells=len(C.cells), nets=C.n, operations=nops,
                   faults=len(faults), fault_universe=args.faults, golden_mismatches=mism, golden_flagged=e_gold,
                   detected=sum(r["detected"] for r in rows), fault_secure=sum(r["fault_secure"] for r in rows),
                   no_effect=sum(r["no_effect"] for r in rows), silent_ops=sum(r["silent"] for r in rows),
                   seconds=round(time.time() - t0, 1), **shadow_info)
    act = [r for r in rows if r["corrupt_share"] > 0]
    if act:   # where the faults that change the product sit relative to the output-bit stuck-at model
        share = np.array([r["corrupt_share"] for r in act])
        summary.update(
            faults_changing_product=len(act),
            corrupt_share_median=round(float(np.median(share)), 4),
            corrupt_share_above_half=round(float((share > 0.5).mean()), 4),
            err_bit_max_above_14=round(float(np.mean([r["err_bit_max"] > 14 for r in act])), 4),
            within_output_bit_range=round(float(np.mean([(r["corrupt_share"] <= 0.5) and (r["err_bit_max"] <= 14)
                                                         for r in act])), 4))
    json.dump(summary, open(os.path.join(args.out, "summary.json"), "w"), indent=1)
    if tables:
        np.save(os.path.join(args.out, "tables.npy"), np.stack(tables).astype(np.int32))
        with open(os.path.join(args.out, "tables_meta.csv"), "w", newline="") as f:
            w = csv.DictWriter(f, fieldnames=list(table_meta[0]))
            w.writeheader()
            w.writerows(table_meta)
    print(json.dumps(summary, indent=1))
    return summary, rows


# instance-path regex -> block name, first match wins (names of the HyReMul RTL)
DEFAULT_BLOCKS = [
    (r"^\(inputs\)$", "Operand inputs (A, B)"),
    (r"Pow2Mult", "Pow2 path"),
    (r"MuxSelfRepair|MuxAppxRepair|MuxPlain", "Repair mux"),
    (r"MuxParityCheck", "Output parity check"),
    (r"TRC", "Two-rail checker"),
    (r"ENC1|BoothEncoderCelln", "Duplicated encoder"),
    (r"ENC0|BoothEncoder", "Booth encoder"),
    (r"PPparity", "Parity prediction"),
    (r"PP_internal|BoothPP", "Partial-product gen."),
    (r"(^|/)CSA", "CSA array"),
    (r"(^|/)CPA", "CPA"),
    (r"TMR_voter", "Voter"),
    (r"Mult(_|\d|/)|BoothMult8bit_", "Multiplier copy"),
]


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--netlist", required=True, help="gate-level Verilog (Design Compiler output)")
    ap.add_argument("--liberty", required=True, nargs="+", help="Liberty .lib file(s) of the cells")
    ap.add_argument("--top", help="top module (default: last module in the file)")
    ap.add_argument("--out", required=True, help="output folder")
    ap.add_argument("--a", default="A", help="multiplicand input bus")
    ap.add_argument("--b", default="B", help="Booth-encoded input bus")
    ap.add_argument("--r", default="R", help="product output bus (use P for BoothMult8bit)")
    ap.add_argument("--e", default="error", help="error output ('' if none); several, comma-separated, "
                    "are OR-ed into one flag, e.g. error,error_mux for SR5")
    ap.add_argument("--tie", action="append", default=[], help="constant input, e.g. rst_n=1 (repeatable)")
    ap.add_argument("--shadow", choices=("pow2", "none"), default="pow2", help="reference for repaired products")
    ap.add_argument("--shadow-bus", help="hierarchical name of the fault-free shadow product, e.g. MuxSelfRepair/B "
                                         "(default: tried automatically, else the floor(B)*A formula)")
    ap.add_argument("--faults", choices=("stem", "pin"), default="pin", help="fault universe (see docstring)")
    ap.add_argument("--blocks", help="JSON list of [regex, block] rules for instance paths")
    ap.add_argument("--tables", type=int, default=0, help="save 256x256 output tables of N random faults")
    ap.add_argument("--trace", nargs="*", default=[], help="operand traces (lines 'a,b') to weight the corrupted share")
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--progress", type=int, default=500)
    return run(ap.parse_args(argv))


if __name__ == "__main__":
    main()
