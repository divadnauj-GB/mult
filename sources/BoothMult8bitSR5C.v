// BoothMult8bitSR5C: HyReMul SR5 with the power-gating controller of the paper. The operating mode is
// fixed at design time (parameter MODE), so each mode is its own netlist:
//
//   MODE 1  M1, every-cycle repair: both domains always on, the error flag selects the Pow2 product.
//           No controller and no clamps.
//   MODE 2  M2, switch-over: only the exact domain E is on. The first flagged product sets the
//           fault flip-flop FF0, which powers up the Pow2 domain P; LW flip-flops later P is ready,
//           every product comes from P and E is switched off.
//   MODE 3  M3, lazy spare: as M2 until P is ready, then both domains stay on and the error flag
//           selects the Pow2 product, as in M1.
//
// Detection circuit (M2, M3): FF0 <= FF0 | error (a fault is confirmed by its first flagged product,
// alpha-count threshold T = 1), followed by a chain of LW flip-flops (LW = 1: FF0 and FF1).
//   pwr_p = FF0          header switch of P: on from the cycle after the first flagged product
//   ready = FF<LW>       P has woken up: the select changes over (M2) or follows the flag (M3)
//   pwr_e = ~ready       (M2 only) E is switched off once P delivers the products
//
// Zeroing (R = 0, zero = 1):
//   - a flagged product while P cannot repair it (M2/M3 until ready). Unflagged products of the
//     faulty exact datapath are still correct, because the check is fault-secure, so they pass;
//   - a product whose multiplexer check fails in a group of ZMASK (4'b1100: bits 8-15).
//
// Rpar carries the parity each group of R must have (0 for a dropped product), so that the stages
// after the check (zero gates, the DPU pipeline register) are checked where the product is used.
//
// PIPE  0  one cycle: datapaths, checker, multiplexer, check and zeroing are combinational.
//       1  register between the multiplexer and its check: the product, its expected group
//          parities, the error flag and the zero decision (22 flip-flops). The check and the zero
//          gates run in the next cycle on the registered product, so they leave the critical path
//          and the check also covers the register. This is the register that a DPU places before
//          its adder tree anyway, plus 6 flip-flops.
//       2  register before the multiplexer: both products, the group parities and the error flag
//          (37 flip-flops); the checker leaves the critical path, one more cycle of latency.
// LW    wake-up cycles of the Pow2 domain, 1 to 3.
// pwr_e / pwr_p drive the header switches; nothing is gated in this netlist, so the power of a
// switched-off domain is taken as a fraction of its leakage in the power model (Eq. 9).
//
// Uses HyReMulExact, Pow2Mult, MuxSel and GroupCheck from BoothMult8bitSR5.v (analyze both files).
module BoothMult8bitSRC #(
    parameter integer N    = 8,
    parameter integer G    = 4,
    parameter integer MODE = 2,
    parameter integer PIPE = 1,
    parameter integer LW   = 1,
    parameter [2*N/G-1:0] ZMASK = 4'b1100
) (
    clk,
    rst_n,
    A,
    B,
    R,
    Rpar,
    error,
    error_mux,
    zero,
    fault,
    pwr_e,
    pwr_p
);
  localparam integer NG = 2 * N / G;
  input clk;
  input rst_n;
  input [N-1:0] A;
  input [N-1:0] B;
  output [2*N-1:0] R;
  output [NG-1:0] Rpar;
  output error;                // checker flag of the product delivered in this cycle
  output [NG-1:0] error_mux;   // multiplexer check, one flag per group
  output zero;                 // the product was dropped
  output fault;                // a fault has been detected (FF0; 0 in M1)
  output pwr_e;
  output pwr_p;

  // ---------------------------------------------------------------- datapaths and clamps
  wire [2*N-1:0] Exact_c, Pow2_c, Exact_k, Pow2_k;
  wire [NG-1:0] Par_c, Par_k;
  wire err_c, err_k;
  wire clamp_e, clamp_p;

  HyReMulExact #(
      .N(N),
      .G(G)
  ) ExactDP (
      .A(A),
      .B(B),
      .Exact(Exact_c),
      .error(err_c),
      .ResParG(Par_c)
  );

  Pow2Mult #(
      .N(N)
  ) Pow2Mult (
      .A(A),
      .B(B),
      .R(Pow2_c)
  );

  // outputs of a switched-off domain are forced to 0 (isolation cells in a power-intent flow):
  // E only in M2, P in M2 and M3
  generate
    if (MODE == 2) begin : clamp_e_g
      DomainClamp #(
          .W(2 * N + NG + 1)
      ) ClampE (
          .X({Exact_c, Par_c, err_c}),
          .clamp(clamp_e),
          .Y({Exact_k, Par_k, err_k})
      );
    end else begin : clamp_e_g
      assign {Exact_k, Par_k, err_k} = {Exact_c, Par_c, err_c};
    end
    if (MODE == 2 || MODE == 3) begin : clamp_p_g
      DomainClamp #(
          .W(2 * N)
      ) ClampP (
          .X(Pow2_c),
          .clamp(clamp_p),
          .Y(Pow2_k)
      );
    end else begin : clamp_p_g
      assign Pow2_k = Pow2_c;
    end
  endgenerate

  // ---------------------------------------------------------------- PIPE = 2: register before the multiplexer
  wire [2*N-1:0] Exact_s, Pow2_s;
  wire [NG-1:0] Par_s;
  wire err_s;
  generate
    if (PIPE == 2) begin : stage_in
      reg [2*N-1:0] ex_q, p2_q;
      reg [NG-1:0] par_q;
      reg err_q;
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
          ex_q <= 0;
          p2_q <= 0;
          par_q <= 0;
          err_q <= 1'b0;
        end else begin
          ex_q <= Exact_k;
          p2_q <= Pow2_k;
          par_q <= Par_k;
          err_q <= err_k;
        end
      assign Exact_s = ex_q;
      assign Pow2_s = p2_q;
      assign Par_s = par_q;
      assign err_s = err_q;
    end else begin : stage_in
      assign Exact_s = Exact_k;
      assign Pow2_s = Pow2_k;
      assign Par_s = Par_k;
      assign err_s = err_k;
    end
  endgenerate

  // ---------------------------------------------------------------- detection circuit, select, check
  wire follow, force_p, zero_ctrl;
  HyReMulCtrl #(
      .MODE(MODE),
      .LW(LW),
      .EARLYP(PIPE == 2)
  ) Ctrl (
      .clk(clk),
      .rst_n(rst_n),
      .err(err_s),
      .follow(follow),
      .force_p(force_p),
      .zero(zero_ctrl),
      .clamp_e(clamp_e),
      .clamp_p(clamp_p),
      .pwr_e(pwr_e),
      .pwr_p(pwr_p),
      .fault(fault)
  );

  // word-level select: a fault here switches the whole product between exact and Pow2
  wire sel = force_p | (follow & err_s);

  wire [2*N-1:0] Y;
  wire [NG-1:0] Ps;
  MuxSel #(
      .N(2 * N),
      .G(G)
  ) MuxSel (
      .A (Exact_s),
      .B (Pow2_s),
      .S (sel),
      .PA(Par_s),
      .Y (Y),
      .Ps(Ps)
  );

  // ---------------------------------------------------------------- PIPE = 1: register between the multiplexer and its check
  wire [2*N-1:0] Y_o;
  wire [NG-1:0] Ps_o, Em_o;
  wire err_o, zc_o;
  generate
    if (PIPE == 1) begin : stage_out
      reg [2*N-1:0] y_q;
      reg [NG-1:0] ps_q;
      reg err_q, zc_q;
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
          y_q <= 0;
          ps_q <= 0;
          err_q <= 1'b0;
          zc_q <= 1'b0;
        end else begin
          y_q <= Y;
          ps_q <= Ps;
          err_q <= err_s;
          zc_q <= zero_ctrl;
        end
      assign Y_o = y_q;
      assign Ps_o = ps_q;
      assign err_o = err_q;
      assign zc_o = zc_q;
    end else begin : stage_out
      assign Y_o = Y;
      assign Ps_o = Ps;
      assign err_o = err_s;
      assign zc_o = zero_ctrl;
    end
  endgenerate

  // the check runs on the registered product when PIPE = 1, so it also covers the register
  GroupCheck #(
      .N(2 * N),
      .G(G)
  ) GroupCheck (
      .Y (Y_o),
      .Ps(Ps_o),
      .Em(Em_o)
  );

  assign zero = zc_o | (|(Em_o & ZMASK));
  assign error = err_o;
  assign error_mux = Em_o;

  ZeroGate #(
      .N (2 * N),
      .NG(NG)
  ) ZeroGate (
      .Y(Y_o),
      .P(Ps_o),
      .zero(zero),
      .R(R),
      .Rpar(Rpar)
  );

