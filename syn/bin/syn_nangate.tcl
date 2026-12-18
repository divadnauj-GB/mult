set LIB_PATH $env(LIBPATH)
set TECH $env(LIBNAME)
set library_file $env(LIBFILE)
set ROOT_PATH    ../..
set RTL_PATH     $ROOT_PATH/sources
# output folder: syn/out, or syn/$SYN_OUT (e.g. out_clk for the runs with a timing constraint)
if {[info exists env(SYN_OUT)] && $env(SYN_OUT) != ""} { set GATE_PATH ../$env(SYN_OUT) } else { set GATE_PATH ../out }
file mkdir $GATE_PATH
set LOG_PATH     ../log

set OPER_COND    typical

set TOPLEVEL     $env(TOPLEVEL)
# output file names: BoothMult8bitSRC is synthesized once per mode, tagged by DESIGN_TAG (e.g. _M2)
set OUTNAME      $TOPLEVEL
if { $TOPLEVEL == "BoothMult8bitSRC" && [info exists env(DESIGN_TAG)] } { append OUTNAME $env(DESIGN_TAG) }

set search_path [ join "${ROOT_PATH}/${LIB_PATH} $search_path" ]

set synthetic_library ${library_file}
set target_library ${library_file}
# LIBFILE may list several .db files (ASAP7 splits its cells over five libraries)
set link_library [concat "*" $target_library $synthetic_library]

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
    #   BoothMult8bitSR5.v  SR4 with a plain mux checked by group parity (extra output error_mux[3:0], G=4 bits per group)
    #   BoothMult8bitSR3.v  SR4 plus 39 flip-flops (registered select / controller cost)
    #   BoothMult8bitSR2.v  Pow2 path off, plain mux with select tied to 0: power of the exact datapath
    #   BoothMult8bitSR.v   2024 version, parity comparison of the duplicated encoder
    # Choose with: export SR_RTL=BoothMult8bitSR2.v
    if {[info exists env(SR_RTL)]} { set SR_RTL $env(SR_RTL) } else { set SR_RTL BoothMult8bitSR5.v }
    puts "HyReMul RTL: ${SR_RTL}"
    analyze -format verilog -work work ${RTL_PATH}/${SR_RTL}
} elseif { $TOPLEVEL  == "BoothMult8bitSRC"} {
    # SR5 with the power-gating controller; the mode is the MODE parameter (SRC_PARAMS), one netlist per mode
    analyze -format verilog -work work ${RTL_PATH}/BoothMult8bitSR5.v
    analyze -format verilog -work work ${RTL_PATH}/BoothMult8bitSR5C.v
} elseif { $TOPLEVEL == "BoothMult8bitR" || $TOPLEVEL == "BoothMult8bitTMRR" } {
    # registered baselines: Mult8 or TMR followed by the 16-bit product register (BoothMult8bitReg.v)
    analyze -format verilog -work work ${RTL_PATH}/BoothMult8bit.v
    analyze -format verilog -work work ${RTL_PATH}/BoothMult8bitTMR.v
    analyze -format verilog -work work ${RTL_PATH}/BoothMult8bitReg.v
} else {
    analyze -format verilog -work work ${RTL_PATH}/BoothMult8bit.v
}

#read_file ${RTL_PATH} -autoread -recursive -format verilog -top $TOPLEVEL

# ------------------------------------------------------------------------------- #
#  Elaborate                                                                      #
# ------------------------------------------------------------------------------- #

# BoothMult8bitSRC parameters, e.g. export SRC_PARAMS="MODE=2,PIPE=1,LW=1" (defaults in the RTL)
if { $TOPLEVEL == "BoothMult8bitSRC" && [info exists env(SRC_PARAMS)] && $env(SRC_PARAMS) != "" } {
    puts "BoothMult8bitSRC parameters: $env(SRC_PARAMS)"
    elaborate $TOPLEVEL -work work -parameters $env(SRC_PARAMS)
    # keep the plain module name so that the netlist, PrimeTime and the testbench find it
    if { [current_design_name] != $TOPLEVEL } { rename_design [current_design_name] $TOPLEVEL }
    current_design $TOPLEVEL
} else {
    elaborate $TOPLEVEL -work work
}
link
uniquify
check_design 

