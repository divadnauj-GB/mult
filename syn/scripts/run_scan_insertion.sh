#!/bin/sh -f

# NOTE: AVOID reading the .ddc to perform scan insertion. The structural hierarchy of the DUT changes. Instead, read_verilog and set_design to top_level
( 
    cd ../run 
    dc_shell -f ../bin/scan_insertion_cv32e.tcl | tee ../log/scan_insertion.log
    mv command.log ../log/scan_insertion.log
)

