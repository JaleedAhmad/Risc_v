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
// Testbench for instruction_mem
module instruction_mem_tb;
reg clk;
reg reset;
reg [31:0] addr;
wire [31:0] instr;
instruction_mem DUT (
.clk(clk),
.addr(addr),
.instr(instr),
.reset(reset)
);
initial begin
clk = 0;
forever #50 clk = ~clk;  // Clock period of 100 time units
end
initial begin
$dumpfile("imem_waveform.vcd");
$dumpvars(0, instruction_mem_tb);
reset = 1;
addr = 0;
#100;  // Hold reset for a bit
reset = 0;
#100;  // Wait for first clock edge after reset
// Test reading mem[0] (nop)
addr = 0;
#100;
// Test mem[1] (add)
addr = 4;
#100;
// Test mem[2] (sub)
addr = 8;
#100;
// Test out of bounds
addr = 32'h10000;  // Way beyond depth
#100;
// Test another I-type
addr = 36;  // mem[9] = addi
#100;
$finish;
end
initial begin
$monitor("Time=%0t | reset=%b | addr=%h | instr=%h", $time, reset, addr, instr);
end
endmodule
