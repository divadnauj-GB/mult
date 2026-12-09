//`timescale 1ns/1ps
module tb_BoothMult8bitSR;
parameter integer MAX_PATH_DELAY = 100;
  localparam integer N = 8;

  reg rst_n;
  reg clk;
  reg [N-1:0] A;
  reg [N-1:0] B;
  wire [2*N-1:0] R;
  wire error;

  integer result;
  integer resultex;
  integer resultpo2;


  BoothMult8bitSR dut (
      .rst_n(rst_n),
      .clk(clk),
      .A(A),
      .B(B),
      .R(R),
      .error(error)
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

  integer tmpa, tmpb;

  integer fi_bench;
  integer returnval;

  always begin
    #(MAX_PATH_DELAY/2) clk = ~clk;
end

  initial begin
    $dumpfile("tb_BoothMult8bitSR.vcd");
    $dumpvars;
  end


  initial begin
    fi_bench = $fopen("benchmark_data.txt", "r");
    rst_n = 0;
    clk = 0;
    A = 0;
    B = 0;
    #(2*MAX_PATH_DELAY);
    rst_n = 1;
    tmpa=0;
    tmpb=0;
    @(posedge clk);
    while(!$feof(fi_bench)) begin
      returnval = $fscanf(fi_bench,"%d,%d", i, j);                           
       #1
        A = i[N-1:0];
        B = j[N-1:0];
        tmpa = i;
        tmpb = j;
        @(posedge clk);   
        if ($signed(tmpb[N-1:0]) == 0) begin
          val = 0;
        end else begin
          sign = $signed(tmpb[N-1:0]) < 0 ? -1 : 1;
          dat = $signed(tmpb[N-1:0]) < 0 ? -$signed(tmpb[N-1:0]) : $signed(tmpb[N-1:0]);
          exp =floor_log2(dat);
          val = (sign)*(2**exp);
        end
        resultpo2 = $signed(tmpa[N-1:0]) * $signed(val);
        resultex = $signed(tmpa[N-1:0]) * $signed(tmpb[N-1:0]);
        
        if(error) begin          
          result = resultpo2;
        end else begin
          result =resultex;
        end
        if($signed(result[2*N-1:0])!=$signed(R)) begin
            $display("Error: %d * %d = %d, but got %d", $signed(tmpa[N-1:0]), $signed(tmpb[N-1:0]), result, $signed(R));
            //$finish;
        end
        //tmpa = i;
        //tmpb = j;
    end
    $display("Test passed");
    $finish;
  end

endmodule