endmodule


// Detection circuit and mode logic. M1: no flip-flops. M2/M3: FF0 (sticky fault flag) and a chain of
// LW flip-flops that delays it by the wake-up time of the Pow2 domain.
module HyReMulCtrl #(
    parameter integer MODE   = 2,
    parameter integer LW     = 1,
    parameter integer EARLYP = 0   // 1 when a register sits between the clamps and the multiplexer
) (
    clk,
    rst_n,
    err,
    follow,
    force_p,
    zero,
    clamp_e,
    clamp_p,
    pwr_e,
    pwr_p,
    fault
);
  input clk;
  input rst_n;
  input err;
  output follow;    // select follows the error flag (M1, and M3 once P is ready)
  output force_p;   // select the Pow2 product (M2 once P is ready)
  output zero;      // drop the product
  output clamp_e;
  output clamp_p;
  output pwr_e;
  output pwr_p;
  output fault;

  generate
    if (MODE == 2 || MODE == 3) begin : det
      reg ff0;
      reg [LW-1:0] wk;    // wk[LW-1] = ready
      always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
          ff0 <= 1'b0;
          wk  <= 0;
        end else begin
          ff0 <= ff0 | err;
          wk  <= {wk, ff0};
        end
      wire ready = wk[LW-1];
      // flip-flop before ready: with a register before the multiplexer, P's clamp opens one
      // cycle earlier so that the first product selected after the switch is already the Pow2 one
      wire prev = (LW == 1) ? ff0 : wk[(LW>1) ? LW-2 : 0];
      assign fault   = ff0;
      assign pwr_p   = ff0;
      assign clamp_p = ~ready & ~((EARLYP != 0) & prev);
      assign zero    = ~ready & err;
      if (MODE == 2) begin : m2
        assign pwr_e   = ~ready;
        assign clamp_e = ready;
        assign force_p = ready;
        assign follow  = 1'b0;
      end else begin : m3
        assign pwr_e   = 1'b1;
        assign clamp_e = 1'b0;
        assign force_p = 1'b0;
        assign follow  = ready;
      end
    end else begin : det
      assign fault   = 1'b0;
      assign pwr_p   = 1'b1;
      assign pwr_e   = 1'b1;
      assign clamp_p = 1'b0;
      assign clamp_e = 1'b0;
      assign zero    = 1'b0;
      assign force_p = 1'b0;
      assign follow  = 1'b1;
    end
  endgenerate

endmodule


module DomainClamp #(
    parameter integer W = 16
) (
    X,
    clamp,
    Y
);
  input [W-1:0] X;
  input clamp;
  output [W-1:0] Y;
  assign Y = X & {W{~clamp}};
endmodule


module ZeroGate #(
    parameter integer N  = 16,
    parameter integer NG = 4
) (
    Y,
    P,
    zero,
    R,
    Rpar
);
  input [N-1:0] Y;
  input [NG-1:0] P;
  input zero;
  output [N-1:0] R;
  output [NG-1:0] Rpar;
  assign R    = Y & {N{~zero}};
  assign Rpar = P & {NG{~zero}};
endmodule
