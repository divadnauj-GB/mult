// Registered baselines for the TCU-level power comparison of the operating modes: the unprotected multiplier
// and TMR, each followed by the 16-bit product register that every multiplier of a TCU drives. HyReMul's
// registered counterpart is BoothMult8bitSRC (PIPE = 1), whose stage register holds the product and 6 check bits
// (4 group parities, error, zero), so those 6 flip-flops count as HyReMul's own overhead.
// The register is written like the stage register of BoothMult8bitSRC (asynchronous active-low reset).

module BoothMult8bitR (clk, rst_n, A, B, R);
  input clk, rst_n;
  input [7:0] A, B;
  output [15:0] R;
  wire [15:0] P;
  reg [15:0] r_q;

  BoothMult8bit Mult (.A(A), .B(B), .P(P));

  always @(posedge clk or negedge rst_n)
    if (!rst_n) r_q <= 16'd0;
    else r_q <= P;

  assign R = r_q;
endmodule

module BoothMult8bitTMRR (clk, rst_n, A, B, R);
  input clk, rst_n;
  input [7:0] A, B;
  output [15:0] R;
  wire [15:0] P;
  reg [15:0] r_q;

  BoothMult8bitTMR TMR (.A(A), .B(B), .P(P));

  always @(posedge clk or negedge rst_n)
    if (!rst_n) r_q <= 16'd0;
    else r_q <= P;

  assign R = r_q;
endmodule
