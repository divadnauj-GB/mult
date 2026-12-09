module BoothMult8bitSR #(
    parameter integer N = 8
) (
    A,
    B,
    R,
    error
);
  input [N-1:0] A;
  input [N-1:0] B;
  output [2*N-1:0] R;
  output error;

  wire [N/2-1:0] Smi;
  wire [N/2-1:0] S2mi;
  wire [N/2-1:0] Smdi;
  wire [N/2-1:0] S2mdi;
  wire [N/2-1:0] Add1i;
  wire [N/2-1:0] Add1di;
  wire [N+2-1:0] PPj[0:N/2-1];

  wire Pa;
  wire Pb;

  /*wire declaration of adder tree*/
  wire [N:0]  PParray   [0:N/2-1];
  wire [N:0]  PPSarray  [0:N/2-1];
  wire [N:0]  PPCarray  [0:N/2-1];
  wire [N:0]  PPCarrayn [0:N/2-1];
  wire [N/2-1:0]  ParityC;

  wire [2*N-1:0] CPAcarry;
  wire [2*N-1:0] CPACarryn;

  wire c1;
  wire c2;
  wire c3;
  wire PC;
  wire Ppp0;
  wire Ppp1;
  wire Ppp2;
  wire Ppp3;
  wire Ppart;
  wire PS2mi;
  wire PSmi;
  wire PS2mdi;
  wire PSmdi;
  wire PAdd1i;
  wire PAdd1di;
  wire Pr;
  wire ResPar;
  wire Pac;
  wire Pbc;
  wire [2*N-1:0] FinalResult;
  wire [2*N-1:0] Pow2MultInst;


  genvar enc_i;
  generate
    for (enc_i = 0; enc_i < N / 2; enc_i = enc_i + 1) begin : enc
      if (enc_i == 0) begin : first
        BoothEncoderFSCell ENC0 (
            .Y  ({B[1:0], 1'b0}),
            .out({Smdi[enc_i], S2mdi[enc_i], Add1di[enc_i], Smi[enc_i], S2mi[enc_i], Add1i[enc_i]})
        );
      end else begin : others
        BoothEncoderFSCell ENC0 (
            .Y  (B[2*enc_i+1:2*enc_i-1]),
            .out({Smdi[enc_i], S2mdi[enc_i], Add1di[enc_i], Smi[enc_i], S2mi[enc_i], Add1i[enc_i]})
        );
      end
    end
  endgenerate


  assign Pa = ^A;
  //assign Pb = ^B;

  genvar pp_i;
  generate
    for (pp_i = 0; pp_i < N / 2; pp_i = pp_i + 1) begin : PP_internal
      BoothPPFS #(
          .N(N)
      ) PP (
          .X(A),
          .smi(Smi[pp_i]),
          .s2mi(S2mi[pp_i]),
          .add1i(Add1i[pp_i]),
          .PPO(PPj[pp_i])
      );
    end
  endgenerate

  /*Adder tree generation*/

  genvar pp_gen;
  generate
    for (pp_gen = 0; pp_gen < N / 2; pp_gen = pp_gen + 1) begin : pp
      if (pp_gen == 0) begin : first
        assign PParray[pp_gen] = {PPj[pp_gen][N+1], PPj[pp_gen][N+1], PPj[pp_gen][N:2]};
      end else begin : others
        assign PParray[pp_gen] = PPj[pp_gen][N:0];
      end
    end
  endgenerate


  CSAhaFS #(
      .N(N + 1)
  ) CSA (
      .X (PParray[0]),
      .Y (PParray[1]),
      .S (PPSarray[0]),
      .C (PPCarray[0]),
      .Cn(PPCarrayn[0])
  );

  assign c1 = PPj[0][N+1] ^ PPj[1][N+1];

  CSAfaFS #(
      .N(N + 1)
  ) CSA1 (
      .X (PParray[2]),
      .Y ({PPSarray[0][N], PPSarray[0][N], PPSarray[0][N:2]}),
      .Ci({PPCarray[0][N], PPCarray[0][N:1]}),
      .S (PPSarray[1]),
      .C (PPCarray[1]),
      .Cn(PPCarrayn[1])
  );

  assign c2 = ^({PPj[2][N+1], c1, PPCarray[0][N]});

  CSAfaFS #(
      .N(N + 1)
  ) CSA2 (
      .X (PParray[3]),
      .Y ({PPSarray[1][N], PPSarray[1][N], PPSarray[1][N:2]}),
      .Ci({PPCarray[1][N], PPCarray[1][N:1]}),
      .S (PPSarray[2]),
      .C (PPCarray[2]),
      .Cn(PPCarrayn[2])
  );

  assign c3 = ^({PPj[3][N+1], c2, PPCarray[1][N]});

  CPAfaFS #(
      .N(2 * N)
  ) CPA (
      .X({c3, PPSarray[2], PPSarray[1][1:0], PPSarray[0][1:0], PPj[0][1:0]}),
      .Y({
        PPCarray[2], Add1i[3], PPCarray[1][0], Add1i[2], PPCarray[0][0], Add1i[1], 1'b0, Add1i[0]
      }),
      .S(FinalResult),
      .C(CPAcarry),
      .Cn(CPACarryn)
  );

  assign ParityC[0] = ^(PPCarrayn[0]);
  assign ParityC[1] = ^(PPCarrayn[1]);
  assign ParityC[2] = ^(PPCarrayn[2]);
  assign ParityC[3] = ^(CPACarryn[2*N-2:0]);//^{CPACarryn[2*N-1], CPACarryn};
  assign PC = ^ParityC;


  PPparity PPparity0 (
      .An(A[N-1]),
      .Pa(Pa),
      .PAdd1(Add1i[0]),
      .PSm(Smi[0]),
      .PS2m(S2mi[0]),
      .Pout(Ppp0)
  );

  PPparity PPparity1 (
      .An(A[N-1]),
      .Pa(Pa),
      .PAdd1(Add1i[1]),
      .PSm(Smi[1]),
      .PS2m(S2mi[1]),
      .Pout(Ppp1)
  );

  PPparity PPparity2 (
      .An(A[N-1]),
      .Pa(Pa),
      .PAdd1(Add1i[2]),
      .PSm(Smi[2]),
      .PS2m(S2mi[2]),
      .Pout(Ppp2)
  );

  PPparity PPparity3 (
      .An(A[N-1]),
      .Pa(Pa),
      .PAdd1(Add1i[3]),
      .PSm(Smi[3]),
      .PS2m(S2mi[3]),
      .Pout(Ppp3)
  );

  assign Ppart = ^({Ppp0, Ppp1, Ppp2, Ppp3});//(((Ppp0 ^ Ppp1) ^ Ppp2) ^ Ppp3);


  assign PS2mi = ^((S2mi));
  assign PSmi = ^((Smi));
  assign PS2mdi = ^((S2mdi));
  assign PSmdi = ^((Smdi));
  assign PAdd1i = ^((Add1i));
  assign PAdd1di = ^((Add1di));


  assign Pr = (PC) ^ Ppart;

  assign ResPar = ^(FinalResult);

  //assign Pac = ^(A);
  assign Pbc = ^(B);

  assign error =  (Pr ^ ResPar) | (PAdd1di ^ PAdd1i) | (PSmdi ^ PSmi) | (PS2mdi^PS2mi) | ((PSmi^B[N-1]) ^ Pbc);

  Pow2Mult #(
      .N(N)
  ) Pow2Mult (
      .A(A),
      .B(B),
      .R(Pow2MultInst)
  );


  MuxSelfRepair #(
      .N(2 * N)
  ) MuxSelfRepair (
      .A(FinalResult),
      .B(Pow2MultInst),
      .S(error),
      .Y(R)
  );
 
  //assign R = error ?  Pow2MultInst :  FinalResult;


