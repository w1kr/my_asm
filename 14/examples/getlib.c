#include <windows.h>
#include <stdio.h>


int main (unsigned int argc, char *argv[], char *envp[]) {

HMODULE lib;

    if (argc < 3) {
        printf ("usage: %s <lib_name> <proc_name>\n");
        _exit(1);
        }
    lib = LoadLibraryA (argv[1]);
    printf ("%s!%s: %08X\n", argv[1], argv[2], GetProcAddress (lib, argv[2]));

    return 0;
}
