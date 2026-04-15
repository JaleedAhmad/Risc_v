//=====================================================
// RISC-V Single Cycle Processor - Integrated Version
//=====================================================

//------------------------------
// Program Counter
//------------------------------
module pc(input clk, input reset, input [31:0] pc_in, output reg [31:0] pc_out);
    always @(posedge clk or posedge reset) begin
        if (reset)
            pc_out <= 0;
        else
            pc_out <= pc_in;
    end
endmodule

//------------------------------
// PC Adder (PC + 4)
//------------------------------
module pc_adder(input [31:0] pc_in, output [31:0] pc_next);
    assign pc_next = pc_in + 4;
endmodule

//------------------------------
// Branch Adder (PC + Immediate)
//------------------------------
module branch_adder(input [31:0] pc_in, input [31:0] imm, output [31:0] branch_addr);
    assign branch_addr = pc_in + imm;
endmodule

//------------------------------
// 2x1 Multiplexer
//------------------------------
module mux2x1 #(parameter WIDTH = 32)
(
    input [WIDTH-1:0] a, b,
    input sel,
    output [WIDTH-1:0] y
);
    assign y = sel ? b : a;
endmodule

//=============================================================
// Instruction Memory (Fixed)
//=============================================================
module instruction_mem(
    input clk,
    input wire [31:0] addr,
    output reg [31:0] instr,
    input reset
);

parameter depth = 1024;
reg [31:0] mem[0:depth-1];
integer k;
always @(posedge clk or posedge reset) begin
    if (reset) begin
        for (k = 0; k < depth; k = k + 1)
            mem[k] <= 32'b0;
               // Preload instructions
        mem[0]  <= 32'b00000000000000000000000000000000; // nop
        mem[1]  <= 32'b00000001100110000000011010110011; // add x13, x16, x25
        mem[2]  <= 32'b01000000001101000000001010110011; // sub x5, x8, x3
        mem[3]  <= 32'b00000000001100100111001110110011; // and x7, x4, x3
        mem[4]  <= 32'b00000000001000011110001000110011; // or  x4, x3, x2
        mem[5]  <= 32'b00000000001000011100001000110011; // xor x4, x3, x2
        mem[6]  <= 32'b00000000010100011001001000110011; // sll x4, x3, x5
        mem[7]  <= 32'b01000000001000011101001010110011; // sra x5, x3, x2
        mem[8]  <= 32'b00000000001000011010001010110011; // slt x5, x3, x2
        // I-type Instructions
        mem[9]  <= 32'b00000000001010101000101100010011; // addi x22, x21, 2
        mem[10] <= 32'b00000000001101000110010010010011; // ori  x9, x8, 3
        mem[11] <= 32'b00000000001100011111000110010011; // andi x3, x3, 3
        mem[12] <= 32'b00000000011000011001000110010011; // slli x3, x3, 6
        mem[13] <= 32'b00000000001000011101000110010011; // srli x3, x3, 2
        mem[14] <= 32'b01000000001100011101001010010011; // srai x5, x3, 3


        instr <= 32'b0;
    end else begin
        instr <= mem[addr >> 2];
    end
end
endmodule
//------------------------------
// Data Memory
//------------------------------
module data_mem(
    input clk,
    input MemRead, MemWrite,
    input [31:0] addr, write_data,
    output [31:0] read_data
);
    reg [31:0] mem [0:255];
    always @(posedge clk) begin
        if (MemWrite)
            mem[addr[9:2]] <= write_data;
    end
    assign read_data = (MemRead) ? mem[addr[9:2]] : 32'b0;
endmodule

//------------------------------
// Register File
//------------------------------
module regfile(
    input clk,
    input RegWrite,
    input [4:0] rs1, rs2, rd,
    input [31:0] write_data,
    output [31:0] read_data1, read_data2
);
    reg [31:0] regs [0:31];
    always @(posedge clk)
        if (RegWrite && rd != 0)
            regs[rd] <= write_data;

    assign read_data1 = regs[rs1];
    assign read_data2 = regs[rs2];
endmodule

//------------------------------
// Immediate Generator
//------------------------------
module imm_gen(input [31:0] instr, output reg [31:0] imm);
    always @(*) begin
        case (instr[6:0])
            7'b0000011, // I-type load
            7'b0010011: imm = {{20{instr[31]}}, instr[31:20]};
            7'b0100011: imm = {{20{instr[31]}}, instr[31:25], instr[11:7]}; // S-type
            7'b1100011: imm = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0}; // B-type
            default:     imm = 32'b0;
        endcase
    end
endmodule

//------------------------------
//  Control Unit (Table-based)
//------------------------------
module controlunit (
    input  [6:0] instruction,
    output reg branch,
    output reg Memread,
    output reg MemtoReg,
    output reg [1:0] ALUOp,
    output reg MemWrite,
    output reg ALUSrc,
    output reg Reg_write
);
    always @(*) begin 
        case (instruction)
            //   ALUSrc MemtoReg Reg_write Memread MemWrite branch ALUOp(2 bits)
