/*
 * BASEXEC.C - Ausfuehrung der Befehle
 */
#include "bas.h"

typedef struct {
    double *var;                /* FOR-Variable, NULL = GOSUB */
    double limit;
    double step;
    LINE *line;
    UCH *ptr;
} FRAME;

static FRAME stack[MAX_STACK];
static int sp = 0;

static LINE *cont_line = NULL;  /* fuer CONT */
static UCH *cont_ptr = NULL;

static LINE *data_line = NULL;  /* DATA-Zeiger; data_ptr NULL = Zeilenanfang */
static UCH *data_ptr = NULL;

static long stmt_count = 0;    /* fuer die Pause bei GET */

static UCH *stmt_ptr;           /* Anfang des laufenden Befehls */

/* Stapel, CONT und DATA-Zeiger zuruecksetzen */
void reset_run(void)
{
    sp = 0;
    cont_line = NULL;
    data_line = prog;
    data_ptr = NULL;
}

/* FOR/GOSUB aus frueheren Direktzeilen verwerfen: ihr Text ist weg */
void purge_direct(void)
{
    int i;

    for (i = 0; i < sp; i++)
        if (stack[i].line == NULL) {
            sp = i;
            break;
        }
}

static int at_end(void)
{
    int c;

    c = peekc();
    return c == 0 || c == ':';
}

UCH *skip_stmt(UCH *p)
{
    int quote;

    quote = 0;
    while (*p && (quote || *p != ':')) {
        if (*p == '"')
            quote = !quote;
        p++;
    }
    return p;
}

static void stop_here(UCH *ptr, int msg)
{
    char buf[24];

    if (cur != NULL) {
        cont_line = cur;
        cont_ptr = ptr;
    }
    if (msg) {
        sid_quiet();
        if (out_col != 0)
            out_nl();
        out_str("BREAK");
        if (cur != NULL) {
            sprintf(buf, " IN %ld", cur->no);
            out_str(buf);
        }
    }
    back_to_ready();
}

static void push(double *var)
{
    if (sp >= MAX_STACK)
        error(E_MEMORY);
    stack[sp].var = var;
    stack[sp].line = cur;
    stack[sp].ptr = tp;
    sp++;
}

static void jump(long no)
{
    LINE *l;

    l = find_line(no);
    if (l == NULL)
        error(E_UNDEF);
    cur = l;
    tp = l->text;
}

/* Sprung zu der Zeilennummer, die bei tp steht */
static void jump_here(void)
{
    CACHE *e;
    UCH *p;

    (void)peekc();
    p = tp;
    e = CACHE_AT(p);
    if (e->p != p || e->kind != C_LINE) {
        jump(scan_lineno(&tp));
        e = CACHE_AT(p);
        e->p = p;
        e->end = p;
        e->kind = C_LINE;
        e->type = V_NUM;
        e->ref = (char *)cur;
        return;
    }
    cur = (LINE *)e->ref;
    tp = cur->text;
}

/* ---- Programm laden und sichern ---- */

static LINE *new_prog;
static char filebuf[LINE_SIZE];
static UCH textbuf[LINE_SIZE];

/* Programmdatei lesen, ohne das laufende Programm anzufassen */
static LINE *read_prog(char *name)
{
    FILE *fp;
    char *p;
    UCH *u;
    long no;
    int n, bad;

    fp = open_file(name, "r", ".BAS");
    ds_set(fp == NULL ? 62 : 0, 0);
    if (fp == NULL)
        error(E_NOFILE);
    new_prog = NULL;
    bad = 0;
    while ((n = read_line(fp, filebuf)) != -1) {
        for (p = filebuf; *p == ' ' || *p == '\t'; p++)
            ;
        if (n >= 0 && *p == 0)
            continue;
        no = 0;
        for (n = (n < 0) ? 9 : 0; IS_DIGIT(p[n]) && n < 6; n++)
            no = no * 10 + (p[n] - '0');
        if (n == 0 || n > 5 || no > MAX_LINENO) {
            bad = 1;
            break;
        }
        crunch(p + n, textbuf);
        u = textbuf;
        store_line(&new_prog, no, u);
    }
    fclose(fp);
    if (bad) {                  /* altes Programm bleibt erhalten */
        free_lines(new_prog);
        error(E_LOAD);
    }
    return new_prog;
}

