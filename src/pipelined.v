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
module IF_ID (
    input  wire        clk,
    input  wire        reset,     // synchronous or async? currently async reset used
    input  wire [31:0] IF_PC,     // PC from IF stage (NOT PC+4 per your design)
    input  wire [31:0] IF_Instr,  // instruction from instruction memory

    output reg  [31:0] ID_PC,     // latched PC for ID stage
    output reg  [31:0] ID_Instr   // latched instruction for ID stage
);

always @(posedge clk or posedge reset) begin
    if (reset) begin
        ID_PC    <= 32'b0;
        ID_Instr <= 32'b0;
    end else begin
        ID_PC    <= IF_PC;
        ID_Instr <= IF_Instr;
    end
end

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
module ID_EX (
    input  wire        clk,
    input  wire        reset,

    // control signals from ID stage
    input  wire        ID_ALUSrc,
    input  wire [1:0]  ID_ALUOp,
    input  wire        ID_MemRead,
    input  wire        ID_MemWrite,
    input  wire        ID_MemtoReg,
    input  wire        ID_RegWrite,
    input  wire        ID_branch,

    // data from ID stage
    input  wire [31:0] ID_PC,
    input  wire [31:0] ID_read_data1,
    input  wire [31:0] ID_read_data2,
    input  wire [31:0] ID_imm,

    // instruction fields
    input  wire [4:0]  ID_rd,
    input  wire [3:0]  ID_funct4, // {instr[30], instr[14:12]}

    // outputs to EX stage
    output reg        EX_ALUSrc,
    output reg [1:0]  EX_ALUOp,
    output reg        EX_MemRead,
    output reg        EX_MemWrite,
    output reg        EX_MemtoReg,
    output reg        EX_RegWrite,
    output reg        EX_branch,

    output reg [31:0] EX_PC,
    output reg [31:0] EX_read_data1,
    output reg [31:0] EX_read_data2,
    output reg [31:0] EX_imm,

    output reg [4:0]  EX_rd,
    output reg [3:0]  EX_funct4
);

always @(posedge clk or posedge reset) begin
    if (reset) begin
        EX_ALUSrc     <= 0;
        EX_ALUOp      <= 2'b00;
        EX_MemRead    <= 0;
        EX_MemWrite   <= 0;
        EX_MemtoReg   <= 0;
        EX_RegWrite   <= 0;
        EX_branch     <= 0;

        EX_PC         <= 32'b0;
        EX_read_data1 <= 32'b0;
        EX_read_data2 <= 32'b0;
        EX_imm        <= 32'b0;

        EX_rd         <= 5'b0;
        EX_funct4     <= 4'b0;
    end else begin
        // latch control signals
        EX_ALUSrc     <= ID_ALUSrc;
        EX_ALUOp      <= ID_ALUOp;
        EX_MemRead    <= ID_MemRead;
        EX_MemWrite   <= ID_MemWrite;
        EX_MemtoReg   <= ID_MemtoReg;
        EX_RegWrite   <= ID_RegWrite;
        EX_branch     <= ID_branch;

        // latch data
        EX_PC         <= ID_PC;
        EX_read_data1 <= ID_read_data1;
        EX_read_data2 <= ID_read_data2;
        EX_imm        <= ID_imm;

        // latch instruction fields
        EX_rd         <= ID_rd;
        EX_funct4     <= ID_funct4;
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
        // {ALUSrc(1), MemtoReg(1), Reg_write(1), Memread(1), MemWrite(1), branch(1), ALUOp(2)}
        case (instruction)
            7'b0110011: {ALUSrc, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp} = 8'b0_0_1_0_0_0_10; // R-type
            7'b0000011: {ALUSrc, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp} = 8'b1_1_1_1_0_0_00; // Load
            7'b0100011: {ALUSrc, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp} = 8'b1_0_0_0_1_0_00; // Store
            7'b1100011: {ALUSrc, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp} = 8'b0_0_0_0_0_1_01; // Branch
            7'b0010011: {ALUSrc, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp} = 8'b1_0_1_0_0_0_10; // I-type
            default:    {ALUSrc, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp} = 8'b0_0_0_0_0_0_00;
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
//------------------------------
// EX_MEM Pipeline
//------------------------------

