#include <stdio.h>
#define isatty(x) 1
#define fgets stub_fgets
extern char *stub_fgets(char *b, int n, FILE *f);