void load_prog(char *name)
{
    LINE *l;

    l = read_prog(name);
    free_lines(prog);
    prog = l;
    cur = NULL;
}

static void file_name(char *name)
{
    VAL v;

    eval_str(&v);
    v.s[v.len] = 0;
    strcpy(name, clean_name((char *)v.s));
    if (name[0] == 0)
        error(E_NONAME);
    /* LOAD"X",8 - Geraete- und Sekundaeradresse ohne Bedeutung */
    while (peekc() == ',') {
        tp++;
        (void)eval_byte();
    }
    if (!at_end())
        error(E_SYNTAX);
}

/* ---- Argumente der Diskettenbefehle ----
   [D0,] "Name" [TO [D1,] "Name2"] [,L80] [,W] [ON U8], bei DOPEN,
   DCLOSE und APPEND davor #n. Laufwerk und Geraet haben unter VMS keine
   Bedeutung und werden ueberlesen. */

typedef struct {
    char name[MAX_STRING + 1];
    char name2[MAX_STRING + 1];
    int lf;                     /* -1 = nicht angegeben */
    int to;                     /* 1 = TO kam vor */
    int reclen;
    int write;
    int id;                     /* Ixx kam vor (HEADER) */
    int drive;                  /* -1 = nicht angegeben */
    int drive2;
} DARGS;

/* Zahl oder (Ausdruck) */
static int small_num(void)
{
    int c;

    c = peekc();
    if (!IS_DIGIT(c) && c != '(')
        error(E_SYNTAX);
    return eval_byte();
}

static void disk_args(DARGS *a)
{
    VAL v;
    char *dst;
    int c, n;

    a->name[0] = 0;
    a->name2[0] = 0;
    a->lf = -1;
    a->to = 0;
    a->reclen = 0;
    a->write = 0;
    a->id = 0;
    a->drive = -1;
    a->drive2 = -1;
    if (peekc() == '#') {
        tp++;
        a->lf = eval_byte();
    }
    while (!at_end()) {
        c = *tp;
        dst = a->to ? a->name2 : a->name;
        if (c == ',' || c == T_ON) {
            tp++;
        } else if (c == T_TO && !a->to) {
            tp++;
            a->to = 1;
        } else if (c == 'U') {
            tp++;
            (void)small_num();
        } else if (c == 'D') {
            tp++;
            n = small_num();
            if (a->to)
                a->drive2 = n;
            else
                a->drive = n;
        } else if (c == 'I' && !a->id) {
            a->id = 1;          /* zwei beliebige Zeichen */
            for (tp++, n = 0; n < 2 && !at_end() && *tp != ','; n++)
                tp++;
        } else if (c == 'L') {
            tp++;
            a->reclen = small_num();
        } else if (c == 'W') {
            tp++;
            a->write = 1;
        } else {
            if ((c != '"' && c != '(') || dst[0] != 0)
                error(E_SYNTAX);
            eval_str(&v);
            v.s[v.len] = 0;
            strcpy(dst, clean_name((char *)v.s));
        }
    }
}

/* Befehle, die nur einen Namen kennen */
static void one_name(DARGS *a, int needed)
{
    disk_args(a);
    if (a->id || a->lf >= 0 || a->to || a->reclen || a->write)
        error(E_SYNTAX);
    if (needed && a->name[0] == 0)
        error(E_NONAME);
}

/* Liefert 1, wenn aus einem Programm nachgeladen wurde. Wie beim CBM
   startet das neue Programm dann, und die Variablen bleiben. */