module EX_MEM (
    input clk, input reset,

    // Inputs from EX stage
    input EX_branch,
    input EX_MemRead,
    input EX_MemWrite,
    input EX_MemtoReg,
    input EX_RegWrite,

    input EX_zero,
    input [31:0] EX_alu_result,
    input [31:0] EX_write_data,
    input [4:0]  EX_rd,
    input [31:0] EX_PC,
    input [31:0] EX_imm,

    // Outputs to MEM stage
    output reg MEM_branch,
    output reg MEM_MemRead,
    output reg MEM_MemWrite,
    output reg MEM_MemtoReg,
    output reg MEM_RegWrite,

    output reg MEM_zero,
    output reg [31:0] MEM_alu_result,
    output reg [31:0] MEM_write_data,
    output reg [4:0]  MEM_rd,
    output reg [31:0] MEM_PC,
    output reg [31:0] MEM_imm
);

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            MEM_branch      <= 0;
            MEM_MemRead     <= 0;
            MEM_MemWrite    <= 0;
            MEM_MemtoReg    <= 0;
            MEM_RegWrite    <= 0;

            MEM_zero        <= 0;
            MEM_alu_result  <= 0;
            MEM_write_data  <= 0;
            MEM_rd          <= 0;
            MEM_PC          <= 0;
            MEM_imm         <= 0;
        end 
        else begin
            MEM_branch      <= EX_branch;
            MEM_MemRead     <= EX_MemRead;
            MEM_MemWrite    <= EX_MemWrite;
            MEM_MemtoReg    <= EX_MemtoReg;
            MEM_RegWrite    <= EX_RegWrite;

            MEM_zero        <= EX_zero;
            MEM_alu_result  <= EX_alu_result;
            MEM_write_data  <= EX_write_data;
            MEM_rd          <= EX_rd;
            MEM_PC          <= EX_PC;
            MEM_imm         <= EX_imm;
        end
    end
endmodule
//------------------------------
// MEM_WB Pipeline
//------------------------------

module MEM_WB(
    input clk,
    input reset,

    // ********** MEM stage inputs **********
    input        MEM_MemtoReg,
    input        MEM_RegWrite,
    input [31:0] MEM_alu_result,
    input [31:0] MEM_mem_data,
    input [4:0]  MEM_rd,

    // ********** WB stage outputs **********
    output reg       WB_MemtoReg,
    output reg       WB_RegWrite,
    output reg [31:0] WB_alu_result,
    output reg [31:0] WB_mem_data,
    output reg [4:0]  WB_rd
);

always @(posedge clk or posedge reset) begin
    if (reset) begin
        WB_MemtoReg   <= 0;
        WB_RegWrite   <= 0;
        WB_alu_result <= 0;
        WB_mem_data   <= 0;
        WB_rd         <= 0;
    end
    else begin
        WB_MemtoReg   <= MEM_MemtoReg;
        WB_RegWrite   <= MEM_RegWrite;
        WB_alu_result <= MEM_alu_result;
        WB_mem_data   <= MEM_mem_data;
        WB_rd         <= MEM_rd;
    end
end

endmodule

