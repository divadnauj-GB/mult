// Power testbench for the gate-level BoothMult8bitTMRR (VCS + SDF), operands from benchmark_data.txt ("a,b" per line,
// as for the other *_bench.v testbenches). MAX_PATH_DELAY: clock period in ps. The product of the operands
// applied in one cycle appears at R one cycle later; every product is checked, and the VCD covers all operations.
module tb_BoothMult8bitTMRR;
  parameter integer MAX_PATH_DELAY = 400;
  localparam integer N = 8;

  reg clk, rst_n;
  reg [N-1:0] A, B;
  wire [2*N-1:0] R;

  BoothMult8bitTMRR dut (
      .clk(clk),
      .rst_n(rst_n),
      .A(A),
      .B(B),
      .R(R)
  );

  always begin
    #(MAX_PATH_DELAY / 2) clk = ~clk;
  end

  integer fi_bench, returnval, i, j, op, nerr, a_q, b_q;

  initial begin
    fi_bench = $fopen("benchmark_data.txt", "r");
    rst_n = 0;
    clk = 0;
    A = 0;
    B = 0;
    nerr = 0;
    op = 0;
    a_q = 0;
    b_q = 0;
    #(2 * MAX_PATH_DELAY);
    rst_n = 1;
    @(posedge clk);
    $dumpfile("tb_BoothMult8bitTMRR.vcd");
    $dumpvars(0, tb_BoothMult8bitTMRR.dut);
    while (!$feof(fi_bench)) begin
      returnval = $fscanf(fi_bench, "%d,%d", i, j);
      #1;
      A = i[N-1:0];
      B = j[N-1:0];
      #(MAX_PATH_DELAY - 3);  // just before the next rising edge, R holds the product of the previous operation
      if (op > 0 && $signed(R) !== a_q * b_q) begin
        nerr = nerr + 1;
        if (nerr < 6) $display("op %0d: %0d * %0d expected %0d, got %0d", op - 1, a_q, b_q, a_q * b_q, $signed(R));
      end
      a_q = $signed(A);
      b_q = $signed(B);
      op = op + 1;
      @(posedge clk);
    end
    $display("BoothMult8bitTMRR: %0d operations, %0d mismatches", op, nerr);
    $finish;
  end

endmodule
