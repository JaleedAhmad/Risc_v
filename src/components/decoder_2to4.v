`timescale 1ns/1ps

module decoder_2to4 (
    input  wire a0, a1,
    input  wire en,
    output wire y0, y1, y2, y3
);
    wire not_a0, not_a1;

    not inv1 (not_a0, a0);
    not inv2 (not_a1, a1);

    // Minterms
    and g1 (y0, en, not_a1, not_a0); // 00
    and g2 (y1, en, not_a1, a0);     // 01
    and g3 (y2, en, a1, not_a0);     // 10
    and g4 (y3, en, a1, a0);         // 11
endmodule
