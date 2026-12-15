# ASAP7 (7 nm FinFET predictive PDK, ASU and ARM)

The scripts use the 7.5-track library (asap7sc7p5t_28), RVT, typical corner (TT, 0.7 V, 25 C), five
libraries (AO, INVBUF, OA, SEQ, SIMPLE). Like the other nodes, synthesis and power use the CCS views:

```
syn/techlib/ASAP7/lib/      asap7sc7p5t_{AO,INVBUF,OA,SEQ,SIMPLE}_RVT_TT_<view>_<date>.lib   (Liberty text)
syn/techlib/ASAP7/db/       the same files as .db                                           (DC, PrimeTime)
syn/techlib/ASAP7/verilog/  the cell models (*.v)                                           (VCS)
```

Views (`ASAP7_MODEL` in `run_syn.sh` and `lsim/power_modes.sh`, default `ccsa`):

| view | content | text size of the five files |
|---|---|---|
| `ccsa` | CCS timing + CCS power + CCS noise (the content of the NanGate15 and CNFET CCS files) | about 630 MB |
| `ccs`  | CCS timing, NLDM power tables | |
| `ccsn` | CCS timing + CCS noise | |
| `nldm` | NLDM timing and power | about 46 MB |

Every view has the same 202 cells, units (ps, V), corner and operating condition (`PVT_0P7V_25C`), so a
netlist synthesized with one view can be timed or simulated with another. `fault_sim/run_nodes.sh` reads
the cell functions from the NLDM text (smaller, same functions); keep the `nldm` files in `lib/`.

1. Liberty files: `cd syn/techlib/ASAP7 && ./fetch_libs.sh` (default `ccsa`; `./fetch_libs.sh nldm` for the
   NLDM text). It downloads the five archives from github.com/The-OpenROAD-Project/asap7sc7p5t_28 (`LIB/CCS`
   or `LIB/NLDM`, about 120 MB for `ccsa`) and unpacks them into `lib/`; it needs 7z (p7zip), bsdtar or
   `python3 -m pip install --user py7zr`.
2. Convert to .db: `cd syn/techlib/ASAP7 && ASAP7_MODEL=ccsa lc_shell -f ../asap7_lib2db.tcl` (a .db newer
   than its .lib is kept).
3. Cell models: the files of `Verilog/` in the same repository go to `verilog/` (VCS uses the RVT ones).

Cite Clark et al., "ASAP7: A 7-nm finFET predictive process design kit", Microelectronics Journal 53, 2016,
and the library paper named in the repository README.

`run_syn.sh`, `lsim/power_modes.sh` and `fault_sim/run_nodes.sh` pick the node up as `asap7` (library tag
`asap7sc7p5t_RVT_TT`) once the five .db files of the view exist. The ASAP7 libraries use ps and fF; give
clock periods in ps. ASAP7 is not manufacturable: use it to compare designs, not to predict silicon.
