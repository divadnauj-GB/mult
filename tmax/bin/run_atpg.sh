ROOT_DIR=..

(
    cd ../run
    tmax -shell ${ROOT_DIR}/bin/run_atpg.tcl | tee atpg.log  
    rm _*.txt # clean temp files 
)

