#!/bin/bash
# Synthesis of every design at every node (Design Compiler). Run from syn/bin; netlists and reports in syn/out.
#   NODES      nodes to run [asap7 130 45 15 7 5]; asap7 is skipped until its .db files exist
#   SRC_MODES  modes of BoothMult8bitSRC, one netlist each [1 2 3]
#   SRC_COMMON other BoothMult8bitSRC parameters ["PIPE=1,LW=1"]
# Designs: BoothMult8bit (Mult8), BoothMult8bitTMR, BoothMult8bitSR (SR5 without controller, mode M1,
# used for the PPA table and the fault simulation) and BoothMult8bitSRC_M<mode> (SR5 with the
# power-gating controller, for the power of the operating modes).
ROOT_DIR=..
export SR_RTL=BoothMult8bitSR5.v
NODES=(${NODES:-asap7 130 45 15 7 5})
SRC_MODES=(${SRC_MODES:-1 2 3})
SRC_COMMON=${SRC_COMMON:-"PIPE=1,LW=1"}

node_cfg() {
    case $1 in
        45)  export LIBPATH="syn/techlib/NanGate_45nm_OCL_v2010_12/pdk_v1.3_v2010_12/NangateOpenCellLibrary_PDKv1_3_v2010_12/Front_End/Liberty/CCS"
             export LIBNAME="NangateOpenCellLibrary"
             export LIBFILE="NangateOpenCellLibrary_typical_ccs.db" ;;
        15)  export LIBPATH="syn/techlib/NanGate_15nm_OCL_v0.1_2014_06_Apache.A/front_end/timing_power_noise/CCS"
             export LIBNAME="NanGate_15nm_OCL"
             export LIBFILE="NanGate_15nm_OCL_typical_conditional_ccs.db" ;;
        130) export LIBPATH="syn/techlib/130nm/db"
             export LIBNAME="sg13g2_stdcell_typ_1p20V_25C"
             export LIBFILE="sg13g2_stdcell_typ_1p20V_25C.db" ;;
        7)   export LIBPATH="syn/techlib/CNFET-OCL/CNFET7/LIB/CCS"
             export LIBNAME="CORE_TypTyp_0p4_25_7nm"
             export LIBFILE="CNFET7_ccs_calibred_TT.db" ;;
        5)   export LIBPATH="syn/techlib/CNFET-OCL/CNFET5/LIB/CCS"
             export LIBNAME="CORE_TypTyp_0p4_25_5nm"
             export LIBFILE="CNFET5_ccs_calibred_TT.db" ;;
        asap7)
             # ASAP7 7.5-track, RVT, typical corner: five libraries (AO, INVBUF, OA, SEQ, SIMPLE),
             # see syn/techlib/ASAP7/README.md for download and .db conversion
             export LIBPATH="syn/techlib/ASAP7/db"
             export LIBNAME="asap7sc7p5t_RVT_TT"
             export LIBFILE="$(cd ../techlib/ASAP7/db 2>/dev/null && ls asap7sc7p5t_*_RVT_TT_*.db 2>/dev/null | tr '\n' ' ')" ;;
        *)   echo "unknown node $1"; return 1 ;;
    esac
}

syn_one() {
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}${DESIGN_TAG}_${LIBNAME}_syn.log
}

(
    cd ../run || exit 1
    for NODE in "${NODES[@]}"; do
        node_cfg "$NODE" || continue
        if [ -z "${LIBFILE// /}" ]; then echo "skip ${NODE}: no library files"; continue; fi
        unset DESIGN_TAG SRC_PARAMS
        for TOP in BoothMult8bit BoothMult8bitSR BoothMult8bitTMR; do
            export TOPLEVEL=$TOP
            syn_one
        done
        export TOPLEVEL="BoothMult8bitSRC"
        for M in "${SRC_MODES[@]}"; do
            export DESIGN_TAG="_M${M}" SRC_PARAMS="MODE=${M},${SRC_COMMON}"
            syn_one
        done
        unset DESIGN_TAG SRC_PARAMS
    done
)
