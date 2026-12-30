`timescale 10 ns / 1 ns

`define DATA_WIDTH 32

module shifter (
	input  [`DATA_WIDTH - 1:0] A,
	input  [              4:0] B,
	input  [              1:0] Shiftop,
	output [`DATA_WIDTH - 1:0] Result
);
	//assign Result = (Shiftop == 2'b00) ? (A << B) :             // 逻辑左移 (SLL/SLLV)
                    //(Shiftop == 2'b10) ? (A >> B) :             // 逻辑右移 (SRL/SRLV)
                   // (Shiftop == 2'b11) ? ($signed(A) >>> B) :   // 算术右移 (SRA/SRAV)
                   // 32'b0;  

	  wire [31:0] r1;
	assign r1 = $signed(A) >>> B;
	assign Result = ~Shiftop[1] ? (A<<B) : 
	                Shiftop[0] ? r1 : (A>>B);   	                                      
	
endmodule
