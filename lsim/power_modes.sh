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
#   RUNS        [Mult8 TMR SR SRC_M1 SRC_M2pre SRC_M2post SRC_M3pre SRC_M3post]
#   PIPE, LW    the BoothMult8bitSRC parameters used at synthesis (SRC_COMMON in run_syn.sh) [1, 1]
#   CLK_<node>  clock period in ps, e.g. CLK_15=360 [400 at asap7/15/7/5 nm, 6670 at 45/130 nm]
#   SYN_OUT     folder of the netlists under syn/ [out]; out_clk for the constrained synthesis
#   ASAP7_MODEL Liberty view of ASAP7 for PrimeTime [ccsa]; the same as at synthesis
#
# Runs:
#   Mult8, TMR, SR  the unprotected, TMR and HyReMul (SR5, mode M1 without controller) multipliers
#   SRC_M1          SR5 with controller, M1
#   SRC_M2pre       M2 before a fault: P clamped (counted as lambda x leakage in Eq. 9)
#   SRC_M2post      M2 after the switch: the exact datapath's flag is forced at op 2; the VCD starts
#                   after the wake-up, products come from P and E is clamped
#   SRC_M3pre/post  the same for M3
# Nothing is power gated in the netlists: a switched-off domain still toggles in simulation, so take
# the blocks of power_hier.csv (ExactDP, Pow2Mult, MuxSel, GroupCheck, Ctrl, clamps, ZeroGate), not the total.

ROOT_DIR=..
export SYN_OUT=${SYN_OUT:-out}
PIPE=${PIPE:-1}
LW=${LW:-1}
NODES=(${NODES:-130 45 asap7 5})
BENCHMARKS=(${BENCHMARKS:-LeNet5 mobilenetv2 resnet18 ResNet50 vgg16 vit})
RUNS=(${RUNS:-Mult8 TMR SR SRC_M1 SRC_M2pre SRC_M2post SRC_M3pre SRC_M3post})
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
        *)          echo "unknown run $1" >&2; return 1 ;;
    esac
}

node_cfg() {
    N15V="syn/techlib/NanGate_15nm_OCL_v0.1_2014_06_Apache.A/front_end/verilog/NanGate_15nm_OCL_conditional.v"
    case $1 in
        asap7) LIB_PATH="syn/techlib/ASAP7/db"
               LIB_NAME="asap7sc7p5t_RVT_TT"
               LIB_FILE="$(cd ../syn/techlib/ASAP7/db 2>/dev/null && ls asap7sc7p5t_*_RVT_TT_${ASAP7_MODEL:-ccsa}_*.db 2>/dev/null | tr '\n' ' ')"
               [ "$(wc -w <<< "$LIB_FILE")" -eq 5 ] || { echo "asap7: need the 5 ${ASAP7_MODEL:-ccsa} .db files" >&2; return 1; }
               LIB_VERILOG="$(cd .. && ls syn/techlib/ASAP7/verilog/asap7sc7p5t_*_RVT_TT_*.v 2>/dev/null | tr '\n' ' ')"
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

for NODE in "${NODES[@]}"; do
    node_cfg "$NODE" || continue
    VFLAGS=""
    for v in $LIB_VERILOG; do VFLAGS="$VFLAGS -v ${ROOT_DIR}/$v"; done
    for RUN in "${RUNS[@]}"; do
        IFS='|' read -r TOP TAG MODE ARGS <<< "$(run_cfg "$RUN")" || continue
        OUT=${TOP}${TAG}
        NETLIST=../syn/${SYN_OUT}/${OUT}_${LIB_NAME}.v
        [ -f "$NETLIST" ] || { echo "skip ${RUN} at ${NODE}: no ${NETLIST}"; continue; }
        PV="-pvalue+tb_${TOP}.MAX_PATH_DELAY=${MAX_PATH_DELAY}"
        [ "$TOP" = "BoothMult8bitSRC" ] && PV="$PV -pvalue+tb_${TOP}.MODE=${MODE} -pvalue+tb_${TOP}.PIPE=${PIPE}"
        rm -rf csrc simv.daidir simv ucli.key
        vcs -timescale=1ps/1ps ../sources/tb_${TOP}_bench.v $PV ${NETLIST} $VFLAGS \
            -sdf max:tb_${TOP}.dut:../syn/${SYN_OUT}/${OUT}_${LIB_NAME}.sdf -debug_all -full64 || exit 1
        for BENCHMARK in "${BENCHMARKS[@]}"; do
            cp ../sources/benchmarks/Trace_mul_operations_${BENCHMARK}.txt benchmark_data.txt
            rm -f tb_${TOP}.vcd
            ./simv $ARGS | tee ../syn/log/${OUT}_${LIB_NAME}_${BENCHMARK}_${RUN}_sim.log
            (
                rm -f ../syn/run/*.*
                cd ../syn/run || exit 1
                export LIBPATH=${LIB_PATH} LIBNAME=${LIB_NAME} LIBFILE="${LIB_FILE}" TOPLEVEL=${TOP} DESIGN_TAG=${TAG}
                pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl > ${ROOT_DIR}/log/${OUT}_${LIB_NAME}_${BENCHMARK}_${RUN}_pwr_pt.log
                cp ${ROOT_DIR}/log/${OUT}_${LIB_NAME}_power_hier.rpt ${ROOT_DIR}/log/${OUT}_${LIB_NAME}_${BENCHMARK}_${RUN}_power_hier.rpt
                python3 ../../lsim/create_report.py -top ${OUT} -tech ${LIB_NAME} -bench ${BENCHMARK}
                python3 ../../lsim/hier_power.py -top ${OUT} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode ${RUN}
            )
        done
    done
done
