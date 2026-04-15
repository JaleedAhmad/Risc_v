`timescale 1ns/1ps

module tb_combined;

    // --- Signal Declarations ---
    reg clk;

    // Component Signals
    reg [3:0] enc_in;  wire [1:0] enc_out;
    reg [1:0] dec_sel; reg dec_en; wire [3:0] dec_out;
    reg [3:0] mux_d;   reg [1:0] mux_s; wire mux_y;
    reg demux_in;      reg [1:0] demux_s; wire [3:0] demux_y;
    reg add_a, add_b, add_cin; wire add_sum, add_cout;
    reg sub_a, sub_b, sub_bin; wire sub_diff, sub_bout;
    reg comp_a, comp_b; wire comp_eq, comp_gt, comp_lt;
    reg sr_si; wire sr_so;

    // --- Instantiations ---
    encoder_4to2    u_enc   (.d0(enc_in[0]), .d1(enc_in[1]), .d2(enc_in[2]), .d3(enc_in[3]), .y0(enc_out[0]), .y1(enc_out[1]));
    decoder_2to4    u_dec   (.a0(dec_sel[0]), .a1(dec_sel[1]), .en(dec_en), .y0(dec_out[0]), .y1(dec_out[1]), .y2(dec_out[2]), .y3(dec_out[3]));
    mux_4to1        u_mux   (.d0(mux_d[0]), .d1(mux_d[1]), .d2(mux_d[2]), .d3(mux_d[3]), .s0(mux_s[0]), .s1(mux_s[1]), .y(mux_y));
    demux_1to4      u_demux (.din(demux_in), .s0(demux_s[0]), .s1(demux_s[1]), .y0(demux_y[0]), .y1(demux_y[1]), .y2(demux_y[2]), .y3(demux_y[3]));
    full_adder      u_add   (.a(add_a), .b(add_b), .cin(add_cin), .sum(add_sum), .cout(add_cout));
    full_subtractor u_sub   (.a(sub_a), .b(sub_b), .bin(sub_bin), .diff(sub_diff), .bout(sub_bout));
    comparator_1bit u_comp  (.a(comp_a), .b(comp_b), .eq(comp_eq), .gt(comp_gt), .lt(comp_lt));
    shift_register_siso u_sr (.clk(clk), .si(sr_si), .so(sr_so));

    // --- Clock ---
    always #5 clk = ~clk;

// --- Tests ---
    initial begin
        $dumpfile("combined_results.vcd");
        $dumpvars(0, tb_combined);

        // --- 1. INITIALIZE EVERYTHING TO 0 ---
        // This removes the "Red" (Unknown) states at time 0
        clk = 0;
        enc_in = 0;
        dec_sel = 0; dec_en = 0;
        mux_d = 0;   mux_s = 0;
        demux_in = 0; demux_s = 0;
        add_a = 0; add_b = 0; add_cin = 0;
        sub_a = 0; sub_b = 0; sub_bin = 0;
        comp_a = 0; comp_b = 0;
        sr_si = 0;

        // Wait a moment so we can see the "0" state clearly
        #10;

        // --- 2. START THE TESTS ---
        
        // 1. Encoder Test
        enc_in = 4'b0010; #10; 

        // 2. Decoder Test
        dec_en = 1; dec_sel = 2'b10; #10; 

        // 3. Mux Test
        mux_d = 4'b1010; mux_s = 2'b11; #10; 

        // 4. Demux Test
        demux_in = 1; demux_s = 2'b00; #10; 

        // 5. Arithmetic Test
        add_a=1; add_b=1; add_cin=0; 
        sub_a=0; sub_b=1; sub_bin=0; 
        #10;

        // 6. Comparator Test
        comp_a=1; comp_b=0; #10; 

        // 7. Shift Register Test
        sr_si = 0; #20; 
        sr_si = 1; #10; 
        sr_si = 0; #10; 
        sr_si = 0; #10;
        sr_si = 0; #10; 

        $finish;
    end
endmodule
