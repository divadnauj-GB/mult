module BoothMult8bitTMR(A,
                          B,
                          P);
  input [7:0] A;
  input [7:0] B;
  output [15:0] P;


  wire [15:0] P0, P1, P2;

  BoothMult8bit BoothMult8bit_0 (
                  .A(A),
                  .B(B),
                  .P(P0)
                );

  BoothMult8bit BoothMult8bit_1 (
                  .A(A),
                  .B(B),
                  .P(P1)
                );
  BoothMult8bit BoothMult8bit_2 (
                  .A(A),
                  .B(B),
                  .P(P2)
                );

  TMR_voter #(.N(16)) TMR_voter_0 (
              .P0(P0),
              .P1(P1),
              .P2(P2),
              .P(P)
            );
endmodule



module TMR_voter #(parameter integer N=8) (
    input [N-1:0] P0,
    input [N-1:0] P1,
    input [N-1:0] P2,
    output [N-1:0] P
  );
  genvar i;
  generate
    for (i = 0; i < N; i = i + 1)
    begin : voter
      TMR_voter_1bit voter_inst (
                       .Input_TMR_1_p(P0[i]),
                       .Input_TMR_2_p(P1[i]),
                       .Input_TMR_3_p(P2[i]),
                       .Output_TMR_3_p(P[i])
                     );
    end
  endgenerate
endmodule



module TMR_voter_1bit(
    Input_TMR_1_p,
    Input_TMR_2_p,
    Input_TMR_3_p,
    Output_TMR_3_p
  );
  input Input_TMR_1_p, Input_TMR_2_p, Input_TMR_3_p;
  output Output_TMR_3_p;
  //assign Output_TMR_3_p = ~(~(Input_TMR_1_p & Input_TMR_2_p) & ~(Input_TMR_2_p & Input_TMR_3_p) & ~(Input_TMR_1_p & Input_TMR_3_p));
  wire cmb_0, cmb_1, cmb_2, cmb_3;
  
  nand2 nand2_0 (
    .A(Input_TMR_1_p),
    .B(Input_TMR_2_p),
    .C(cmb_0)
  );

  nand2 nand2_1 (
    .A(Input_TMR_2_p),
    .B(Input_TMR_3_p),
    .C(cmb_1)
  );

  nand2 nand2_2 (
    .A(Input_TMR_1_p),
    .B(Input_TMR_3_p),
    .C(cmb_2)
  );

  and2 and2_0 (
    .A(cmb_0),
    .B(cmb_1),
    .C(cmb_3)
  );

  nand2 nand2_3 (
    .A(cmb_3),
    .B(cmb_2),
    .C(Output_TMR_3_p)
  );

endmodule





/*
 
----------------------------------------------------------------------------
-- Company:         	Politecnico di Torino
-- Engineer:          	Josie E. Rodriguez Condia
--
-- Create Date:     		23/10/2022
-- Module Name:   			Floating point multiplier (Ripple Carry)
-- Project Name:   			Open TCU
-- Target Devices:		
-- Tool versions:    		ModelSim
-- Description:
--
----------------------------------------------------------------------------
-- Revisions:
--  REV:        Date:          			Description:
--  1.0.a       	23/10/2022      	 	Created Top level file
----------------------------------------------------------------------------
 
 
Library IEEE;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
 
entity voter_TMR_1 is
	port(
		Input_TMR_1_p		 	:	in  std_logic;
		Input_TMR_2_p 			:	in  std_logic;
		Input_TMR_3_p 			:	in  std_logic;
		Output_TMR_3_p			:	out std_logic
		);
	end voter_TMR_1;
 
architecture ar of voter_TMR_1 is
 
begin
 
	Output_TMR_3_p <= not(not(Input_TMR_1_p and Input_TMR_2_p) and not(Input_TMR_2_p and Input_TMR_3_p) and not(Input_TMR_1_p and Input_TMR_3_p));
 
end ar;
 
*/

