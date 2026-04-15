#include <stdio.h>
void displayValue(void);

int main() {
    int val = 500;
    displayValue();
    printf("Main val: %d\n", val);
    return 0;
}

void displayValue(void) {
    int val = 5;
    printf("Function val: %d\n", val);
}
