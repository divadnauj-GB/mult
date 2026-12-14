// Exhaustive check of the M1 top BoothMult8bitSR (SR5): R == A*B, error == 0, error_mux == 0.
`timescale 1ns/1ps
module tb_SR_exh;
  reg [7:0] A, B;
  wire [15:0] R;
  wire error;
  wire [3:0] error_mux;
  integer i, j, nerr;
  BoothMult8bitSR dut (.rst_n(1'b1), .clk(1'b0), .A(A), .B(B), .R(R), .error(error), .error_mux(error_mux));
  initial begin
    nerr = 0;
    for (i = 0; i < 256; i = i + 1)
      for (j = 0; j < 256; j = j + 1) begin
        A = i; B = j; #1;
        if ($signed(R) !== $signed(A) * $signed(B) || error !== 1'b0 || error_mux !== 4'd0) begin
          nerr = nerr + 1;
          if (nerr < 5) $display("A=%0d B=%0d R=%0d error=%b error_mux=%b", $signed(A), $signed(B), $signed(R), error, error_mux);
        end
      end
    $display("RESULT exhaustive M1 top: %0d mismatches over 65536 pairs", nerr);
    $finish;
  end
endmodule
