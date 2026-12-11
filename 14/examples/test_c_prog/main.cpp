/*

*/

#include <stdio.h>
#include <windows.h>


int main () {

    printf ("hello\n");
    //printf ("hello %d\n", 0x1122334455667788);
    printf ("hello %p %d %d %d %d %d %d %p\n", &main, 1, 2, 3, 4, 5, 6, &main);
    printf ("hello %p %d %d %d %d %d %d %p\n", &main, 1, 2, 3, 4, 5, 6, &main);

    return 0;
}

