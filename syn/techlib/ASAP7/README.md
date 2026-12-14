# ASAP7 (7 nm FinFET predictive PDK, ASU and ARM)

The scripts expect the 7.5-track library, RVT, typical corner (TT), NLDM views:

```
syn/techlib/ASAP7/lib/      asap7sc7p5t_{AO,INVBUF,OA,SEQ,SIMPLE}_RVT_TT_nldm_<date>.lib   (Liberty text, for scfsim)
syn/techlib/ASAP7/db/       the same five files as .db                                     (DC, PrimeTime)
syn/techlib/ASAP7/verilog/  the cell models (*.v)                                          (VCS)
```

1. Get the library: `git clone https://github.com/The-OpenROAD-Project/asap7.git` (the 7.5-track cells are in
   `asap7sc7p5t_28/`; cite Clark et al., "ASAP7: A 7-nm finFET predictive process design kit", Microelectronics
   Journal 53, 2016, and the library paper named in the repository README).
2. Unpack the Liberty archives (`7z x` on the `.7z` files in `LIB/NLDM/`), copy the five `*_RVT_TT_*` files to
   `lib/` and the files of `Verilog/` to `verilog/`.
3. Convert to .db: `cd syn/techlib/ASAP7 && lc_shell -f ../asap7_lib2db.tcl`.

`run_syn.sh`, `lsim/power_modes.sh` and `fault_sim/run_nodes.sh` pick the node up as `asap7` once these files
exist (library tag `asap7sc7p5t_RVT_TT`). The ASAP7 libraries use ps and fF; give clock periods in ps.
Nominal supply 0.7 V. ASAP7 is not manufacturable: use it to compare designs, not to predict silicon.
