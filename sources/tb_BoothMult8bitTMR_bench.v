//`timescale 1ns/1ps
module tb_BoothMult8bitTMR;
parameter integer MAX_PATH_DELAY = 1;
  reg  [ 7:0] a;
  reg  [ 7:0] b;
  wire [15:0] c;

  /*
  boothmul dut (
      .a(a),
      .b(b),
      .c(c)
  );*/

  BoothMult8bitTMR dut (
      .A(a),
      .B(b),
      .P(c)
  );

  integer i;
  integer j;
  integer result;

  integer fi_bench;
  integer returnval;

  initial begin
    $dumpfile("tb_BoothMult8bitTMR.vcd");
    $dumpvars;
  end

  initial begin
    fi_bench = $fopen("benchmark_data.txt", "r");
    a = 0;
    b = 0;
    #MAX_PATH_DELAY;
    while(!$feof(fi_bench)) begin
      #1;
      returnval = $fscanf(fi_bench,"%d,%d", i, j);
      a = $signed(i[7:0]);
      b = $signed(j[7:0]);
      #MAX_PATH_DELAY;
      result = $signed(a) * $signed(b);
      if ($signed(c) != $signed(result[15:0])) begin
        $display("Error: %d * %d = %d, but got %d", $signed(a), $signed(b), result, $signed(c));
        
      end        
    end
    $finish;
  end

endmodule
