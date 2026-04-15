`timescale 1ns/1ps

// --- Primitives for Shift Register ---

module d_latch (input d, en, output q, qn);
    wire dn, d_nand, dn_nand;
    not (dn, d);
    nand (d_nand, d, en);
    nand (dn_nand, dn, en);
    
    // Cross-coupled NANDs
    nand (q, d_nand, qn);
    nand (qn, dn_nand, q);
endmodule

module dff_gate (input clk, d, output q);
    wire not_clk, q_m, qn_m, qn;
    not (not_clk, clk);
    // Master-Slave configuration
    d_latch master (d, clk, q_m, qn_m);
    d_latch slave  (q_m, not_clk, q, qn);
endmodule

// --- Main Shift Register Module ---

module shift_register_siso (
    input  wire clk,
    input  wire si,
    output wire so
);
    wire q0, q1, q2;

    dff_gate f0 (clk, si, q0);
    dff_gate f1 (clk, q0, q1);
    dff_gate f2 (clk, q1, q2);
    dff_gate f3 (clk, q2, so);
endmodule
