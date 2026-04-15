//=============================================================
// Program Counter
//=============================================================
module pc(clk, reset, pcin, pcout);
    input clk, reset;
    input [31:0] pcin;
    output reg [31:0] pcout;

    always @(posedge clk or posedge reset) begin
        if (reset)
            pcout <= 32'b0;
        else
            pcout <= pcin;
    end
endmodule

//=============================================================
// PC + 4 Adder
//=============================================================
module pc_adder(from_pc, pc_next);
    input [31:0] from_pc;
    output [31:0] pc_next;

    assign pc_next = from_pc + 4;
endmodule

//=============================================================
//Instruction Memory
//=============================================================
module instruction_mem(
    input clk,
    input [31:0] addr,
    output reg [31:0] instr,
    input reset
);

parameter depth = 1024;
reg [31:0] mem[0:depth-1];

always @(posedge clk) begin
    if ((addr >> 2) < depth) begin
        instr <= mem[addr >> 2];
    end else begin
        instr <= 32'h00000000;
    end
end

integer k;

always @(posedge clk or posedge reset) begin
    if (reset) begin
        for (k = 0; k < depth; k = k + 1)
            mem[k] = 32'b0;
        // R-type Instruction
        mem[0]  = 32'b00000000000000000000000000000000; // nop
        mem[1]  = 32'b00000001100110000000011010110011; // add x13, x16, x25
        mem[2]  = 32'b01000000001101000000001010110011; // sub x5, x8, x3
        mem[3]  = 32'b00000000001100100111001110110011; // and x7, x4, x3
        mem[4]  = 32'b00000000001000011110001000110011; // or  x4, x3, x2
        mem[5]  = 32'b00000000001000011100001000110011; // xor x4, x3, x2
        mem[6]  = 32'b00000000010100011001001000110011; // sll x4, x3, x5
        mem[7]  = 32'b01000000001000011101001010110011; // sra x5, x3, x2
        mem[8]  = 32'b00000000001000011010001010110011; // slt x5, x3, x2

        // I-type Instruction                                                       
        mem[9]  = 32'b00000000001010101000101100010011; // addi x22, x21, 2
        mem[10] = 32'b00000000001101000110010010010011; // ori  x9, x8, 3
        mem[11] = 32'b00000000001100011111000110010011; // andi x3, x3, 3
        mem[12] = 32'b00000000011000011001000110010011; // slli x3, x3, 6
        mem[13] = 32'b00000000001000011101000110010011; // srli x3, x3, 2
        mem[14] = 32'b01000000001100011101001010010011; // srai x5, x3, 3
    end
end

endmodule
//=============================================================
// Branch Target Adder (PC + Immediate)
//=============================================================
module branch_adder(from_pc, imm, branch_target);
    input [31:0] from_pc, imm;
    output [31:0] branch_target;

    assign branch_target = from_pc + imm;
endmodule

//=============================================================
// 2x1 MUX for Next PC Selection
//=============================================================
module mux2x1(in0, in1, sel, out);
    input [31:0] in0, in1;
    input sel;
    output [31:0] out;

    assign out = sel ? in1 : in0;
endmodule


//______________________________________________________________________________
//      ALU
//______________________________________________________________________________