static int do_load(int disk)
{
    char name[MAX_STRING + 1];
    DARGS a;
    int running;

    if (disk) {
        one_name(&a, 1);
        strcpy(name, a.name);
    } else {
        file_name(name);
    }
    running = (cur != NULL);
    if (!running) {
        out_str("LOADING");
        out_nl();
    }
    load_prog(name);
    reset_run();
    clear_funcs();              /* DEF FN zeigt in den alten Text */
    if (!running) {
        clear_vars();
        back_to_ready();
    }
    if (prog == NULL)
        back_to_ready();
    cur = prog;
    tp = cur->text;
    return 1;
}

static void do_save(int disk)
{
    char name[MAX_STRING + 1];
    DARGS a;
    FILE *fp;
    LINE *l;
    int bad;

    if (disk) {
        one_name(&a, 1);
        strcpy(name, a.name);
    } else {
        file_name(name);
    }
    fp = open_file(name, "w", ".BAS");
    ds_set(fp == NULL ? 26 : 0, 0);
    if (fp == NULL)
        error(E_SAVE);
    for (l = prog; l; l = l->next)
        list_line(l, fp);
    bad = ferror(fp);
    if (fclose(fp) != 0 || bad) {
        ds_set(25, 0);
        error(E_SAVE);
    }
}

static void do_verify(void)
{
    char name[MAX_STRING + 1];
    LINE *a, *b, *list;
    int same;

    file_name(name);
    if (cur == NULL) {
        out_str("VERIFYING");
        out_nl();
    }
    list = read_prog(name);
    a = prog;
    b = list;
    while (a && b && a->no == b->no &&
           strcmp((char *)a->text, (char *)b->text) == 0) {
        a = a->next;
        b = b->next;
    }
    same = (a == NULL && b == NULL);
    free_lines(list);
    if (!same)
        error(E_VERIFY);
    if (cur == NULL) {
        out_str("OK");
        out_nl();
    }
}

/* ---- einzelne Befehle ---- */

static void do_list(void)
{
    long from, to;
    LINE *l;

    from = 0;
    to = MAX_LINENO;
    if (!at_end()) {
        if (IS_DIGIT(*tp)) {
            from = scan_lineno(&tp);
            to = from;
        }
        if (peekc() == T_MINUS) {
            tp++;
            to = MAX_LINENO;
            if (IS_DIGIT(peekc()))
                to = scan_lineno(&tp);
        }
        if (!at_end())
            error(E_SYNTAX);
    }
    for (l = prog; l && l->no <= to && !brk_flag; l = l->next)
        if (l->no >= from)
            list_line(l, (FILE *)NULL);
    if (brk_flag)
        stop_here(tp, 1);
    back_to_ready();            /* LIST beendet auch ein Programm */
}

static void print_val(VAL *v)
{
    char buf[40];
    int i;

    if (v->type == V_STR) {
        for (i = 0; i < v->len; i++)
            out_pchar(v->s[i]);
    } else {
        fmt_num(v->num, buf);
        out_str(buf);
        out_char(' ');
    }
}

static void do_print(void)
{
    VAL v;
    int c, n, nl;

    nl = 1;
    while (!at_end()) {
        c = *tp;
        nl = 0;
        if (c == ';') {
            tp++;
        } else if (c == ',') {
            tp++;
            do
                out_char(' ');
            while (out_col % 10 != 0);
        } else if (c == T_TAB || c == T_SPC) {
            tp++;
            n = eval_byte();
            expect(')');
            if (c == T_TAB)
                n -= out_col;
            while (n-- > 0)
                out_char(' ');
        } else {
            eval(&v);
            print_val(&v);
            nl = 1;
        }
    }
    if (nl)
        out_nl();
}

/* Einen Wert aus INPUT oder DATA lesen und zuweisen. Liefert 0, wenn
   danach weder Trennzeichen noch Ende steht. */
