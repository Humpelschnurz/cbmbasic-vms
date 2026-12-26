/*
 * BASTOK.C - Token-Umwandlung, LIST, Programmspeicher
 */
#include "bas.h"

/* Reihenfolge = Tokencode ab 128. Die Suche nimmt wie das ROM den ersten
   Treffer, deshalb steht INPUT# vor INPUT und GOTO vor GO. */
static char *kw[] = {
    "END", "FOR", "NEXT", "DATA", "INPUT#", "INPUT", "DIM", "READ",
    "LET", "GOTO", "RUN", "IF", "RESTORE", "GOSUB", "RETURN", "REM",
    "STOP", "ON", "WAIT", "LOAD", "SAVE", "VERIFY", "DEF", "POKE",
    "PRINT#", "PRINT", "CONT", "LIST", "CLR", "CMD", "SYS", "OPEN",
    "CLOSE", "GET", "NEW", "TAB(", "TO", "FN", "SPC(", "THEN",
    "NOT", "STEP", "+", "-", "*", "/", "^", "AND",
    "OR", ">", "=", "<", "SGN", "INT", "ABS", "USR",
    "FRE", "POS", "SQR", "RND", "LOG", "EXP", "COS", "SIN",
    "TAN", "ATN", "PEEK", "LEN", "STR$", "VAL", "ASC", "CHR$",
    "LEFT$", "RIGHT$", "MID$", "GO", "CONCAT", "DOPEN", "DCLOSE", "RECORD",
    "HEADER", "COLLECT", "BACKUP", "COPY", "APPEND", "DSAVE", "DLOAD",
    "CATALOG", "RENAME", "SCRATCH", "DIRECTORY"
};
#define KW_COUNT (T_LAST - 128 + 1)

static int upc(int c)
{
    return IS_LOWER(c) ? c - 'a' + 'A' : c;
}

/* BANK gehoert nicht zu BASIC 4.0, und Programme koennen Variablen wie
   BANK oder BANKROLL haben. Als Befehl gilt es daher nur am Anfang einer
   Anweisung, wenn danach eine Zahl oder nach Leerzeichen ein Ausdruck
   folgt. from bis dst ist die schon gewandelte Zeile. */
static int is_bank(char *src, UCH *from, UCH *dst)
{
    static char word[5] = "BANK";
    int i, blank;

    for (i = 0; i < 4; i++)
        if (upc(src[i] & 0xFF) != word[i])
            return 0;
    src += 4;
    blank = (*src == ' ');
    while (*src == ' ')
        src++;
    i = upc(*src & 0xFF);
    if (!IS_DIGIT(i) && !(blank && (IS_UPPER(i) || i == '(')))
        return 0;
    while (dst > from && dst[-1] == ' ')
        dst--;
    if (dst == from || dst[-1] == ':' || dst[-1] == T_THEN)
        return 1;
    while (dst > from && (IS_DIGIT(dst[-1]) || dst[-1] == ' '))
        dst--;                  /* nur die Zeilennummer davor? */
    return dst == from;
}

/* Quelltext in Token-Text wandeln; dst wird nie laenger als src */
void crunch(char *src, UCH *dst)
{
    int i, c, quote;
    char *k, *s;
    UCH *from;

    from = dst;
    while (*src) {
        c = *src & 0xFF;
        if (c == '"') {
            quote = 1;
            *dst++ = '"';
            src++;
            while (*src && quote) {
                if (*src == '"')
                    quote = 0;
                *dst++ = (UCH)*src++;
            }
            continue;
        }
        if (c == '\t')
            c = ' ';
        if (c < ' ' || c > 126) {
            src++;
            continue;
        }
        if (c == '?') {
            *dst++ = T_PRINT;
            src++;
            continue;
        }
        if ((c == 'B' || c == 'b') && is_bank(src, from, dst)) {
            *dst++ = T_BANK;
            src += 4;
            continue;
        }
        for (i = 0; i < KW_COUNT; i++) {
            k = kw[i];
            s = src;
            while (*k && *k == upc(*s & 0xFF)) {
                k++;
                s++;
            }
            if (*k == 0)
                break;
        }
        if (i == KW_COUNT) {
            *dst++ = (UCH)upc(c);
            src++;
            continue;
        }
        src = s;
        i += 128;
        *dst++ = (UCH)i;
        if (i == T_REM) {
            while (*src)
                *dst++ = (UCH)*src++;
        } else if (i == T_DATA) {
            quote = 0;
            while (*src && (quote || *src != ':')) {
                if (*src == '"')
                    quote = !quote;
                *dst++ = (UCH)*src++;
            }
        }
    }
    *dst = 0;
}

/* Eine Zeile listen, auf Datei oder (fp == NULL) auf den Schirm */
void list_line(LINE *l, FILE *fp)
{
    char num[24];
    char *k;
    UCH *p;
    int quote, raw, c;

    sprintf(num, "%ld ", l->no);
    if (fp)
        fputs(num, fp);
    else
        out_str(num);
    quote = 0;
    raw = 0;                    /* 1 = in DATA, 2 = in REM */
    for (p = l->text; (c = *p) != 0; p++) {
        if (((c >= 128 && c <= T_LAST) || c == T_BANK) && !quote && !raw) {
            for (k = c == T_BANK ? "BANK" : kw[c - 128]; *k; k++) {
                if (fp)
                    putc(*k, fp);
                else
                    out_char(*k);
            }
            if (c == T_REM)
                raw = 2;
            if (c == T_DATA)
                raw = 1;
            continue;
        }
        if (c == '"')
            quote = !quote;
        if (c == ':' && !quote && raw == 1)
            raw = 0;
        if (fp)
            putc(c, fp);
        else
            out_char(c);
    }
    if (fp)
        putc('\n', fp);
    else
        out_nl();
}

/* Zeile einfuegen, ersetzen oder (leerer Text) loeschen */
void store_line(LINE **head, long no, UCH *text)
{
    LINE **pp, *l;

    mem_stale();
    while (*text == ' ')
        text++;
    pp = head;
    while (*pp && (*pp)->no < no)
        pp = &(*pp)->next;
    if (*pp && (*pp)->no == no) {
        l = *pp;
        *pp = l->next;
        free((char *)l);
    }
    if (*text == 0)
        return;
    l = (LINE *)malloc(sizeof(LINE) + strlen((char *)text));
    if (l == NULL)
        error(E_MEMORY);
    l->no = no;
    strcpy((char *)l->text, (char *)text);
    l->next = *pp;
    *pp = l;
}

void free_lines(LINE *l)
{
    LINE *n;

    mem_stale();
    while (l) {
        n = l->next;
        free((char *)l);
        l = n;
    }
}

LINE *find_line(long no)
{
    LINE *l;

    l = prog;
    if (cur != NULL && no > cur->no)
        l = cur;                /* wie im ROM: vorwaerts ab hier */
    while (l && l->no < no)
        l = l->next;
    return (l && l->no == no) ? l : NULL;
}

long scan_lineno(UCH **pp)
{
    UCH *p;
    long n;

    p = *pp;
    n = 0;
    for (;;) {
        while (*p == ' ')
            p++;
        if (!IS_DIGIT(*p))
            break;
        n = n * 10 + (*p++ - '0');
        if (n > MAX_LINENO)
            error(E_SYNTAX);
    }
    *pp = p;
    return n;
}
