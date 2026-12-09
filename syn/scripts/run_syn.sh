#!/bin/sh -f

(
    cd ../run 

    dc_shell -f ../bin/syn_nangate.tcl | tee ../log/syn_nangate.log
    mv command.log ../synthesis.log
)