static int read_item(UCH **pp, LVAL *lv)
{
    UCH *p, *s;
    double x;
    int len;

    p = *pp;
    while (*p == ' ')
        p++;
    if (lv->type == V_STR) {
        if (*p == '"') {
            s = ++p;
            while (*p && *p != '"')
                p++;
            len = p - s;
            if (*p)
                p++;
        } else {
            s = p;
            while (*p && *p != ',' && *p != ':')
                p++;
            len = p - s;
        }
        while (*p == ' ')
            p++;
        *pp = p;
        if (*p && *p != ',' && *p != ':')
            return 0;
        if (len > MAX_STRING)
            error(E_STRLONG);
        set_str(lv, s, len);
        return 1;
    }
    x = scan_snum(&p);
    *pp = p;
    if (*p && *p != ',' && *p != ':')
        return 0;
    set_num(lv, x);
    return 1;
}

static UCH inp[LINE_SIZE];

static void input_line(int first)
{
    int n;

    out_str(first ? "? " : "?? ");
    out_flush();
    n = read_line(stdin, (char *)inp);
    out_home();
    if (brk_flag)
        stop_here(stmt_ptr, 1);
    if (n == -2)
        error(E_STRLONG);
    /* Leere Eingabe beendet das Programm wie auf dem PET. CONT stellt
       die Frage noch einmal. */
    if (n <= 0)
        stop_here(stmt_ptr, 0);
}

/* Im Direktmodus den Status zeigen, wenn er mehr als OK sagt */
static void show_status(void)
{
    char buf[80];

    if (cur != NULL || ds_code == 0)
        return;
    ds_message(buf);
    out_str(buf);
    out_nl();
}

/* OPEN n [,Geraet [,Sekundaeradresse [,"Name,Typ,Modus"]]] */
static void do_open(void)
{
    VAL v;
    int lf, dev, sa;

    lf = eval_byte();
    dev = 1;
    sa = 0;
    v.len = 0;
    if (peekc() == ',') {
        tp++;
        dev = eval_byte();
        if (peekc() == ',') {
            tp++;
            sa = eval_byte();
            if (peekc() == ',') {
                tp++;
                eval_str(&v);
            }
        }
    }
    if (!at_end())
        error(E_SYNTAX);
    v.s[v.len] = 0;
    file_open(lf, dev, sa, (char *)v.s);
    if (dev >= 7)
        show_status();
}

static void do_print_file(void)
{
    int lf;

    lf = eval_byte();
    if (!at_end())
        expect(',');
    file_out(lf);
    do_print();
    file_out_end();
}

static void do_input_file(void)
{
    LVAL lv;
    UCH *p;
    int lf;

    if (cur == NULL)
        error(E_DIRECT);
    lf = eval_byte();
    expect(',');
    file_line(lf, (char *)inp);
    p = inp;
    for (;;) {
        if (brk_flag)           /* CONT liest noch einmal */
            stop_here(stmt_ptr, 1);
        get_lval(&lv);
        if (!read_item(&p, &lv))
            error(E_FILEDATA);
        if (peekc() != ',')
            break;
        tp++;
        if (*p == ',') {
            p++;
        } else {
            file_line(lf, (char *)inp);
            p = inp;
        }
    }
}

static void do_input(void)
{
    UCH *vars, *p;
    LVAL lv;

    if (cur == NULL)
        error(E_DIRECT);
    if (peekc() == '"') {
        for (tp++; *tp && *tp != '"'; tp++)
            out_pchar(*tp);
        if (*tp)
            tp++;
        expect(';');
    }
    vars = tp;
again:
    tp = vars;
    input_line(1);
    p = inp;
    for (;;) {
        get_lval(&lv);
        if (!read_item(&p, &lv)) {
            out_str("?REDO FROM START");
            out_nl();
            goto again;
        }
        if (peekc() != ',')
            break;
        tp++;
        if (*p == ',') {
            p++;
        } else {
            input_line(0);
            p = inp;
        }
    }
    if (*p) {
        out_str("?EXTRA IGNORED");
        out_nl();
    }
}

