//=====================================================
// RISC-V Pipelined Processor with Forwarding & Hazard Detection
//=====================================================

//------------------------------
// Hazard Detection Unit
//------------------------------
module HazardDetectionUnit(
    input [4:0] IF_ID_rs1,
    input [4:0] IF_ID_rs2,
    input [4:0] ID_EX_rd,
    input ID_EX_MemRead,
    output reg PCWrite,
    output reg IF_ID_Write,
    output reg ID_EX_Flush_Mux // 1 = Select NOP (Stall), 0 = Normal
);
    always @(*) begin
        // Load-Use Hazard Detection
        // If instruction in EX is a Load and its destination matches 
        // source registers of the instruction in ID.
        if (ID_EX_MemRead && ((ID_EX_rd == IF_ID_rs1) || (ID_EX_rd == IF_ID_rs2))) begin
            PCWrite = 0;           // Stall PC
            IF_ID_Write = 0;       // Stall IF/ID pipeline reg
            ID_EX_Flush_Mux = 1;   // Insert Bubble in ID/EX
        end else begin
            PCWrite = 1;
            IF_ID_Write = 1;
            ID_EX_Flush_Mux = 0;
        end
    end
endmodule

//------------------------------
// Program Counter (Updated with Enable)
//------------------------------
module pc(
    input clk, 
    input reset, 
    input write_en,       // New: Stall control
    input [31:0] pc_in, 
    output reg [31:0] pc_out
);
    always @(posedge clk or posedge reset) begin
        if (reset)
            pc_out <= 0;
        else if (write_en) // Only update if enabled
            pc_out <= pc_in;
    end
endmodule

//------------------------------
// IF/ID Pipeline Register (Updated with Enable & Flush)
//------------------------------
module IF_ID (
    input  wire        clk,
    input  wire        reset,
    input  wire        write_en, // New: Stall control
    input  wire        flush,    // New: Branch flush
    input  wire [31:0] IF_PC,
    input  wire [31:0] IF_Instr,
    output reg  [31:0] ID_PC,
    output reg  [31:0] ID_Instr
);
    always @(posedge clk or posedge reset) begin
        if (reset || flush) begin
            ID_PC    <= 32'b0;
            ID_Instr <= 32'b0;
        end else if (write_en) begin
            ID_PC    <= IF_PC;
            ID_Instr <= IF_Instr;
        end
        // If !write_en, retain value (Stall)
    end
endmodule

//------------------------------
// ID/EX Pipeline Register (Updated with Flush)
//------------------------------
module ID_EX (
    input  wire        clk,
    input  wire        reset,
    input  wire        flush, // New: Flush for stalls/branches

    // Control signals
    input  wire        ID_ALUSrc,
    input  wire [1:0]  ID_ALUOp,
    input  wire        ID_MemRead,
    input  wire        ID_MemWrite,
    input  wire        ID_MemtoReg,
    input  wire        ID_RegWrite,
    input  wire        ID_branch,

    // Data
    input  wire [31:0] ID_PC,
    input  wire [31:0] ID_read_data1,
    input  wire [31:0] ID_read_data2,
    input  wire [31:0] ID_imm,

    // Instruction fields
    input  wire [4:0]  ID_rd,
    input  wire [4:0]  ID_rs1,
    input  wire [4:0]  ID_rs2,
    input  wire [3:0]  ID_funct4,

    // Outputs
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
    output reg [4:0]  EX_rs1,
    output reg [4:0]  EX_rs2,
    output reg [3:0]  EX_funct4
);

    always @(posedge clk or posedge reset) begin
        if (reset || flush) begin
            // Synchronous flush/reset clears control signals to 0 (Bubble)
            EX_ALUSrc     <= 0; EX_ALUOp <= 2'b00; EX_MemRead <= 0;
            EX_MemWrite   <= 0; EX_MemtoReg <= 0; EX_RegWrite <= 0;
            EX_branch     <= 0;
            EX_PC         <= 0; EX_read_data1 <= 0; EX_read_data2 <= 0;
            EX_imm        <= 0;
            EX_rd         <= 0; EX_rs1 <= 0; EX_rs2 <= 0; EX_funct4 <= 0;
        end else begin
            EX_ALUSrc     <= ID_ALUSrc; EX_ALUOp <= ID_ALUOp; EX_MemRead <= ID_MemRead;
            EX_MemWrite   <= ID_MemWrite; EX_MemtoReg <= ID_MemtoReg; EX_RegWrite <= ID_RegWrite;
            EX_branch     <= ID_branch;
            EX_PC         <= ID_PC; EX_read_data1 <= ID_read_data1; EX_read_data2 <= ID_read_data2;
            EX_imm        <= ID_imm;
            EX_rd         <= ID_rd; 
            EX_rs1        <= ID_rs1;
            EX_rs2        <= ID_rs2;
            EX_funct4     <= ID_funct4;
        end
    end
