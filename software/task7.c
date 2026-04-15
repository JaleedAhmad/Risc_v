#include <stdio.h>
#include <malloc.h>

void INIT_SYSTEM();
void PROCESS_DATA();

char CONFIG_STR[] = "SYSTEM_READY";
int global_counter;
const int MAX_LIMIT = 100;

int main() {
    static int flag = 1;
    
    char *buffer = (char*)malloc(sizeof(char) * 10);

    INIT_SYSTEM();         

    return 0;
}

void INIT_SYSTEM() {
    int local_a;
    PROCESS_DATA();        
}

void PROCESS_DATA() {
    int local_b;
}