/* GET: eine Taste holen, ohne zu warten */
static void do_get(void)
{
    static long last = 0;
    LVAL lv;
    UCH ch;
    int c, lf;

    if (cur == NULL)
        error(E_DIRECT);
    lf = -1;
    if (peekc() == '#') {       /* GET#n, */
        tp++;
        lf = eval_byte();
        expect(',');
    } else {
        out_get();
    }
    for (;;) {
        get_lval(&lv);
        c = (lf >= 0) ? file_char(lf) : get_key();
        if (brk_flag)
            return;             /* run_loop meldet BREAK */
        if (c == -2)            /* Ende der Eingabedatei */
            stop_here(stmt_ptr, 0);
        /* Warteschleifen wie 10 GET A$:IF A$="" THEN 10 sollen die
           Maschine nicht auslasten */
        if (c < 0 && stmt_count - last <= 3)
            short_wait();
        last = stmt_count;
        ch = (UCH)c;
        if (lv.type == V_STR) {
            set_str(&lv, &ch, c < 0 ? 0 : 1);
        } else {
            if (c >= 0 && !IS_DIGIT(c) && strchr(" +-.E", c) == NULL)
                error(E_SYNTAX);
            set_num(&lv, IS_DIGIT(c) ? (double)(c - '0') : 0.0);
        }
        if (peekc() != ',')
            break;
        tp++;
    }
}

static void do_directory(void)
{
    DARGS a;

    one_name(&a, 0);
    list_directory(a.name);
}

static void do_scratch(void)
{
    DARGS a;

    one_name(&a, 1);            /* nie ohne Namen loeschen */
    scratch_files(a.name);
    show_status();
}

/* RENAME, COPY und CONCAT: "A" TO "B" */
static void do_two_names(int tok)
{
    DARGS a;

    disk_args(&a);
    if (a.id || a.lf >= 0 || a.reclen || a.write)
        error(E_SYNTAX);
    if (tok == T_COPY && a.to && a.name[0] == 0 && a.name2[0] == 0) {
        ds_set(74, 0);          /* COPY D0 TO D1: kein zweites Laufwerk */
    } else {
        if (a.name[0] == 0 || a.name2[0] == 0)
            error(E_NONAME);
        if (tok == T_RENAME)
            rename_file(a.name, a.name2);
        else if (tok == T_COPY)
            copy_file(a.name, a.name2);
        else
            concat_file(a.name, a.name2);
    }
    show_status();
}

/* HEADER, COLLECT, BACKUP: es gibt keine CBM-Diskette, und echte Dateien
   bleiben unberuehrt. Laufwerk 0 verhaelt sich wie eine Diskette mit
   Schreibschutz, Laufwerk 1 ist nicht vorhanden. */
static void do_whole_disk(int tok)
{
    DARGS a;

    disk_args(&a);
    if (a.lf >= 0 || a.reclen || a.write || a.name2[0] ||
        (a.id && tok != T_HEADER) || (a.name[0] && tok != T_HEADER) ||
        a.to != (tok == T_BACKUP))
        error(E_SYNTAX);
    if (a.drive > 1 || a.drive2 > 1)
        error(E_QUANT);
    if (tok == T_BACKUP) {
        if (a.drive < 0 || a.drive2 < 0)
            error(E_SYNTAX);
        if (a.drive == a.drive2)
            error(E_QUANT);
        ds_set(74, 0);
    } else if (tok == T_COLLECT) {
        ds_set(a.drive == 1 ? 74 : 0, 0);
    } else {
        if (a.name[0] == 0)
            error(E_NONAME);
        if (!you_sure())
            return;
        ds_set(a.drive == 1 ? 74 : 26, 0);
        show_status();
        error(E_BADDISK);
    }
    show_status();
}

