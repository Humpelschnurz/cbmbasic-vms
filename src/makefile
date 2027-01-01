# VMS-Zweig unter Linux: gcc -w -DVMS -Dvms=1 -Dvax=1 -Itests/vmsstub -o cbmvms bas*.c tests/vmsstub/stub.c -lm
# Nur fuer die Entwicklung unter Unix. Unter VMS: @BUILD
CFLAGS = -std=c89 -pedantic -Wall -Wextra -O2
SRC = basmain.c basio.c bastok.c basnum.c basvar.c basexpr.c basexec.c basdir.c basfile.c basnet.c basmem.c bascpu.c bassid.c basvic.c
cbmbasic: $(SRC) bas.h
	$(CC) $(CFLAGS) -o cbmbasic $(SRC) -lm
