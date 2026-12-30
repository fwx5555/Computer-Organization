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


	// 增加了对 011 (SLTU) 的减法支持
        assign cin = (ALUop == 3'b110) | (ALUop == 3'b111) | (ALUop == 3'b011);
	assign B_in = cin ? ~B : B;

// 加法器
	assign add_result = {1'b0, A} + {1'b0, B_in} + cin;
	assign sum = add_result[`DATA_WIDTH - 1:0];
	assign cout = add_result[`DATA_WIDTH];
	
	assign Overflow = (A[`DATA_WIDTH - 1] == B_in[`DATA_WIDTH - 1]) & (sum[`DATA_WIDTH - 1] != A[`DATA_WIDTH - 1]);
	
	// 增加了对 011 (SLTU) 的减法支持
	assign CarryOut = (ALUop == 3'b010) ? cout : 
                  ((ALUop == 3'b110) | (ALUop == 3'b111) | (ALUop == 3'b011)) ? ~cout : 
                  1'b0;

	assign Result = (ALUop == 3'b000) ? (A & B) :     //AND      
                (ALUop == 3'b001) ? (A | B) :          //OR
                (ALUop == 3'b100) ? (A ^ B) :           // 新增：XOR 位异或
                (ALUop == 3'b101) ? ~(A | B) :          // 新增：NOR 位或非
                ((ALUop == 3'b010) | (ALUop == 3'b110)) ? sum : // ADD ，SUB
                (ALUop == 3'b111) ? {31'b0, (sum[`DATA_WIDTH - 1] ^ Overflow)} : // SLT 有符号比较
                (ALUop == 3'b011) ? {31'b0, ~cout} :    // 新增：SLTU 无符号比较
                32'b0;

	assign Zero = ~|Result;

endmodule
