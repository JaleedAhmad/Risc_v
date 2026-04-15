#include <stdio.h>

int extractBit(int val, int pos) {
    return (val >> pos) & 1;
}

int main() {
    int value, position;
    printf("Input integer: ");
    scanf("%d", &value);
    
    printf("Bit index to check (0-31): ");
    scanf("%d", &position);

    int status = extractBit(value, position);
    printf("The bit at index %d is: %d\n", position, status);

    return 0;
}
