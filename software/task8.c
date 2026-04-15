#include <stdio.h>

void displayStackArray() {
    int evens[5] = {2, 4, 6, 8, 10};
    
    for (int j = 0; j < 5; j++) {
        printf("%d - ", evens[j]);
    }
    printf("\n");
}

int main() {
    displayStackArray();
    return 0;
}
