#!/bin/bash
# Exhaustive stuck-at fault simulation of HyReMul (SR5, M1 top BoothMult8bitSR) on the DC netlist
# of every node, to confirm that the checks survive each library's mapping.
# Run from fault_sim/ after syn/bin/run_syn.sh. Results in out/SR5_<LIB_NAME>/ (summary.json, blocks.csv).
# scfsim needs the Liberty text (.lib) of the library the netlist was mapped to (several files for
# ASAP7). CNFET 5 nm ships only a .db; write a .lib once with Library Compiler:
#   lc_shell> read_db X.db ; write_lib -format lib -output X.lib <library name>
# scfsim reads only the cell functions, which are the same in every ASAP7 view: it uses the NLDM text
# (about 50 MB instead of 630 MB for ccsa) whatever view the netlist was synthesized with.
# node|library tag|Liberty text; NODES selects the nodes [130 45 asap7 5] (15 and 7 still defined)
LIBS=(
  "asap7|asap7sc7p5t_RVT_TT|../syn/techlib/ASAP7/lib/asap7sc7p5t_*_RVT_TT_nldm_*.lib"
  "130|sg13g2_stdcell_typ_1p20V_25C|../syn/techlib/130nm/lib/sg13g2_stdcell_typ_1p20V_25C.lib"
  "45|NangateOpenCellLibrary|../syn/techlib/NanGate_45nm_OCL_v2010_12/pdk_v1.3_v2010_12/NangateOpenCellLibrary_PDKv1_3_v2010_12/Front_End/Liberty/CCS/NangateOpenCellLibrary_typical_ccs.lib"
  "15|NanGate_15nm_OCL|../syn/techlib/NanGate_15nm_OCL_v0.1_2014_06_Apache.A/front_end/timing_power_noise/CCS/NanGate_15nm_OCL_typical_conditional_ccs.lib"
  "7|CORE_TypTyp_0p4_25_7nm|../syn/techlib/CNFET-OCL/CNFET7/LIB/CCS/CNFET7_ccs_calibred_TT.lib"
  "5|CORE_TypTyp_0p4_25_5nm|../syn/techlib/CNFET-OCL/CNFET5/LIB/CCS/CNFET5_ccs_calibred_TT.lib"
)
NODES=" ${NODES:-130 45 asap7 5} "
for entry in "${LIBS[@]}"; do
    NODE=${entry%%|*}; rest=${entry#*|}
    [[ "$NODES" == *" $NODE "* ]] || continue
    NAME=${rest%%|*}; PATTERN=${rest#*|}
    NETLIST=../syn/${SYN_OUT:-out}/BoothMult8bitSR_${NAME}.v
    [ -f "$NETLIST" ] || { echo "skip ${NAME}: no ${NETLIST}"; continue; }
    LIBFILES=( $PATTERN )
    [ -f "${LIBFILES[0]}" ] || { echo "skip ${NAME}: no Liberty text ${PATTERN}"; continue; }
    python3 scfsim.py --netlist "$NETLIST" --liberty "${LIBFILES[@]}" --top BoothMult8bitSR \
        --out out/SR5_${NAME}_${SYN_OUT:-out} --e error,error_mux --progress 1000
done
