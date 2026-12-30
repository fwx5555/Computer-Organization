`timescale 10 ns / 1 ns

`define DATA_WIDTH 32

module alu(
	input  [`DATA_WIDTH - 1:0]  A,
	input  [`DATA_WIDTH - 1:0]  B,
	input  [              2:0]  ALUop,
	output                      Overflow,
	output                      CarryOut,
	output                      Zero,
	output [`DATA_WIDTH - 1:0]  Result
);
	
	wire cin;
	wire [`DATA_WIDTH - 1:0] B_in;
	wire [`DATA_WIDTH:0] add_result; 
	wire [`DATA_WIDTH - 1:0] sum;
	wire cout;


	assign cin = (ALUop == 3'b110) | (ALUop == 3'b111);
	assign B_in = cin ? ~B : B;

// 加法器
	assign add_result = {1'b0, A} + {1'b0, B_in} + cin;
	assign sum = add_result[`DATA_WIDTH - 1:0];
	assign cout = add_result[`DATA_WIDTH];
	assign{cout,sum}=add_result;
	assign Overflow = (A[`DATA_WIDTH - 1] == B_in[`DATA_WIDTH - 1]) & (sum[`DATA_WIDTH - 1] != A[`DATA_WIDTH - 1]);
	assign CarryOut = (ALUop == 3'b010) ? cout : 
                  ((ALUop == 3'b110) | (ALUop == 3'b111)) ? ~cout : 
                  1'b0;

	assign Result = (ALUop == 3'b000) ? (A & B) :          
                (ALUop == 3'b001) ? (A | B) :          
                ((ALUop == 3'b010) | (ALUop == 3'b110)) ? sum : 
                (ALUop == 3'b111) ? {31'b0, (sum[`DATA_WIDTH - 1] ^ Overflow)} : 
                32'b0; 

	assign Zero = ~|Result;

endmodule
