#!/bin/bash

PWD_init=`pwd`

#Top_entities=("PositAdder" "ApproxPositDiv" "PositDiv" "Int2Posit" "Long2Posit" "ULong2Posit" "ApproxPositMult" "PositMult" "Posit2Int" "Posit2Long" "Posit2ULong" "Posit2UInt" "Quire2Posit" "PositMAC" "ApproxPositSqrt" "PositSqrt" "UInt2Posit" "PositAdder64" "ApproxPositDiv64" "PositDiv64" "Int2Posit64" "Long2Posit64" "ULong2Posit64" "ApproxPositMult64" "PositMult64" "Posit64_2Int" "Posit64_2Long" "Posit64_2ULong" "Posit64_2UInt" "Quire2Posit64" "PositMAC64" "ApproxPositSqrt64" "PositSqrt64" "UInt2Posit64")
Top_entities=("NV_NVDLA_CMAC_CORE_MAC_mul")

for item in "${Top_entities[@]}" 
do
    export DESIGN_NAME=$item
    export DESIGN_FILE=/home/jd.guerrero/multipliers/syn/out/${DESIGN_NAME}.v
    export CELL_REPORT=/home/jd.guerrero/multipliers/syn/out/${DESIGN_NAME}_regs.txt
    export SEQ_MODULE=1
    export TOP=NV_NVDLA_CMAC_CORE_MAC_mul
    export ATPG_PATH=${PWD_init}/ATPG/$DESIGN_NAME
    echo $DESIGN_FILE
    mkdir -p $ATPG_PATH
    cd ${ATPG_PATH}
    rm *.csv
    #tmax -shell ${PWD_init}/ATPG_Tmax_seq.tcl > tmax_log.log
    tmax2 -shell ${PWD_init}/ATPG_Tmax_seq_indv_faults.tcl > tmax_log.log

done