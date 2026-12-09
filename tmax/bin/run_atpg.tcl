set ROOT_PATH    ../..
set RTL_PATH     $ROOT_PATH/sources
set GATE_PATH    ../out

#################################
# TCL line count implementation #
################################# 
proc count_lines_in_file {file_path} {


    set file_handle [open $file_path "r"]
    set line_count 0

    while {[gets $file_handle line] != -1} {
        incr line_count
    }
    close $file_handle
    return $line_count
}

######################################################
# To parse tmax's report_patterns -summary -internal #
######################################################
proc get_num_of_patterns {file_path} {
    set patterns ""
    set file_handle [open $file_path "r"]

    while {[gets $file_handle line] != -1} {
        if {[regexp {(\d+)} $line match patterns]} {
            break
        }
    }

    close $file_handle
    return $patterns
}

######################################################
# To parse tmax's report_summaries Faults            #
######################################################
proc get_test_coverage_percentage {file_path} {
    set file_handle [open $file_path "r"]
    set percentage 0.0

    while {[gets $file_handle line] != -1} {
        if {[regexp {test coverage\s+([\d.]+)%} $line - coverage]} {
            set percentage $coverage
            break
        }
    }

    close $file_handle
    return $percentage
}

proc incremental_ATPG {initial_effort} {

    ############################################
    ## incremental TPG to eliminate ND faults ## 
    ############################################

    report_faults -class ND > ND.txt 
    set filename "ND.txt"
    set ND_faults [count_lines_in_file $filename]
    set TPG_limit [expr $initial_effort]
    set iteration 0

    set statistics_filename   "statistics.csv"
    set statistics_filehandle [open $statistics_filename "w"]

    puts $statistics_filehandle "Iteration, ATPG Abort Limit, ND, #Patterns, TC %" 

    while {$ND_faults > 0} {

        try {
            set_atpg -abort_limit $TPG_limit
            run_atpg -auto
            report_faults -class ND > ND.txt
        } on error _ {
            puts "ND faults eliminated. Gracefully exiting..."
            break 
        }

        # iteration stats #
        report_faults -class ND            > _ND.txt 
        report_patterns -summary -internal > _patterns.txt 
        report_summaries Faults            > _testcov.txt

        set filename_ND "_ND.txt"
        set filename_pats "_patterns.txt"
        set filename_testcov "_testcov.txt"

        set ND_faults [count_lines_in_file $filename_ND]
        set patterns  [get_num_of_patterns $filename_pats]
        set testcov   [get_test_coverage_percentage $filename_testcov]
                        
        puts $statistics_filehandle "$iteration, $TPG_limit, $ND_faults, $patterns, $testcov" 

        set iteration [incr iteration 1]  

        if { $iteration == 65} {
            puts "Max Iterations Reached. Exiting ..."
            break
        }
    }

    close $statistics_filehandle
    return
}

#################################
#           TetraMAX            #
################################# 

# BUILD #
read_netlist $ROOT_PATH/syn/out/NangateOpenCellLibrary.tlib -library -verbose
read_netlist $ROOT_PATH/syn/out/vhd_syn/Multiplier_31_0_3000.v -insensitive
#read_netlist $ROOT_PATH/syn/out/v_syn/Multiplier_31_0_3000.v -insensitive
run_build_model

# DRC #
run_drc

# TEST #
set_faults -model stuck -report collapsed
add_faults -all
set_patterns -internal

write_faults $ROOT_PATH/tmax/out/faults_collapsed.faults -all -replace 
exit  

run_atpg -auto
incremental_ATPG 5000

write_patterns $ROOT_PATH/tmax/out/patterns.stil -format stil -internal -replace
report_summaries faults   > $ROOT_PATH/tmax/log/faults_summary.log 
report_summaries patterns > $ROOT_PATH/tmax/log/patterns_summary.log

exit 
