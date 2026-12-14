// Self-checking RTL test of BoothMult8bitSRC (any Verilog-2005 simulator, e.g. Icarus):
//   iverilog -g2005 -s tb_SRC_check -Ptb_SRC_check.MODE=2 -Ptb_SRC_check.PIPE=1 -Ptb_SRC_check.LW=1 \
//            BoothMult8bitSR5.v BoothMult8bitSR5C.v tb_SRC_check.v && vvp a.out +ERR_AT=100
// Parameters: MODE (1, 2, 3), PIPE (0, 1, 2), LW (1 to 3).
// Plusargs: +ERR_AT=<op where the checker flag is forced to 1, -1 none> +ERR_N=<number of flagged ops>
//           +ERR_GAP=<ops between them> +NOPS=<operations>
// Checks every product against A*B, the Pow2 product (M2 after the switch, or a repaired product) or
// 0 (dropped), the parities in Rpar, and that error_mux stays 0. Prints one RESULT line.
`timescale 1ns/1ps
module tb_SRC_check;
  parameter integer MODE = 2, PIPE = 1, LW = 1;
  localparam integer L = (PIPE == 0) ? 0 : 1;
  localparam integer SD = (PIPE == 1) ? 1 : 0;
  reg clk = 0, rst_n = 0;
  reg [7:0] A = 0, B = 0;
  wire [15:0] R;
  wire [3:0] Rpar, error_mux;
  wire error, zero, fault, pwr_e, pwr_p;
  integer ERR_AT, ERR_N, ERR_GAP, NOPS, cyc, nerr, nzero, nrep, i, k, exp_ex, exp_p2;
  integer a_h[0:3];
  integer b_h[0:3];
  integer e_h[0:3];
  reg pe_h[0:3];
  reg flag_now;

  BoothMult8bitSRC #(.MODE(MODE), .PIPE(PIPE), .LW(LW)) dut (
    .clk(clk), .rst_n(rst_n), .A(A), .B(B), .R(R), .Rpar(Rpar), .error(error), .error_mux(error_mux),
    .zero(zero), .fault(fault), .pwr_e(pwr_e), .pwr_p(pwr_p));

  always #5 clk = ~clk;

  function integer pow2p;
    input integer a, b;
    integer m, e;
    begin
      if (b == 0) pow2p = 0;
      else begin
        m = (b < 0) ? -b : b; e = 0;
        while (m > 1) begin m = m >> 1; e = e + 1; end
        pow2p = ((b < 0) ? -1 : 1) * (1 << e) * a;
      end
    end
  endfunction

  initial begin
    if (!$value$plusargs("ERR_AT=%d", ERR_AT)) ERR_AT = -1;
    if (!$value$plusargs("ERR_N=%d", ERR_N)) ERR_N = 1;
    if (!$value$plusargs("ERR_GAP=%d", ERR_GAP)) ERR_GAP = 1;
    if (!$value$plusargs("NOPS=%d", NOPS)) NOPS = 400;
    nerr = 0; nzero = 0; nrep = 0;
    for (i = 0; i < 4; i = i + 1) begin a_h[i] = 0; b_h[i] = 0; e_h[i] = 0; pe_h[i] = 1'b1; end
    #12 rst_n = 1;
    for (cyc = 0; cyc < NOPS; cyc = cyc + 1) begin
      @(posedge clk); #1;
      A = $random; B = $random;
      flag_now = (ERR_AT >= 0 && cyc >= ERR_AT && cyc < ERR_AT + ERR_N * ERR_GAP && (cyc - ERR_AT) % ERR_GAP == 0);
      if (flag_now) force dut.err_c = 1'b1; else release dut.err_c;
      for (i = 3; i > 0; i = i - 1) begin a_h[i] = a_h[i-1]; b_h[i] = b_h[i-1]; e_h[i] = e_h[i-1]; end
      a_h[0] = $signed(A); b_h[0] = $signed(B); e_h[0] = flag_now;
      @(negedge clk);
      for (i = 3; i > 0; i = i - 1) pe_h[i] = pe_h[i-1];
      pe_h[0] = pwr_e;
      if (cyc >= L) begin
        exp_ex = a_h[L] * b_h[L];
        exp_p2 = pow2p(a_h[L], b_h[L]);
        if (zero) begin
          nzero = nzero + 1;
          if (R !== 16'd0 || Rpar !== 4'd0) begin nerr = nerr + 1; $display("cycle %0d: zero but R=%h Rpar=%b", cyc, R, Rpar); end
        end else begin
          if ((MODE == 2 && !pe_h[SD]) || (e_h[L] && error)) begin
            if ($signed(R) !== exp_p2) begin nerr = nerr + 1; $display("cycle %0d: expected Pow2 %0d got %0d", cyc, exp_p2, $signed(R)); end
            if (e_h[L]) nrep = nrep + 1;
          end else if ($signed(R) !== exp_ex) begin
            nerr = nerr + 1; $display("cycle %0d: expected %0d got %0d (pwr_e=%b)", cyc, exp_ex, $signed(R), pwr_e);
          end
          for (k = 0; k < 4; k = k + 1)
            if (Rpar[k] !== ^R[4*k +: 4]) begin nerr = nerr + 1; $display("cycle %0d: Rpar[%0d] wrong", cyc, k); end
        end
        if (error_mux !== 4'd0) begin nerr = nerr + 1; $display("cycle %0d: error_mux=%b", cyc, error_mux); end
      end
    end
    $display("RESULT MODE=%0d PIPE=%0d LW=%0d ERR_AT=%0d ERR_N=%0d ERR_GAP=%0d: errors=%0d zeroed=%0d repaired=%0d fault=%b pwr_e=%b pwr_p=%b",
             MODE, PIPE, LW, ERR_AT, ERR_N, ERR_GAP, nerr, nzero, nrep, fault, pwr_e, pwr_p);
    $finish;
  end
endmodule
