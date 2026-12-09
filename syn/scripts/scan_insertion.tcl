set GATE_PATH			../standalone
set LOG_PATH			../log

set TECH 			NangateOpenCell
set TOPLEVEL			riscv_core_new

set search_path [ join "../techlib/ $search_path" ]
set search_path [ join "$GATE_PATH $search_path" ]


## SCAN LIB ## 
set target_library NangateOpenCellLibrary_typical_ccs_scan.db
set link_library NangateOpenCellLibrary_typical_ccs_scan.db
set_dont_use "NangateOpenCellLibrary/FA_X1"
set_dont_use "NangateOpenCellLibrary/HA_X1"
set OPER_COND typical
read_db NangateOpenCellLibrary_typical_ccs_scan.db

#read_ddc $TOPLEVEL.ddc
read_verilog $TOPLEVEL.v
current_design riscv_core_0_128_1_16_1_1_0_0_0_0_0_0_0_0_0_3_6_15_5_1a110800
link
check_design
#compile_ultra -incremental -gate_clock -scan -no_autoungroup


#set cg_cells [get_cells * -hierarchical -filter "@ref_name =~ SNPS_CLOCK_GATE*"]
set_dft_clock_gating_pin [get_cells * -hierarchical -filter "@ref_name =~ SNPS_CLOCK_GATE*"] -pin_name TE
#set_dft_signal -type ScanEnable -port test_en_i -usage clock_gating -connect_to $cg_cells


report_area
#set_dft_configuration -scan_compression enable

set test_default_scan_style multiplexed_flip_flop

### Set pins functionality ###
set_dft_signal  -view existing_dft -type ScanEnable -port test_en_i
set_dft_signal  -view spec -type ScanEnable -port test_en_i 
#-usage clock_gating

#set_dft_signal -view spec -port test_en_i -type ScanEnable -active_state 1

#-active_state 1
#set_dft_signal -view existing_dft -type Constant -port clock_en_i -active_state 1
#set_dft_signal -view existing_dft -type ScanClock -timing { 1 20 } -port clk_i
#set_dft_signal -view existing_dft -type Reset -active_state 0 -port rst_ni
set_scan_element false NangateOpenCellLibrary/DLH_X1


set_scan_configuration -chain_count 2
#set_scan_compression_configuration -chain_count 10


create_test_protocol -infer_asynch -infer_clock
dft_drc
preview_dft
insert_dft

streaming_dft_planner

change_names -rules verilog -hierarchy

report_scan_path -test_mode all

report_area

write -hierarchy -format verilog -output "${GATE_PATH}/${TOPLEVEL}_scan.v"
write_sdf -version 3.0 "${GATE_PATH}/${TOPLEVEL}_scan.sdf"
write_sdc "${GATE_PATH}/${TOPLEVEL}_scan.sdc"
write_test_protocol -output "${GATE_PATH}/${TOPLEVEL}_scan.spf" -test_mode Internal_scan
#write_test_protocol -output "${GATE_PATH}/${TOPLEVEL}_scancompress.spf" -test_mode ScanCompression_mode

#quit
