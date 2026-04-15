#include <stdio.h>

void tracker() {
    static int runs = 10;
    runs++;
    printf("Run number: %d\n", runs);
}

int main() {
    tracker(); 
    tracker(); 
    tracker(); 
    return 0;
}