7'b0110011: {ALUSrc, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp} = 10'b0_0_1_0_0_0_10; // R-type
7'b0000011: {ALUSrc, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp} = 10'b1_1_1_1_0_0_00; // Load
7'b0100011: {ALUSrc, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp} = 10'b1_0_0_0_1_0_00; // Store
7'b1100011: {ALUSrc, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp} = 10'b0_0_0_0_0_1_01; // Branch
7'b0010011: {ALUSrc, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp} = 10'b1_0_1_0_0_0_10; // I-type
            default:    {ALUSrc, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp} = 8'b00000000;
        endcase
    end
endmodule

//------------------------------
// ALU Control Unit
//------------------------------
module alu_control(input [1:0] ALUOp, input [3:0] funct, output reg [3:0] operation);
    always @(*) begin
        case (ALUOp)
            2'b00: operation = 4'b0010; // load/store: add
            2'b01: operation = 4'b0110; // branch: subtract
            2'b10: begin
                case (funct)
                    4'b0000: operation = 4'b0010; // ADD
                    4'b1000: operation = 4'b0110; // SUB
                    4'b0111: operation = 4'b0000; // AND
                    4'b0110: operation = 4'b0001; // OR
                    default: operation = 4'b1111;
                endcase
            end
            default: operation = 4'b1111;
        endcase
    end
endmodule

//------------------------------
// ALU
//------------------------------
module alu(input [31:0] A, B, input [3:0] ALUcontrol, output reg [31:0] result, output zero);
    always @(*) begin
        case (ALUcontrol)
            4'b0000: result = A & B;
            4'b0001: result = A | B;
            4'b0010: result = A + B;
            4'b0110: result = A - B;
            default: result = 0;
        endcase
    end
    assign zero = (result == 0);
endmodule
//=====================================================
// RISC-V Single Cycle Processor - Top Module (Datapath)
//=====================================================
module tope(input clk, input reset);
    //------------- Wires -------------
    wire [31:0] pc_out, pc_next, pc_plus4, instr;
    wire [31:0] read_data1, read_data2, imm, alu_in2, alu_result, mem_data, write_data, branch_addr;
    wire zero;
    wire branch, MemRead, MemtoReg, MemWrite, ALUSrc, RegWrite;
    wire [1:0] ALUOp;
    wire [3:0] ALUctrl;

    //------------- Program Counter -------------
    pc PC(
        .clk(clk),
        .reset(reset),
        .pc_in(pc_next),
        .pc_out(pc_out)
    );

    //------------- Instruction Memory -------------
    instruction_mem IM(
        .clk(clk),
        .addr(pc_out),
        .instr(instr),
        .reset(reset)
    );

    //------------- PC + 4 -------------
    pc_adder PCA(
        .pc_in(pc_out),
        .pc_next(pc_plus4)
    );

    //------------- Immediate Generator -------------
    imm_gen IG(
        .instr(instr),
        .imm(imm)
    );

    //------------- Control Unit -------------
    controlunit CU(
        .instruction(instr[6:0]),
        .branch(branch),
        .Memread(MemRead),
        .MemtoReg(MemtoReg),
        .ALUOp(ALUOp),
        .MemWrite(MemWrite),
        .ALUSrc(ALUSrc),
        .Reg_write(RegWrite)
    );

    //------------- Register File -------------
    regfile RF(
        .clk(clk),
        .RegWrite(RegWrite),
        .rs1(instr[19:15]),
        .rs2(instr[24:20]),
        .rd(instr[11:7]),
        .write_data(write_data),
        .read_data1(read_data1),
        .read_data2(read_data2)
    );

    //------------- ALU Source Mux -------------
    mux2x1 #(.WIDTH(32)) MUX_ALUSrc(
        .a(read_data2),
        .b(imm),
        .sel(ALUSrc),
        .y(alu_in2)
    );

    //------------- ALU Control -------------
    alu_control ALUCTRL(
        .ALUOp(ALUOp),
        .funct({instr[30], instr[14:12]}),
        .operation(ALUctrl)
    );

    //------------- ALU -------------
    alu ALU(
        .A(read_data1),
        .B(alu_in2),
        .ALUcontrol(ALUctrl),
        .result(alu_result),
        .zero(zero)
    );

    //------------- Data Memory -------------
    data_mem DM(
        .clk(clk),
        .MemRead(MemRead),
        .MemWrite(MemWrite),
        .addr(alu_result),
        .write_data(read_data2),
        .read_data(mem_data)
    );

    //------------- Write-Back Mux -------------
    mux2x1 #(.WIDTH(32)) MUX_WB(
        .a(alu_result),
        .b(mem_data),
        .sel(MemtoReg),
        .y(write_data)
    );

    //------------- Branch Address -------------
    branch_adder BA(
        .pc_in(pc_out),
        .imm(imm),
        .branch_addr(branch_addr)
    );

    //------------- PC Mux -------------
    mux2x1 #(.WIDTH(32)) MUX_PC(
        .a(pc_plus4),
        .b(branch_addr),
        .sel(branch & zero),
        .y(pc_next)
    );

endmodule


//------------------------------
// Testbench
//------------------------------
module RISCV_tb();
    reg clk, reset;
    tope DUT(clk, reset);
    initial begin
    $dumpfile("riscv_wave.vcd");
    $dumpvars(0, RISCV_tb);
end

    initial begin
        clk = 0; reset = 1;
        #5 reset = 0;
    end

    always #5 clk = ~clk;

    initial begin
        #200 $finish;
    end
endmodule

