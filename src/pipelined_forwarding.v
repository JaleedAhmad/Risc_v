//=====================================================
// RISC-V Pipelined Processor with Forwarding Unit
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

//------------------------------
// 3x1 Multiplexer (For Forwarding) - NEW MODULE
//------------------------------
module mux3x1 #(parameter WIDTH = 32)
(
    input [WIDTH-1:0] a,       // 00: Original (ID/EX)
    input [WIDTH-1:0] b,       // 01: Forward from WB
    input [WIDTH-1:0] c,       // 10: Forward from MEM
    input [1:0] sel,
    output reg [WIDTH-1:0] y
);
    always @(*) begin
        case(sel)
            2'b00: y = a;
            2'b01: y = b;
            2'b10: y = c;
            default: y = a;
        endcase
    end
endmodule

//------------------------------
// Forwarding Unit - NEW MODULE
//------------------------------
module ForwardingUnit (
    input [4:0] EX_rs1, 
    input [4:0] EX_rs2, 
    input [4:0] MEM_rd, 
    input MEM_RegWrite, 
    input [4:0] WB_rd, 
    input WB_RegWrite, 
    output reg [1:0] ForwardA, 
    output reg [1:0] ForwardB
);
    always @(*) begin
        // Forwarding for Operand A (RS1)
        // EX Hazard (Priority 1): Data is in MEM stage pipeline register
        if (MEM_RegWrite && (MEM_rd != 0) && (MEM_rd == EX_rs1))
            ForwardA = 2'b10;
        // MEM Hazard (Priority 2): Data is in WB stage pipeline register
        else if (WB_RegWrite && (WB_rd != 0) && (WB_rd == EX_rs1))
            ForwardA = 2'b01;
        else
            ForwardA = 2'b00;

        // Forwarding for Operand B (RS2)
        // EX Hazard (Priority 1)
        if (MEM_RegWrite && (MEM_rd != 0) && (MEM_rd == EX_rs2))
            ForwardB = 2'b10;
        // MEM Hazard (Priority 2)
        else if (WB_RegWrite && (WB_rd != 0) && (WB_rd == EX_rs2))
            ForwardB = 2'b01;
        else
            ForwardB = 2'b00;
    end
endmodule

