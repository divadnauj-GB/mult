// Power testbench for the gate-level BoothMult8bitSRC (VCS + SDF), operands from benchmark_data.txt
// ("a,b" per line, as for the other *_bench.v testbenches).
// Parameters (-pvalue+tb_BoothMult8bitSRC.<name>=<value>):
//   MAX_PATH_DELAY  clock period in ps
//   MODE, PIPE      the values the netlist was synthesized with (for the self-check only)
// Plusargs:
//   +FAULT_AT=<n>   force the exact datapath's error flag (ExactDP/error) to 1 during operation n,
//                   which starts the switch-over in M2/M3 (-1: never)
//   +DUMP_FROM=<n>  start the VCD at operation n (skip the wake-up transient)
module tb_BoothMult8bitSRC;
  parameter integer MAX_PATH_DELAY = 400;
  parameter integer MODE = 2;
  parameter integer PIPE = 1;
  localparam integer N = 8;
  localparam integer L = (PIPE == 0) ? 0 : 1;
  localparam integer SD = (PIPE == 1) ? 1 : 0;

  reg rst_n, clk;
  reg [N-1:0] A, B;
  wire [2*N-1:0] R;
  wire [3:0] Rpar, error_mux;
  wire error, zero, fault, pwr_e, pwr_p;

  BoothMult8bitSRC dut (
      .clk(clk),
      .rst_n(rst_n),
      .A(A),
      .B(B),
      .R(R),
      .Rpar(Rpar),
      .error(error),
      .error_mux(error_mux),
      .zero(zero),
      .fault(fault),
      .pwr_e(pwr_e),
      .pwr_p(pwr_p)
  );

  always begin
    #(MAX_PATH_DELAY / 2) clk = ~clk;
  end

  function integer pow2p;
    input integer a, b;
    integer m, e;
    begin
      if (b == 0) pow2p = 0;
      else begin
        m = (b < 0) ? -b : b;
        e = 0;
        while (m > 1) begin
          m = m >> 1;
          e = e + 1;
        end
        pow2p = ((b < 0) ? -1 : 1) * (1 << e) * a;
      end
    end
  endfunction

  integer FAULT_AT, DUMP_FROM, fi_bench, returnval, i, j, op, k, nerr, nzero, nrep, expv;
  integer a_h[0:3];
  integer b_h[0:3];
  integer f_h[0:3];
  reg pe_h[0:3];

  initial begin
    if (!$value$plusargs("FAULT_AT=%d", FAULT_AT)) FAULT_AT = -1;
    if (!$value$plusargs("DUMP_FROM=%d", DUMP_FROM)) DUMP_FROM = 0;
    fi_bench = $fopen("benchmark_data.txt", "r");
    rst_n = 0;
    clk = 0;
    A = 0;
    B = 0;
    nerr = 0;
    nzero = 0;
    nrep = 0;
    op = 0;
    for (k = 0; k < 4; k = k + 1) begin
      a_h[k] = 0;
      b_h[k] = 0;
      f_h[k] = 0;
      pe_h[k] = 1'b1;
    end
    #(2 * MAX_PATH_DELAY);
    rst_n = 1;
    @(posedge clk);
    while (!$feof(fi_bench)) begin
      returnval = $fscanf(fi_bench, "%d,%d", i, j);
      #1;
      A = i[N-1:0];
      B = j[N-1:0];
      if (op == FAULT_AT) force dut.ExactDP.error = 1'b1;
      else if (op == FAULT_AT + 1) release dut.ExactDP.error;
      if (op == DUMP_FROM) begin
        $dumpfile("tb_BoothMult8bitSRC.vcd");
        $dumpvars(0, tb_BoothMult8bitSRC.dut);
      end
      for (k = 3; k > 0; k = k - 1) begin
        a_h[k] = a_h[k-1];
        b_h[k] = b_h[k-1];
        f_h[k] = f_h[k-1];
      end
      a_h[0] = $signed(A);
      b_h[0] = $signed(B);
      f_h[0] = (op == FAULT_AT);
      #(MAX_PATH_DELAY - 3);  // sample just before the next rising edge
      for (k = 3; k > 0; k = k - 1) pe_h[k] = pe_h[k-1];
      pe_h[0] = pwr_e;
      if (op >= L + 1) begin
        if (zero) begin
          nzero = nzero + 1;
          if (R !== 0) nerr = nerr + 1;
        end else begin
          expv = ((MODE == 2 && !pe_h[SD]) || (f_h[L] && error)) ? pow2p(a_h[L], b_h[L]) : a_h[L] * b_h[L];
          if (f_h[L] && error) nrep = nrep + 1;
          if ($signed(R) !== expv) begin
            nerr = nerr + 1;
            if (nerr < 6) $display("op %0d: %0d * %0d expected %0d, got %0d", op, a_h[L], b_h[L], expv, $signed(R));
          end
        end
      end
      op = op + 1;
      @(posedge clk);
    end
    $display("MODE=%0d FAULT_AT=%0d: %0d operations, %0d mismatches, %0d zeroed, %0d repaired, fault=%b pwr_e=%b pwr_p=%b",
             MODE, FAULT_AT, op, nerr, nzero, nrep, fault, pwr_e, pwr_p);
    $finish;
  end

endmodule
