`timescale 1ns/1ps

module comparator_1bit (
    input  wire a, b,
    output wire eq, gt, lt
);
    wire not_a, not_b;

    not (not_a, a);
    not (not_b, b);

    xnor (eq, a, b);     // Equal
    and  (gt, a, not_b); // Greater
    and  (lt, not_a, b); // Less
endmodule