static void do_dopen(int append)
{
    DARGS a;

    disk_args(&a);
    if (a.id || a.lf < 0 || a.to || (append && (a.write || a.reclen)))
        error(E_SYNTAX);
    if (a.name[0] == 0)
        error(E_NONAME);
    file_dopen(a.lf, a.name, append ? 'A' : a.write ? 'W' : 'R', a.reclen);
    show_status();
}

static void do_dclose(void)
{
    DARGS a;

    disk_args(&a);
    if (a.id || a.name[0] || a.to || a.reclen || a.write)
        error(E_SYNTAX);
    if (a.lf >= 0)
        file_close(a.lf);
    else
        file_close_disk();
}

/* RECORD#n, Satz [,Byte] */
static void do_record(void)
{
    double x;
    int lf, byte;

    expect('#');
    lf = eval_byte();
    expect(',');
    x = eval_num();
    if (x < 0.0 || x >= 65536.0)
        error(E_QUANT);
    byte = 1;
    if (peekc() == ',') {
        tp++;
        byte = eval_byte();
    }
    if (!at_end())
        error(E_SYNTAX);
    file_record(lf, (long)x, byte);
}

/* data_ptr auf den naechsten DATA-Wert stellen */
static void next_data(void)
{
    UCH *p;

    p = data_ptr;
    if (p != NULL && *p == ',') {
        data_ptr = p + 1;
        return;
    }
    while (data_line != NULL) {
        if (p == NULL)
            p = data_line->text;
        for (;;) {
            while (*p == ' ' || *p == ':')
                p++;
            if (*p == 0 || *p == T_REM)
                break;
            if (*p == T_DATA) {
                data_ptr = p + 1;
                return;
            }
            p = skip_stmt(p);
        }
        data_line = data_line->next;
        p = NULL;
    }
    data_ptr = NULL;
    error(E_DATA);
}

static void do_read(void)
{
    LVAL lv;

    for (;;) {
        get_lval(&lv);
        next_data();
        if (!read_item(&data_ptr, &lv)) {
            cur = data_line;    /* Fehler liegt in der DATA-Zeile */
            error(E_SYNTAX);
        }
        if (peekc() != ',')
            break;
        tp++;
    }
}

static void do_let(void)
{
    LVAL lv;
    VAL v;

    get_lval(&lv);
    expect(T_EQ);
    eval(&v);
    if (v.type == V_STR)
        set_str(&lv, v.s, v.len);
    else
        set_num(&lv, v.num);
}

static void do_for(void)
{
    LVAL lv;
    double limit, step;
    int i;

    get_lval(&lv);
    if (lv.type != V_NUM)
        error(E_SYNTAX);
    expect(T_EQ);
    set_num(&lv, eval_num());
    expect(T_TO);
    limit = eval_num();
    step = 1.0;
    if (peekc() == T_STEP) {
        tp++;
        step = eval_num();
    }
    if (!at_end())
        error(E_SYNTAX);
    for (i = sp - 1; i >= 0 && stack[i].var != NULL; i--)
        if (stack[i].var == lv.np) {
            sp = i;             /* gleiche Schleife neu begonnen */
            break;
        }
    push(lv.np);
    stack[sp - 1].limit = limit;
    stack[sp - 1].step = step;
}

/* Liefert 1, wenn zurueck in die Schleife gesprungen wurde */
static int do_next(void)
{
    LVAL lv;
    FRAME *f;
    int i, named, c, s;

    named = !at_end();
    for (;;) {
        i = sp - 1;
        if (named) {
            get_lval(&lv);
            while (i >= 0 && stack[i].var != NULL && stack[i].var != lv.np)
                i--;
        }
        if (i < 0 || stack[i].var == NULL)
            error(E_NEXT);
        sp = i + 1;
        f = &stack[i];
        *f->var = fl_add(*f->var, f->step);
        c = (*f->var > f->limit) - (*f->var < f->limit);
        s = (f->step > 0.0) - (f->step < 0.0);
        if (c != s) {
            cur = f->line;
            tp = f->ptr;
            return 1;
        }
        sp = i;
        if (!named || peekc() != ',')
            return 0;
        tp++;
    }
}

