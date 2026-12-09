import os
import sys
import csv

FILE_NAMEs=["Trace_mul_operations_LeNet5.csv", "Trace_mul_operations_mobilenetv2.csv", "Trace_mul_operations_resnet18.csv", 
            "Trace_mul_operations_vgg16.csv", "Trace_mul_operations_vit.csv"]
NUM_SAMPLES=256*256

def read_file(filename):
    file_content=[]
    try:
        with open(filename,'r') as file:
            file_content = file.readlines()   
                 
    except OSError as err:
        print(err)
        
    return(file_content)

def main():
    
    for filename in FILE_NAMEs:
        trace_data = read_file(filename)
        new_trace_data = []
        lenght = len(trace_data)
        
        if lenght<NUM_SAMPLES:
            step_size = 1
        else:
            step_size = lenght//NUM_SAMPLES
            
        with open(filename.replace(".csv",".txt"),"w") as outfile:    
            for index in range(1,lenght,step_size):
                fields=trace_data[index].split(",")        
                new_trace_data.append(f"{fields[0].lstrip()},{fields[1].lstrip()}\n")
                outfile.write(f"{fields[0].lstrip()},{fields[1].lstrip()}\n")
                
        print(lenght,len(new_trace_data))
    
    







if __name__=="__main__":
    main()
    