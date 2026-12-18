#!/bin/bash
# Power of every design and operating mode, per node and DNN operand trace: gate-level simulation
# with SDF (VCS), time-based power (PrimeTime PX), totals (create_report.py -> <bench>_power_report.csv)
# and per-block power (hier_power.py -> lsim/power_hier.csv) for the power model of the paper (Eq. 9).
# Replaces the per-node blocks of logic_sim.sh.
#
# Run from lsim/ after syn/bin/run_syn.sh; set the clocks first with
#   python3 clock_periods.py && source clocks.env
# Run from lsim/ after syn/bin/run_syn.sh. Settings (environment variables, defaults in brackets):
#   NODES       [130 45 asap7 5] (15 and 7 still defined); a node is skipped when its netlists are missing
#   BENCHMARKS  [LeNet5 mobilenetv2 resnet18 ResNet50 vgg16 vit]
#   RUNS        [Mult8 TMR SR SRC_M1 SRC_M2pre SRC_M2post SRC_M3pre SRC_M3post Mult8R TMRR]
#   PIPE, LW    the BoothMult8bitSRC parameters used at synthesis (SRC_COMMON in run_syn.sh) [1, 1]
#   CLK_<node>  clock period in ps for area-driven netlists (SYN_OUT=out), e.g. CLK_45=3050
#               [400 at asap7/15/7/5 nm, 6670 at 45/130 nm]; netlists synthesized with a clock
#               (SYN_OUT=out_clk*) are simulated at the period in their own .sdc
#   SYN_OUT     folder of the netlists under syn/ [out]; out_clk for the constrained synthesis
#   ASAP7_MODEL Liberty view of ASAP7 for PrimeTime [ccsa]; the same as at synthesis
#   CHECK=1     only check tools, clocks and input files, run nothing
#
# VCS compiles with +define+TETRAMAX: without it, the NanGate 45 nm cell models drive their own reset pins
# (ng_xbuf), the reset conflicts with rst_n and the flip-flops are never reset; the controller's sticky
# flip-flop then stays X. A run whose simulation ends with X, mismatches or a fault that did not register fails.
# Outputs: lsim/<bench>_power_report.csv (totals), lsim/power_hier.csv (per block), and in syn/log per run
# <design>_<lib>_<bench>_<run>_{vcs,sim,pwr_pt}.log, _power3.rpt and _power_hier.rpt. A failed step prints
# its log's last lines and the run is listed as FAILED at the end; the other runs go on.
#
# Runs:
#   Mult8, TMR, SR  the unprotected, TMR and HyReMul (SR5, mode M1 without controller) multipliers
#   SRC_M1          SR5 with controller, M1
#   SRC_M2pre       M2 before a fault: P clamped (counted as lambda x leakage in Eq. 9)
#   SRC_M2post      M2 after the switch: the exact datapath's flag is forced at op 2; the VCD starts
#                   after the wake-up, products come from P and E is clamped
#   SRC_M3pre/post  the same for M3
#   Mult8R, TMRR    Mult8 and TMR with the 16-bit product register, the baselines of the operating modes
# Nothing is power gated in the netlists: a switched-off domain still toggles in simulation, so take
# the blocks of power_hier.csv (ExactDP, Pow2Mult, MuxSel, GroupCheck, Ctrl, clamps, ZeroGate), not the total.

ROOT_DIR=..
set -o pipefail
export SYN_OUT=${SYN_OUT:-out}
PIPE=${PIPE:-1}
LW=${LW:-1}
NODES=(${NODES:-130 45 asap7 5})
BENCHMARKS=(${BENCHMARKS:-LeNet5 mobilenetv2 resnet18 ResNet50 vgg16 vit})
RUNS=(${RUNS:-Mult8 TMR SR SRC_M1 SRC_M2pre SRC_M2post SRC_M3pre SRC_M3post Mult8R TMRR})
DUMP_POST=$((LW + 8))