module alu(
	input [31:0] a,
	input [31:0] b,
	input [3:0] control,
	output reg [31:0] alu_out,
	output reg zero
);
	always @(*) begin
		case(control)
			4'b0000: alu_out = a & b;
			4'b0001: alu_out = a | b;
			4'b0010: alu_out = a + b;
			4'b0110: alu_out = a - b;
			4'b0011: alu_out = ~a;
			4'b1101: alu_out = a ^ b; 
			4'b0100: alu_out = ~(a & b);
			4'b0111: alu_out = ~(a | b);
			4'b1001: alu_out = a << b[4:0];
			4'b1010: alu_out = a >> b[4:0];
			4'b1011: alu_out = $signed (a) >>> b[4:0];
			4'b1000: alu_out = ($signed (a) < $signed(b)) ? 32'b1 : 32'b0;
			default: alu_out = 32'b0;
		endcase
		zero = (alu_out == 32'b0);
	end
endmodule

//______________________________________________________________________________
//      ALU_Control
//______________________________________________________________________________
module alu_control(
	input [1:0] ALUOp,
	input [6:0] funct7,
	input [2:0] funct3,
	output reg [3:0] control
);
	always @(*) begin
		case ({ALUOp, funct7, funct3})
			12'b00_0000000_000: control = 4'b0000;
			12'b00_0000000_001: control = 4'b0001;
			12'b10_0000000_000: control = 4'b0010;
			12'b10_0100000_000: control = 4'b0110;
			12'b10_0000000_111: control = 4'b0011;
			12'b00_0000000_100: control = 4'b1101;
			12'b00_0100000_000: control = 4'b0100;
			12'b00_0100000_001: control = 4'b0111;
			12'b10_0000000_001: control = 4'b1001;
			12'b10_0000000_101: control = 4'b1010;
			12'b10_0100000_101: control = 4'b1011;
			12'b10_0000000_010: control = 4'b1000;
		default:		    control = 4'b0000;
		endcase
	end
endmodule
//=============================================================
// RISCV Top-level Integration
//=============================================================
module RISCV_instantiate(
    input clk, reset,
    input Branch,              // Renamed from PCSrc to represent the branch control signal
    input [31:0] imm,          // Immediate value for branch offset
    input [1:0] ALUOp,
    input [6:0] funct7,
    input [2:0] funct3,
    input [31:0] a,            // ALU operand A (e.g., from rs1)
    input [31:0] b,             // ALU operand B (e.g., from rs2)
    output [31:0] instr
);

    // Intermediate wires
    wire [31:0] pctoadder, addertopc, branch_target, pcin;
    wire [3:0] control;
    wire [31:0] alu_out;
    wire zero;
    wire PCSrc;                // Internal PCSrc based on Branch & zero

    // Program Counter
    pc PC (.clk(clk), .reset(reset), .pcin(pcin), .pcout(pctoadder));

    // PC + 4 Adder
    pc_adder PCA (.from_pc(pctoadder), .pc_next(addertopc));

    // Branch Target Adder (PC + Immediate)
    branch_adder BTA (.from_pc(pctoadder), .imm(imm), .branch_target(branch_target));

    // Instruction Memory
    instruction_mem IM (.clk(clk), .addr(pctoadder), .instr(instr), .reset(reset));

    // ALU Control
    alu_control AC (.ALUOp(ALUOp), .funct7(funct7), .funct3(funct3), .control(control));

    // ALU
    alu ALU (.a(a), .b(b), .control(control), .alu_out(alu_out), .zero(zero));

    // Compute PCSrc for branch (assuming beq-like behavior: branch if zero)
    assign PCSrc = Branch & zero;

    // 2x1 MUX to choose next PC
    mux2x1 MUX (.in0(addertopc), .in1(branch_target), .sel(PCSrc), .out(pcin));

endmodule

//=============================================================
// Testbench
//=============================================================
module RISCV_Instantiate_tb;

    reg clk, reset;
    reg Branch;
    reg [31:0] imm;
    reg [1:0] ALUOp;
    reg [6:0] funct7;
    reg [2:0] funct3;
    reg [31:0] a, b;
    wire [31:0] instr;

    RISCV_instantiate UUT (
        .clk(clk),
        .reset(reset),
        .Branch(Branch),
        .imm(imm),
        .ALUOp(ALUOp),
        .funct7(funct7),
        .funct3(funct3),
        .a(a),
        .b(b),
        .instr(instr)
    );

    initial begin
        clk = 0;
        forever #50 clk = ~clk;
    end

    // Reset and control signal generation
    initial begin
        reset = 1'b1;
        Branch = 1'b0;
        imm = 32'd16;   // Example branch offset
        ALUOp = 2'b10;
        funct7 = 7'b0100000;
        funct3 = 3'b000; // Set for subtract
        a = 32'd5;
        b = 32'd5;       // Equal, so zero should be 1 if subtract
        #100;
        reset = 1'b0;
        #300;

        // Trigger branch (since a == b, zero = 1, PCSrc = Branch & zero = 1)
        Branch = 1'b1;
        #200;

        // Change to unequal to test no branch
        a = 32'd5;
        b = 32'd10;      // Unequal, zero = 0, PCSrc = 0 even if Branch=1
        #100;

        Branch = 1'b0;
        #300;

        $finish;
    end

    initial begin
        $dumpfile("waveform.vcd");
        $dumpvars(0, RISCV_Instantiate_tb);
    end
endmodule
