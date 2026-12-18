#!/bin/bash
# Synthesis of every design at every node (Design Compiler). Run from syn/bin; netlists and reports in syn/out.
#   NODES      nodes to run [130 45 asap7 5]; 15 (NanGate15) and 7 (CNFET 7 nm) are still defined but
#              left out of the paper; asap7 is skipped until its .db files exist
#   TOPS       designs without controller [BoothMult8bit BoothMult8bitSR BoothMult8bitTMR BoothMult8bitR BoothMult8bitTMRR];
#              BoothMult8bitR and BoothMult8bitTMRR are Mult8 and TMR with the 16-bit product register
#   SRC_MODES  modes of BoothMult8bitSRC, one netlist each [1 2 3]; SRC_MODES="" synthesizes none
#   SRC_COMMON other BoothMult8bitSRC parameters ["PIPE=1,LW=1"]
#   CLOCKS     file with the reference clock of each node in ps (export CLK_<node>=<ps>), e.g.
#              ../../lsim/clocks.env written by lsim/clock_periods.py. When set, every design is
#              synthesized with a timing constraint of CLK_SCALE x CLK_<node> (iso-frequency per node).
#              [unset: no constraint]
#   CLK_SCALE  factor on the reference clock, e.g. 0.8 to ask for a 20% shorter period [1.0]
#   SYN_OUT    output folder under syn/ [out without constraint, out_clk with one]
#   ASAP7_MODEL Liberty view of ASAP7 [ccsa = CCS timing + power + noise, like the CCS files of the other
#              nodes; ccs, ccsn or nldm]; give each view its own SYN_OUT to compare them
# Examples (from syn/bin):
#   ./run_syn.sh                                              # area-driven, as before, into syn/out
#   CLOCKS=../../lsim/clocks.env ./run_syn.sh                 # constrained at the reference clocks, into syn/out_clk
#   for s in 1.0 0.9 0.8 0.7 0.6; do CLOCKS=../../lsim/clocks.env CLK_SCALE=$s SYN_OUT=out_clk_s$s ./run_syn.sh; done
#                                                             # sweep; then python3 fmax_summary.py
# Designs: BoothMult8bit (Mult8), BoothMult8bitTMR, BoothMult8bitSR (SR5 without controller, mode M1,
# used for the PPA table and the fault simulation) and BoothMult8bitSRC_M<mode> (SR5 with the
# power-gating controller, for the power of the operating modes).
ROOT_DIR=..
export SR_RTL=BoothMult8bitSR5.v
NODES=(${NODES:-130 45 asap7 5})
SRC_MODES=(${SRC_MODES-1 2 3})
TOPS=(${TOPS:-BoothMult8bit BoothMult8bitSR BoothMult8bitTMR BoothMult8bitR BoothMult8bitTMRR})
SRC_COMMON=${SRC_COMMON:-"PIPE=1,LW=1"}
CLK_SCALE=${CLK_SCALE:-1.0}
if [ -n "$CLOCKS" ]; then
    [ -f "$CLOCKS" ] || { echo "CLOCKS file $CLOCKS not found"; exit 1; }
    source "$CLOCKS"
    export SYN_OUT=${SYN_OUT:-out_clk}
else
    export SYN_OUT=${SYN_OUT:-out}
fi

# ps per library time unit: ns for IHP 130 nm and NanGate 45 nm, ps for the other libraries
ps_per_unit() { case $1 in 130|45) echo 1000 ;; *) echo 1 ;; esac; }

clock_cfg() {
    unset CLK_PERIOD
    local ref
    ref=$(eval echo "\${CLK_$1}")
    if [ -n "$CLOCKS" ] && [ -n "$ref" ]; then
        export CLK_PERIOD=$(awk -v r="$ref" -v s="$CLK_SCALE" -v u="$(ps_per_unit $1)" 'BEGIN { printf "%.4g", r * s / u }')
        echo "node $1: clock ${ref} ps x ${CLK_SCALE} -> CLK_PERIOD ${CLK_PERIOD} (library unit)"
    elif [ -n "$CLOCKS" ]; then
        echo "node $1: no CLK_$1 in $CLOCKS, synthesized without constraint"
    fi
}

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
             # ASAP7 7.5-track, RVT, typical corner: five libraries (AO, INVBUF, OA, SEQ, SIMPLE) in the
             # view ASAP7_MODEL; see syn/techlib/ASAP7/README.md for download and .db conversion
             export LIBPATH="syn/techlib/ASAP7/db"
             export LIBNAME="asap7sc7p5t_RVT_TT"
             export LIBFILE="$(cd ../techlib/ASAP7/db 2>/dev/null && ls asap7sc7p5t_*_RVT_TT_${ASAP7_MODEL:-ccsa}_*.db 2>/dev/null | tr '\n' ' ')"
             n=$(wc -w <<< "$LIBFILE")
             if [ "$n" -ne 5 ]; then
                 echo "asap7: $n of 5 ${ASAP7_MODEL:-ccsa} .db files in syn/techlib/ASAP7/db"; LIBFILE=""
             else echo "asap7: ${ASAP7_MODEL:-ccsa} view"; fi ;;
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
        clock_cfg "$NODE"
        mkdir -p ../${SYN_OUT}
        unset DESIGN_TAG SRC_PARAMS
        for TOP in "${TOPS[@]}"; do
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
