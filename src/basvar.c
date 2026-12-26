/*
 * BASVAR.C - Variablen und Felder
 */
#include "bas.h"
#include <math.h>

typedef struct var_s {
    struct var_s *next;
    int name;                   /* 1. Zeichen * 256 + 2. Zeichen */
    int type;
    double num;
    STR str;
} VAR;

typedef struct arr_s {
    struct arr_s *next;
    int name;
    int type;
    int nd;
    long dim[MAX_DIMS];         /* Anzahl Elemente je Dimension */
    long total;
    double *np;
    STR *sp;
} ARR;

#define HASH_SIZE 64
#define HASH(n) ((((n) >> 8) * 7 + (n)) & (HASH_SIZE - 1))

/* DEF FN: param zeigt auf die Variable, text auf den Ausdruck im Programm */
typedef struct func_s {
    struct func_s *next;
    int name;
    double *param;
    UCH *text;
} FUNC;

static FUNC *funcs = NULL;

static VAR *vtab[HASH_SIZE];
static ARR *arrs = NULL;

void clear_funcs(void)
{
    FUNC *f;

    while ((f = funcs) != NULL) {
        funcs = f->next;
        free((char *)f);
    }
}

void clear_vars(void)
{
    int i;
    long k;
    VAR *v, *vn;
    ARR *a;

    cache_drop();
    clear_funcs();
    file_close_all();           /* wie CLR beim CBM */
    for (i = 0; i < HASH_SIZE; i++) {
        for (v = vtab[i]; v; v = vn) {
            vn = v->next;
            if (v->str.p)
                free((char *)v->str.p);
            free((char *)v);
        }
        vtab[i] = NULL;
    }
    while ((a = arrs) != NULL) {
        arrs = a->next;
        if (a->sp) {
            for (k = 0; k < a->total; k++)
                if (a->sp[k].p)
                    free((char *)a->sp[k].p);
            free((char *)a->sp);
        }
        if (a->np)
            free((char *)a->np);
        free((char *)a);
    }
}

/* Name lesen; nur die ersten zwei Zeichen zaehlen */
static int scan_name(int *type)
{
    int c, name;

    c = peekc();
    if (!IS_UPPER(c))
        error(E_SYNTAX);
    name = c << 8;
    tp++;
    c = peekc();
    if (IS_UPPER(c) || IS_DIGIT(c)) {
        name |= c;
        do {
            tp++;
            c = peekc();
        } while (IS_UPPER(c) || IS_DIGIT(c));
    }
    *type = V_NUM;
    if (c == '%' || c == '$') {
        *type = (c == '%') ? V_INT : V_STR;
        tp++;
    }
    return name;
}

static ARR *find_arr(int name, int type)
{
    ARR *a;

    for (a = arrs; a; a = a->next)
        if (a->name == name && a->type == type)
            return a;
    return NULL;
}

/* Indexliste ab hinter der Klammer lesen */
static int scan_index(long *ix)
{
    int n;
    double x;

    n = 0;
    for (;;) {
        x = eval_num();
        if (x < 0.0 || x >= 32768.0)
            error(E_QUANT);
        if (n >= MAX_DIMS)
            error(E_SUBSCR);
        ix[n++] = (long)x;
        if (peekc() != ',')
            break;
        tp++;
    }
    expect(')');
    return n;
}

/* ix[] = hoechster Index je Dimension */
static ARR *new_arr(int name, int type, int nd, long *ix)
{
    ARR *a;
    long total;
    int i;

    total = 1;
    for (i = 0; i < nd; i++) {
        if (total > MAX_ELEMS / (ix[i] + 1))
            error(E_MEMORY);
        total *= ix[i] + 1;
    }
    a = (ARR *)calloc(1, sizeof(ARR));
    if (a == NULL)
        error(E_MEMORY);
    if (type == V_STR)
        a->sp = (STR *)calloc((unsigned)total, sizeof(STR));
    else
        a->np = (double *)calloc((unsigned)total, sizeof(double));
    if (a->sp == NULL && a->np == NULL) {
        free((char *)a);
        error(E_MEMORY);
    }
    a->name = name;
    a->type = type;
    a->nd = nd;
    a->total = total;
    for (i = 0; i < nd; i++)
        a->dim[i] = ix[i] + 1;
    a->next = arrs;
    arrs = a;
    return a;
}

