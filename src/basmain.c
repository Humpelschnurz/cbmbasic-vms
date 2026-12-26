/*
 * BASMAIN.C - Hauptprogramm, Direktmodus, Fehlerbehandlung
 */
#include "bas.h"

LINE *prog = NULL;
LINE *cur = NULL;
UCH *tp = NULL;

static jmp_buf ready_jb;
static char inbuf[LINE_SIZE];
static UCH dirbuf[LINE_SIZE];
static char *start_file = NULL;

static char *err_text[] = {
    "NEXT WITHOUT FOR", "SYNTAX", "RETURN WITHOUT GOSUB", "OUT OF DATA",
    "ILLEGAL QUANTITY", "OVERFLOW", "OUT OF MEMORY", "UNDEF'D STATEMENT",
    "BAD SUBSCRIPT", "REDIM'D ARRAY", "DIVISION BY ZERO", "ILLEGAL DIRECT",
    "TYPE MISMATCH", "STRING TOO LONG", "FORMULA TOO COMPLEX",
    "CAN'T CONTINUE", "FILE NOT FOUND", "LOAD", "SAVE", "NOT IMPLEMENTED",
    "UNDEF'D FUNCTION", "FILE OPEN", "FILE NOT OPEN", "NOT INPUT FILE",
    "NOT OUTPUT FILE", "TOO MANY FILES", "DEVICE NOT PRESENT",
    "MISSING FILE NAME", "FILE DATA", "WRITE", "VERIFY", "BAD DISK"
};

void back_to_ready(void)
{
    longjmp(ready_jb, 1);
}

void error(int nr)
{
    char buf[80];

    file_out_abort();
    if (out_col != 0)
        out_nl();
    out_char('?');
    out_str(err_text[nr]);
    out_str(" ERROR");
    if (cur != NULL) {
        sprintf(buf, " IN %ld", cur->no);
        out_str(buf);
    }
    reset_run();
    back_to_ready();
}

static void direct_line(void)
{
    char *p;
    UCH *u;
    long no;

    p = inbuf;
    while (*p == ' ' || *p == '\t')
        p++;
    if (IS_DIGIT(*p)) {
        crunch(p, dirbuf);
        u = dirbuf;
        no = scan_lineno(&u);
        store_line(&prog, no, u);
        clear_vars();
        reset_run();
        return;
    }
    /* BYE und EXIT gibt es im Original nicht: zurueck zu DCL */
    if (strcmp(p, "BYE") == 0 || strcmp(p, "bye") == 0 ||
        strcmp(p, "EXIT") == 0 || strcmp(p, "exit") == 0) {
        out_flush();
        exit(EXIT_GOOD);
    }
    cache_drop();
    crunch(p, dirbuf);
    if (dirbuf[0] == 0)
        return;
    purge_direct();
    tp = dirbuf;
    run_loop();
    back_to_ready();
}

static void banner(void)
{
    out_str("*** CBM BASIC 4.0 *** ");
    out_str(BAS_VERSION);
    out_nl();
    out_nl();
    sprintf(inbuf, " %ld BYTES FREE", bytes_free());
    out_str(inbuf);
    out_nl();
}

/* SYS 64790: Programm, Variablen und Speicher sind danach leer */
void cold_start(void)
{
    LINE *l;

    file_out_abort();
    clear_vars();
    l = prog;
    prog = NULL;
    free_lines(l);
    reset_run();
    out_pchar(147);
    mem_init(0);
    sid_reset();
    banner();
    back_to_ready();
}

int main(int argc, char **argv)
{
    int n;

    /* So startet CBMNET.COM den Vermittler fuer andere Knoten */
    if (argc > 1 && (strcmp(argv[1], "/NET") == 0 ||
                     strcmp(argv[1], "/net") == 0)) {
        net_serve();
        exit(EXIT_GOOD);
    }
    io_init();
    rnd_init();
    dirbuf[0] = 0;
    tp = dirbuf;
    if (argc > 1)
        start_file = argv[1];
    banner();

    if (setjmp(ready_jb) == 0 && start_file != NULL) {
        load_prog(start_file);
        reset_run();
        dirbuf[0] = T_RUN;
        dirbuf[1] = 0;
        tp = dirbuf;
        run_loop();
    }
    /* Hierher auch nach jedem Fehler und nach jedem Direktbefehl */
    cur = NULL;
    expr_depth = 0;
    sid_ready();
    brk_flag = 0;
    if (out_col != 0)
        out_nl();
    out_nl();
    out_str("READY.");
    out_nl();
    for (;;) {
        out_flush();
        n = read_line(stdin, inbuf);
        out_home();
        if (n == -1 && brk_flag) {
            brk_flag = 0;
            continue;
        }
        if (n == -1)
            break;
        if (n == -2)
            error(E_STRLONG);
        brk_flag = 0;
        direct_line();
    }
    out_flush();
    exit(EXIT_GOOD);
    return 0;
}