endmodule

module MuxSelfRepairCell (
    A,
    B,
    S,
    Y
);
  input A, B, S;
  output Y;
  wire mux;
  wire mux2;
  wire and1;
  wire not1;
  wire and2;
  wire xor1;
  wire xor2;
  wire and3;
  wire and4;


  //assign mux = (B & S) | (A & (~S));

  and2 uand1 (
      .A(B),
      .B(S),
      .C(and1)
  );

  not1 unot1 (
      .A(S),
      .B(not1)
  );

  and2 uand2 (
      .A(A),
      .B(not1),
      .C(and2)
  );

  or2 uor1 (
      .A(and1),
      .B(and2),
      .C(mux)
  );


  //assign mux2 = ((~S) & (A ^ mux)) | (S & (B ^ mux));

  xor2 uxor1 (
      .A(B),
      .B(mux),
      .C(xor1)
  );

  xor2 uxor2 (
      .A(A),
      .B(mux),
      .C(xor2)
  );

  and2 uand3 (
      .A(S),
      .B(xor1),
      .C(and3)
  );

  and2 uand4 (
      .A(not1),
      .B(xor2),
      .C(and4)
  );

  or2 uor2 (
      .A(and3),
      .B(and4),
      .C(mux2)
  );

  //assign Y = mux ^ mux2;

  xor2 uxor3 (
      .A(mux),
      .B(mux2),
      .C(Y)
  );


