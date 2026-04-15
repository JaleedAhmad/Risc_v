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

//=============================================================
// RISCV Top-level Integration
//=============================================================
module RISCV_instantiate(
    input clk, reset,
    input PCSrc,              // Control signal for branch selection
    input [31:0] imm          // Immediate value for branch offset
);

    // Intermediate wires
    wire [31:0] pctoadder, addertopc, branch_target, pcin;

    // Program Counter
    pc PC (.clk(clk), .reset(reset), .pcin(pcin), .pcout(pctoadder));

    // PC + 4 Adder
    pc_adder PCA (.from_pc(pctoadder), .pc_next(addertopc));

    // Branch Target Adder (PC + Immediate)
    branch_adder BTA (.from_pc(pctoadder), .imm(imm), .branch_target(branch_target));

    // 2x1 MUX to choose next PC
    mux2x1 MUX (.in0(addertopc), .in1(branch_target), .sel(PCSrc), .out(pcin));

endmodule

//=============================================================
// Testbench
//=============================================================
module RISCV_Instantiate_tb;

    reg clk, reset;
    reg PCSrc;
    reg [31:0] imm;

    RISCV_instantiate UUT (
        .clk(clk),
        .reset(reset),
        .PCSrc(PCSrc),
        .imm(imm)
    );

    initial begin
        clk = 0;
        forever #50 clk = ~clk;
    end

    // Reset and control signal generation
    initial begin
        reset = 1'b1;
        PCSrc = 1'b0;
        imm = 32'd16;   // Example branch offset
        #100;
        reset = 1'b0;
        #300;

        // Trigger branch
        PCSrc = 1'b1;
        #200;

        PCSrc = 1'b0;
        #300;

        $finish;
    end

    initial begin
        $dumpfile("waveform.vcd");
        $dumpvars(0, UUT);
    end
endmodule

