`timescale 1ns/1ps

module full_subtractor (
    input  wire a, b, bin,
    output wire diff, bout
);
    wire w1, w2, w3, not_a, not_w1;

    // Difference Logic
    xor (w1, a, b);
    xor (diff, w1, bin);

    // Borrow Logic
    not (not_a, a);
    not (not_w1, w1);

    and (w2, not_a, b);
    and (w3, not_w1, bin);
    or  (bout, w2, w3);
endmodule
