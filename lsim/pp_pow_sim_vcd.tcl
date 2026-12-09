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


set fileList [glob -nocomplain -directory $GATE_PATH *.v]
#analyze -format vhdl -work work ${RTL_PATH}/Mult_32_R4B_Dadda7to3_RCLA.vhd
#analyze -format verilog -work work ${RTL_PATH}/BoothMult8bit.v
#analyze -format verilog -work work ${RTL_PATH}/${TOPLEVEL}.v
#analyze -format verilog -work work ${RTL_PATH}/boothmul.v
if { $TOPLEVEL  == "BoothMult8bitTMR"} {
    read_verilog ${GATE_PATH}/${TOPLEVEL}_${TECH}.v
} elseif { $TOPLEVEL  == "BoothMult8bitSR"} {
   read_verilog ${GATE_PATH}/${TOPLEVEL}_${TECH}.v
} else {
   read_verilog ${GATE_PATH}/${TOPLEVEL}_${TECH}.v
}


#read_sdf ${GATE_PATH}/${TOPLEVEL}_${TECH}.sdf
current_design ${TOPLEVEL}

link 


#read_ddc ${GATE_PATH}/${TOPLEVEL}_${TECH}.ddc 
set_input_transition 0.1 [all_inputs]
read_parasitics ${GATE_PATH}/${TOPLEVEL}_${TECH}.spef.gz
read_sdc ${GATE_PATH}/${TOPLEVEL}_${TECH}.sdc
read_sdf ${GATE_PATH}/${TOPLEVEL}_${TECH}.sdf


read_vcd -strip_path tb_${TOPLEVEL}/dut ${ROOT_PATH}/lsim/tb_${TOPLEVEL}.vcd
#read_saif ${ROOT_PATH}/lsim/tb_${TOPLEVEL}.saif -strip_path tb_${TOPLEVEL}/dut
set_waveform_options -file pwr_vcd

calculate_power -waveform -statistics
report_power -file pwr_vcd

report_power > ${LOG_PATH}/${TOPLEVEL}_${TECH}_power3.rpt
report_timing > ${LOG_PATH}/${TOPLEVEL}_${TECH}_timing.rpt

quit