//------------------------------
// IF/ID Pipeline Register
//------------------------------
module IF_ID (
    input  wire        clk,
    input  wire        reset,
    input  wire [31:0] IF_PC,
    input  wire [31:0] IF_Instr,
    output reg  [31:0] ID_PC,
    output reg  [31:0] ID_Instr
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

//------------------------------
// Instruction Memory
//------------------------------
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
                
            // Preload instructions (Test case with hazards)
            mem[0]  <= 32'b00000000000000000000000000000000; // nop
            mem[1]  <= 32'b00000000101000000000000010010011; // addi x1, x0, 10
            mem[2]  <= 32'b00000001010000000000000100010011; // addi x2, x0, 20
            mem[3]  <= 32'b00000000001000001000000110110011; // add x3, x1, x2  (Normal)
            mem[4]  <= 32'b00000000000100011000001000110011; // add x4, x3, x1  (Data Hazard: x3 used immediately)
            mem[5]  <= 32'b00000000001100100000001010110011; // add x5, x4, x3  (Data Hazard: x4 used immediately, x3 from WB)

            instr <= 32'b0;
        end else begin
            instr <= mem[addr >> 2];
        end
    end
endmodule

//------------------------------
// ID/EX Pipeline Register - UPDATED
//------------------------------
module ID_EX (
    input  wire        clk,
    input  wire        reset,

    // control signals
    input  wire        ID_ALUSrc,
    input  wire [1:0]  ID_ALUOp,
    input  wire        ID_MemRead,
    input  wire        ID_MemWrite,
    input  wire        ID_MemtoReg,
    input  wire        ID_RegWrite,
    input  wire        ID_branch,

    // data
    input  wire [31:0] ID_PC,
    input  wire [31:0] ID_read_data1,
    input  wire [31:0] ID_read_data2,
    input  wire [31:0] ID_imm,

    // instruction fields
    input  wire [4:0]  ID_rd,
    input  wire [4:0]  ID_rs1,     // NEW
    input  wire [4:0]  ID_rs2,     // NEW
    input  wire [3:0]  ID_funct4,

    // outputs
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
    output reg [4:0]  EX_rs1,     // NEW
    output reg [4:0]  EX_rs2,     // NEW
    output reg [3:0]  EX_funct4
);

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            EX_ALUSrc     <= 0; EX_ALUOp <= 2'b00; EX_MemRead <= 0;
            EX_MemWrite   <= 0; EX_MemtoReg <= 0; EX_RegWrite <= 0;
            EX_branch     <= 0;
            EX_PC         <= 0; EX_read_data1 <= 0; EX_read_data2 <= 0;
            EX_imm        <= 0;
            EX_rd         <= 0; EX_rs1 <= 0; EX_rs2 <= 0;
            EX_funct4     <= 0;
        end else begin
            EX_ALUSrc     <= ID_ALUSrc; EX_ALUOp <= ID_ALUOp; EX_MemRead <= ID_MemRead;
            EX_MemWrite   <= ID_MemWrite; EX_MemtoReg <= ID_MemtoReg; EX_RegWrite <= ID_RegWrite;
            EX_branch     <= ID_branch;
            EX_PC         <= ID_PC; EX_read_data1 <= ID_read_data1; EX_read_data2 <= ID_read_data2;
            EX_imm        <= ID_imm;
            EX_rd         <= ID_rd; 
            EX_rs1        <= ID_rs1; // Pass RS1
            EX_rs2        <= ID_rs2; // Pass RS2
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
    integer i;
    
    // Initialize registers for simulation clarity
    initial begin
        for(i=0; i<32; i=i+1) regs[i] = 0;
    end

    always @(posedge clk)
        if (RegWrite && rd != 0)
            regs[rd] <= write_data;

    assign read_data1 = (rs1 == 0) ? 0 : regs[rs1];
    assign read_data2 = (rs2 == 0) ? 0 : regs[rs2];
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
// Control Unit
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

    input EX_branch, EX_MemRead, EX_MemWrite, EX_MemtoReg, EX_RegWrite,
    input EX_zero,
    input [31:0] EX_alu_result, EX_write_data,
    input [4:0]  EX_rd,
    input [31:0] EX_PC, EX_imm,

    output reg MEM_branch, MEM_MemRead, MEM_MemWrite, MEM_MemtoReg, MEM_RegWrite,
    output reg MEM_zero,
    output reg [31:0] MEM_alu_result, MEM_write_data,
    output reg [4:0]  MEM_rd,
    output reg [31:0] MEM_PC, MEM_imm
);
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            MEM_branch <= 0; MEM_MemRead <= 0; MEM_MemWrite <= 0; MEM_MemtoReg <= 0; MEM_RegWrite <= 0;
            MEM_zero <= 0; MEM_alu_result <= 0; MEM_write_data <= 0; MEM_rd <= 0; MEM_PC <= 0; MEM_imm <= 0;
        end else begin
            MEM_branch <= EX_branch; MEM_MemRead <= EX_MemRead; MEM_MemWrite <= EX_MemWrite;
            MEM_MemtoReg <= EX_MemtoReg; MEM_RegWrite <= EX_RegWrite;
            MEM_zero <= EX_zero; MEM_alu_result <= EX_alu_result; MEM_write_data <= EX_write_data;
            MEM_rd <= EX_rd; MEM_PC <= EX_PC; MEM_imm <= EX_imm;
        end
    end
endmodule

//------------------------------
// MEM_WB Pipeline
//------------------------------
module MEM_WB(
    input clk, input reset,

    input        MEM_MemtoReg, MEM_RegWrite,
    input [31:0] MEM_alu_result, MEM_mem_data,
    input [4:0]  MEM_rd,

    output reg        WB_MemtoReg, WB_RegWrite,
    output reg [31:0] WB_alu_result, WB_mem_data,
    output reg [4:0]  WB_rd
);
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            WB_MemtoReg <= 0; WB_RegWrite <= 0; WB_alu_result <= 0;
            WB_mem_data <= 0; WB_rd <= 0;
        end else begin
            WB_MemtoReg <= MEM_MemtoReg; WB_RegWrite <= MEM_RegWrite;
            WB_alu_result <= MEM_alu_result; WB_mem_data <= MEM_mem_data;
            WB_rd <= MEM_rd;
        end
    end
endmodule

