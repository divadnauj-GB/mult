import os
import sys
import csv

import argparse
parser = argparse.ArgumentParser(description='Stereo Vision Core Simulation')
parser.add_argument('-top','--top', default='BoothMult8bit', type=str, help='top entity')
parser.add_argument('-tech','--technolgy', default="NanGate_15nm_OCL", type=str, help='technology')
parser.add_argument('-bench','--benchmark', default="LeNet5", type=str, help='technology')



ITEMS = ["Total cell area","data arrival time","Net Switching Power",
         "Cell Internal Power", "Cell Leakage Power", "Total Power", 
         "Glitching Power", "Peak Power", "Peak Time"]

OCL=["NangateOpenCellLibrary", "sg13g2_stdcell_typ_1p20V_25C"]

def read_file(filename):
    file_content=[]
    try:
        with open(filename,'r') as file:
            file_content = file.readlines()   
                 
    except OSError as err:
        print(err)
        
    return(file_content)




def main():
    
    args=parser.parse_args()
    top_entity=args.top
    tech = args.technolgy
    bench = args.benchmark
    
    power_report_file=os.path.join("..","log",f"{top_entity}_{tech}_power3.rpt")
    out_dir=os.environ.get("SYN_OUT","out")   # syn/out, or syn/$SYN_OUT for the constrained runs
    area_report_file=os.path.join("..",out_dir,f"{top_entity}_{tech}_area.txt")
    timing_report_file=os.path.join("..",out_dir,f"{top_entity}_{tech}_timing.txt")
    output_report_file=os.path.join("..","..","lsim",f"{bench}_power_report.csv")
    
    power_report_data= read_file(power_report_file)
    area_report_data= read_file(area_report_file)
    timing_report_data= read_file(timing_report_file)
    
    new_trace_data = {}
    
    for item in ITEMS:
        for line in power_report_data:            
            if item in line:
                line_fmt=(line.replace("(","=")).strip()
                line_fields = line_fmt.split("=")
                if item not in new_trace_data:
                    new_trace_data[item]=float(line_fields[1])
    
    for item in ITEMS:
        for line in area_report_data:            
            if item in line:               
                line_fields = line.split(":")
                if item not in new_trace_data:
                    new_trace_data[item]=float(line_fields[1])
    
    
    for item in ITEMS:
        for line in timing_report_data:            
            if item in line:   
                line_fmt=(line.replace("data arrival time","data_arrival_time")).strip()        
                line_fields = line_fmt.split() 
                if tech in OCL:
                    time_val=float(line_fields[1])*1000
                else:
                    time_val=float(line_fields[1])
                if item not in new_trace_data:
                    new_trace_data[item]=time_val
    
    if not os.path.exists(output_report_file):
        print(output_report_file)
        with open(output_report_file,"+a") as ofile:  
            nline=f"bench,tech,design"
            for item in ITEMS:
                nline=nline+f",{item}"
            nline=nline+"\n"
            ofile.write(nline)   
           
    with open(output_report_file,"+a") as ofile:
        nline=f"{bench},{tech},{top_entity}"
        for item in ITEMS:
            if item in new_trace_data:
                nline=nline+f",{new_trace_data[item]}"
            else:
                nline=nline+f","
        nline=nline+"\n"
        ofile.write(nline)        
    



    
    
    
    
    







if __name__=="__main__":
    main()
    