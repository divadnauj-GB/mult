import os
import sys
import csv

import argparse
parser = argparse.ArgumentParser(description='Stereo Vision Core Simulation')
parser.add_argument('-top','--top', default='BoothMult8bit', type=str, help='top entity')
parser.add_argument('-tech','--technolgy', default="NanGate_15nm_OCL", type=str, help='technology')
parser.add_argument('-bench','--benchmark', default="LeNet5", type=str, help='technology')
parser.add_argument('-mode','--mode', default="", type=str, help='run of power_modes.sh (Mult8, SRC_M2post, ...)')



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
    
    # one row per (bench, tech, design, run): a rerun replaces its row instead of adding a duplicate
    header = ["bench", "tech", "design", "run"] + ITEMS
    row = [bench, tech, top_entity, args.mode] + [str(new_trace_data.get(item, "")) for item in ITEMS]
    rows = []
    if os.path.exists(output_report_file):
        with open(output_report_file, newline="") as f:
            old = list(csv.reader(f))
        if old and old[0] == header:
            rows = [r for r in old[1:] if r[:4] != row[:4]]
        elif old:
            keep = output_report_file.replace(".csv", "_old_format.csv")
            os.replace(output_report_file, keep)
            print(f"[create_report] {output_report_file} had no run column: moved to {keep}")
    rows.append(row)
    with open(output_report_file, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)


if __name__=="__main__":
    main()
    