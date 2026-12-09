ROOT_DIR=..

(
    cd ../run
    
    export LIBPATH="syn/techlib/NanGate_45nm_OCL_v2010_12/pdk_v1.3_v2010_12/NangateOpenCellLibrary_PDKv1_3_v2010_12/Front_End/Liberty/CCS"
    export LIBNAME="NangateOpenCellLibrary"
    export LIBFILE="NangateOpenCellLibrary_typical_ccs.db"

    export TOPLEVEL="BoothMult8bit"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  
    export TOPLEVEL="BoothMult8bitSR"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  
    export TOPLEVEL="BoothMult8bitTMR"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  


    export LIBPATH="syn/techlib/NanGate_15nm_OCL_v0.1_2014_06_Apache.A/front_end/timing_power_noise/CCS"
    export LIBNAME="NanGate_15nm_OCL"
    export LIBFILE="NanGate_15nm_OCL_typical_conditional_ccs.db"
 
    export TOPLEVEL="BoothMult8bit"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  
    export TOPLEVEL="BoothMult8bitSR"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  
    export TOPLEVEL="BoothMult8bitTMR"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  


    export LIBPATH="syn/techlib/130nm/db"
    export LIBNAME="sg13g2_stdcell_typ_1p20V_25C"
    export LIBFILE="sg13g2_stdcell_typ_1p20V_25C.db"

    export TOPLEVEL="BoothMult8bit"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  
    export TOPLEVEL="BoothMult8bitSR"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  
    export TOPLEVEL="BoothMult8bitTMR"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  


    export LIBPATH="syn/techlib/CNFET-OCL/CNFET7/LIB/CCS"
    export LIBNAME="CORE_TypTyp_0p4_25_7nm"
    export LIBFILE="CNFET7_ccs_calibred_TT.db"

    export TOPLEVEL="BoothMult8bit"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  
    export TOPLEVEL="BoothMult8bitSR"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  
    export TOPLEVEL="BoothMult8bitTMR"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  


    export LIBPATH="syn/techlib/CNFET-OCL/CNFET5/LIB/CCS"
    export LIBNAME="CORE_TypTyp_0p4_25_5nm"
    export LIBFILE="CNFET5_ccs_calibred_TT.db"
   
    export TOPLEVEL="BoothMult8bit"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  
    export TOPLEVEL="BoothMult8bitSR"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  
    export TOPLEVEL="BoothMult8bitTMR"
    dc_shell -f ${ROOT_DIR}/bin/syn_nangate.tcl | tee ${ROOT_DIR}/log/${TOPLEVEL}_${LIBNAME}_syn.log  

)