endmodule

//------------------------------
// EX_MEM Pipeline (Updated with Flush)
//------------------------------
module EX_MEM (
    input clk, input reset,
    input flush, // New: Flush for control hazards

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
        if (reset || flush) begin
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
// Unchanged Modules (Pass-through for completeness)
//------------------------------
module pc_adder(input [31:0] pc_in, output [31:0] pc_next);
    assign pc_next = pc_in + 4;
endmodule

module branch_adder(input [31:0] pc_in, input [31:0] imm, output [31:0] branch_addr);
    assign branch_addr = pc_in + imm;
endmodule

module mux2x1 #(parameter WIDTH = 32)(input [WIDTH-1:0] a, b, input sel, output [WIDTH-1:0] y);
    assign y = sel ? b : a;
endmodule

module mux3x1 #(parameter WIDTH = 32)(input [WIDTH-1:0] a, b, c, input [1:0] sel, output reg [WIDTH-1:0] y);
    always @(*) case(sel) 2'b00: y = a; 2'b01: y = b; 2'b10: y = c; default: y = a; endcase
endmodule

module ForwardingUnit (input [4:0] EX_rs1, EX_rs2, MEM_rd, WB_rd, input MEM_RegWrite, WB_RegWrite, output reg [1:0] ForwardA, ForwardB);
    always @(*) begin
        if (MEM_RegWrite && (MEM_rd != 0) && (MEM_rd == EX_rs1)) ForwardA = 2'b10;
        else if (WB_RegWrite && (WB_rd != 0) && (WB_rd == EX_rs1)) ForwardA = 2'b01;
        else ForwardA = 2'b00;

        if (MEM_RegWrite && (MEM_rd != 0) && (MEM_rd == EX_rs2)) ForwardB = 2'b10;
        else if (WB_RegWrite && (WB_rd != 0) && (WB_rd == EX_rs2)) ForwardB = 2'b01;
        else ForwardB = 2'b00;
    end
endmodule

module instruction_mem(input clk, input wire [31:0] addr, output reg [31:0] instr, input reset);
    parameter depth = 1024;
    reg [31:0] mem[0:depth-1];
    integer k;
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            for (k = 0; k < depth; k = k + 1) mem[k] <= 32'b0;
            // Test Instructions:
            // 1. Load-Use Hazard
            mem[0] <= 32'b00000000000000000000000000000000; // nop
            mem[1] <= 32'b00000000000100000010000010000011; // lw x1, 1(x0)
            mem[2] <= 32'b00000000000100000000000100010011; // addi x2, x0, 1
            mem[3] <= 32'b00000000000100000000000110110011; // add x3, x0, x1  <-- HAZARD! (Uses x1 immediately after load)
            mem[4] <= 32'b00000000000000000000000000000000; // nop
            instr <= 32'b0;
        end else instr <= mem[addr >> 2];
    end
endmodule

module data_mem(input clk, MemRead, MemWrite, input [31:0] addr, write_data, output [31:0] read_data);
    reg [31:0] mem [0:255];
    always @(posedge clk) if (MemWrite) mem[addr[9:2]] <= write_data;
    assign read_data = (MemRead) ? mem[addr[9:2]] : 32'b0;
endmodule

module regfile(input clk, RegWrite, input [4:0] rs1, rs2, rd, input [31:0] write_data, output [31:0] read_data1, read_data2);
    reg [31:0] regs [0:31];
    integer i;
    initial for(i=0; i<32; i=i+1) regs[i] = 0;
    always @(posedge clk) if (RegWrite && rd != 0) regs[rd] <= write_data;
    assign read_data1 = (rs1 == 0) ? 0 : regs[rs1];
    assign read_data2 = (rs2 == 0) ? 0 : regs[rs2];
endmodule

module imm_gen(input [31:0] instr, output reg [31:0] imm);
    always @(*) begin
        case (instr[6:0])
            7'b0000011, 7'b0010011: imm = {{20{instr[31]}}, instr[31:20]};
            7'b0100011: imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            7'b1100011: imm = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
            default: imm = 32'b0;
        endcase
    end
endmodule

module controlunit (input [6:0] instruction, output reg branch, Memread, MemtoReg, output reg [1:0] ALUOp, output reg MemWrite, ALUSrc, Reg_write);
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

module alu_control(input [1:0] ALUOp, input [3:0] funct, output reg [3:0] operation);
    always @(*) begin
        case (ALUOp)
            2'b00: operation = 4'b0010; // add
            2'b01: operation = 4'b0110; // sub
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

module MEM_WB(
    input clk, input reset,
    input MEM_MemtoReg, MEM_RegWrite,
    input [31:0] MEM_alu_result, MEM_mem_data,
    input [4:0]  MEM_rd,
    output reg WB_MemtoReg, WB_RegWrite,
    output reg [31:0] WB_alu_result, WB_mem_data,
    output reg [4:0]  WB_rd
);
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            WB_MemtoReg <= 0; WB_RegWrite <= 0; WB_alu_result <= 0; WB_mem_data <= 0; WB_rd <= 0;
        end else begin
            WB_MemtoReg <= MEM_MemtoReg; WB_RegWrite <= MEM_RegWrite;
            WB_alu_result <= MEM_alu_result; WB_mem_data <= MEM_mem_data; WB_rd <= MEM_rd;
        end
    end
endmodule

//=====================================================
// TOP MODULE (UPDATED WITH HAZARD DETECTION)
//=====================================================
module tope(input clk, input reset);

    //------------- Internal Wires -------------
    wire [31:0] pc_out, pc_next, pc_plus4, instr;
    wire [31:0] ID_PC, ID_Instr, read_data1, read_data2, imm;
    
    // Control Signals (ID)
    wire branch, MemRead, MemtoReg, MemWrite, ALUSrc, RegWrite;
    wire [1:0] ALUOp;
    
    // EX Stage Wires
    wire EX_ALUSrc, EX_MemRead, EX_MemWrite, EX_MemtoReg, EX_RegWrite, EX_branch;
    wire [1:0] EX_ALUOp;
    wire [31:0] EX_PC, EX_read_data1, EX_read_data2, EX_imm;
    wire [4:0] EX_rd, EX_rs1, EX_rs2;
    wire [3:0] EX_funct4;
    wire [31:0] EX_alu_in2;
    wire [3:0]  ALUctrl;
    wire [31:0] alu_result;
    wire zero;

    // Forwarding Wires
    wire [1:0] ForwardA, ForwardB;
    wire [31:0] ALU_A_Forwarded, ALU_B_Forwarded;

    // Hazard Detection Wires
    wire PCWrite, IF_ID_Write, Stall_Flush_Mux;
    
    // Flush Wires (for Branch Control)
    wire Branch_Taken;
    wire IF_Flush, ID_Flush, EX_Flush;

    // MEM Stage Wires
    wire MEM_MemRead, MEM_MemWrite, MEM_MemtoReg, MEM_RegWrite, MEM_branch;
    wire [31:0] MEM_alu_result, MEM_write_data, MEM_PC, MEM_imm;
    wire [4:0]  MEM_rd;
    wire        MEM_zero;
    wire [31:0] mem_data;
    wire [31:0] branch_addr;

    // WB Stage Wires
    wire WB_MemtoReg, WB_RegWrite;
    wire [31:0] WB_alu_result, WB_mem_data, WB_write_data;
    wire [4:0] WB_rd;

    //=====================================================
    // LOGIC: Branch Flushing & Hazard Control
    //=====================================================
    // If branch is taken in MEM stage, flush previous stages
    assign Branch_Taken = MEM_branch & MEM_zero;
    assign IF_Flush = Branch_Taken; 
    
    // ID Flush Logic: Flush if Branch Taken OR Load-Use Stall
    assign ID_Flush = Branch_Taken || Stall_Flush_Mux; 
    
    assign EX_Flush = Branch_Taken; 

    // Mux to Zero out Control Signals if Stalling
    // Note: ID_Flush handle by Pipeline Register synchronous clear, 
    // so we pass 'Stall_Flush_Mux' into ID/EX as part of flush logic or similar.
    // In this design, 'ID_Flush' above combines both conditions.

    //=====================================================
    // STAGES
    //=====================================================

    // --- IF Stage ---
    pc PC_inst(.clk(clk), .reset(reset), .write_en(PCWrite), .pc_in(pc_next), .pc_out(pc_out));
    
    instruction_mem IM_inst(.clk(clk), .addr(pc_out), .instr(instr), .reset(reset));
    
    pc_adder PCA_inst(.pc_in(pc_out), .pc_next(pc_plus4));
    
    IF_ID IFID_inst(
        .clk(clk), .reset(reset), .write_en(IF_ID_Write), .flush(IF_Flush),
        .IF_PC(pc_out), .IF_Instr(instr), 
        .ID_PC(ID_PC), .ID_Instr(ID_Instr)
    );

    // --- ID Stage ---
    HazardDetectionUnit HDU_inst(
        .IF_ID_rs1(ID_Instr[19:15]), .IF_ID_rs2(ID_Instr[24:20]),
        .ID_EX_rd(EX_rd), .ID_EX_MemRead(EX_MemRead),
        .PCWrite(PCWrite), .IF_ID_Write(IF_ID_Write), .ID_EX_Flush_Mux(Stall_Flush_Mux)
    );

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

    // --- ID/EX Pipeline Register ---
    ID_EX IDEX_inst(
        .clk(clk), .reset(reset), .flush(ID_Flush), // Flushes on Branch OR Load-Use
        .ID_ALUSrc(ALUSrc), .ID_ALUOp(ALUOp), .ID_MemRead(MemRead), .ID_MemWrite(MemWrite),
        .ID_MemtoReg(MemtoReg), .ID_RegWrite(RegWrite), .ID_branch(branch),
        .ID_PC(ID_PC), .ID_read_data1(read_data1), .ID_read_data2(read_data2), .ID_imm(imm),
        .ID_rd(ID_Instr[11:7]), .ID_rs1(ID_Instr[19:15]), .ID_rs2(ID_Instr[24:20]),
        .ID_funct4({ID_Instr[30], ID_Instr[14:12]}),
        // Outputs
        .EX_ALUSrc(EX_ALUSrc), .EX_ALUOp(EX_ALUOp), .EX_MemRead(EX_MemRead), .EX_MemWrite(EX_MemWrite),
        .EX_MemtoReg(EX_MemtoReg), .EX_RegWrite(EX_RegWrite), .EX_branch(EX_branch),
        .EX_PC(EX_PC), .EX_read_data1(EX_read_data1), .EX_read_data2(EX_read_data2), .EX_imm(EX_imm),
        .EX_rd(EX_rd), .EX_rs1(EX_rs1), .EX_rs2(EX_rs2), .EX_funct4(EX_funct4)
    );

    // --- EX Stage ---
    ForwardingUnit FU_inst (
        .EX_rs1(EX_rs1), .EX_rs2(EX_rs2),
        .MEM_rd(MEM_rd), .MEM_RegWrite(MEM_RegWrite),
        .WB_rd(WB_rd), .WB_RegWrite(WB_RegWrite),
        .ForwardA(ForwardA), .ForwardB(ForwardB)
    );

    mux3x1 #(.WIDTH(32)) MUX_ForwardA (.a(EX_read_data1), .b(WB_write_data), .c(MEM_alu_result), .sel(ForwardA), .y(ALU_A_Forwarded));
    mux3x1 #(.WIDTH(32)) MUX_ForwardB (.a(EX_read_data2), .b(WB_write_data), .c(MEM_alu_result), .sel(ForwardB), .y(ALU_B_Forwarded));

    mux2x1 #(.WIDTH(32)) MUX_ALUSrc (.a(ALU_B_Forwarded), .b(EX_imm), .sel(EX_ALUSrc), .y(EX_alu_in2));

    alu_control ALUCTRL (.ALUOp(EX_ALUOp), .funct(EX_funct4), .operation(ALUctrl));
    alu ALU (.A(ALU_A_Forwarded), .B(EX_alu_in2), .ALUcontrol(ALUctrl), .result(alu_result), .zero(zero));
    branch_adder BA (.pc_in(EX_PC), .imm(EX_imm), .branch_addr(branch_addr));

    // --- EX/MEM Pipeline Register ---
    EX_MEM EXMEM_inst(
        .clk(clk), .reset(reset), .flush(EX_Flush),
        .EX_branch(EX_branch), .EX_MemRead(EX_MemRead), .EX_MemWrite(EX_MemWrite),
        .EX_MemtoReg(EX_MemtoReg), .EX_RegWrite(EX_RegWrite),
        .EX_zero(zero), .EX_alu_result(alu_result), .EX_write_data(ALU_B_Forwarded),
        .EX_rd(EX_rd), .EX_PC(EX_PC), .EX_imm(EX_imm),
        
        .MEM_branch(MEM_branch), .MEM_MemRead(MEM_MemRead), .MEM_MemWrite(MEM_MemWrite),
        .MEM_MemtoReg(MEM_MemtoReg), .MEM_RegWrite(MEM_RegWrite),
        .MEM_zero(MEM_zero), .MEM_alu_result(MEM_alu_result), .MEM_write_data(MEM_write_data),
        .MEM_rd(MEM_rd), .MEM_PC(MEM_PC), .MEM_imm(MEM_imm)
    );

    // --- MEM Stage ---
    data_mem DM_inst(.clk(clk), .MemRead(MEM_MemRead), .MemWrite(MEM_MemWrite), .addr(MEM_alu_result), .write_data(MEM_write_data), .read_data(mem_data));

    assign pc_next = (MEM_branch & MEM_zero) ? branch_addr : pc_plus4;

    // --- MEM/WB Pipeline Register ---
    MEM_WB MEMWB_inst(
        .clk(clk), .reset(reset),
        .MEM_MemtoReg(MEM_MemtoReg), .MEM_RegWrite(MEM_RegWrite),
        .MEM_alu_result(MEM_alu_result), .MEM_mem_data(mem_data), .MEM_rd(MEM_rd),
        .WB_MemtoReg(WB_MemtoReg), .WB_RegWrite(WB_RegWrite),
        .WB_alu_result(WB_alu_result), .WB_mem_data(WB_mem_data), .WB_rd(WB_rd)
    );

    // --- WB Stage ---
    mux2x1 #(.WIDTH(32)) MUX_WB (.a(WB_alu_result), .b(WB_mem_data), .sel(WB_MemtoReg), .y(WB_write_data));

endmodule

//------------------------------
// Testbench
//------------------------------
module RISCV_tb();
    reg clk, reset;
    tope DUT(clk, reset);

    initial begin
        $dumpfile("riscv_hazard.vcd");
        $dumpvars(0, RISCV_tb);
    end

    initial begin
        clk = 0; reset = 1;
        #5 reset = 0;
    end

    always #5 clk = ~clk;

    initial begin
        #300 $finish;
    end
endmodule
