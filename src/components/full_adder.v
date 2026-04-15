`timescale 1ns/1ps

module full_adder (
    input  wire a, b, cin,
    output wire sum, cout
);
    wire w1, w2, w3;

    // Sum Logic
    xor (w1, a, b);
    xor (sum, w1, cin);

    // Carry Logic
    and (w2, w1, cin);
    and (w3, a, b);
    or  (cout, w2, w3);
endmodule