static void do_gosub(void)
{
    UCH *p;

    p = tp;
    tp = skip_stmt(tp);
    push((double *)NULL);
    tp = p;
    jump_here();
}

static void do_return(void)
{
    while (sp > 0 && stack[sp - 1].var != NULL)
        sp--;
    if (sp == 0)
        error(E_RETURN);
    sp--;
    cur = stack[sp].line;
    tp = stack[sp].ptr;
}

/* GOTO, GO TO oder GOSUB lesen; 0 = nichts davon */
static int scan_goto(void)
{
    int c;

    c = peekc();
    if (c == T_GO) {
        tp++;
        expect(T_TO);
        return T_GOTO;
    }
    if (c != T_GOTO && c != T_GOSUB)
        return 0;
    tp++;
    return c;
}

/* Liefert 1, wenn gesprungen wurde */
static int do_on(void)
{
    int n, kind;

    n = eval_byte();
    kind = scan_goto();
    if (kind == 0)
        error(E_SYNTAX);
    while (--n > 0) {
        (void)scan_lineno(&tp);
        if (peekc() != ',')
            break;
        tp++;
    }
    if (n != 0) {
        tp = skip_stmt(tp);
        return 0;
    }
    if (kind == T_GOSUB)
        do_gosub();
    else
        jump_here();
    return 1;
}

/* Liefert 1, wenn tp schon auf dem naechsten Befehl steht */
static int do_if(void)
{
    int c;

    if (eval_num() == 0.0) {
        tp += strlen((char *)tp);   /* Rest der Zeile ueberlesen */
        return 1;
    }
    c = peekc();
    if (c == T_GOTO || c == T_GO) {
        (void)scan_goto();
        jump_here();
        return 1;
    }
    expect(T_THEN);
    if (IS_DIGIT(peekc()))
        jump_here();
    return 1;
}

static void no_args(void)
{
    if (!at_end())
        error(E_SYNTAX);
}

