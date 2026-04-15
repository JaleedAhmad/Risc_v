`timescale 1ns/1ps

module encoder_4to2 (
    input  wire d0, d1, d2, d3,
    output wire y0, y1
);
    // Logic: y0 = d1 + d3, y1 = d2 + d3
    or g1 (y0, d1, d3);
    or g2 (y1, d2, d3);
endmodule
