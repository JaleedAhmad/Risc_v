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
        // Initialize memory contents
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

        instr <= 32'b0; // also reset instr
    end else begin
        // Fetch instruction only after reset released
        if (addr >> 2 < depth)
            instr <= mem[addr >> 2];
        else
            instr <= 32'h00000000;
    end
end

endmodule
//=============================================================
// 1KB Data Memory (256 x 32-bit words = 1024 bytes)
// Supports 32-bit read/write, 32-bit address (word-aligned)
//=============================================================
module data_mem (
    input clk,
    input reset,
    input [31:0] addr,         // byte address (only addr[31:2] used for word index)
    input [31:0] write_data,   // data to write
    input memWrite,            // write enable (active high)
    input memRead,             // read enable (active high)
    output reg [31:0] read_data // read data output (combinational)
);

parameter WORDS = 256; // 256 * 4 bytes = 1024 bytes = 1 KB
reg [31:0] mem[0:WORDS-1];
integer i;

// initialize memory on reset (synchronous to clk or async reset behavior as provided)
always @(posedge clk or posedge reset) begin
    if (reset) begin
        for (i = 0; i < WORDS; i = i + 1)
            mem[i] <= 32'b0;
    end else begin
        // Synchronous write when memWrite asserted and address in range
        if (memWrite) begin
            if ((addr >> 2) < WORDS)
                mem[addr >> 2] <= write_data;
            // else address out of range: ignore write
        end
    end
end

// Asynchronous read (combinational) — drives read_data immediately based on addr/memRead
always @(*) begin
    if (memRead) begin
        if ((addr >> 2) < WORDS)
            read_data = mem[addr >> 2];
        else
            read_data = 32'b0; // out-of-range read -> 0
    end else begin
        read_data = 32'b0;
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
	output zero
);
	assign zero = (alu_out == 32'b0);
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
// RISCV Top-level Integration (updated to include Data Memory)
//=============================================================
module RISCV_instantiate(
    input clk, reset,
    input Branch,              // branch control input
    input [31:0] imm,          // Immediate for branch target
    input [1:0] ALUOp,
    input [6:0] funct7,
    input [2:0] funct3,
    input [31:0] a,            // ALU operand A (e.g., rs1)
    input [31:0] b,            // ALU operand B (e.g., rs2)
    // Instruction fetch output
    output [31:0] instr,
    // Data memory interface (new)
    input MemRead,
    input MemWrite,
    input [31:0] mem_addr,     // byte address for data memory
    input [31:0] mem_wdata,    // data to write to data memory
    output [31:0] mem_rdata    // data read from data memory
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

    // Instruction Memory (unchanged)
    wire [31:0] instr_internal;
    instruction_mem IM (.clk(clk), .addr(pctoadder), .instr(instr_internal), .reset(reset));
    assign instr = instr_internal;

    // ALU Control
    alu_control AC (.ALUOp(ALUOp), .funct7(funct7), .funct3(funct3), .control(control));

    // ALU
    alu ALU (.a(a), .b(b), .control(control), .alu_out(alu_out), .zero(zero));

    // Compute PCSrc for branch (assuming beq-like behavior: branch if zero)
    assign PCSrc = Branch & zero;

    // 2x1 MUX to choose next PC
    mux2x1 MUX (.in0(addertopc), .in1(branch_target), .sel(PCSrc), .out(pcin));

    // Data Memory instantiation
    data_mem DM (
        .clk(clk),
        .reset(reset),
        .addr(mem_addr),
        .write_data(mem_wdata),
        .memWrite(MemWrite),
        .memRead(MemRead),
        .read_data(mem_rdata)
    );

endmodule
//=============================================================
// Testbench (updated to exercise Data Memory)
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

    // Data memory signals
    reg MemRead, MemWrite;
    reg [31:0] mem_addr;
    reg [31:0] mem_wdata;
    wire [31:0] mem_rdata;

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
        .instr(instr),
        // data memory ports
        .MemRead(MemRead),
        .MemWrite(MemWrite),
        .mem_addr(mem_addr),
        .mem_wdata(mem_wdata),
        .mem_rdata(mem_rdata)
    );

    // Clock generation
    initial begin
        clk = 0;
        forever #50 clk = ~clk; // 100 time unit period
    end

    initial begin
        // initialize signals
        reset = 1'b1;
        Branch = 1'b0;
        imm = 32'd16;
        ALUOp = 2'b10;
        funct7 = 7'b0100000;
        funct3 = 3'b000;
        a = 32'd5;
        b = 32'd5;

        // Data memory init
        MemRead = 0;
        MemWrite = 0;
        mem_addr = 32'd0;
        mem_wdata = 32'd0;

        #120;              // hold reset for a bit (>= one clock edge)
        reset = 1'b0;
        #200;

        // --- Branch test (original) ---
        Branch = 1'b1;     // since a==b, zero=1 => branch taken
        #200;

        // Change to unequal -> no branch
        a = 32'd5;
        b = 32'd10;
        #100;

        Branch = 1'b0;
        #300;

        // --- Data memory write test ---
        // Write 0xDEADBEEF at byte address 0x00000004 (word index 1)
        mem_addr = 32'h00000004; // byte address: word 1
        mem_wdata = 32'hDEADBEEF;
        MemWrite = 1'b1;
        MemRead  = 1'b0;
        #100; // one or more clock cycles for synchronous write

        // Deassert write
        MemWrite = 1'b0;
        #50;

        // Read back from same address
        MemRead = 1'b1;
        mem_addr = 32'h00000004;
        #20; // combinational read should present data immediately
        $display("Time=%0t: read_data = 0x%08h (expected 0xDEADBEEF)", $time, mem_rdata);

        // Clear read
        MemRead = 1'b0;
        #100;

        $finish;
    end

    initial begin
        $dumpfile("waveform.vcd");
        $dumpvars(0, UUT);
    end
endmodule

