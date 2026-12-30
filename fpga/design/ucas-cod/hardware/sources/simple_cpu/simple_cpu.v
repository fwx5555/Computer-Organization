    `timescale 10ns / 1ns

module simple_cpu(
	input             clk,
	input             rst,

	output [31:0]     PC,
	input  [31:0]     Instruction,

	output [31:0]     Address,
	output            MemWrite,
	output [31:0]     Write_data,
	output [ 3:0]     Write_strb,

	input  [31:0]     Read_data,
	output            MemRead
);

	// THESE THREE SIGNALS ARE USED IN OUR TESTBENCH
	// PLEASE DO NOT MODIFY SIGNAL NAMES
	// AND PLEASE USE THEM TO CONNECT PORTS
	// OF YOUR INSTANTIATION OF THE REGISTER FILE MODULE
	wire			RF_wen;
	wire [4:0]		RF_waddr;
	wire [31:0]		RF_wdata;


        //PC更新

        reg [31:0] pc_reg;
        assign PC = pc_reg;
        
        wire [31:0] next_PC;

        always @(posedge clk) begin
            if (rst) begin
                pc_reg <= 32'd0;
            end else begin
                pc_reg <= next_PC;
            end
        end

        //指令拆解 

        wire [5:0]  opcode = Instruction[31:26];
        wire [4:0]  rs     = Instruction[25:21];
        wire [4:0]  rt     = Instruction[20:16];
        wire [4:0]  rd     = Instruction[15:11];
        wire [4:0]  shamt  = Instruction[10:6];
        wire [5:0]  func   = Instruction[5:0];
        wire [15:0] imm    = Instruction[15:0];
        wire [25:0] target = Instruction[25:0];

        //立即数扩展
        wire [31:0] imm_ZE = {16'b0, imm}; //零扩展
        wire [31:0] imm_SE = {{16{imm[15]}}, imm}; //符号扩展

        //指令大类判断 
        wire is_r_type = (opcode == 6'b000000);
        wire is_branch = (opcode[5:2] == 4'b0001) | (opcode == 6'b000001); 
        wire is_load   = opcode[5] & ~opcode[3];
        wire is_store  = opcode[5] & opcode[3];
        wire is_i_arith= (opcode[5:3] == 3'b001); //addiu,andi等

        //实例化寄存器堆RF
        wire [31:0] rdata1, rdata2;

        reg_file u_rf (
            .clk(clk),
            .raddr1(rs), .raddr2(rt),
            .rdata1(rdata1), .rdata2(rdata2),
            .waddr(RF_waddr), .wdata(RF_wdata), .wen(RF_wen)
        );

        //实例化ALU
        wire [31:0] alu_A, alu_B, alu_result;
        wire [2:0]  alu_op;
        wire        alu_zero;

        //ALU输入A
        wire is_mov = is_r_type & ((func == 6'b001011) | (func == 6'b001010));
        assign alu_A = is_mov ? 32'b0 : rdata1; 

        //ALU输入B(算术运算与内存访问用扩展立即数)
        wire use_zero_ext = (opcode == 6'b001100) | (opcode == 6'b001101) | (opcode == 6'b001110);
        assign alu_B = (is_r_type | is_branch | is_mov) ? rdata2 :
                       (is_i_arith | is_load | is_store) ? (use_zero_ext ? imm_ZE : imm_SE) :
                       32'b0;

        //ALU操作码生成
        assign alu_op = (is_load | is_store | (opcode == 6'b001001)) ? 3'b010 : // ADD
                        (opcode == 6'b000100 | opcode == 6'b000101) ? 3'b110 :  // SUB (beq, bne)
                        (opcode == 6'b001100) ? 3'b000 : // ANDI
                        (opcode == 6'b001101) ? 3'b001 : // ORI
                        (opcode == 6'b001110) ? 3'b100 : // XORI
                        (opcode == 6'b001010) ? 3'b111 : // SLTI
                        (opcode == 6'b001011) ? 3'b011 : // SLTIU
                        (is_branch) ? 3'b111 :           // SLT (bgez, bltz, blez, bgtz 用比较)
                        (is_r_type) ? (
                            (func == 6'b100100) ? 3'b000 : // AND
                            (func == 6'b100101) ? 3'b001 : // OR
                            (func == 6'b100110) ? 3'b100 : // XOR
                            (func == 6'b100111) ? 3'b101 : // NOR
                            (func == 6'b100000 | func == 6'b100001) ? 3'b010 : // ADD/ADDU
                            (func == 6'b100010 | func == 6'b100011) ? 3'b110 : // SUB/SUBU
                            (func == 6'b101010) ? 3'b111 : // SLT
                            (func == 6'b101011) ? 3'b011 : // SLTU
                            3'b010
                        ) : 3'b010;

        alu u_alu (
            .A(alu_A), .B(alu_B), .ALUop(alu_op),
            .Result(alu_result), .Zero(alu_zero),
            .Overflow(), .CarryOut()
        );

        //实例化移位器(Shifter)
        wire [1:0]  shift_op = func[1:0];
        wire [31:0] shift_result;
        wire is_shift_v = is_r_type & (func[5:3] == 3'b000) & func[2]; 
        wire [4:0]  shift_amount = is_shift_v ? rdata1[4:0] : shamt;

        shifter u_shifter (
            .A(rdata2), .B(shift_amount), .Shiftop(shift_op), .Result(shift_result)
        );

        //PC跳转逻辑
        wire [31:0] pc_plus_4 = pc_reg + 32'd4;
	    wire [31:0] pc_plus_8 = pc_reg + 32'd8; //新增 PC+8（jal分支延迟槽）
        wire [31:0] branch_addr = pc_plus_4 + {imm_SE[29:0], 2'b00}; //
        wire [31:0] jump_addr   = {pc_plus_4[31:28], target, 2'b00}; 

        wire is_j    = (opcode == 6'b000010);
        wire is_jal  = (opcode == 6'b000011);
        wire is_jr   = is_r_type & (func == 6'b001000);
        wire is_jalr = is_r_type & (func == 6'b001001);
        
        //分支条件判断
        wire is_beq  = (opcode == 6'b000100) & alu_zero;
        wire is_bne  = (opcode == 6'b000101) & ~alu_zero;
        wire is_blez = (opcode == 6'b000110) & (rdata1[31] | (~|rdata1)); // <=0 : 符号位为1 或 32位全为0
        wire is_bgtz = (opcode == 6'b000111) & (~rdata1[31] & (|rdata1)); //  >0 : 符号位为0 且 32位不全为0
        wire is_bltz = (opcode == 6'b000001) & (rt == 5'b00000) & rdata1[31];  //  <0 : 符号位为1
        wire is_bgez = (opcode == 6'b000001) & (rt == 5'b00001) & ~rdata1[31]; // >=0 : 符号位为0

        wire branch_taken = is_beq | is_bne | is_blez | is_bgtz | is_bltz | is_bgez;

        assign next_PC = (is_j | is_jal) ? jump_addr :
                         (is_jr | is_jalr) ? rdata1 :
                         (branch_taken) ? branch_addr :
                         pc_plus_4;

        // 内存访存
        assign MemRead  = is_load;
        assign MemWrite = is_store;
        assign Address  = {alu_result[31:2], 2'b00}; // 强行字对齐

        wire [1:0] align = alu_result[1:0]; // 地址后两位，决定非对齐偏移

        //Write_strb掩码
       // 优化后的 Write_strb：去除不等号比较，改为基于 align 值的直接罗列
        assign Write_strb = (opcode == 6'b101011) ? 4'b1111 : // sw
                            (opcode == 6'b101000) ? (4'b0001 << align) : // sb
                            (opcode == 6'b101001) ? (4'b0011 << align) : // sh
                            (opcode == 6'b101010) ? (
                                (align == 2'b00) ? 4'b0001 : // swl align=0
                                (align == 2'b01) ? 4'b0011 : // swl align=1
                                (align == 2'b10) ? 4'b0111 : 4'b1111 // swl align=2,3
                            ) : 
                            (opcode == 6'b101110) ? (
                                (align == 2'b11) ? 4'b1000 : // swr align=3
                                (align == 2'b10) ? 4'b1100 : // swr align=2
                                (align == 2'b01) ? 4'b1110 : 4'b1111 // swr align=1,0
                            ) : 
                            4'b0000;
        //Write_data数据对齐
        assign Write_data = (opcode == 6'b101000) ? {4{rdata2[7:0]}} : // sb
                            (opcode == 6'b101001) ? {2{rdata2[15:0]}} : // sh
                            (opcode == 6'b101010) ? (align==0 ? {24'b0, rdata2[31:24]} : align==1 ? {16'b0, rdata2[31:16]} : align==2 ? {8'b0, rdata2[31:8]} : rdata2) : // swl
                            (opcode == 6'b101110) ? (align==3 ? {rdata2[7:0], 24'b0} : align==2 ? {rdata2[15:0], 16'b0} : align==1 ? {rdata2[23:0], 8'b0} : rdata2) : // swr
                            rdata2; // sw

        //Load数据重组
        wire [7:0] lb_byte = (align==0) ? Read_data[7:0] : (align==1) ? Read_data[15:8] : (align==2) ? Read_data[23:16] : Read_data[31:24];
        wire [15:0] lh_half = (align==0) ? Read_data[15:0] : Read_data[31:16];
        
        wire [31:0] load_result = 
            (opcode == 6'b100000) ? {{24{lb_byte[7]}}, lb_byte} : // lb
            (opcode == 6'b100100) ? {24'b0, lb_byte} :            // lbu
            (opcode == 6'b100001) ? {{16{lh_half[15]}}, lh_half} :// lh
            (opcode == 6'b100101) ? {16'b0, lh_half} :            // lhu
            (opcode == 6'b100011) ? Read_data :                   // lw
            (opcode == 6'b100010) ? (align==0 ? {Read_data[7:0], rdata2[23:0]} : align==1 ? {Read_data[15:0], rdata2[15:0]} : align==2 ? {Read_data[23:0], rdata2[7:0]} : Read_data) : // lwl
            (opcode == 6'b100110) ? (align==3 ? {rdata2[31:8], Read_data[31:24]} : align==2 ? {rdata2[31:16], Read_data[31:16]} : align==1 ? {rdata2[31:24], Read_data[31:8]} : Read_data) : // lwr
            32'b0;

      
        //寄存器写回
       
        wire is_lui = (opcode == 6'b001111);
        wire movz_cond = is_r_type & (func == 6'b001010) & (rdata2 == 32'd0);
        wire movn_cond = is_r_type & (func == 6'b001011) & (rdata2 != 32'd0);
        wire is_shift  = is_r_type & (func[5:3] == 3'b000);
        wire is_r_arith = is_r_type & func[5];

        assign RF_wen = is_r_arith | is_i_arith | is_lui | is_load | 
                        is_jal | is_jalr | movz_cond | movn_cond | is_shift;

        assign RF_waddr = (is_jal) ? 5'd31 :
                          (is_i_arith | is_load | is_lui) ? rt :
                          rd;

        assign RF_wdata = (is_load) ? load_result :
                          (is_lui)  ? {imm, 16'b0} :
                          (is_jal | is_jalr) ? pc_plus_8 :
                          (is_shift) ? shift_result :
                          (movz_cond | movn_cond) ? rdata1 :
                          alu_result;
	
endmodule
