#include <stdio.h>

void showData(int val) {
    printf("Data received: %d\n", val);
}

int main() {
    int num = 100;
    int *pNum = &num; 

    printf("Pointer value: %d\n", *pNum);
    *pNum = 200;
    printf("Updated num: %d\n", num); 

    int numbers[5] = {10, 20, 30, 40, 50};
    int *pArr = numbers; 

    for (int k = 0; k < 5; k++) {
        printf("Element %d: %d\n", k, *(pArr + k));
    }

    void (*action)(int) = showData;
    action(500); 

    return 0;
}
