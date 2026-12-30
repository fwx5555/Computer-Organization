`timescale 10ns / 1ns

module custom_cpu(
	input         clk,
	input         rst,

	//指令请求c
	output reg [31:0] PC,
	output            Inst_Req_Valid,
	input             Inst_Req_Ready,

	//指令响应
	input      [31:0] Instruction,
	input             Inst_Valid,
	output            Inst_Ready,

	//数据请求c
	output     [31:0] Address,
	output            MemWrite,
	output     [31:0] Write_data,
	output     [ 3:0] Write_strb,
	output            MemRead,
	input             Mem_Req_Ready,

	//数据响应
	input      [31:0] Read_data,
	input             Read_data_Valid,
	output            Read_data_Ready,
	//中断，计数器
	input             intr,

	output [31:0] cpu_perf_cnt_0,
	output [31:0] cpu_perf_cnt_1,
	output [31:0] cpu_perf_cnt_2,
	output [31:0] cpu_perf_cnt_3,
	output [31:0] cpu_perf_cnt_4,
	output [31:0] cpu_perf_cnt_5,
	output [31:0] cpu_perf_cnt_6,
	output [31:0] cpu_perf_cnt_7,
	output [31:0] cpu_perf_cnt_8,
	output [31:0] cpu_perf_cnt_9,
	output [31:0] cpu_perf_cnt_10,
	output [31:0] cpu_perf_cnt_11,
	output [31:0] cpu_perf_cnt_12,
	output [31:0] cpu_perf_cnt_13,
	output [31:0] cpu_perf_cnt_14,
	output [31:0] cpu_perf_cnt_15,

	output [69:0] inst_retire
);

    //独热码有限状态机
    localparam INIT = 9'b000000001;
    localparam IF   = 9'b000000010;
    localparam IW   = 9'b000000100;
    localparam ID   = 9'b000001000;
    localparam EX   = 9'b000010000;
    localparam LD   = 9'b000100000;
    localparam ST   = 9'b001000000;
    localparam RDW  = 9'b010000000;
    localparam WB   = 9'b100000000;

    
    reg [8:0] state = INIT, next_state;

    always @(posedge clk) begin
        if (rst) state <= INIT;//一段，复位
        else     state <= next_state;
    end

    always @(*) begin//二段
        case (state)
            INIT: next_state = IF;
            IF:   next_state = Inst_Req_Ready ? IW : IF;
            IW:   next_state = Inst_Valid    ? ID : IW;
            ID:   next_state = (IR == 32'd0) ? IF : EX;//nop
            EX: begin
		if      (is_branch || is_regimm || is_j)
                    next_state = IF;
                else if (is_load)
                    next_state = LD;
                else if (is_store)
                    next_state = ST;
                else
                    next_state = WB;
            end
            LD:   next_state = Mem_Req_Ready ? RDW : LD;
            ST:   next_state = Mem_Req_Ready ? IF  : ST;
            RDW:  next_state = Read_data_Valid ? WB : RDW;
            WB:   next_state = IF;
            default: next_state = INIT;
        endcase
    end

    //握手信号
    assign Inst_Req_Valid  = (state == IF);
    assign Inst_Ready      = (state == IW) || (state == INIT);
    assign MemRead         = (state == LD);
    assign MemWrite        = (state == ST);
    assign Read_data_Ready = (state == RDW) || (state == INIT);


    reg [31:0] IR;//指令寄存器
    reg [31:0] PC_IR;//保存pc

    always @(posedge clk) begin
        if (state == IF && Inst_Req_Ready)
            PC_IR <= PC;
    end

    always @(posedge clk) begin
        if (state == IW && Inst_Valid)
            IR <= Instruction;
    end

    //指令字段译码
    wire [5:0] opcode = IR[31:26];
    wire [4:0] rs     = IR[25:21];
    wire [4:0] rt     = IR[20:16];
    wire [4:0] rd     = IR[15:11];
    wire [4:0] shamt  = IR[10:6];
    wire [5:0] func   = IR[5:0];
    wire [15:0] imm   = IR[15:0];
    wire [25:0] j_addr= IR[25:0];

    wire [31:0] imm_SE = {{16{imm[15]}}, imm};
    wire [31:0] imm_ZE = {16'd0, imm};

    //指令类型译码
    wire is_r_type   = (opcode == 6'b000000);
    wire is_j        = (opcode == 6'b000010);
    wire is_jal      = (opcode == 6'b000011);
    wire is_branch   = (opcode[5:2] == 4'b0001);
    wire is_regimm   = (opcode == 6'b000001);
    wire is_i_calc   = (opcode[5:3] == 3'b001);
    wire is_load     = (opcode[5:3] == 3'b100);
    wire is_store    = (opcode[5:3] == 3'b101);
    wire is_lui      = (opcode == 6'b001111);
    
    // 新  MUL指令译码
    wire is_mul      = (opcode == 6'b011100) && (func == 6'b000010);


    wire is_r_calc   = is_r_type && func[5];
    wire is_r_shift  = is_r_type && (func[5:3] == 3'b000);
    wire is_jr       = is_r_type && (func == 6'b001000);
    wire is_jalr     = is_r_type && (func == 6'b001001);
    wire is_movz     = is_r_type && (func == 6'b001010);
    wire is_movn     = is_r_type && (func == 6'b001011);

    //分支条件判断
    wire beq_taken  = (opcode == 6'b000100) && alu_zero;
    wire bne_taken  = (opcode == 6'b000101) && !alu_zero;
    wire blez_taken = (opcode == 6'b000110) && (A[31] || (A == 32'd0));
    wire bgtz_taken = (opcode == 6'b000111) && (!A[31] && (A != 32'd0));
    wire bltz_taken = is_regimm && (rt == 5'b00000) && A[31];
    wire bgez_taken = is_regimm && (rt == 5'b00001) && !A[31];
    wire is_branch_taken = beq_taken || bne_taken || blez_taken || bgtz_taken
                         || bltz_taken || bgez_taken;

    //寄存器堆实例化
    wire [31:0] rdata1, rdata2;
    wire        RF_wen;
    wire [4:0]  RF_waddr;
    wire [31:0] RF_wdata;

    reg_file u_rf (
        .clk   (clk),
        .raddr1(rs),      .raddr2(rt),
        .rdata1(rdata1),  .rdata2(rdata2),
        .waddr (RF_waddr),.wen(RF_wen), .wdata(RF_wdata)
    );

    //数据通路寄存器
    reg [31:0] A, B;//ID从堆读的值
    reg [31:0] ALUOut;
    reg [31:0] MDR;//RDW从内存读的

    always @(posedge clk) begin
        if (state == ID) begin
            A <= rdata1;
            B <= rdata2;
        end
    end

    always @(posedge clk) begin
        if (state == EX)
            ALUOut <= alu_result;
    end

    always @(posedge clk) begin
        if (state == RDW && Read_data_Valid)
            MDR <= Read_data;
    end

    //ALU实例化
    wire [2:0] ALUop;
    wire [31:0] alu_result;
    wire        alu_zero;

    //000=AND 001=OR 010=ADD 011=SLTU 100=XOR 101=NOR 110=SUB 111=SLT
    assign ALUop =
        (state == IF) ? 3'b010 :
        (state == EX && is_r_calc) ? (
            (func == 6'b100000 || func == 6'b100001) ? 3'b010 :
            (func == 6'b100010 || func == 6'b100011) ? 3'b110 :
            (func == 6'b100100) ? 3'b000 :
            (func == 6'b100101) ? 3'b001 :
            (func == 6'b100110) ? 3'b100 :
            (func == 6'b100111) ? 3'b101 :
            (func == 6'b101010) ? 3'b111 :
            (func == 6'b101011) ? 3'b011 :
            3'b010
        ) :
        (state == EX && is_i_calc) ? (
            (opcode == 6'b001000 || opcode == 6'b001001) ? 3'b010 :
            (opcode == 6'b001010) ? 3'b111 :
            (opcode == 6'b001011) ? 3'b011 :
            (opcode == 6'b001100) ? 3'b000 :
            (opcode == 6'b001101) ? 3'b001 :
            (opcode == 6'b001110) ? 3'b100 :
            3'b010
        ) :
        (state == EX && (is_branch || is_regimm)) ? 3'b110 :
        (state == EX && (is_load || is_store)) ? 3'b010 :
        (state == EX && (is_j || is_jal || is_jr || is_jalr)) ? 3'b010 :
        3'b010;

    wire [31:0] ALU_A =
        (state == IF) ? PC :
        (state == EX && (is_j || is_jal || is_jr || is_jalr)) ? PC :
        (state == EX && (is_movz || is_movn)) ? 32'd0 :
        A;

    wire [31:0] ALU_B =
        (state == IF) ? 32'd4 :
        (state == EX && (is_j || is_jal || is_jr || is_jalr)) ? 32'd4 :
        (state == EX && is_regimm) ? 32'd0 :
        (state == EX && is_i_calc && (opcode[2] == 1'b0)) ? imm_SE :
        (state == EX && is_i_calc && (opcode[2] == 1'b1)) ? imm_ZE :
        (state == EX && (is_load || is_store)) ? imm_SE :
        B;

    alu u_alu (
        .A      (ALU_A),
        .B      (ALU_B),
        .ALUop  (ALUop),
        .Result (alu_result),
        .Zero   (alu_zero),
        .Overflow(),
        .CarryOut()
    );

    //移位器实例化
    wire [31:0] shift_result;
    wire        is_shift_v = is_r_shift && func[2];
    wire [4:0]  shift_amt  = is_shift_v ? A[4:0] : shamt;

    shifter u_shifter (
        .A      (B),
        .B      (shift_amt),
        .Shiftop(func[1:0]),
        .Result (shift_result)
    );

    //PC更新
    wire [31:0] branch_target = PC_IR + 4 + {imm_SE[29:0], 2'b00};
    wire [31:0] jump_target   = {PC_IR[31:28], j_addr, 2'b00};

    always @(posedge clk) begin
        if (rst)
            PC <= 32'd0;
        else if (state == IF && Inst_Req_Ready)
            PC <= PC + 4;
        else if (state == EX) begin
            if      (is_branch_taken) PC <= branch_target;
            else if (is_j || is_jal)  PC <= jump_target;
            else if (is_jr || is_jalr) PC <= A;
        end
    end

    //内存接口
    wire [1:0] align = ALUOut[1:0];
    assign Address = {ALUOut[31:2], 2'b00};
    assign Write_data =
        (opcode == 6'b101000) ? {4{B[7:0]}} :
        (opcode == 6'b101001) ? {2{B[15:0]}} :
        (opcode == 6'b101011) ? B :
        (opcode == 6'b101010) ? (
            (align == 2'b00) ? {24'd0, B[31:24]} :
            (align == 2'b01) ? {16'd0, B[31:16]} :
            (align == 2'b10) ? { 8'd0, B[31: 8]} :
            B
        ) :
        (opcode == 6'b101110) ? (
            (align == 2'b00) ? B :
            (align == 2'b01) ? {B[23:0],  8'd0} :
            (align == 2'b10) ? {B[15:0], 16'd0} :
            {B[ 7:0], 24'd0}
        ) : B;

    assign Write_strb =
        (opcode == 6'b101000) ? (4'b0001 << align) :
        (opcode == 6'b101001) ? (4'b0011 << align) :
        (opcode == 6'b101011) ? 4'b1111 :
        (opcode == 6'b101010) ? (
            (align == 2'b00) ? 4'b0001 :
            (align == 2'b01) ? 4'b0011 :
            (align == 2'b10) ? 4'b0111 :
            4'b1111
        ) :
        (opcode == 6'b101110) ? (
            (align == 2'b00) ? 4'b1111 :
            (align == 2'b01) ? 4'b1110 :
            (align == 2'b10) ? 4'b1100 :
            4'b1000
        ) : 4'b0000;

    //读数据扩展对齐
    wire [7:0]  lb_byte  = (align == 2'b00) ? MDR[7:0] :
                           (align == 2'b01) ? MDR[15:8] :
                           (align == 2'b10) ? MDR[23:16] : MDR[31:24];

    wire [15:0] lh_half  = (align == 2'b00) ? MDR[15:0] : MDR[31:16];

    wire [31:0] load_result =
        (opcode == 6'b100000) ? {{24{lb_byte[7]}}, lb_byte} :
        (opcode == 6'b100100) ? {24'd0, lb_byte} :
        (opcode == 6'b100001) ? {{16{lh_half[15]}}, lh_half} :
        (opcode == 6'b100101) ? {16'd0, lh_half} :
        (opcode == 6'b100011) ? MDR :
        (opcode == 6'b100010) ? (
            (align == 2'b00) ? {MDR[7:0],  B[23:0]} :
            (align == 2'b01) ? {MDR[15:0], B[15:0]} :
            (align == 2'b10) ? {MDR[23:0], B[7:0]} :
            MDR
        ) :
        (opcode == 6'b100110) ? (
            (align == 2'b00) ? MDR :
            (align == 2'b01) ? {B[31:24], MDR[31: 8]} :
            (align == 2'b10) ? {B[31:16], MDR[31:16]} :
            {B[31: 8], MDR[31:24]}
        ) : 32'd0;

    // 新  计算乘法结果，A和B分别是rs和rt寄存器的值
    wire [31:0] mul_result = A * B;
    //寄存器写回使能
    assign RF_wen = (state == WB) && (
        is_r_calc || is_r_shift || is_i_calc || is_load || is_jal || is_jalr ||
        (is_movz && (B == 32'd0)) || (is_movn && (B != 32'd0))
        ||is_mul  //新
    );

    assign RF_waddr =
        (is_jal) ? 5'd31 :
        (is_i_calc || is_load) ? rt :
        rd;

    assign RF_wdata =
        is_load      ? load_result :
        is_lui       ? {imm, 16'd0} :
       (is_jal || is_jalr) ? (PC_IR + 32'd8) :
        is_r_shift   ? shift_result :
        (is_movz || is_movn) ? A :
        is_mul       ? mul_result ://新
        ALUOut;

    //指令退役
    wire inst_retire_valid =
        (state == WB) ||
        (state == EX && (is_branch_taken || is_j || is_jal || is_jr || is_jalr)) ||
        (state == ST && Mem_Req_Ready) ||
        (state == ID && (IR == 32'd0));

    assign inst_retire = inst_retire_valid ? {
        RF_wen,//1
        RF_waddr,//5
        RF_wdata,//32
        PC_IR//32
    } : 70'd0;

    //性能计数器
    reg [31:0] cycle_cnt;
    reg [31:0] inst_cnt;
    reg [31:0] nop_cnt;
    reg [31:0] mem_read_cnt;
    reg [31:0] mem_write_cnt;
    reg [31:0] branch_cnt;
    reg [31:0] branch_taken_cnt;
    reg [31:0] jump_cnt;
    reg [31:0] iw_delay_cnt;
    reg [31:0] ld_delay_cnt;
    reg [31:0] st_delay_cnt;
    reg [31:0] rdw_delay_cnt;

    always @(posedge clk) begin
        if (rst) begin
            cycle_cnt         <= 32'd0;
            inst_cnt          <= 32'd0;
            nop_cnt           <= 32'd0;
            mem_read_cnt      <= 32'd0;
            mem_write_cnt     <= 32'd0;
            branch_cnt        <= 32'd0;
            branch_taken_cnt  <= 32'd0;
            jump_cnt          <= 32'd0;
            iw_delay_cnt      <= 32'd0;
            ld_delay_cnt      <= 32'd0;
            st_delay_cnt      <= 32'd0;
            rdw_delay_cnt     <= 32'd0;
        end else begin
            cycle_cnt <= cycle_cnt + 32'd1;

            if (inst_retire_valid)
                inst_cnt <= inst_cnt + 32'd1;

            if (state == ID && (IR == 32'd0))
                nop_cnt <= nop_cnt + 32'd1;

            if (state == ID && is_load)
                mem_read_cnt <= mem_read_cnt + 32'd1;

            if (state == ID && is_store)
                mem_write_cnt <= mem_write_cnt + 32'd1;

            if (state == ID && (is_branch || is_regimm))
                branch_cnt <= branch_cnt + 32'd1;

            if (state == EX && is_branch_taken)
                branch_taken_cnt <= branch_taken_cnt + 32'd1;

            if (state == ID && (is_j || is_jal || is_jr || is_jalr))
                jump_cnt <= jump_cnt + 32'd1;

            if (state == IW)
                iw_delay_cnt <= iw_delay_cnt + 32'd1;

            if (state == LD)
                ld_delay_cnt <= ld_delay_cnt + 32'd1;

            if (state == ST)
                st_delay_cnt <= st_delay_cnt + 32'd1;

            if (state == RDW)
                rdw_delay_cnt <= rdw_delay_cnt + 32'd1;
        end
    end

    assign cpu_perf_cnt_0  = cycle_cnt;
    assign cpu_perf_cnt_1  = inst_cnt;
    assign cpu_perf_cnt_2  = nop_cnt;
    assign cpu_perf_cnt_3  = mem_read_cnt;
    assign cpu_perf_cnt_4  = mem_write_cnt;
    assign cpu_perf_cnt_5  = branch_cnt;
    assign cpu_perf_cnt_6  = branch_taken_cnt;
    assign cpu_perf_cnt_7  = jump_cnt;
    assign cpu_perf_cnt_8  = iw_delay_cnt;
    assign cpu_perf_cnt_9  = ld_delay_cnt;
    assign cpu_perf_cnt_10 = st_delay_cnt;
    assign cpu_perf_cnt_11 = rdw_delay_cnt;
    assign cpu_perf_cnt_12 = 32'd0;
    assign cpu_perf_cnt_13 = 32'd0;
    assign cpu_perf_cnt_14 = 32'd0;
    assign cpu_perf_cnt_15 = 32'd0;

endmodule