void get_lval(LVAL *lv)
{
    int name, type, nd, i;
    long ix[MAX_DIMS], tens[MAX_DIMS], k;
    VAR *v;
    ARR *a;
    CACHE *e;
    UCH *start, *open, *first;

    (void)peekc();
    start = tp;
    first = tp;
    lv->sys = 0;
    a = NULL;
    e = CACHE_AT(tp);
    if (e->p == tp && e->kind == C_VAR) {
        tp = e->end;
        lv->type = e->type;
        lv->np = e->np;
        lv->sp = e->sp;
        return;
    }
    if (e->p == tp && e->kind == C_ARR) {
        tp = e->end;
        type = e->type;
        a = (ARR *)e->ref;
        name = a->name;
    } else {
        name = scan_name(&type);
        if (peekc() == '(')
            tp++;
        else
            start = NULL;
    }
    lv->type = type;
    if (start != NULL) {
        open = tp;
        nd = scan_index(ix);
        if (a == NULL) {
            a = find_arr(name, type);
            if (a == NULL) {
                for (i = 0; i < nd; i++)
                    tens[i] = 10;
                a = new_arr(name, type, nd, tens);
            }
            e = cache_new(start, C_ARR);
            e->end = open;
            e->type = type;
            e->ref = (char *)a;
        }
        if (a->nd != nd)
            error(E_SUBSCR);
        k = 0;
        for (i = 0; i < nd; i++) {
            if (ix[i] >= a->dim[i])
                error(E_SUBSCR);
            k = k * a->dim[i] + ix[i];
        }
        lv->np = a->np ? a->np + k : NULL;
        lv->sp = a->sp ? a->sp + k : NULL;
        return;
    }
    if (name == ('T' << 8 | 'I') && type != V_INT)
        lv->sys = SYS_TI;
    if (name == ('S' << 8 | 'T') && type == V_NUM)
        lv->sys = SYS_ST;
    if (name == ('D' << 8 | 'S') && type != V_INT)
        lv->sys = SYS_DS;
    if (lv->sys) {
        lv->np = NULL;
        lv->sp = NULL;
        return;
    }
    for (v = vtab[HASH(name)]; v; v = v->next)
        if (v->name == name && v->type == type)
            break;
    if (v == NULL) {
        v = (VAR *)calloc(1, sizeof(VAR));
        if (v == NULL)
            error(E_MEMORY);
        v->name = name;
        v->type = type;
        v->num = 0.0;
        v->next = vtab[HASH(name)];
        vtab[HASH(name)] = v;
    }
    lv->np = &v->num;
    lv->sp = &v->str;
    e = cache_new(first, C_VAR);
    e->type = type;
    e->np = lv->np;
    e->sp = lv->sp;
}

/* Ein Eintrag von DIM */
void dim_var(void)
{
    int name, type, nd;
    long ix[MAX_DIMS];
    UCH *start;
    LVAL lv;

    (void)peekc();
    start = tp;
    name = scan_name(&type);
    if (peekc() != '(') {
        tp = start;
        get_lval(&lv);          /* einfache Variable nur anlegen */
        return;
    }
    tp++;
    nd = scan_index(ix);
    if (find_arr(name, type))
        error(E_REDIM);
    (void)new_arr(name, type, nd, ix);
}

static FUNC *find_func(int name)
{
    FUNC *f;

    for (f = funcs; f; f = f->next)
        if (f->name == name)
            return f;
    return NULL;
}

/* Funktionsname hinter FN lesen */
static int func_name(void)
{
    int name, type;

    name = scan_name(&type);
    if (type != V_NUM)
        error(E_TYPE);
    return name;
}

/* DEF FNA(X)=Ausdruck */
void def_func(void)
{
    int name;
    LVAL lv;
    FUNC *f;

    expect(T_FN);
    name = func_name();
    expect('(');
    get_lval(&lv);
    if (lv.type != V_NUM || lv.sys)
        error(E_SYNTAX);
    expect(')');
    expect(T_EQ);
    f = find_func(name);
    if (f == NULL) {
        f = (FUNC *)malloc(sizeof(FUNC));
        if (f == NULL)
            error(E_MEMORY);
        f->name = name;
        f->next = funcs;
        funcs = f;
    }
    f->param = lv.np;
    f->text = tp;
    tp = skip_stmt(tp);
}

/* tp steht hinter FN. Der Parameter behaelt nach dem Aufruf seinen Wert. */
double call_func(void)
{
    int name;
    double x, saved;
    UCH *back;
    FUNC *f;

    name = func_name();
    expect('(');
    x = eval_num();
    expect(')');
    f = find_func(name);
    if (f == NULL)
        error(E_UNDEFFN);
    saved = *f->param;
    *f->param = x;
    back = tp;
    tp = f->text;
    x = eval_num();
    if (peekc() != 0 && *tp != ':')
        error(E_SYNTAX);
    tp = back;
    *f->param = saved;
    return x;
}

void set_num(LVAL *lv, double x)
{
    if (lv->type == V_STR)
        error(E_TYPE);
    if (lv->sys)                /* nur TI$ laesst sich setzen */
        error(E_SYNTAX);
    if (lv->type == V_INT)
        x = (double)to_int16(x);
    *lv->np = x;
}

void set_str(LVAL *lv, UCH *s, int len)
{
    UCH *p;

    if (lv->type != V_STR)
        error(E_TYPE);
    if (lv->sys == SYS_DS)
        error(E_SYNTAX);
    if (lv->sys) {
        clock_set(s, len);
        return;
    }
    p = NULL;
    if (len > 0) {
        p = (UCH *)malloc((unsigned)len);
        if (p == NULL)
            error(E_MEMORY);
        memcpy((char *)p, (char *)s, len);
    }
    if (lv->sp->p)
        free((char *)lv->sp->p);
    lv->sp->p = p;
    lv->sp->len = len;
}

/* FRE: so gerechnet, wie es auf einem CBM mit 32 KB ausginge */
long bytes_free(void)
{
    LINE *l;
    VAR *v;
    ARR *a;
    long used, k;
    int i;

    used = 0;
    for (l = prog; l; l = l->next)
        used += strlen((char *)l->text) + 5;
    for (i = 0; i < HASH_SIZE; i++)
        for (v = vtab[i]; v; v = v->next)
            used += 7 + v->str.len;
    for (a = arrs; a; a = a->next) {
        used += 5 + 2 * a->nd;
        used += a->total * (a->type == V_STR ? 3 : a->type == V_INT ? 2 : 5);
        if (a->sp)
            for (k = 0; k < a->total; k++)
                used += a->sp[k].len;
    }
    return used > 31743 ? 0 : 31743 - used;
}