# run -> top module | file tag | MODE | simulation plusargs
run_cfg() {
    case $1 in
        Mult8)      echo "BoothMult8bit||0|" ;;
        TMR)        echo "BoothMult8bitTMR||0|" ;;
        SR)         echo "BoothMult8bitSR||0|" ;;
        SRC_M1)     echo "BoothMult8bitSRC|_M1|1|" ;;
        SRC_M2pre)  echo "BoothMult8bitSRC|_M2|2|" ;;
        SRC_M2post) echo "BoothMult8bitSRC|_M2|2|+FAULT_AT=2 +DUMP_FROM=${DUMP_POST}" ;;
        SRC_M3pre)  echo "BoothMult8bitSRC|_M3|3|" ;;
        SRC_M3post) echo "BoothMult8bitSRC|_M3|3|+FAULT_AT=2 +DUMP_FROM=${DUMP_POST}" ;;
        Mult8R)     echo "BoothMult8bitR||0|" ;;
        TMRR)       echo "BoothMult8bitTMRR||0|" ;;
        *)          echo "unknown run $1" >&2; return 1 ;;
    esac
}

node_cfg() {
    LIB_AS_SOURCE=0
    N15V="syn/techlib/NanGate_15nm_OCL_v0.1_2014_06_Apache.A/front_end/verilog/NanGate_15nm_OCL_conditional.v"
    case $1 in
        asap7) LIB_PATH="syn/techlib/ASAP7/db"
               LIB_NAME="asap7sc7p5t_RVT_TT"
               LIB_FILE="$(cd ../syn/techlib/ASAP7/db 2>/dev/null && ls asap7sc7p5t_*_RVT_TT_${ASAP7_MODEL:-ccsa}_*.db 2>/dev/null | tr '\n' ' ')"
               [ "$(wc -w <<< "$LIB_FILE")" -eq 5 ] || { echo "asap7: need the 5 ${ASAP7_MODEL:-ccsa} .db files" >&2; return 1; }
               LIB_VERILOG="$(cd .. && ls syn/techlib/ASAP7/verilog/asap7sc7p5t_*_RVT_TT_*.v 2>/dev/null | tr '\n' ' ')"
               # VCS reads these as source, not as libraries (-v): each file repeats the flip-flop primitives
               # (altos_dff_*) behind the same include guards, and read as libraries the guards set by the first
               # files hide every copy (Error-[URMI] altos_dff_sr_err, altos_dff_sr_0 in the SEQ cells)
               LIB_AS_SOURCE=1
               MAX_PATH_DELAY=${CLK_asap7:-400} ;;
        5)     LIB_PATH="syn/techlib/CNFET-OCL/CNFET5/LIB/CCS"; LIB_NAME="CORE_TypTyp_0p4_25_5nm"
               LIB_FILE="CNFET5_ccs_calibred_TT.db"; LIB_VERILOG=$N15V; MAX_PATH_DELAY=${CLK_5:-400} ;;
        7)     LIB_PATH="syn/techlib/CNFET-OCL/CNFET7/LIB/CCS"; LIB_NAME="CORE_TypTyp_0p4_25_7nm"
               LIB_FILE="CNFET7_ccs_calibred_TT.db"; LIB_VERILOG=$N15V; MAX_PATH_DELAY=${CLK_7:-400} ;;
        15)    LIB_PATH="syn/techlib/NanGate_15nm_OCL_v0.1_2014_06_Apache.A/front_end/timing_power_noise/CCS"
               LIB_NAME="NanGate_15nm_OCL"; LIB_FILE="NanGate_15nm_OCL_typical_conditional_ccs.db"
               LIB_VERILOG=$N15V; MAX_PATH_DELAY=${CLK_15:-400} ;;
        45)    LIB_PATH="syn/techlib/NanGate_45nm_OCL_v2010_12/pdk_v1.3_v2010_12/NangateOpenCellLibrary_PDKv1_3_v2010_12/Front_End/Liberty/CCS"
               LIB_NAME="NangateOpenCellLibrary"; LIB_FILE="NangateOpenCellLibrary_typical_ccs.db"
               LIB_VERILOG="syn/techlib/NanGate_45nm_OCL_v2010_12/pdk_v1.3_v2010_12/NangateOpenCellLibrary_PDKv1_3_v2010_12/Front_End/Verilog/NangateOpenCellLibrary.v"
               MAX_PATH_DELAY=${CLK_45:-6670} ;;
        130)   LIB_PATH="syn/techlib/130nm/db"; LIB_NAME="sg13g2_stdcell_typ_1p20V_25C"
               LIB_FILE="sg13g2_stdcell_typ_1p20V_25C.db"; LIB_VERILOG="syn/techlib/130nm/verilog/sg13g2_stdcell.v"
               MAX_PATH_DELAY=${CLK_130:-6670} ;;
        *)     echo "unknown node $1" >&2; return 1 ;;
    esac
}

