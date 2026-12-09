set LIB_PATH $env(LIBPATH)
set TECH $env(LIBNAME)
set library_file $env(LIBFILE)
set ROOT_PATH    ../..
set RTL_PATH     $ROOT_PATH/syn/out
set GATE_PATH    ../out
set LOG_PATH     ../log


set OPER_COND    typical

set TOPLEVEL     $env(TOPLEVEL)

set search_path [ join "${ROOT_PATH}/${LIB_PATH} $search_path" ]

set synthetic_library ${library_file}
set target_library ${library_file}
set link_library [list $target_library $synthetic_library "*"]

# ------------------------------------------------------------------------------- #
# Analyze                                                                         #
# ------------------------------------------------------------------------------- #
set fileList [glob -nocomplain -directory $GATE_PATH *.v]
#analyze -format vhdl -work work ${RTL_PATH}/Mult_32_R4B_Dadda7to3_RCLA.vhd
#analyze -format verilog -work work ${RTL_PATH}/BoothMult8bit.v
#analyze -format verilog -work work ${RTL_PATH}/${TOPLEVEL}.v
#analyze -format verilog -work work ${RTL_PATH}/boothmul.v
if { $TOPLEVEL  == "BoothMult8bitTMR"} {
    analyze -format verilog -work work ${GATE_PATH}/${TOPLEVEL}_${TECH}.v
} elseif { $TOPLEVEL  == "BoothMult8bitSR"} {
    analyze -format verilog -work work ${GATE_PATH}/${TOPLEVEL}_${TECH}.v
} else {
    analyze -format verilog -work work ${GATE_PATH}/${TOPLEVEL}_${TECH}.v
}

#read_file ${RTL_PATH} -autoread -recursive -format verilog -top $TOPLEVEL

# ------------------------------------------------------------------------------- #
#  Elaborate                                                                      #
# ------------------------------------------------------------------------------- #

elaborate $TOPLEVEL -work work



compile 
change_names -hierarchy -rules verilog -verbose
#
#report_power > ${LOG_PATH}/${TOPLEVEL}_${TECH}_power1.rpt
read_saif -input $ROOT_PATH/lsim/tb_${TOPLEVEL}.saif -instance_name tb_${TOPLEVEL}/dut -verbose
compile -exact_map

report_power -net -cell -analysis_effort high  > ${LOG_PATH}/${TOPLEVEL}_${TECH}_power2.rpt
report_power -analysis_effort high  > ${LOG_PATH}/${TOPLEVEL}_${TECH}_power1.rpt
quit