endmodule

module MuxSelfRepair #(
    parameter integer N = 8
) (
    A,
    B,
    S,
    Y
);
  input [N-1:0] A;
  input [N-1:0] B;
  input S;
  output [N-1:0] Y;

  genvar mux_i;
  generate
    for (mux_i = 0; mux_i < N; mux_i = mux_i + 1) begin : mux
      MuxSelfRepairCell MuxSelfRepairCell (
          .A(A[mux_i]),
          .B(B[mux_i]),
          .S(S),
          .Y(Y[mux_i])
      );
    end
  endgenerate
endmodule


module Pow2Mult #(
    parameter integer N = 8
) (
    A,
    B,
    R
);
  input [N-1:0] A;
  input [N-1:0] B;
  output [2*N-1:0] R;

  wire Pow2Add1i;
  wire Pow2Smi;
  wire Pow2S2mi;
  wire [1:0] Pow2Shift;
  wire [N:0] Pow2PP0;
  wire [N+2:0] Pow2CPAr;
  wire [N+2-1:0] Pow2CPArsum;

  BoothPow2EncoderFS BE (
      .Y(B),
      .Add1i(Pow2Add1i),
      .Smi(Pow2Smi),
      .S2mi(Pow2S2mi),
      .Shift(Pow2Shift)
  );

  BoothPP #(
      .N(N)
  ) PP (
      .X(A),
      .smi(Pow2Smi),
      .s2mi(Pow2S2mi),
      .add1i(Pow2Add1i),
      .PPO(Pow2PP0)
  );

  CPAfa #(
      .N(N + 2)
  ) CPA (
      .X({{{Pow2PP0[N]}}, Pow2PP0}),
      .Y({{(N + 1) {1'b0}}, Pow2Add1i}),
      .S(Pow2CPAr)
  );

  assign Pow2CPArsum = Pow2CPAr[N+1:0];

  assign R = {{(2 * N - (N + 2)) {Pow2CPArsum[N+1]}}, Pow2CPArsum} << {Pow2Shift,1'b0};

endmodule


module BoothPP #(
    parameter integer N = 8
) (
    X,
    smi,
    s2mi,
    add1i,
    PPO
);
  input [N-1:0] X;
  input smi;
  input s2mi;
  input add1i;
  output [N:0] PPO;


  wire [N:0] PP_internal;

  genvar j;
  generate
    for (j = 0; j < N; j = j + 1) begin : gendec
      if (j == 0) begin : first
        BoothDecoderFSCell DEC (
            .xj(X[j]),
            .xj_1(1'b0),
            .smi(smi),
            .s2mi(s2mi),
            .add1i(add1i),
            .out(PP_internal[j])
        );
      end else begin : others
        BoothDecoderFSCell DEC (
            .xj(X[j]),
            .xj_1(X[j-1]),
            .smi(smi),
            .s2mi(s2mi),
            .add1i(add1i),
            .out(PP_internal[j])
        );
      end
    end
  endgenerate


  BoothDecoderFSCell DECN (
      .xj(X[N-1]),
      .xj_1(X[N-1]),
      .smi(smi),
      .s2mi(s2mi),
      .add1i(add1i),
      .out(PP_internal[N])
  );

  assign PPO = PP_internal;

endmodule

module BoothPow2EncoderFS (
    Y,
    Add1i,
    Smi,
    S2mi,
    Shift
);
  input [7:0] Y;
  output Add1i;
  output Smi;
  output S2mi;
  output [1:0] Shift;

  wire [6:0] xorarr;
  wire [7:0] hsc;
  wire [6:0] abs;
  wire A;
  wire B;
  wire C;
  wire AB;
  wire branch2;
  wire branch1;
  wire Z;
  wire Zero;
  wire m128;
  wire gate1;

  genvar xorid;
  generate
    for (xorid = 0; xorid < 7; xorid = xorid + 1) begin : pow2xorvec
      assign xorarr[xorid] = Y[xorid] ^ Y[7];
    end
  endgenerate

  assign hsc[0] = Y[7];

  genvar haid;
  generate
    for (haid = 0; haid < 7; haid = haid + 1) begin : pow2havec
      HA HA (
          .a(xorarr[haid]),
          .b(hsc[haid]),
          .sum(abs[haid]),
          .cout(hsc[haid+1])
      );
    end
  endgenerate


  assign A = ~(abs[6] | abs[5]);
  assign B = ~(abs[4] | abs[3]);
  assign C = ~(abs[2] | abs[1]);

  assign AB = (A & B);

  assign branch2 = ((A & abs[4]) | abs[6]);
  assign branch1 = ((C & abs[0]) | abs[2]);

  assign Z = ((C & (~abs[0])) & AB);

  assign Zero = Z & (~(Y[7]));

  assign m128 = ~(Z & Y[7]);
  assign Smi = m128 & (branch2 | (branch1 & AB));
  assign S2mi = ~(Smi | Zero);
  assign Add1i = Y[7];

  assign gate1 = (Z | abs[6]);
  assign Shift[1] = (gate1 | (abs[5] | abs[4]));
  assign Shift[0] = (gate1 | ((abs[3] | abs[2]) & (~(abs[5] | abs[4]))));

endmodule

module BoothEncoderCell (
    Y,
    out
);
  input [2:0] Y;
  output [2:0] out;

  wire smi;
  wire s2mi;
  wire add1i;
  wire tmpsmi;
  wire xnor1;

  assign tmpsmi = Y[0] ^ Y[1];
  assign smi = tmpsmi;
  assign xnor1 = ~(Y[2] ^ Y[1]);
  assign s2mi = ~(xnor1 | tmpsmi);
  assign add1i = Y[2];

  assign out = {smi, s2mi, add1i};

endmodule


module BoothEncoderFSCell (
    Y,
    out
);
  input [2:0] Y;
  output [5:0] out;

  BoothEncoderCell ENC0 (
      .Y  (Y),
      .out(out[2:0])
  );

  BoothEncoderCell ENC1 (
      .Y  (Y),
      .out(out[5:3])
  );

endmodule

module BoothDecoderFSCell (
    xj,
    xj_1,
    smi,
    s2mi,
    add1i,
    out
);

  input xj;
  input xj_1;
  input smi;
  input s2mi;
  input add1i;
  output out;

  wire and1;
  wire and3;
  wire nor1;
  wire ppi;

  assign and1 = (xj & smi);
  assign and3 = (xj_1 & s2mi);
  assign nor1 = ~(and1 | and3);
  assign ppi  = ~(nor1 ^ add1i);
  assign out  = ppi;

endmodule



module BoothPPFS #(
    parameter integer N = 8
) (
    X,
    smi,
    s2mi,
    add1i,
    PPO
);
  input [N-1:0] X;
  input smi;
  input s2mi;
  input add1i;
  output [N+1:0] PPO;


  wire [N+1:0] PP_internal;

  genvar j;
  generate
    for (j = 0; j < N; j = j + 1) begin : gendecfs
      if (j == 0) begin : first
        BoothDecoderFSCell DEC (
            .xj(X[j]),
            .xj_1(1'b0),
            .smi(smi),
            .s2mi(s2mi),
            .add1i(add1i),
            .out(PP_internal[j])
        );
      end else begin : others
        BoothDecoderFSCell DEC (
            .xj(X[j]),
            .xj_1(X[j-1]),
            .smi(smi),
            .s2mi(s2mi),
            .add1i(add1i),
            .out(PP_internal[j])
        );
      end
    end
  endgenerate


  BoothDecoderFSCell DECN (
      .xj(X[N-1]),
      .xj_1(X[N-1]),
      .smi(smi),
      .s2mi(s2mi),
      .add1i(add1i),
      .out(PP_internal[N])
  );

  BoothDecoderFSCell DECN1 (
      .xj(X[N-1]),
      .xj_1(X[N-1]),
      .smi(smi),
      .s2mi(s2mi),
      .add1i(add1i),
      .out(PP_internal[N+1])
  );

  assign PPO = PP_internal;

endmodule

module HA (
    a,
    b,
    sum,
    cout
);
  input a;
  input b;
  output sum;
  output cout;
  assign sum  = (a ^ b);
  assign cout = (a & b);
endmodule

module FA (
    a,
    b,
    cin,
    sum,
    cout
);
  input a;
  input b;
  input cin;
  output sum;
  output cout;

  assign sum  = a ^ b ^ cin;
  assign cout = (a & b) | (b & cin) | (a & cin);

endmodule


module HAfs (
    a,
    b,
    sum,
    cout,
    coutn
);
  input a;
  input b;
  output sum;
  output cout;
  output coutn;

  xor2 uxor1 (
      .A(a),
      .B(b),
      .C(sum)
  );

  and2 uand1 (
      .A(a),
      .B(b),
      .C(cout)
  );

  nand2 unand1 (
      .A(a),
      .B(b),
      .C(coutn)
  );
endmodule

module FAfs (
    a,
    b,
    cin,
    sum,
    cout,
    coutn
);
  input a;
  input b;
  input cin;
  output sum;
  output cout;
  output coutn;
  wire xor1;
  wire and1;
  wire and11;
  wire and22;
  wire and33;
  wire nor1;

  xor2 uxor1 (
      .A(a),
      .B(b),
      .C(xor1)
  );

  xor2 uxor2 (
      .A(xor1),
      .B(cin),
      .C(sum)
  );

  and2 uand1 (
      .A(xor1),
      .B(cin),
      .C(and1)
  );

  and2 uand11 (
      .A(a),
      .B(b),
      .C(and11)
  );

  and2 uand22 (
      .A(xor1),
      .B(cin),
      .C(and22)
  );

  and2 uand33 (
      .A(a),
      .B(b),
      .C(and33)
  );

  or2 uor1 (
      .A(and1),
      .B(and11),
      .C(cout)
  );
/*
  nor2 unor1 (
      .A(and1),
      .B(and11),
      .C(nor1)
  );

  not1 unot1 (
      .A(nor1),
      .B(cout)
  );
*/
  nor2 unor2 (
      .A(and22),
      .B(and33),
      .C(coutn)
  );

endmodule

module CSAhaFS #(
    parameter integer N = 8
) (
    X,
    Y,
    S,
    C,
    Cn
);
  input [N-1:0] X;
  input [N-1:0] Y;
  output [N-1:0] S;
  output [N-1:0] C;
  output [N-1:0] Cn;

  wire [N-1:0] Sv;
  wire [N-1:0] Cv;
  wire [N-1:0] Cvn;

  genvar adder_i;
  generate
    for (adder_i = 0; adder_i < N; adder_i = adder_i + 1) begin :genadder
      HAfs HA (
          .a(X[adder_i]),
          .b(Y[adder_i]),
          .sum(Sv[adder_i]),
          .cout(Cv[adder_i]),
          .coutn(Cvn[adder_i])
      );
    end
  endgenerate

  assign S  = Sv;
  assign C  = Cv;
  assign Cn = Cvn;

endmodule


module CSAfaFS #(
    parameter integer N = 8
) (
    X,
    Y,
    Ci,
    S,
    C,
    Cn
);
  input [N-1:0] X;
  input [N-1:0] Y;
  input [N-1:0] Ci;
  output [N-1:0] S;
  output [N-1:0] C;
  output [N-1:0] Cn;

  wire [N-1:0] Sv;
  wire [N-1:0] Cv;
  wire [N-1:0] Cvn;

  genvar adder_i;
  generate
    for (adder_i = 0; adder_i < N; adder_i = adder_i + 1) begin : genadder
      FAfs FA (
          .a(X[adder_i]),
          .b(Y[adder_i]),
          .cin(Ci[adder_i]),
          .sum(Sv[adder_i]),
          .cout(Cv[adder_i]),
          .coutn(Cvn[adder_i])
      );
    end
  endgenerate

  assign S  = Sv;
  assign C  = Cv;
  assign Cn = Cvn;

endmodule

module CPAfa #(
    parameter integer N = 8
) (
    X,
    Y,
    S
);
  input [N-1:0] X;
  input [N-1:0] Y;
  output [N:0] S;


  wire [N-1:0] Sv;
  wire [N-1:0] Cv;

  genvar adder_id;
  generate
    for (adder_id = 0; adder_id < N; adder_id = adder_id + 1) begin : genadder
      if (adder_id == 0) begin : first
        HA HA (
            .a(X[adder_id]),
            .b(Y[adder_id]),
            .sum(Sv[adder_id]),
            .cout(Cv[adder_id])
        );
      end else if (adder_id == 1) begin : second
        HA HA (
            .a(X[adder_id]),
            .b(Cv[adder_id-1]),
            .sum(Sv[adder_id]),
            .cout(Cv[adder_id])
        );
      end else begin : others
        FA FA (
            .a(X[adder_id]),
            .b(Y[adder_id]),
            .cin(Cv[adder_id-1]),
            .sum(Sv[adder_id]),
            .cout(Cv[adder_id])
        );
      end
    end
  endgenerate

  assign S = {Cv[N-1], Sv};

endmodule

module CPAfaFS #(
    parameter integer N = 8
) (
    X,
    Y,
    S,
    C,
    Cn
);
  input [N-1:0] X;
  input [N-1:0] Y;
  output [N-1:0] S;
  output [N-1:0] C;
  output [N-1:0] Cn;


  wire [N-1:0] Sv;
  wire [N-1:0] Cv;
  wire [N-1:0] Cvn;

  genvar adder_id;
  generate
    for (adder_id = 0; adder_id < N; adder_id = adder_id + 1) begin : genadder
      if (adder_id == 0) begin : first
        HAfs HA (
            .a(X[adder_id]),
            .b(Y[adder_id]),
            .sum(Sv[adder_id]),
            .cout(Cv[adder_id]),
            .coutn(Cvn[adder_id])
        );
      end else if (adder_id == 1) begin : second
        HAfs HA (
            .a(X[adder_id]),
            .b(Cv[adder_id-1]),
            .sum(Sv[adder_id]),
            .cout(Cv[adder_id]),
            .coutn(Cvn[adder_id])
        );
      end else begin : others
        FAfs FA (
            .a(X[adder_id]),
            .b(Y[adder_id]),
            .cin(Cv[adder_id-1]),
            .sum(Sv[adder_id]),
            .cout(Cv[adder_id]),
            .coutn(Cvn[adder_id])
        );
      end
    end
  endgenerate

  assign S  = Sv;
  assign C  = Cv;
  assign Cn = Cvn;
endmodule


module PPparity (
    An,
    Pa,
    PAdd1,
    PSm,
    PS2m,
    Pout
);
  input An;
  input Pa;
  input PAdd1;
  input PSm;
  input PS2m;
  output Pout;

  wire a;
  wire b;
  wire c;
  wire d;

  assign a = Pa ^ An;
  assign b = a & PS2m;
  assign c = Pa & PSm;
  assign d = b | c;
  assign Pout = ((PAdd1) ^ d);
endmodule


module and2 (
    A,
    B,
    C
);
  input A, B;
  output C;
  assign C = A & B;
endmodule

module xor2 (
    A,
    B,
    C
);
  input A, B;
  output C;
  assign C = A ^ B;
endmodule

module or2 (
    A,
    B,
    C
);
  input A, B;
  output C;
  assign C = A | B;
endmodule

module nand2 (
    A,
    B,
    C
);
  input A, B;
  output C;
  assign C = ~(A & B);
endmodule

module nor2 (
    A,
    B,
    C
);
  input A, B;
  output C;
  assign C = ~(A | B);
endmodule

module not1 (
    A,
    B
);
  input A;
  output B;
  assign B = ~A;
endmodule

