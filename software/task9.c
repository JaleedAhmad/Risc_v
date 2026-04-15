#include <stdlib.h>
#include <stdio.h>

int main() {
    int size = 5;
    int *heapArr = (int *)malloc(size * sizeof(int));

    if (heapArr == NULL) {
        printf("Heap allocation error\n");
        return 1;
    }

    for (int i = 0; i < size; i++) {
        heapArr[i] = (i + 1) * 10;
    }

    for (int i = 0; i < size; i++) {
        printf("%d ", heapArr[i]);
    }
    printf("\n");

    free(heapArr);
    return 0;
}