/* Einen Befehl ausfuehren. 1 = tp steht schon auf dem naechsten Befehl */
static int exec_stmt(void)
{
    int c, n, flip;
    long no;

    c = peekc();
    if (IS_UPPER(c)) {
        do_let();
        return 0;
    }
    if (c < 128)
        error(E_SYNTAX);
    tp++;
    switch (c) {
    case T_LET:
        do_let();
        return 0;
    case T_PRINT:
        do_print();
        return 0;
    case T_IF:
        return do_if();
    case T_GO:
        expect(T_TO);
        jump_here();
        return 1;
    case T_GOTO:
        jump_here();
        return 1;
    case T_GOSUB:
        do_gosub();
        return 1;
    case T_RETURN:
        no_args();
        do_return();
        return 0;
    case T_FOR:
        do_for();
        return 0;
    case T_NEXT:
        return do_next();
    case T_ON:
        return do_on();
    case T_INPUT:
        do_input();
        return 0;
    case T_GET:
        do_get();
        return 0;
    case T_OPEN:
        do_open();
        return 0;
    case T_CLOSE:
        c = eval_byte();
        no_args();
        file_close(c);
        return 0;
    case T_PRINTN:
        do_print_file();
        return 0;
    case T_INPUTN:
        do_input_file();
        return 0;
    case T_DEF:
        if (cur == NULL)
            error(E_DIRECT);
        def_func();
        return 0;
    case T_CATALOG:
    case T_DIRECT:
        do_directory();
        return 0;
    case T_SCRATCH:
        do_scratch();
        return 0;
    case T_RENAME:
        do_two_names(T_RENAME);
        return 0;
    case T_READ:
        do_read();
        return 0;
    case T_DATA:
        tp = skip_stmt(tp);
        return 0;
    case T_RESTORE:
        no_args();
        data_line = prog;
        data_ptr = NULL;
        return 0;
    case T_REM:
        while (*tp)
            tp++;
        return 0;
    case T_DIM:
        for (;;) {
            dim_var();
            if (peekc() != ',')
                return 0;
            tp++;
        }
    case T_RUN:
        no = -1;
        if (!at_end()) {
            if (!IS_DIGIT(*tp))
                error(E_SYNTAX);
            no = scan_lineno(&tp);
            no_args();
        }
        clear_vars();
        reset_run();
        bank_set(0);
        if (no >= 0) {
            jump(no);
        } else {
            if (prog == NULL)
                back_to_ready();
            cur = prog;
            tp = cur->text;
        }
        return 1;
    case T_CLR:
        no_args();
        clear_vars();
        reset_run();
        return 0;
    case T_NEW:
        no_args();
        clear_vars();
        free_lines(prog);
        prog = NULL;
        reset_run();
        sid_reset();
        back_to_ready();
        return 0;
    case T_END:
        no_args();
        stop_here(tp, 0);
        return 0;
    case T_STOP:
        no_args();
        stop_here(tp, 1);
        return 0;
    case T_CONT:
        no_args();
        if (cur != NULL)
            error(E_SYNTAX);
        if (cont_line == NULL)
            error(E_CONT);
        cur = cont_line;
        tp = cont_ptr;
        return 1;
    case T_LIST:
        do_list();
        return 0;
    case T_LOAD:
        return do_load(0);
    case T_DLOAD:
        return do_load(1);
    case T_SAVE:
        do_save(0);
        return 0;
    case T_DSAVE:
        do_save(1);
        return 0;
    case T_VERIFY:
        do_verify();
        return 0;
    case T_CMD:
        c = eval_byte();
        if (!at_end())
            expect(',');
        file_cmd(c);
        do_print();
        return 0;
    case T_HEADER:
    case T_COLLECT:
    case T_BACKUP:
        do_whole_disk(c);
        return 0;
    case T_POKE:
    case T_WAIT:
        no = mem_addr(eval_num());
        expect(',');
        n = eval_byte();
        if (c == T_POKE) {
            bank_poke(no, n);
            return 0;
        }
        flip = 0;
        if (!at_end()) {
            expect(',');
            flip = eval_byte();
        }
        mem_wait(no, n, flip);
        return 0;
    case T_BANK:
        bank_set(eval_byte());
        return 0;
    case T_SYS:
        cpu_sys(mem_addr(eval_num()));
        return 0;
    case T_DOPEN:
        do_dopen(0);
        return 0;
    case T_APPEND:
        do_dopen(1);
        return 0;
    case T_DCLOSE:
        do_dclose();
        return 0;
    case T_RECORD:
        do_record();
        return 0;
    case T_COPY:
        do_two_names(T_COPY);
        return 0;
    case T_CONCAT:
        do_two_names(T_CONCAT);
        return 0;
    }
    if (c == T_TO || c == T_FN || (c >= T_THEN && c <= T_MIDS) ||
        c == T_TAB || c == T_SPC || c > T_LAST)
        error(E_SYNTAX);
    error(E_SYNTAX);
    return 0;
}

/* Ab tp ausfuehren, bis Programm oder Direktzeile zu Ende ist */
void run_loop(void)
{
    int c;

    for (;;) {
        c = peekc();
        if (brk_flag) {
            brk_flag = 0;
            stop_here(tp, 1);
        }
        if (c == ':') {
            tp++;
            continue;
        }
        if (c == 0) {
            if (cur == NULL)
                return;
            if (cur->next == NULL) {
                cont_line = NULL;
                return;
            }
            cur = cur->next;
            tp = cur->text;
            continue;
        }
        stmt_ptr = tp;
        if ((++stmt_count & 15) == 0) {
            out_tick();
            net_tick();
        }
        if (exec_stmt())
            continue;
        if (!at_end())
            error(E_SYNTAX);
    }
}