LOG=../syn/log
# node_cfg plus the clock: when the netlists were synthesized with a clock (SYN_OUT=out_clk*), simulate
# at that period, so power and synthesis use the same clock; CLK_<node> only for area-driven netlists
node_setup() {
    node_cfg "$1" || return 1
    local unit=1 sdc=../syn/${SYN_OUT}/BoothMult8bitSR_${LIB_NAME}.sdc p
    case $1 in 130|45) unit=1000 ;; esac
    [ -f "$sdc" ] || return 0
    p=$(awk -v u=$unit '/create_clock/ {for (i = 1; i <= NF; i++) if ($i == "-period") {printf "%d", $(i+1) * u + 0.5; exit}}' "$sdc")
    if [ -n "$p" ] && [ "$p" != "$MAX_PATH_DELAY" ]; then
        [ -n "$NOTE_CLK" ] && echo "  node $1: CLK_$1=${MAX_PATH_DELAY} ps differs from the ${p} ps of the netlists; using ${p} ps"
        MAX_PATH_DELAY=$p
    fi
    return 0
}
mkdir -p $LOG ../syn/run
need() { [ -e "$1" ] || { echo "    missing: $1"; MISSING=1; }; }
fail() {   # message, log file
    echo "FAILED: $1 (log: $2)"; [ -f "$2" ] && tail -n 15 "$2" | sed 's/^/    | /'
    FAILED+=("$1")
}

# ---- check: tools, clocks and the input files of every run, before anything starts
MISSING=0
for t in vcs pt_shell python3; do command -v $t >/dev/null || { echo "not in PATH: $t"; MISSING=1; }; done
for NODE in "${NODES[@]}"; do
    NOTE_CLK=1 node_setup "$NODE" || { MISSING=1; continue; }
    v=CLK_${NODE}
    echo "node ${NODE}: clock ${MAX_PATH_DELAY} ps$([ -z "${!v}" ] && [ ! -f ../syn/${SYN_OUT}/BoothMult8bitSR_${LIB_NAME}.sdc ] && echo " (default: CLK_${NODE} not set, source clocks.env)"), netlists in syn/${SYN_OUT}"
    for f in $LIB_FILE; do need "../${LIB_PATH}/$f"; done
    for f in $LIB_VERILOG; do need "../$f"; done
    for RUN in "${RUNS[@]}"; do
        IFS='|' read -r TOP TAG MODE ARGS <<< "$(run_cfg "$RUN")" || { MISSING=1; continue; }
        for ext in .v .sdf .sdc .spef.gz; do need "../syn/${SYN_OUT}/${TOP}${TAG}_${LIB_NAME}${ext}"; done
        need "../sources/tb_${TOP}_bench.v"
    done
done
for BENCHMARK in "${BENCHMARKS[@]}"; do need "../sources/benchmarks/Trace_mul_operations_${BENCHMARK}.txt"; done
if [ "$MISSING" = 1 ]; then echo "check failed: fix the items above"; exit 1; fi
echo "check passed"
[ "${CHECK:-0}" = 1 ] && exit 0

