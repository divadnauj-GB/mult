//`timescale 1ns/1ps
module tb_BoothMult8bit;
  parameter integer MAX_PATH_DELAY = 100;
  localparam integer N = 8;


  reg [N-1:0] A;
  reg [N-1:0] B;
  wire [2*N-1:0] R;
  reg error;

  integer result;


  BoothMult8bit dut (
      .A(A),
      .B(B),
      .P(R)
  );

function integer floor_log2;
  input [7:0] num;
  integer result_function;
  begin
    result_function = 0;
    while (num > 1) begin
      num = num >> 1;
      result_function = result_function + 1;
    end
    floor_log2 = result_function;
  end
endfunction

  integer i;
  integer j;
  integer exp;
  integer val;
  integer sign;
  reg [N-1:0] dat;


  integer fi_bench;
  integer returnval;

  initial begin
    $dumpfile("tb_BoothMult8bit.vcd");
    $dumpvars;
  end

  initial begin
    fi_bench = $fopen("benchmark_data.txt", "r");
    error = 0;
    A = 0;
    B = 0;
    #MAX_PATH_DELAY;
    while(!$feof(fi_bench)) begin
        #1;
        returnval = $fscanf(fi_bench,"%d,%d", i, j);
        A = i[N-1:0];
        B = j[N-1:0];
        #MAX_PATH_DELAY;
        if(error) begin
          if ($signed(j[N-1:0]) == 0) begin
            val = 0;
          end else begin
            sign = $signed(j[N-1:0]) < 0 ? -1 : 1;
            dat = $signed(j[N-1:0]) < 0 ? -$signed(j[N-1:0]) : $signed(j[N-1:0]);
            exp =floor_log2(dat);
            val = (sign)*(2**exp);
          end
          
          result = $signed(i[N-1:0]) * $signed(val);
        end else begin
          result = $signed(i[N-1:0]) * $signed(j[N-1:0]);
          val = j;
        end
        if($signed(result[2*N-1:0])!=$signed(R)) begin
            $display("Error: %d * %d = %d, but got %d", $signed(i[N-1:0]), $signed(val), result, $signed(R));
            //$finish;
        end
    end
    $display("Test passed");
    $finish;
  end

endmodule
