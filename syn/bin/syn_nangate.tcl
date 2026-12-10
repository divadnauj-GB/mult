set LIB_PATH $env(LIBPATH)
set TECH $env(LIBNAME)
set library_file $env(LIBFILE)
set ROOT_PATH    ../..
set RTL_PATH     $ROOT_PATH/sources
set GATE_PATH    ../out
set LOG_PATH     ../log

set OPER_COND    typical

set TOPLEVEL     $env(TOPLEVEL)

set search_path [ join "${ROOT_PATH}/${LIB_PATH} $search_path" ]

set synthetic_library ${library_file}
set target_library ${library_file}
set link_library [list $target_library $synthetic_library "*"]

# Prohibit the use of Latches 
set_dont_use "NangateOpenCellLibrary/DLH_X1"
set_dont_use "NangateOpenCellLibrary/DLH_X2"
set_dont_use "NangateOpenCellLibrary/DLL_X1"
set_dont_use "NangateOpenCellLibrary/DLL_X2"

set DFF_CELL DFF_X2
set LIB_DFF_D NangateOpenCellLibrary/DFF_X2/D

saif_map -start
# ------------------------------------------------------------------------------- #
# Analyze                                                                         #
# ------------------------------------------------------------------------------- #
set fileList [glob -nocomplain -directory $RTL_PATH *.v]
#analyze -format vhdl -work work ${RTL_PATH}/Mult_32_R4B_Dadda7to3_RCLA.vhd
#analyze -format verilog -work work ${RTL_PATH}/BoothMult8bit.v
#analyze -format verilog -work work ${RTL_PATH}/${TOPLEVEL}.v
#analyze -format verilog -work work ${RTL_PATH}/boothmul.v
if { $TOPLEVEL  == "BoothMult8bitTMR"} {
    analyze -format verilog -work work ${RTL_PATH}/BoothMult8bit.v
    analyze -format verilog -work work ${RTL_PATH}/BoothMult8bitTMR.v
} elseif { $TOPLEVEL  == "BoothMult8bitSR"} {
    # HyReMul RTL version (all define module BoothMult8bitSR):
    #   BoothMult8bitSR4.v  main design: both datapaths, two-rail checker, self-correcting mux (default)
    #   BoothMult8bitSR3.v  SR4 plus 39 flip-flops (registered select / controller cost)
    #   BoothMult8bitSR2.v  Pow2 path off, plain mux with select tied to 0: power of the exact datapath
    #   BoothMult8bitSR.v   2024 version, parity comparison of the duplicated encoder
    # Choose with: export SR_RTL=BoothMult8bitSR2.v
    if {[info exists env(SR_RTL)]} { set SR_RTL $env(SR_RTL) } else { set SR_RTL BoothMult8bitSR4.v }
    puts "HyReMul RTL: ${SR_RTL}"
    analyze -format verilog -work work ${RTL_PATH}/${SR_RTL}
} else {
    analyze -format verilog -work work ${RTL_PATH}/BoothMult8bit.v
}

#read_file ${RTL_PATH} -autoread -recursive -format verilog -top $TOPLEVEL

# ------------------------------------------------------------------------------- #
#  Elaborate                                                                      #
# ------------------------------------------------------------------------------- #

elaborate $TOPLEVEL -work work
link
uniquify
check_design 

set_operating_conditions $OPER_COND

# ------------------------------------------------------------------------------- #
#  Compile and Export                                                             #
# ------------------------------------------------------------------------------- #

compile_ultra -no_autoungroup 

change_names -hierarchy -rules verilog -verbose

write_sdf -version 3.0 "${GATE_PATH}/${TOPLEVEL}_${TECH}.sdf"
report_annotated_delay
write -hierarchy -format verilog -output "${GATE_PATH}/${TOPLEVEL}_${TECH}.v"
write -hierarchy -format ddc -output "${GATE_PATH}/${TOPLEVEL}_${TECH}.ddc"
write_parasitics -output "${GATE_PATH}/${TOPLEVEL}_${TECH}.spef.gz"
write_sdc "${GATE_PATH}/${TOPLEVEL}_${TECH}.sdc"
#write_test_protocol -output "${GATE_PATH}/${TOPLEVEL}.spf"
write_tmax_library -path "${GATE_PATH}"
report_cell -nosplit [all_registers] >  ${GATE_PATH}/${TOPLEVEL}_${TECH}_regs.txt

report_reference -nosplit -hierarchy > ${GATE_PATH}/${TOPLEVEL}_${TECH}_refs.txt
report_area > ${GATE_PATH}/${TOPLEVEL}_${TECH}_area.txt
report_cell > ${GATE_PATH}/${TOPLEVEL}_${TECH}_cell.txt
report_timing -input_pins -nets -nworst 1 -path_type only > ${GATE_PATH}/${TOPLEVEL}_${TECH}_timing.txt
check_design
quit