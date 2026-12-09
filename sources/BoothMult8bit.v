module BoothMult8bit(A,B,P);
  input [7:0] A;
  input [7:0] B;
  output [15:0] P;

  wire [3:0] smi;
  wire [3:0] s2mi;
  wire [3:0] add1i;
  wire [9:0] PPj [0:3];
  wire [8:0]  PParray   [0:3];
  wire [8:0]  PPSarray  [0:3];
  wire [8:0]  PPCarray  [0:3];
  wire [15:0] FinalResult;


  wire c1;
  wire c2;
  wire c3;

  genvar enc_i;
  generate
    for(enc_i=0;enc_i<4;enc_i=enc_i+1)
    begin : enc
      if(enc_i==0)
      begin: first
        BoothEncoderCell BEC (
                           .Y({B[1:0],1'b0}),
                           .out({smi[enc_i], s2mi[enc_i], add1i[enc_i]})
                         );
      end
      else
      begin: others
        BoothEncoderCell BEC (
                           .Y(B[2*enc_i+1:2*enc_i-1]),
                           .out({smi[enc_i], s2mi[enc_i], add1i[enc_i]})
                         );
      end
    end
  endgenerate


  genvar pp_i;
  generate
    for(pp_i=0;pp_i<4;pp_i=pp_i+1)
    begin : PP_internal
      BoothPP BPP (
                .X(A),
                .smi(smi[pp_i]),
                .s2mi(s2mi[pp_i]),
                .add1i(add1i[pp_i]),
                .PPO(PPj[pp_i])
              );
    end
  endgenerate


  genvar pp_gen;
  generate
    for (pp_gen = 0; pp_gen < 4; pp_gen = pp_gen + 1)
    begin: pp
      if (pp_gen == 0)
      begin : first
        assign PParray[pp_gen] = {PPj[pp_gen][8+1], PPj[pp_gen][8+1], PPj[pp_gen][8:2]};
      end
      else
      begin : others
        assign PParray[pp_gen] = PPj[pp_gen][8:0];
      end
    end
  endgenerate


  CSAha #(
          .N(9)
        ) CSA (
          .X (PParray[0]),
          .Y (PParray[1]),
          .S (PPSarray[0]),
          .C (PPCarray[0])
        );

  assign c1 = PPj[0][9] ^ PPj[1][9];

  CSAfa #(
          .N(9)
        ) CSA1 (
          .X (PParray[2]),
          .Y ({PPSarray[0][8], PPSarray[0][8], PPSarray[0][8:2]}),
          .Ci({PPCarray[0][8], PPCarray[0][8:1]}),
          .S (PPSarray[1]),
          .C (PPCarray[1])
        );

  assign c2 = ^({PPj[2][8+1], c1, PPCarray[0][8]});

  CSAfa #(
          .N(9)
        ) CSA2 (
          .X (PParray[3]),
          .Y ({PPSarray[1][8], PPSarray[1][8], PPSarray[1][8:2]}),
          .Ci({PPCarray[1][8], PPCarray[1][8:1]}),
          .S (PPSarray[2]),
          .C (PPCarray[2])
        );

  assign c3 = ^({PPj[3][8+1], c2, PPCarray[1][8]});

  CPAfa #(
          .N(16)
        ) CPA (
          .X({c3, PPSarray[2], PPSarray[1][1:0], PPSarray[0][1:0], PPj[0][1:0]}),
          .Y({
               PPCarray[2], add1i[3], PPCarray[1][0], add1i[2], PPCarray[0][0], add1i[1], 1'b0, add1i[0]
             }),
          .S(FinalResult)
        );

  assign P = FinalResult;

endmodule


module CSAha #(
    parameter integer N = 8
  ) (
    X,
    Y,
    S,
    C
  );
  input [N-1:0] X;
  input [N-1:0] Y;
  output [N-1:0] S;
  output [N-1:0] C;

  wire [N-1:0] Sv;
  wire [N-1:0] Cv;

  genvar adder_i;
  generate
    for (adder_i = 0; adder_i < N; adder_i = adder_i + 1)
    begin: genadder
      HA HA (
           .a(X[adder_i]),
           .b(Y[adder_i]),
           .sum(Sv[adder_i]),
           .cout(Cv[adder_i])
         );
    end
  endgenerate

  assign S  = Sv;
  assign C  = Cv;

endmodule


module CSAfa #(
    parameter integer N = 8
  ) (
    X,
    Y,
    Ci,
    S,
    C
  );
  input [N-1:0] X;
  input [N-1:0] Y;
  input [N-1:0] Ci;
  output [N-1:0] S;
  output [N-1:0] C;

  wire [N-1:0] Sv;
  wire [N-1:0] Cv;

  genvar adder_i;
  generate
    for (adder_i = 0; adder_i < N; adder_i = adder_i + 1)
    begin: genadder
      FA FA (
           .a(X[adder_i]),
           .b(Y[adder_i]),
           .cin(Ci[adder_i]),
           .sum(Sv[adder_i]),
           .cout(Cv[adder_i])
         );
    end
  endgenerate

  assign S  = Sv;
  assign C  = Cv;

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
  output [N-1:0] S;


  wire [N-1:0] Sv;
  wire [N-1:0] Cv;

  genvar adder_id;
  generate
    for (adder_id = 0; adder_id < N; adder_id = adder_id + 1)
    begin: genadder
      if (adder_id == 0)
      begin : first
        HA HA (
             .a(X[adder_id]),
             .b(Y[adder_id]),
             .sum(Sv[adder_id]),
             .cout(Cv[adder_id])
           );
      end
      else if (adder_id == 1)
      begin : second
        HA HA (
             .a(X[adder_id]),
             .b(Cv[adder_id-1]),
             .sum(Sv[adder_id]),
             .cout(Cv[adder_id])
           );
      end
      else
      begin : others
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

  assign S  = Sv;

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
  output [N+1:0] PPO;


  wire [N+1:0] PP_internal;

  genvar j;
  generate
    for (j = 0; j < N; j = j + 1)
    begin: gendec
      if (j == 0)
      begin : first
        BoothDecoderFSCell DEC (
                             .xj(X[j]),
                             .xj_1(1'b0),
                             .smi(smi),
                             .s2mi(s2mi),
                             .add1i(add1i),
                             .out(PP_internal[j])
                           );
      end
      else
      begin : others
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

  wire xor1;
  wire and1;
  wire and11;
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

  nor2 unor1 (
         .A(and1),
         .B(and11),
         .C(nor1)
       );

  not1 unot1 (
         .A(nor1),
         .B(cout)
       );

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
