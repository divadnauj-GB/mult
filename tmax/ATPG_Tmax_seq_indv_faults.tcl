#!/usr/bin/tclsh
set ROOT_PATH    /home/jd.guerrero/multipliers
set design_file $::env(DESIGN_FILE)
set top_module $::env(TOP)
set atpg_path $::env(ATPG_PATH)

#================================================================================
#           Read the library and the gate level design
#================================================================================
#read_netlist /home/jd.guerrero/Documents/syn_libraries/15nm/verilog/NanGate_15nm_OCL_conditional.v -library
# read_netlist /home/jd.guerrero/Documents/syn_libraries/15nm/verilog/NanGate_15nm_OCL_functional.v -library
# read_netlist /home/jd.guerrero/Documents/GitHub/Posit-repo/TMax/Flo-Posit/PositAdd/twos_comp/PositAdd_32_2/PositAdd_32_2.v -master
read_netlist /home/jd.guerrero/multipliers/syn/out/NangateOpenCellLibrary.tlib -library -verbose

read_netlist  $design_file -master_modules

#================================================================================
# procedure that reads the cell report from obtained from syntesys in DC 
# and replaces eavery flip-flop by a buffer (NVDLA test papers)
# at the end the modules is built in order to proceed with the ATPG steps
#================================================================================
set all_instance_names {}
# if { [info exists ::env(CELL_REPORT)] } {
#     #add_net_connections TIE0 rst -all
#     set cell_report $::env(CELL_REPORT)
#     set fp [open $cell_report r]
#     set file_inst_names [read $fp]
#     close $fp
#     set instances_names [split $file_inst_names "\n"]
#     foreach line $instances_names {
#         if {[string first "DFF" $line] != -1} {
#             set list_instances [regexp -all -inline {\S+} $line]           
#             set instance_name [lindex $list_instances 0]  
#             lappend all_instance_names $instance_name
#             lappend instance_name "DLATDFF2BUF"   
#             eval set_build -instance_modify {$instance_name}           
#         }
#     }
# }
#set_build -delete_unused_gates
report_settings -all
run_build_model $top_module

foreach instance_name $all_instance_names {
    report_instances $instance_name   
}

add_pi_constraints 0 cfg_is_fp16
add_pi_constraints 0 cfg_is_int8

add_pi_constraints x exp_sft[0]
add_pi_constraints x exp_sft[1]
add_pi_constraints x exp_sft[2]
add_pi_constraints x exp_sft[3]


add_pi_constraints 1 op_a_pvld[0]
add_pi_constraints 1 op_a_pvld[1]

#================================================================================
# This procedure set the DRC parameters such as clock signals and 
# test patterns procedure, very useful to diferentiate sequential from combinational
# circuits
#================================================================================

#add_clocks 0 clk -timing {200 50 80 40} -shift
#set_drc -pipeline -clock clk

if { ([info exists ::env(CELL_REPORT)]==0) && ([info exist ::env(SEQ_MODULE)]==1) } {
   add_clocks 0 clk_i -timing {200 50 80 40}    
   set_drc -clock clk_i  
}

report_clocks
run_drc
report_memory -all


#write_netlist $atpg_path/$top_module.v -format verilog -replace 
#================================================================================
# Definition of the fault model
# reset any fault status to not detected 
# generate the fault list files 
#================================================================================

set_faults -model stuck
add_faults -all
#update_faults -reset_au
set module_name $top_module

write_faults $atpg_path/${module_name}_unc.fau -all -uncollapsed -replace
write_faults $atpg_path/${module_name}_col.fau -class {NC AN ND} -collapsed -replace
#write_faults $atpg_path/${module_name}_col.fau -all -collapsed -replace
report_faults -summary

# if { ([info exists ::env(CELL_REPORT)]==0) && ([info exist ::env(SEQ_MODULE)]==1) } {
#     set_atpg -full_seq_atpg -fill X -num_threads 16  
# } else {
#     set_atpg -fill X -num_threads 16 
# }

#set_atpg -full_seq_atpg -fill X -num_threads 16
#set_simulation -num_threads 16

run_atpg -auto

set_faults -summary verbose -fault_coverage
report_summaries
report_summaries patterns > patterns_report.txt
report_faults -profile > $atpg_path/${module_name}_profile.csv
set_faults -summary verbose -fault_coverage
report_faults -summary
report_faults -level {5 100} > $atpg_path/$module_name.hier
report_faults -summary > $atpg_path/$module_name.sum
report_patterns -internal -all > $atpg_path/${module_name}.csv

quit

#================================================================================
# this procedures read and iterate over the list of faults in order to simulate
# one fault at a time, generating only the test patterns for such a fault.
#================================================================================
set fp [open $atpg_path/${module_name}_col.fau r]
set file_faults [read $fp]
close $fp
set list_faults [split $file_faults "\n"]
foreach line $list_faults {
    # split the line ans separate in three fields: faulttype, faultstatus, fault_path
    set newline [regexp -all -inline {\S+} $line]           
        set fault_type [lindex $newline 0]        
        set fault_path [lindex $newline 2]
        set fault_active [lindex $newline 1]
        set faultID [string map {/ -} $fault_path]
        puts "Fault path and type:"
        puts $newline
        puts $fault_type
        puts $fault_path
        if { $fault_type != ""} {
            remove_faults -all
            if {$fault_type=="sa0"} {
                add_faults $fault_path -stuck 0
            } else {
                add_faults $fault_path -stuck 1
            }
            update_faults -reset_au

            set_patterns -delete
            set_patterns -internal
            # establish the atpg mode according to the type of target circuit, 
            # additionally the don care bits of the TP are label as X.
            if { ([info exists ::env(CELL_REPORT)]==0) && ([info exist ::env(SEQ_MODULE)]==1) } {
                set_atpg -full_seq_atpg -fill X -num_threads 16  
            } else {
                set_atpg -fill X -num_threads 16 
            }
                 
            set_simulation -num_threads 16

            run_atpg 

            # here we print the resport summaries, just for information in the log file
            set_faults -summary verbose -fault_coverage
            report_summaries
            report_summaries patterns > patterns_report.txt
            
            # retrieve the report of the number of generated TP by the ATP and put it into a variable for later processing
            redirect -variable report_patterns {report_summaries patterns}
            puts $report_patterns
            set data [split $report_patterns "\n"]
            foreach line $data {
                if {[string first "#internal patterns" $line] != -1} {
                    set newstring [regexp -all -inline {\S+} $line] 
                    # if the number of patterns are different from 0 it can proceed to generate report files; otherwise it continues to the next fault
                    if {[lindex $newstring 2]!=0} { 
                        puts "Test pattern generated" 
                        report_faults -profile > $atpg_path/${module_name}_profile.csv
                        set_faults -summary verbose -fault_coverage
                        report_faults -summary
                        report_faults -level {5 100} > $atpg_path/$module_name.hier
                        report_faults -summary > $atpg_path/$module_name.sum
                        report_patterns -internal -all > $atpg_path/${module_name}.csv
                    }
                }
            }
        }
}

quit