# libraries without a 'typical' operating condition (ASAP7: PVT_0P7V_25C) keep their default one
if {[catch {set_operating_conditions $OPER_COND}]} { puts "Using the library's default operating conditions" }

# ------------------------------------------------------------------------------- #
#  Compile and Export                                                             #
# ------------------------------------------------------------------------------- #

# SR5: the output parity check is redundant by construction (parity(S?B:A) == S?parity(B):parity(A)),
# so keep logic optimization from crossing its module boundaries. No effect on the other designs.
set sr5_designs [get_designs -quiet {*MuxParityCheck* *MuxSel* *GroupCheck* *MuxPlain* *MuxCell* *ParityTree*}]
if {[sizeof_collection $sr5_designs] > 0} { set_boundary_optimization $sr5_designs false }

# ------------------------------------------------------------------------------- #
#  Timing constraint (optional): CLK_PERIOD in the library's time unit             #
#  (run_syn.sh sets it from the clocks of lsim/clocks.env, given in ps).           #
#  Designs with flip-flops (BoothMult8bitSRC): clock on port clk.                  #
#  Combinational designs: virtual clock, every input-to-output path within T.      #
#  Inputs and outputs are referred to the clock with zero delay.                   #
# ------------------------------------------------------------------------------- #
if { [info exists env(CLK_PERIOD)] && $env(CLK_PERIOD) != "" } {
    set T $env(CLK_PERIOD)
    if { [sizeof_collection [all_registers]] > 0 } {
        create_clock -name clk -period $T [get_ports clk]
    } else {
        create_clock -name clk -period $T
    }
    set data_in [remove_from_collection [all_inputs] [get_ports -quiet {clk rst_n}]]
    set_input_delay 0 -clock clk $data_in
    set_output_delay 0 -clock clk [all_outputs]
    if { [sizeof_collection [get_ports -quiet rst_n]] > 0 } { set_false_path -from [get_ports rst_n] }
    puts "Timing constraint: period ${T} (library time unit)"
}

compile_ultra -no_autoungroup 

change_names -hierarchy -rules verilog -verbose

write_sdf -version 3.0 "${GATE_PATH}/${OUTNAME}_${TECH}.sdf"
report_annotated_delay
write -hierarchy -format verilog -output "${GATE_PATH}/${OUTNAME}_${TECH}.v"
write -hierarchy -format ddc -output "${GATE_PATH}/${OUTNAME}_${TECH}.ddc"
write_parasitics -output "${GATE_PATH}/${OUTNAME}_${TECH}.spef.gz"
write_sdc "${GATE_PATH}/${OUTNAME}_${TECH}.sdc"
#write_test_protocol -output "${GATE_PATH}/${TOPLEVEL}.spf"
write_tmax_library -path "${GATE_PATH}"
report_cell -nosplit [all_registers] >  ${GATE_PATH}/${OUTNAME}_${TECH}_regs.txt

report_reference -nosplit -hierarchy > ${GATE_PATH}/${OUTNAME}_${TECH}_refs.txt
report_area > ${GATE_PATH}/${OUTNAME}_${TECH}_area.txt
# per-block area (exact domain, Pow2 domain, multiplexer and check, controller) for the breakdown figure
report_area -hierarchy -nosplit > ${GATE_PATH}/${OUTNAME}_${TECH}_area_hier.txt
report_cell > ${GATE_PATH}/${OUTNAME}_${TECH}_cell.txt
report_timing -input_pins -nets -nworst 1 -path_type only > ${GATE_PATH}/${OUTNAME}_${TECH}_timing.txt
report_qor > ${GATE_PATH}/${OUTNAME}_${TECH}_qor.txt
report_constraint -all_violators > ${GATE_PATH}/${OUTNAME}_${TECH}_violators.txt
check_design
quit