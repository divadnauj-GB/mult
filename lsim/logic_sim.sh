ROOT_DIR=..

BENCHMARKS=( LeNet5 mobilenetv2 resnet18 ResNet50 vgg16 vit )
#BENCHMARKS=( ResNet50 vgg16 )

for BENCHMARK in ${BENCHMARKS[*]} ; do 

    BENCHMARK_PATH="../sources/benchmarks/Trace_mul_operations_${BENCHMARK}.txt"
    cp ${BENCHMARK_PATH} benchmark_data.txt
    rm "${BENCHMARK}_power_report.csv"

    rm *.vcd *.saif
    ############################################################################################################
    #                                                5nm                                       #
    ############################################################################################################
    LIB_PATH="syn/techlib/CNFET-OCL/CNFET5/LIB/CCS"
    LIB_NAME="CORE_TypTyp_0p4_25_5nm"
    LIB_FILE="CNFET5_ccs_calibred_TT.db"
    LIB_VERILOG="syn/techlib/NanGate_15nm_OCL_v0.1_2014_06_Apache.A/front_end/verilog/NanGate_15nm_OCL_conditional.v"
    MAX_PATH_DELAY=400

    TOP_LEVEL="BoothMult8bit"
    M_PATH_DELAY=69
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr_pt.log 
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim


    TOP_LEVEL="BoothMult8bitSR"
    M_PATH_DELAY=132
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr_pt.log 
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim


    TOP_LEVEL="BoothMult8bitTMR"
    M_PATH_DELAY=72
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr_pt.log 
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim


    rm *.vcd *.saif
    ############################################################################################################
    #                                                7nm                                       #
    ############################################################################################################
    LIB_PATH="syn/techlib/CNFET-OCL/CNFET7/LIB/CCS"
    LIB_NAME="CORE_TypTyp_0p4_25_7nm"
    LIB_FILE="CNFET7_ccs_calibred_TT.db"
    LIB_VERILOG="syn/techlib/NanGate_15nm_OCL_v0.1_2014_06_Apache.A/front_end/verilog/NanGate_15nm_OCL_conditional.v"
    MAX_PATH_DELAY=400

    TOP_LEVEL="BoothMult8bit"
    M_PATH_DELAY=104
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}7nm_pwr_pt.log 
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim


    TOP_LEVEL="BoothMult8bitSR"
    M_PATH_DELAY=202
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}7nm_pwr_pt.log 
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim


    TOP_LEVEL="BoothMult8bitTMR"
    M_PATH_DELAY=108
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}7nm_pwr_pt.log 
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim


    rm *.vcd *.saif
    ############################################################################################################
    #                                                15nm                                       #
    ############################################################################################################
    LIB_PATH="syn/techlib/NanGate_15nm_OCL_v0.1_2014_06_Apache.A/front_end/timing_power_noise/CCS"
    LIB_NAME="NanGate_15nm_OCL"
    LIB_FILE="NanGate_15nm_OCL_typical_conditional_ccs.db"
    LIB_VERILOG="syn/techlib/NanGate_15nm_OCL_v0.1_2014_06_Apache.A/front_end/verilog/NanGate_15nm_OCL_conditional.v"
    MAX_PATH_DELAY=400

    TOP_LEVEL="BoothMult8bit"
    M_PATH_DELAY=186
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64 
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr_pt.log 
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim


    TOP_LEVEL="BoothMult8bitSR"
    M_PATH_DELAY=356
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr_pt.log 
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim


    TOP_LEVEL="BoothMult8bitTMR"
    M_PATH_DELAY=194
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr_pt.log 
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim


    rm *.vcd *.saif
    ############################################################################################################
    #                                                45nm                                       #
    ############################################################################################################

    LIB_PATH="syn/techlib/NanGate_45nm_OCL_v2010_12/pdk_v1.3_v2010_12/NangateOpenCellLibrary_PDKv1_3_v2010_12/Front_End/Liberty/CCS"
    LIB_NAME="NangateOpenCellLibrary"
    LIB_FILE="NangateOpenCellLibrary_typical_ccs.db"
    LIB_VERILOG="syn/techlib/NanGate_45nm_OCL_v2010_12/pdk_v1.3_v2010_12/NangateOpenCellLibrary_PDKv1_3_v2010_12/Front_End/Verilog/NangateOpenCellLibrary.v"
    MAX_PATH_DELAY=6670

    TOP_LEVEL="BoothMult8bit"
    M_PATH_DELAY=3100
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr_pt.log
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim


    TOP_LEVEL="BoothMult8bitSR"
    M_PATH_DELAY=3050
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr_pt.log 
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim


    TOP_LEVEL="BoothMult8bitTMR"
    M_PATH_DELAY=2020
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr_pt.log 
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim



    rm *.vcd *.saif
    ############################################################################################################
    #                                                130nm                                       #
    ############################################################################################################
    LIB_PATH="syn/techlib/130nm/db"
    LIB_NAME="sg13g2_stdcell_typ_1p20V_25C"
    LIB_FILE="sg13g2_stdcell_typ_1p20V_25C.db"
    LIB_VERILOG="syn/techlib/130nm/verilog/sg13g2_stdcell.v"
    MAX_PATH_DELAY=6670


    TOP_LEVEL="BoothMult8bit"
    M_PATH_DELAY=5210
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr_pt.log 
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim


    TOP_LEVEL="BoothMult8bitSR"
    M_PATH_DELAY=5265
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr_pt.log 
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim


    TOP_LEVEL="BoothMult8bitTMR"
    M_PATH_DELAY=3275
    rm -r csrc simv.daidir 
    rm simv ucli.key
    vcs -timescale=1ps/1ps ../sources/tb_${TOP_LEVEL}_bench.v -pvalue+tb_${TOP_LEVEL}.MAX_PATH_DELAY=${MAX_PATH_DELAY} ../syn/out/${TOP_LEVEL}_${LIB_NAME}.v -v ${ROOT_DIR}/${LIB_VERILOG} -sdf max:tb_${TOP_LEVEL}.dut:../syn/out/${TOP_LEVEL}_${LIB_NAME}.sdf -debug_all -full64
    ./simv 
    # vcd2saif -input tb_${TOP_LEVEL}.vcd -output tb_${TOP_LEVEL}.saif
    rm ../syn/run/*.*
    cd ../syn/run
    export LIBPATH=${LIB_PATH}
    export LIBNAME=${LIB_NAME}
    export LIBFILE=${LIB_FILE}
    export TOPLEVEL=${TOP_LEVEL}
    # design_vision -f ${ROOT_DIR}/../lsim/logic_sim.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr.log 
    pt_shell -f ${ROOT_DIR}/../lsim/pt_pow_sim_vcd.tcl | tee ${ROOT_DIR}/log/${TOP_LEVEL}_${LIB_NAME}_pwr_pt.log 
    python ../../lsim/create_report.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK}
    python3 ../../lsim/hier_power.py -top ${TOP_LEVEL} -tech ${LIB_NAME} -bench ${BENCHMARK} -mode M1
    cd ../../lsim
done