//=====================================================
// TOP MODULE (UPDATED WITH FORWARDING)
//=====================================================
module tope(input clk, input reset);

    //------------- IF Stage Wires -------------
    wire [31:0] pc_out, pc_next, pc_plus4, instr;

    //------------- ID Stage Wires -------------
    wire [31:0] ID_PC, ID_Instr;
    wire [31:0] read_data1, read_data2, imm;
    wire branch, MemRead, MemtoReg, MemWrite, ALUSrc, RegWrite;
    wire [1:0] ALUOp;

    //------------- EX Stage Wires -------------
    wire EX_ALUSrc, EX_MemRead, EX_MemWrite, EX_MemtoReg, EX_RegWrite, EX_branch;
    wire [1:0] EX_ALUOp;
    wire [31:0] EX_PC, EX_read_data1, EX_read_data2, EX_imm;
    wire [4:0] EX_rd;
    wire [3:0] EX_funct4;
    wire [4:0] EX_rs1, EX_rs2; // NEW WIRES

    wire [31:0] EX_alu_in2;
    wire [3:0]  ALUctrl;
    wire [31:0] alu_result;
    wire zero;

    // Forwarding Wires
    wire [1:0] ForwardA, ForwardB;
    wire [31:0] ALU_A_Forwarded;
    wire [31:0] ALU_B_Forwarded;

    //------------- MEM Stage Wires -------------
    wire MEM_MemRead, MEM_MemWrite, MEM_MemtoReg, MEM_RegWrite, MEM_branch;
    wire [31:0] MEM_alu_result, MEM_write_data, MEM_PC;
    wire [4:0]  MEM_rd;
    wire        MEM_zero;
    wire [31:0] MEM_imm;
    wire [31:0] mem_data;
    wire [31:0] branch_addr;

    //------------- WB Stage Wires -------------
    wire WB_MemtoReg, WB_RegWrite;
    wire [31:0] WB_alu_result, WB_mem_data;
    wire [4:0] WB_rd;
    wire [31:0] WB_write_data;

    //=====================================================
    // IF STAGE
    //=====================================================
    pc PC_inst(.clk(clk), .reset(reset), .pc_in(pc_next), .pc_out(pc_out));
    instruction_mem IM_inst(.clk(clk), .addr(pc_out), .instr(instr), .reset(reset));
    pc_adder PCA_inst(.pc_in(pc_out), .pc_next(pc_plus4));
    IF_ID IFID_inst(.clk(clk), .reset(reset), .IF_PC(pc_out), .IF_Instr(instr), .ID_PC(ID_PC), .ID_Instr(ID_Instr));

    //=====================================================
    // ID STAGE
    //=====================================================
    imm_gen IG_inst(.instr(ID_Instr), .imm(imm));
    
    controlunit CU_inst(
        .instruction(ID_Instr[6:0]), .branch(branch), .Memread(MemRead), 
        .MemtoReg(MemtoReg), .ALUOp(ALUOp), .MemWrite(MemWrite), 
        .ALUSrc(ALUSrc), .Reg_write(RegWrite)
    );

    regfile RF_inst(
        .clk(clk), .RegWrite(WB_RegWrite),
        .rs1(ID_Instr[19:15]), .rs2(ID_Instr[24:20]), .rd(WB_rd),
        .write_data(WB_write_data),
        .read_data1(read_data1), .read_data2(read_data2)
    );

    //=====================================================
    // ID/EX PIPELINE REGISTER
    //=====================================================
    ID_EX IDEX_inst(
        .clk(clk), .reset(reset),
        .ID_ALUSrc(ALUSrc), .ID_ALUOp(ALUOp), .ID_MemRead(MemRead), .ID_MemWrite(MemWrite),
        .ID_MemtoReg(MemtoReg), .ID_RegWrite(RegWrite), .ID_branch(branch),
        .ID_PC(ID_PC), .ID_read_data1(read_data1), .ID_read_data2(read_data2), .ID_imm(imm),
        .ID_rd(ID_Instr[11:7]), 
        .ID_rs1(ID_Instr[19:15]), // CONNECTED
        .ID_rs2(ID_Instr[24:20]), // CONNECTED
        .ID_funct4({ID_Instr[30], ID_Instr[14:12]}),
        
        // Outputs
        .EX_ALUSrc(EX_ALUSrc), .EX_ALUOp(EX_ALUOp), .EX_MemRead(EX_MemRead), .EX_MemWrite(EX_MemWrite),
        .EX_MemtoReg(EX_MemtoReg), .EX_RegWrite(EX_RegWrite), .EX_branch(EX_branch),
        .EX_PC(EX_PC), .EX_read_data1(EX_read_data1), .EX_read_data2(EX_read_data2), .EX_imm(EX_imm),
        .EX_rd(EX_rd), 
        .EX_rs1(EX_rs1), 
        .EX_rs2(EX_rs2),
        .EX_funct4(EX_funct4)
    );

    //=====================================================
    // EX STAGE (UPDATED FOR FORWARDING)
    //=====================================================

    // 1. Forwarding Unit
    ForwardingUnit FU_inst (
        .EX_rs1(EX_rs1),
        .EX_rs2(EX_rs2),
        .MEM_rd(MEM_rd),
        .MEM_RegWrite(MEM_RegWrite),
        .WB_rd(WB_rd),
        .WB_RegWrite(WB_RegWrite),
        .ForwardA(ForwardA),
        .ForwardB(ForwardB)
    );

    // 2. Mux for Forwarding A (Operands: Original, WB result, MEM result)
    mux3x1 #(.WIDTH(32)) MUX_ForwardA (
        .a(EX_read_data1),      // 00: ID/EX Output
        .b(WB_write_data),      // 01: From WB (Mem Hazard)
        .c(MEM_alu_result),     // 10: From MEM (Ex Hazard)
        .sel(ForwardA),
        .y(ALU_A_Forwarded)
    );

    // 3. Mux for Forwarding B
    mux3x1 #(.WIDTH(32)) MUX_ForwardB (
        .a(EX_read_data2),      // 00: ID/EX Output
        .b(WB_write_data),      // 01: From WB
        .c(MEM_alu_result),     // 10: From MEM
        .sel(ForwardB),
        .y(ALU_B_Forwarded)
    );

    // 4. Mux for ALUSrc (Selects between Register/Forwarded Val or Immediate)
    mux2x1 #(.WIDTH(32)) MUX_ALUSrc_EX_inst(
        .a(ALU_B_Forwarded),    // USE FORWARDED VALUE
        .b(EX_imm),
        .sel(EX_ALUSrc),
        .y(EX_alu_in2)
    );

    alu_control ALUCTRL_EX_inst(.ALUOp(EX_ALUOp), .funct(EX_funct4), .operation(ALUctrl));

    alu ALU_inst(
        .A(ALU_A_Forwarded),    // USE FORWARDED VALUE
        .B(EX_alu_in2), 
        .ALUcontrol(ALUctrl), 
        .result(alu_result), 
        .zero(zero)
    );

    branch_adder BA_inst(.pc_in(EX_PC), .imm(EX_imm), .branch_addr(branch_addr));

    //=====================================================
    // EX/MEM PIPELINE REGISTER
    //=====================================================
    EX_MEM EXMEM_inst(
        .clk(clk), .reset(reset),
        .EX_branch(EX_branch), .EX_MemRead(EX_MemRead), .EX_MemWrite(EX_MemWrite),
        .EX_MemtoReg(EX_MemtoReg), .EX_RegWrite(EX_RegWrite),
        .EX_zero(zero), .EX_alu_result(alu_result), 
        .EX_write_data(ALU_B_Forwarded), // Use Forwarded Data for Store instructions
        .EX_rd(EX_rd), .EX_PC(EX_PC), .EX_imm(EX_imm),
        
        .MEM_branch(MEM_branch), .MEM_MemRead(MEM_MemRead), .MEM_MemWrite(MEM_MemWrite),
        .MEM_MemtoReg(MEM_MemtoReg), .MEM_RegWrite(MEM_RegWrite),
        .MEM_zero(MEM_zero), .MEM_alu_result(MEM_alu_result), .MEM_write_data(MEM_write_data),
        .MEM_rd(MEM_rd), .MEM_PC(MEM_PC), .MEM_imm(MEM_imm)
    );

    //=====================================================
    // MEM STAGE
    //=====================================================
    data_mem DM_inst(
        .clk(clk), .MemRead(MEM_MemRead), .MemWrite(MEM_MemWrite),
        .addr(MEM_alu_result), .write_data(MEM_write_data), .read_data(mem_data)
    );

    assign pc_next = (MEM_branch & MEM_zero) ? branch_addr : pc_plus4;

    //=====================================================
    // MEM/WB PIPELINE REGISTER
    //=====================================================
    MEM_WB MEMWB_inst(
        .clk(clk), .reset(reset),
        .MEM_MemtoReg(MEM_MemtoReg), .MEM_RegWrite(MEM_RegWrite),
        .MEM_alu_result(MEM_alu_result), .MEM_mem_data(mem_data), .MEM_rd(MEM_rd),
        .WB_MemtoReg(WB_MemtoReg), .WB_RegWrite(WB_RegWrite),
        .WB_alu_result(WB_alu_result), .WB_mem_data(WB_mem_data), .WB_rd(WB_rd)
    );

    //=====================================================
    // WB STAGE
    //=====================================================
    mux2x1 #(.WIDTH(32)) MUX_WB_inst(
        .a(WB_alu_result), .b(WB_mem_data), .sel(WB_MemtoReg), .y(WB_write_data)
    );

endmodule


//------------------------------
// Testbench
//------------------------------
module RISCV_tb();
    reg clk, reset;
    tope DUT(clk, reset);

    initial begin
        $dumpfile("riscv_forwarding.vcd");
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
