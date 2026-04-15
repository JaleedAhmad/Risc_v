module PC(clk, rst, pc_in, pc_out);

input clk, rst;
input [31:0] pc_in;
output reg [31:0] pc_out;

always @(posedge clk or posedge rst) begin

   if (rst)
      pc_out <= 32'b0;
   else 
     pc_out <= pc_in;
     
end
endmodule
//.........................PC Adder.................//
module PCplus4(fromPC,Adder_Sum);
input [31:0] fromPC;
output [31:0] Adder_Sum;
assign Adder_Sum = fromPC + 4;
endmodule

//................Branch Address....................//
module Branch_Address(
  input [31:0] fromPC,
  input [31:0] imm,
  output [31:0] branch_target
);
  assign branch_target = fromPC + imm;
endmodule

//...............MUX...............................//
module MUX(
input [31:0] in0, in1,
input sel,
output [31:0] out);

  assign out = sel ? in1 : in0;
endmodule


//....................IM...........................
module IM(
  input [31:0] read_address,
  output [31:0] instruction
);

  reg [31:0] ROM [0:255];

  // ROM initialization at synthesis / simulation time
  initial begin
      ROM[0] = 32'b0000000_00001_00010_000_00011_0110011;  // ADD x3, x2, x1
      ROM[1] = 32'b0100000_00001_00010_000_00011_0110011;  // SUB x3, x2, x1
      ROM[2] = 32'b0000000_00001_00010_001_00011_0110011;  // SLL x3, x2, x1
      ROM[3] = 32'b0000000_00001_00010_010_00011_0110011;  // SLT x3, x2, x1
      ROM[4] = 32'b0000000_00001_00010_011_00011_0110011;  // SLTU x3, x2, x1
      ROM[5] = 32'b0000000_00001_00010_100_00011_0110011;  // XOR x3, x2, x1
      ROM[6] = 32'b0000000_00001_00010_101_00011_0110011;  // SRL x3, x2, x1
      ROM[7] = 32'b0100000_00001_00010_101_00011_0110011;  // SRA x3, x2, x1
      ROM[8] = 32'b0000000_00001_00010_110_00011_0110011;  // OR x3, x2, x1
      ROM[9] = 32'b0000000_00001_00010_111_00011_0110011;  // AND x3, x2, x1
  end

  assign instruction = ROM[read_address[9:2]];

endmodule


//..................DM......................
module DM(
   input [31:0] address,
   input [31:0] write_data,
   input mem_read, input mem_write,
   output [31:0] read_data
    );
    
   reg [31:0] RAM [0:255];
   assign read_data = (mem_read == 1) ? RAM[address[9:2]] : 32'b0;
   
   always @(*) begin
   if (mem_write) 
         RAM[address[9:2]] = write_data;
   end 
endmodule

//................ALU.........................
module ALU(
input [31:0] A,
input [31:0] B,
input [3:0] ALUControl,
output reg [31:0] result,
output reg zero);
always @(*) begin
     case (ALUControl)
         4'b0000: result = A&B;
         4'b0001: result = A|B;
         4'b0010: result = A+B;
         4'b0011: result = A-B;
         4'b0100: result = ~A;
         4'b0101: result = A^B;
         4'b0111: result = ~(A&B);
         4'b1000: result = ~(A|B);
         4'b1001: result = A << B[4:0];
         4'b1010: result = A >> B[4:0];
         4'b1011: result = $signed(A) <<< B[4:0];
         4'b1100: result = ($signed(A) < $signed(B)) ? 32'b1 : 32'b0;
         default: result = 32'b000;
     endcase
     zero = ((result == 0) ||(A == B)) ? 1 : 0 ;
end
endmodule

//................ALUControl.................
module ALU_Control(
input [6:0] func7,
input [2:0] func3,
input [1:0] ALUOp,
output reg [3:0] alu_ctrl
);
always @(*) begin
    case ({ALUOp, func7, func3})
        12'b00_0000000_111: alu_ctrl = 4'b0000; //AND
        12'b00_0000000_110: alu_ctrl = 4'b0001; //OR
        12'b10_0000000_000: alu_ctrl = 4'b0010; //ADD
        12'b10_0100000_000: alu_ctrl = 4'b0110; //Sub
        12'b10_0000000_111: alu_ctrl = 4'b0011; //NOT
        12'b00_0000000_100: alu_ctrl = 4'b1101; //XOR
        12'b00_0100000_000: alu_ctrl = 4'b0100; //NAND
        12'b00_0100000_001: alu_ctrl = 4'b0111; //NOR
        12'b10_0100000_001: alu_ctrl = 4'b1001; //SLL
        12'b10_0000000_101: alu_ctrl = 4'b1010; //SRL
        12'b10_0100000_101: alu_ctrl = 4'b1011; //SRA
        12'b10_0000000_010: alu_ctrl = 4'b1000; //SLT
        default: alu_ctrl = 4'b0000;
        endcase
end
endmodule


//................RISC-V Top..................
module RISCV_Top(input clk, rst, PCSrc, input [31:0] imm);

wire [31:0] pc_in, PCtoAdder, AddertoPC, branch_target, muxtoPC, instruction, ALUtoDM, 
     rd2toDM, mux2out, result, read_data, rd1;
wire zero, mem_read, mem_write;
wire [6:0] func7;
wire [2:0] func3;
wire [3:0] ALUctrlout;
wire [1:0] ALUOp;

PC pc(.clk(clk), .rst(rst), .pc_in(muxtoPC), .pc_out(PCtoAdder));
PCplus4 pc4(.fromPC(PCtoAdder), .Adder_Sum(AddertoPC));
Branch_Address ba(.fromPC(PCtoAdder), .imm(imm), .branch_target(branch_target));
MUX m1(.in0(AddertoPC), .in1(branch_target), .sel(PCSrc), .out(muxtoPC));
ALU alu(.A(rd1), .B(mux2out), .ALUControl(ALUctrlout), .result(result), .zero(zero));
ALU_Control alu_c(.func7(func7), .func3(func3), .ALUOp(ALUOp), .alu_ctrl(ALUctrlout));
IM im(.read_address(PCtoAdder), .instruction(instruction));
DM dm(.address(ALUtoDM), .write_data(rd2toDM), .mem_read(mem_read), .mem_write(mem_write), .read_data(read_data));
endmodule


module tb_RISCV;

reg clk, rst, PCSrc;
reg [31:0] imm;

RISCV_Top uut(.clk(clk), .rst(rst), .PCSrc(PCSrc), .imm(imm));
initial begin 
   clk = 0;
end

always #10 clk = ~clk;

initial begin
    imm = 32'd8;   //branch to 8 bytes ahead
    PCSrc = 1'b0;
    rst = 1'b1;  #20;
    rst = 1'b0; #40;
    PCSrc = 1'b1; #80;
    PCSrc = 1'b0; #200;
    $finish;
end
endmodule
