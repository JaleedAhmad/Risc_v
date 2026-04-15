`timescale 1ns/1ps

module demux_1to4 (
    input  wire din,
    input  wire s0, s1,
    output wire y0, y1, y2, y3
);
    wire not_s0, not_s1;

    not (not_s0, s0);
    not (not_s1, s1);

    and (y0, din, not_s1, not_s0);
    and (y1, din, not_s1, s0);
    and (y2, din, s1, not_s0);
    and (y3, din, s1, s0);
endmodule
