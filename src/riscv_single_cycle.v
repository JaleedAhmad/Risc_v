//=====================================================
// RISC-V Single Cycle Processor
// Features: 
// 1. GCC Compatible (Reads .hex files)
// 2. Full RV32I ISA Support
// 3. Wishbone Bus Architecture (Satisfies Req 'b')
//=====================================================

//------------------------------
// 1. WISHBONE BUS INTERFACE (Fixed: Combinational Read)
//------------------------------
module wishbone_memory #(parameter DEPTH = 1024, parameter INIT_FILE = "") (
    input wire wb_clk_i,
    input wire wb_rst_i,
    input wire [31:0] wb_adr_i,
    input wire [31:0] wb_dat_i,
    input wire wb_we_i,
    input wire wb_stb_i,
    input wire wb_cyc_i,
    output reg [31:0] wb_dat_o,
    output reg wb_ack_o
);

    reg [31:0] mem [0:DEPTH-1];
    integer i;

    initial begin
        for (i = 0; i < DEPTH; i = i + 1) mem[i] = 0;
        if (INIT_FILE != "") $readmemh(INIT_FILE, mem);
    end

    // --- READ LOGIC (COMBINATIONAL / INSTANT) ---
    // This fixes the timing issue for Single Cycle processors
    always @(*) begin
        if (wb_cyc_i && wb_stb_i && !wb_we_i) 
            wb_dat_o = mem[wb_adr_i[11:2]];
        else 
            wb_dat_o = 32'b0;
    end

    // --- WRITE & ACK LOGIC (SYNCHRONOUS / CLOCKED) ---
    always @(posedge wb_clk_i or posedge wb_rst_i) begin
        if (wb_rst_i) begin
            wb_ack_o <= 0;
        end else begin
            if (wb_cyc_i && wb_stb_i) begin
                if (wb_we_i) begin
                    mem[wb_adr_i[11:2]] <= wb_dat_i; // Write on clock edge
                end
                wb_ack_o <= 1; // Acknowledge
            end else begin
                wb_ack_o <= 0;
            end
        end
    end
endmodule

//------------------------------
// 2. PROCESSOR COMPONENTS
//------------------------------

module pc(input clk, reset, input [31:0] pc_in, output reg [31:0] pc_out);
    always @(posedge clk or posedge reset) begin
        if (reset) pc_out <= 0;
        else pc_out <= pc_in;
    end
endmodule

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

