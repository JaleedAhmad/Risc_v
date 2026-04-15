#include <stdio.h>

unsigned int flipBits(unsigned int input, int width) {
    unsigned int output = 0;
    for (int k = 0; k < width; k++) {
        output <<= 1;
        output |= (input & 1);
        input >>= 1;
    }
    return output;
}

int main() {
    unsigned int inputData;
    int width;

    printf("Number to reverse: ");
    scanf("%u", &inputData);
    
    printf("Bit width (e.g., 8, 16, 32): ");
    scanf("%d", &width);

    unsigned int result = flipBits(inputData, width);
    printf("Original: %u | Reversed: %u\n", inputData, result);

    return 0;
}
