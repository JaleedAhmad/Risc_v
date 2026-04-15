`timescale 1ns/1ps

module mux_4to1 (
    input  wire d0, d1, d2, d3,
    input  wire s0, s1,
    output wire y
);
    wire not_s0, not_s1;
    wire a, b, c, d_term;

    not (not_s0, s0);
    not (not_s1, s1);

    and (a, d0, not_s1, not_s0); // Select 00
    and (b, d1, not_s1, s0);     // Select 01
    and (c, d2, s1, not_s0);     // Select 10
    and (d_term, d3, s1, s0);    // Select 11

    or  (y, a, b, c, d_term);
endmodule