module tope(input clk, input reset);

    //------------- IF Stage Wires -------------
    wire [31:0] pc_out, pc_next, pc_plus4, instr;

    //------------- ID Stage Wires -------------
    wire [31:0] ID_PC, ID_Instr;
    wire [31:0] read_data1, read_data2, imm;
    wire branch, MemRead, MemtoReg, MemWrite, ALUSrc, RegWrite;
    wire [1:0] ALUOp;

    //------------- EX Stage Wires (from ID/EX) -------------
    wire EX_ALUSrc, EX_MemRead, EX_MemWrite, EX_MemtoReg, EX_RegWrite, EX_branch;
    wire [1:0] EX_ALUOp;
    wire [31:0] EX_PC, EX_read_data1, EX_read_data2, EX_imm;
    wire [4:0] EX_rd;
    wire [3:0] EX_funct4;

    wire [31:0] EX_alu_in2;
    wire [3:0]  ALUctrl;
    wire [31:0] alu_result;
    wire zero;

    //------------- MEM Stage Wires (from EX/MEM) -------------
    wire MEM_MemRead, MEM_MemWrite, MEM_MemtoReg, MEM_RegWrite, MEM_branch;
    wire [31:0] MEM_alu_result, MEM_write_data, MEM_PC;
    wire [4:0]  MEM_rd;
    wire        MEM_zero;
    wire [31:0] MEM_imm;

    wire [31:0] mem_data;
    wire [31:0] branch_addr;

    //------------- WB Stage Wires (from MEM/WB) -------------
    wire WB_MemtoReg, WB_RegWrite;
    wire [31:0] WB_alu_result, WB_mem_data;
    wire [4:0] WB_rd;
    wire [31:0] WB_write_data;


    //=====================================================
    // IF STAGE
    //=====================================================

    pc PC_inst(
        .clk(clk), .reset(reset),
        .pc_in(pc_next),
        .pc_out(pc_out)
    );

    instruction_mem IM_inst(
        .clk(clk),
        .addr(pc_out),
        .instr(instr),
        .reset(reset)
    );

    pc_adder PCA_inst(
        .pc_in(pc_out),
        .pc_next(pc_plus4)
    );

    IF_ID IFID_inst(
        .clk(clk), .reset(reset),
        .IF_PC(pc_out),
        .IF_Instr(instr),
        .ID_PC(ID_PC),
        .ID_Instr(ID_Instr)
    );


    //=====================================================
    // ID STAGE
    //=====================================================

    imm_gen IG_inst(
        .instr(ID_Instr),
        .imm(imm)
    );

    controlunit CU_inst(
        .instruction(ID_Instr[6:0]),
        .branch(branch),
        .Memread(MemRead),
        .MemtoReg(MemtoReg),
        .ALUOp(ALUOp),
        .MemWrite(MemWrite),
        .ALUSrc(ALUSrc),
        .Reg_write(RegWrite)
    );

    regfile RF_inst(
        .clk(clk),
        .RegWrite(WB_RegWrite),            // <- Pipeline version
        .rs1(ID_Instr[19:15]),
        .rs2(ID_Instr[24:20]),
        .rd(WB_rd),                        // <- Writeback stage rd
        .write_data(WB_write_data),        // <- Final WB data
        .read_data1(read_data1),
        .read_data2(read_data2)
    );


    //=====================================================
    // ID/EX PIPELINE REGISTER
    //=====================================================

    ID_EX IDEX_inst(
        .clk(clk), .reset(reset),

        .ID_ALUSrc(ALUSrc),
        .ID_ALUOp(ALUOp),
        .ID_MemRead(MemRead),
        .ID_MemWrite(MemWrite),
        .ID_MemtoReg(MemtoReg),
        .ID_RegWrite(RegWrite),
        .ID_branch(branch),

        .ID_PC(ID_PC),
        .ID_read_data1(read_data1),
        .ID_read_data2(read_data2),
        .ID_imm(imm),

        .ID_rd(ID_Instr[11:7]),
        .ID_funct4({ID_Instr[30], ID_Instr[14:12]}),

        .EX_ALUSrc(EX_ALUSrc),
        .EX_ALUOp(EX_ALUOp),
        .EX_MemRead(EX_MemRead),
        .EX_MemWrite(EX_MemWrite),
        .EX_MemtoReg(EX_MemtoReg),
        .EX_RegWrite(EX_RegWrite),
        .EX_branch(EX_branch),

        .EX_PC(EX_PC),
        .EX_read_data1(EX_read_data1),
        .EX_read_data2(EX_read_data2),
        .EX_imm(EX_imm),

        .EX_rd(EX_rd),
        .EX_funct4(EX_funct4)
    );


    //=====================================================
    // EX STAGE
    //=====================================================

    mux2x1 #(.WIDTH(32)) MUX_ALUSrc_EX_inst(
        .a(EX_read_data2),
        .b(EX_imm),
        .sel(EX_ALUSrc),
        .y(EX_alu_in2)
    );

    alu_control ALUCTRL_EX_inst(
        .ALUOp(EX_ALUOp),
        .funct(EX_funct4),
        .operation(ALUctrl)
    );

    alu ALU_inst(
        .A(EX_read_data1),
        .B(EX_alu_in2),
        .ALUcontrol(ALUctrl),
        .result(alu_result),
        .zero(zero)
    );

    branch_adder BA_inst(
        .pc_in(EX_PC),
        .imm(EX_imm),
        .branch_addr(branch_addr)
    );


    //=====================================================
    // EX/MEM PIPELINE REGISTER
    //=====================================================

    EX_MEM EXMEM_inst(
        .clk(clk), .reset(reset),

        .EX_branch(EX_branch),
        .EX_MemRead(EX_MemRead),
        .EX_MemWrite(EX_MemWrite),
        .EX_MemtoReg(EX_MemtoReg),
        .EX_RegWrite(EX_RegWrite),

        .EX_zero(zero),
        .EX_alu_result(alu_result),
        .EX_write_data(EX_read_data2),
        .EX_rd(EX_rd),
        .EX_PC(EX_PC),
        .EX_imm(EX_imm),

        .MEM_branch(MEM_branch),
        .MEM_MemRead(MEM_MemRead),
        .MEM_MemWrite(MEM_MemWrite),
        .MEM_MemtoReg(MEM_MemtoReg),
        .MEM_RegWrite(MEM_RegWrite),

        .MEM_zero(MEM_zero),
        .MEM_alu_result(MEM_alu_result),
        .MEM_write_data(MEM_write_data),
        .MEM_rd(MEM_rd),
        .MEM_PC(MEM_PC),
        .MEM_imm(MEM_imm)
    );


    //=====================================================
    // MEM STAGE
    //=====================================================

    data_mem DM_inst(
        .clk(clk),
        .MemRead(MEM_MemRead),
        .MemWrite(MEM_MemWrite),
        .addr(MEM_alu_result),
        .write_data(MEM_write_data),
        .read_data(mem_data)
    );

    // Branch decision resolved in MEM stage
    assign pc_next = (MEM_branch & MEM_zero) ? branch_addr : pc_plus4;


    //=====================================================
    // MEM/WB PIPELINE REGISTER
    //=====================================================

    MEM_WB MEMWB_inst(
        .clk(clk), .reset(reset),

        .MEM_MemtoReg(MEM_MemtoReg),
        .MEM_RegWrite(MEM_RegWrite),
        .MEM_alu_result(MEM_alu_result),
        .MEM_mem_data(mem_data),
        .MEM_rd(MEM_rd),

        .WB_MemtoReg(WB_MemtoReg),
        .WB_RegWrite(WB_RegWrite),
        .WB_alu_result(WB_alu_result),
        .WB_mem_data(WB_mem_data),
        .WB_rd(WB_rd)
    );


    //=====================================================
    // WB STAGE
    //=====================================================

    mux2x1 #(.WIDTH(32)) MUX_WB_inst(
        .a(WB_alu_result),
        .b(WB_mem_data),
        .sel(WB_MemtoReg),
        .y(WB_write_data)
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

