import matplotlib.pyplot as plt 
import argparse as cli
import csv 

def plot(x_axis : tuple, y_left_axis : tuple, y_right_axis : tuple) -> None:

    x_axis_name, x_axis_data = x_axis
    y_left_axis_name, y_left_axis_data = y_left_axis
    y_right_axis_name, y_right_axis_data = y_right_axis
    
    ax  = plt.gca()
    ax2 = ax.twinx()
    plt.axis('on')

    #ax.plot(range(50), 'b',linewidth=1.5)
    ax.set_ylabel("Test Coverage (%)",fontsize=10,color='black')
    ax2.set_ylabel("# Not Detected Faults",fontsize=10,color='black')
    ax.set_ylim(ymax=100)
    ax.set_xlim(xmax=100)
    ax.grid(True)
    plt.title("name", fontsize=20,color='black')
    ax.set_xlabel(f'ATPG Iterations', fontsize=14, color='b')
    plt.show()


def parse_csv(filename : str) -> dict:
    ########################################
    # iteration, effort, nd, patterns, tc% #
    ########################################
    retval = dict()
    with open(filename) as infile: 
        reader = csv.reader(infile)
        next(reader) # consume header 
        for line in reader: 
            line = list(map(str.strip,line))
            retval[int(line[0])] = [float(line[4]), int(line[3]), int(line[2])]
        
    return retval

def extract_column(parsed_data: dict, index: int) -> list:
    return [value[index] for value in parsed_data.values()]

def main():
    
    data = parse_csv(args.csv_filename)

    test_coverages = extract_column(data, 0)
    number_of_patterns = extract_column(data, 1)
    number_of_nd_faults = extract_column(data, 2)
    plot([1,2],[3,4],[5,6])

    
    


if __name__ == "__main__":
    parser = cli.ArgumentParser()
    parser.add_argument("-f", "--csv_filename", action = "store", required = True, help = "ATPG statistics")
    parser.add_argument("-p","--plot_name",  action = "store", required=False, default = "ATPG", help = "Plot Name")
    args = parser.parse_args()
    main()