# ---- runs
FAILED=(); DONE=()
for NODE in "${NODES[@]}"; do
    node_setup "$NODE" || continue
    VFLAGS=""
    VOPT="-v"; [ "$LIB_AS_SOURCE" = 1 ] && VOPT=""
    for v in $LIB_VERILOG; do VFLAGS="$VFLAGS $VOPT ${ROOT_DIR}/$v"; done
    for RUN in "${RUNS[@]}"; do
        IFS='|' read -r TOP TAG MODE ARGS <<< "$(run_cfg "$RUN")" || continue
        OUT=${TOP}${TAG}
        NETLIST=../syn/${SYN_OUT}/${OUT}_${LIB_NAME}.v
        PV="-pvalue+tb_${TOP}.MAX_PATH_DELAY=${MAX_PATH_DELAY}"
        [ "$TOP" = "BoothMult8bitSRC" ] && PV="$PV -pvalue+tb_${TOP}.MODE=${MODE} -pvalue+tb_${TOP}.PIPE=${PIPE}"
        rm -rf csrc simv.daidir simv ucli.key
        echo "== ${NODE} ${RUN}: compile (VCS)"
        VLOG=$LOG/${OUT}_${LIB_NAME}_${RUN}_vcs.log
        if ! vcs -timescale=1ps/1ps ../sources/tb_${TOP}_bench.v $PV ${NETLIST} $VFLAGS \
                -sdf max:tb_${TOP}.dut:../syn/${SYN_OUT}/${OUT}_${LIB_NAME}.sdf +define+TETRAMAX -debug_all -full64 > $VLOG 2>&1 \
                || [ ! -x simv ]; then
            fail "${NODE} ${RUN} VCS" $VLOG; continue
        fi
        for BENCHMARK in "${BENCHMARKS[@]}"; do
            ID=${OUT}_${LIB_NAME}_${BENCHMARK}_${RUN}
            echo "== ${NODE} ${RUN} ${BENCHMARK}: simulate"
            cp ../sources/benchmarks/Trace_mul_operations_${BENCHMARK}.txt benchmark_data.txt
            rm -f tb_${TOP}.vcd
            ./simv $ARGS > $LOG/${ID}_sim.log 2>&1
            grep -E "mismatches|Test passed|^Error" $LOG/${ID}_sim.log | tail -n 2 | sed 's/^/   /'
            if [ ! -s tb_${TOP}.vcd ]; then fail "${NODE} ${RUN} ${BENCHMARK} simulation (no VCD)" $LOG/${ID}_sim.log; continue; fi
            # a simulation whose products or controller are wrong gives meaningless power: stop this run
            SL=$LOG/${ID}_sim.log; bad=""
            # checked from symptom to cause: the last message that applies is the one reported
            [[ "$ARGS" == *FAULT_AT* ]] && ! grep -q "fault=1" $SL && bad="the injected fault did not reach the controller"
            grep -q "^Error" $SL && bad="testbench reports wrong products"
            nmis=$(grep -oE "[0-9]+ mismatches" $SL | tail -n 1 | cut -d' ' -f1)
            [ -n "$nmis" ] && [ "$nmis" -gt 0 ] && bad="$nmis mismatches"
            grep -qE "fault=x|pwr_e=x|pwr_p=x" $SL && bad="controller state unknown (X): flip-flops not reset"
            if [ -n "$bad" ]; then fail "${NODE} ${RUN} ${BENCHMARK} simulation: $bad" $SL; continue; fi
            echo "== ${NODE} ${RUN} ${BENCHMARK}: power (PrimeTime)"
            rm -f $LOG/${OUT}_${LIB_NAME}_power3.rpt $LOG/${OUT}_${LIB_NAME}_power_hier.rpt
            (
                rm -f ../syn/run/*.*
                cd ../syn/run || exit 1
                export LIBPATH=${LIB_PATH} LIBNAME=${LIB_NAME} LIBFILE="${LIB_FILE}" TOPLEVEL=${TOP} DESIGN_TAG=${TAG}
                pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl > ${ROOT_DIR}/log/${ID}_pwr_pt.log 2>&1
            )
            if [ ! -s $LOG/${OUT}_${LIB_NAME}_power3.rpt ] || [ ! -s $LOG/${OUT}_${LIB_NAME}_power_hier.rpt ]; then
                fail "${NODE} ${RUN} ${BENCHMARK} PrimeTime (no power report)" $LOG/${ID}_pwr_pt.log; continue
            fi
            cp $LOG/${OUT}_${LIB_NAME}_power3.rpt $LOG/${ID}_power3.rpt
            cp $LOG/${OUT}_${LIB_NAME}_power_hier.rpt $LOG/${ID}_power_hier.rpt
            if ! ( cd ../syn/run && python3 ../../lsim/create_report.py -top ${OUT} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode ${RUN} \
                   && python3 ../../lsim/hier_power.py -top ${OUT} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode ${RUN} ) \
                   > $LOG/${ID}_report.log 2>&1; then
                fail "${NODE} ${RUN} ${BENCHMARK} report scripts" $LOG/${ID}_report.log; continue
            fi
            DONE+=("${NODE} ${RUN} ${BENCHMARK}")
        done
    done
done

echo
echo "done: ${#DONE[@]}, failed: ${#FAILED[@]}"
for f in "${FAILED[@]}"; do echo "  FAILED $f"; done
echo "outputs: lsim/<bench>_power_report.csv, lsim/power_hier.csv, syn/log/*_power3.rpt and *_power_hier.rpt"
[ ${#FAILED[@]} -eq 0 ]