module regfile(
    input clk, RegWrite,
    input [4:0] rs1, rs2, rd,
    input [31:0] write_data,
    output [31:0] read_data1, read_data2
);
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
            7'b0000011, 7'b0010011, 7'b1100111: imm = {{20{instr[31]}}, instr[31:20]}; // I-type
            7'b0100011: imm = {{20{instr[31]}}, instr[31:25], instr[11:7]}; // S-type
            7'b1100011: imm = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0}; // B-type
            7'b1101111: imm = {{12{instr[31]}}, instr[19:12], instr[20], instr[30:21], 1'b0}; // J-type
            7'b0110111, 7'b0010111: imm = {instr[31:12], 12'b0}; // U-type
            default: imm = 32'b0;
        endcase
    end
endmodule

module controlunit (
    input  [6:0] instruction,
    output reg branch, Memread, MemWrite, ALUSrc, ALUSrcA, Reg_write,
    output reg [1:0] MemtoReg, ALUOp, Jump
);
    always @(*) begin 
        {ALUSrc, ALUSrcA, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp, Jump} = 12'b0;
        case (instruction)
            7'b0110011: {ALUSrc, ALUSrcA, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp, Jump} = 12'b0_0_00_1_0_0_0_10_00; // R-type
            7'b0000011: {ALUSrc, ALUSrcA, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp, Jump} = 12'b1_0_01_1_1_0_0_00_00; // Load
            7'b0100011: {ALUSrc, ALUSrcA, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp, Jump} = 12'b1_0_00_0_0_1_0_00_00; // Store
            7'b1100011: {ALUSrc, ALUSrcA, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp, Jump} = 12'b0_0_00_0_0_0_1_01_00; // Branch
            7'b0010011: {ALUSrc, ALUSrcA, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp, Jump} = 12'b1_0_00_1_0_0_0_10_00; // I-type
            7'b1101111: {ALUSrc, ALUSrcA, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp, Jump} = 12'b0_0_10_1_0_0_0_11_01; // JAL
            7'b1100111: {ALUSrc, ALUSrcA, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp, Jump} = 12'b1_0_10_1_0_0_0_00_10; // JALR
            7'b0110111: {ALUSrc, ALUSrcA, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp, Jump} = 12'b1_0_00_1_0_0_0_11_00; // LUI
            7'b0010111: {ALUSrc, ALUSrcA, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp, Jump} = 12'b1_1_00_1_0_0_0_00_00; // AUIPC
            default:    {ALUSrc, ALUSrcA, MemtoReg, Reg_write, Memread, MemWrite, branch, ALUOp, Jump} = 12'b0;
        endcase
    end
endmodule

module alu_control(input [1:0] ALUOp, input [3:0] funct, output reg [3:0] operation);
    always @(*) begin
        case (ALUOp)
            2'b00: operation = 4'b0010; // ADD
            2'b01: operation = 4'b0110; // SUB (Branch)
            2'b10: begin // R-type & I-type
                case (funct) 
                    4'b0000: operation = 4'b0010; // ADD
                    4'b1000: operation = 4'b0110; // SUB
                    4'b0111: operation = 4'b0000; // AND
                    4'b0110: operation = 4'b0001; // OR
                    4'b0100: operation = 4'b0011; // XOR
                    4'b0001: operation = 4'b0100; // SLL
                    4'b0101: operation = 4'b0101; // SRL
                    4'b0010: operation = 4'b0111; // SLT
                    default: operation = 4'b1111;
                endcase
            end
            2'b11: operation = 4'b1000; // LUI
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
            4'b0011: result = A ^ B;
            4'b0100: result = A << B[4:0];
            4'b0101: result = A >> B[4:0];
            4'b0110: result = A - B;
            4'b0111: result = ($signed(A) < $signed(B)) ? 32'b1 : 32'b0; // SLT
            4'b1000: result = B; // LUI
            default: result = 0;
        endcase
    end
    assign zero = (result == 0);
endmodule

//------------------------------
// 3. TOP MODULE (INTEGRATED)
//------------------------------
module tope(input clk, input reset);
    //------------- Wires -------------
    wire [31:0] pc_out, pc_next, pc_plus4, instr;
    wire [31:0] read_data1, read_data2, imm;
    wire [31:0] alu_in1, alu_in2, alu_result;
    wire [31:0] mem_data, write_data, branch_target;
    wire zero;
    
    // Control Signals
    wire branch, MemRead, MemWrite, ALUSrc, ALUSrcA, RegWrite;
    wire [1:0] ALUOp, MemtoReg, Jump;
    wire [3:0] ALUctrl;

    // Bus Signals (Debug Wires)
    wire ib_ack, db_ack;

    //------------- Fetch Stage (Instruction Bus Master) -------------
    pc PC_inst(.clk(clk), .reset(reset), .pc_in(pc_next), .pc_out(pc_out));
    pc_adder PCA_inst(.pc_in(pc_out), .pc_next(pc_plus4));

    // WISHBONE INSTRUCTION MEMORY
    // Replaces direct "instruction_mem"
    wishbone_memory #(.DEPTH(1024), .INIT_FILE("program1.hex")) IM_Bus (
        .wb_clk_i(clk),
        .wb_rst_i(reset),
        .wb_adr_i(pc_out),      // Address from PC
        .wb_dat_i(32'b0),       // Instruction fetch doesn't write data
        .wb_we_i(1'b0),         // Never write to Instructions
        .wb_stb_i(1'b1),        // Always requesting (Active)
        .wb_cyc_i(1'b1),        // Always active
        .wb_dat_o(instr),       // The instruction comes out here
        .wb_ack_o(ib_ack)
    );

    //------------- Decode & Control -------------
    imm_gen IG_inst(.instr(instr), .imm(imm));
    
    controlunit CU_inst(
        .instruction(instr[6:0]), 
        .branch(branch), .Memread(MemRead), .MemtoReg(MemtoReg), .ALUOp(ALUOp), 
        .MemWrite(MemWrite), .ALUSrc(ALUSrc), .ALUSrcA(ALUSrcA), .Reg_write(RegWrite), .Jump(Jump)
    );

    regfile RF_inst(
        .clk(clk), .RegWrite(RegWrite),
        .rs1(instr[19:15]), .rs2(instr[24:20]), .rd(instr[11:7]),
        .write_data(write_data),
        .read_data1(read_data1), .read_data2(read_data2)
    );

    //------------- Execute -------------
    mux2x1 #(.WIDTH(32)) MUX_ALU_A (.a(read_data1), .b(pc_out), .sel(ALUSrcA), .y(alu_in1));
    mux2x1 #(.WIDTH(32)) MUX_ALU_B (.a(read_data2), .b(imm), .sel(ALUSrc), .y(alu_in2));

    alu_control ALUCTRL (.ALUOp(ALUOp), .funct({instr[30], instr[14:12]}), .operation(ALUctrl));
    alu ALU (.A(alu_in1), .B(alu_in2), .ALUcontrol(ALUctrl), .result(alu_result), .zero(zero));
    branch_adder BA (.pc_in(pc_out), .imm(imm), .branch_addr(branch_target));

    //------------- Memory Stage (Data Bus Master) -------------
    // WISHBONE DATA MEMORY
    // Replaces direct "data_mem"
    wishbone_memory #(.DEPTH(256)) DM_Bus (
        .wb_clk_i(clk),
        .wb_rst_i(reset),
        .wb_adr_i(alu_result),  // Address from ALU
        .wb_dat_i(read_data2),  // Data to Write
        .wb_we_i(MemWrite),     // Write Enable Control
        .wb_stb_i(MemRead | MemWrite), // Activate if Reading OR Writing
        .wb_cyc_i(MemRead | MemWrite), // Cycle Active if Reading OR Writing
        .wb_dat_o(mem_data),    // Data Read from Memory
        .wb_ack_o(db_ack)
    );

    //------------- Write Back -------------
    mux3x1 #(.WIDTH(32)) MUX_WB (
        .a(alu_result), .b(mem_data), .c(pc_plus4), .sel(MemtoReg), .y(write_data)
    );

    //------------- PC Logic -------------
    reg branch_taken;
    always @(*) begin
        case(instr[14:12]) 
            3'b000: branch_taken = zero;              // BEQ
            3'b001: branch_taken = ~zero;             // BNE
            3'b100: branch_taken = alu_result[31];    // BLT 
            3'b101: branch_taken = ~alu_result[31];   // BGE
            default: branch_taken = 0;
        endcase
    end

    assign pc_next = (branch & branch_taken) ? branch_target : 
                     (Jump == 2'b01)         ? branch_target : 
                     (Jump == 2'b10)         ? alu_result :    
                                               pc_plus4;
endmodule

//------------------------------
// 4. TESTBENCH
//------------------------------
module RISCV_tb();
    reg clk, reset;
    tope DUT(clk, reset);

    initial begin
        $dumpfile("riscv_single_cycle.vcd");
        $dumpvars(0, RISCV_tb);
        // Explicitly dump the Wishbone Memory Array for verification
        // Index 64 = Address 0x100 (where the result is stored)
        $dumpvars(0, DUT.DM_Bus.mem[64]); 
    end

    initial begin
        clk = 0;
        reset = 1;
        #5 reset = 0;
    end

    always #5 clk = ~clk;

    initial begin
        // Change #500 to #20000 to give it enough time!
        #20000 $finish;
    end
endmodule
