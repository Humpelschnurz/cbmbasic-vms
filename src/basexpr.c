/*
 * BASEXPR.C - Auswertung von Ausdruecken
 */
#include "bas.h"
#include <math.h>

/* Rangfolge wie im ROM, hoehere Zahl bindet staerker */
#define P_OR   1
#define P_AND  2
#define P_NOT  3
#define P_REL  4
#define P_ADD  5
#define P_MUL  6
#define P_NEG  7
#define P_POW  8

int expr_depth = 0;

static void expr(VAL *v, int prec);

CACHE cache[CACHE_SIZE];

void cache_drop(void)
{
    int i;

    for (i = 0; i < CACHE_SIZE; i++)
        cache[i].p = NULL;
}

/* Eintrag fuer die Stelle p; weiter geht es bei tp */
CACHE *cache_new(UCH *p, int kind)
{
    CACHE *e;

    (void)peekc();
    e = CACHE_AT(p);
    e->p = p;
    e->end = tp;
    e->kind = kind;
    e->type = V_NUM;
    e->np = &e->num;
    return e;
}

int skip_blanks(void)
{
    while (*tp == ' ')
        tp++;
    return *tp;
}

void expect(int c)
{
    if (peekc() != c)
        error(E_SYNTAX);
    tp++;
}

int to_int16(double x)
{
    int i;

    if (x < -32768.0 || x >= 32768.0)
        error(E_QUANT);
    i = (int)x;
    return (double)i > x ? i - 1 : i;   /* abrunden */
}

int to_byte(double x)
{
    if (x < 0.0 || x >= 256.0)
        error(E_QUANT);
    return (int)x;
}

static void need_num(VAL *v)
{
    if (v->type != V_NUM)
        error(E_TYPE);
}

static void need_str(VAL *v)
{
    if (v->type != V_STR)
        error(E_TYPE);
}

static void num_val(VAL *v, double x)
{
    v->type = V_NUM;
    v->num = x;
}

static void sub_str(VAL *v, int from, int len)
{
    int i;

    if (from > v->len)
        from = v->len;
    if (len > v->len - from)
        len = v->len - from;
    if (from > 0)
        for (i = 0; i < len; i++)
            v->s[i] = v->s[from + i];
    v->len = len;
}

/* LEFT$, RIGHT$, MID$ */
static void str_func(int tok, VAL *v)
{
    int n, m;

    expect('(');
    expr(v, 0);
    need_str(v);
    expect(',');
    n = eval_byte();
    m = MAX_STRING;
    if (tok == T_MIDS) {
        if (n == 0)
            error(E_QUANT);
        if (peekc() == ',') {
            tp++;
            m = eval_byte();
        }
    }
    expect(')');
    if (tok == T_LEFTS)
        sub_str(v, 0, n);
    else if (tok == T_RIGHTS)
        sub_str(v, n < v->len ? v->len - n : 0, n);
    else
        sub_str(v, n - 1, m);
}

static void function(int tok, VAL *v)
{
    UCH *p;
    char buf[40];

    if (tok >= T_LEFTS && tok <= T_MIDS) {
        str_func(tok, v);
        return;
    }
    expect('(');
    expr(v, 0);
    expect(')');
    switch (tok) {
    case T_FRE:
        num_val(v, (double)bytes_free());
        break;
    case T_LEN:
        need_str(v);
        num_val(v, (double)v->len);
        break;
    case T_ASC:
        need_str(v);
        if (v->len == 0)
            error(E_QUANT);
        num_val(v, (double)v->s[0]);
        break;
    case T_VAL:
        need_str(v);
        v->s[v->len] = 0;
        p = v->s;
        num_val(v, scan_snum(&p));
        break;
    case T_STRS:
        need_num(v);
        fmt_num(v->num, buf);
        v->type = V_STR;
        v->len = strlen(buf);
        memcpy((char *)v->s, buf, v->len);
        break;
    case T_CHRS:
        need_num(v);
        v->s[0] = (UCH)to_byte(v->num);
        v->type = V_STR;
        v->len = 1;
        break;
    case T_POS:
        num_val(v, (double)(out_col > 255 ? 255 : out_col));
        break;
    case T_PEEK:
        need_num(v);
        num_val(v, (double)bank_peek(mem_addr(v->num)));
        break;
    case T_USR:
        need_num(v);
        num_val(v, cpu_usr(v->num));
        break;
    default:
        need_num(v);
        num_val(v, fl_func(tok, v->num));
        break;
    }
}

static void primary(VAL *v)
{
    int c;
    LVAL lv;
    CACHE *e;
    UCH *p;

    c = peekc();
    e = CACHE_AT(tp);
    if (e->p == tp && e->type != V_STR && e->kind <= C_VAR) {
        tp = e->end;
        num_val(v, *e->np);
    } else if (IS_DIGIT(c) || c == '.') {
        p = tp;
        num_val(v, scan_num(&tp));
        cache_new(p, C_NUM)->num = v->num;
    } else if (IS_UPPER(c)) {
        get_lval(&lv);
        if (lv.sys == SYS_ST) {
            num_val(v, (double)io_status);
        } else if (lv.sys == SYS_DS) {
            if (lv.type == V_STR) {
                v->type = V_STR;
                ds_message((char *)v->s);
                v->len = strlen((char *)v->s);
            } else {
                num_val(v, (double)ds_code);
            }
        } else if (lv.sys) {
            if (lv.type == V_STR) {
                v->type = V_STR;
                v->len = 6;
                clock_text((char *)v->s);
            } else {
                num_val(v, clock_ticks());
            }
        } else if (lv.type == V_STR) {
            v->type = V_STR;
            v->len = lv.sp->len;
            if (v->len > 0)
                memcpy((char *)v->s, (char *)lv.sp->p, v->len);
        } else {
            num_val(v, *lv.np);
        }
    } else if (c == '"') {
        v->type = V_STR;
        v->len = 0;
        for (tp++; *tp && *tp != '"'; tp++) {
            if (v->len >= MAX_STRING)
                error(E_STRLONG);
            v->s[v->len++] = *tp;
        }
        if (*tp == '"')
            tp++;
    } else if (c == '(') {
        tp++;
        expr(v, 0);
        expect(')');
    } else if (c == T_MINUS) {
        tp++;
        expr(v, P_NEG);
        need_num(v);
        if (v->num != 0.0)
            v->num = -v->num;
    } else if (c == T_PLUS) {
        tp++;
        primary(v);
    } else if (c == T_NOT) {
        tp++;
        expr(v, P_NOT);
        need_num(v);
        v->num = (double)(-to_int16(v->num) - 1);
    } else if (c >= T_SGN && c <= T_MIDS) {
        tp++;
        function(c, v);
    } else if (c == T_FN) {
        tp++;
        num_val(v, call_func());
    } else {
        error(E_SYNTAX);
    }
}

static int cmp_str(VAL *a, VAL *b)
{
    int i;

    for (i = 0; i < a->len && i < b->len; i++)
        if (a->s[i] != b->s[i])
            return a->s[i] < b->s[i] ? -1 : 1;
    return (a->len > b->len) - (a->len < b->len);
}

/* Rang der Token T_PLUS bis T_LT */
static char op_prec[10] = {
    P_ADD, P_ADD, P_MUL, P_MUL, P_POW, P_AND, P_OR, P_REL, P_REL, P_REL
};
#define PREC(c) ((c) >= T_PLUS && (c) <= T_LT ? op_prec[(c) - T_PLUS] : 0)

/* Rechter Operand. Der haeufigste Fall ist eine bekannte Zahl oder
   Variable, hinter der nichts staerker bindet. */
static void operand(VAL *w, int prec)
{
    CACHE *e;

    (void)peekc();
    e = CACHE_AT(tp);
    if (e->p == tp && e->type != V_STR && e->kind <= C_VAR &&
        PREC(*e->end) <= prec) {
        tp = e->end;
        w->type = V_NUM;
        w->num = *e->np;
    } else {
        expr(w, prec);
    }
}

/* Operatoren verarbeiten, die staerker binden als prec */
static void expr(VAL *v, int prec)
{
    int op, p, rel, r;
    VAL w;

    if (++expr_depth > MAX_DEPTH)
        error(E_COMPLEX);
    primary(v);
    for (;;) {
        op = peekc();
        p = PREC(op);
        if (p <= prec)
            break;
        if (p == P_REL) {
            rel = 0;            /* 1 = groesser, 2 = gleich, 4 = kleiner */
            while ((op = peekc()) >= T_GT && op <= T_LT) {
                r = 1 << (op - T_GT);
                if (rel & r)
                    error(E_SYNTAX);
                rel |= r;
                tp++;
            }
            operand(&w, P_REL);
            if (v->type != w.type)
                error(E_TYPE);
            if (v->type == V_STR)
                r = cmp_str(v, &w);
            else
                r = (v->num > w.num) - (v->num < w.num);
            r = (r > 0) ? 1 : (r == 0) ? 2 : 4;
            num_val(v, (rel & r) ? -1.0 : 0.0);
            continue;
        }
        tp++;
        operand(&w, p);
        if (op == T_PLUS && v->type == V_STR) {
            need_str(&w);
            if (v->len + w.len > MAX_STRING)
                error(E_STRLONG);
            memcpy((char *)v->s + v->len, (char *)w.s, w.len);
            v->len += w.len;
            continue;
        }
        need_num(v);
        need_num(&w);
        switch (op) {
        case T_PLUS:  v->num = fl_add(v->num, w.num); break;
        case T_MINUS: v->num = fl_add(v->num, -w.num); break;
        case T_MUL:   v->num = fl_mul(v->num, w.num); break;
        case T_DIV:   v->num = fl_div(v->num, w.num); break;
        case T_POW:   v->num = fl_pow(v->num, w.num); break;
        case T_AND:
            v->num = (double)(to_int16(v->num) & to_int16(w.num));
            break;
        case T_OR:
            v->num = (double)(to_int16(v->num) | to_int16(w.num));
            break;
        }
    }
    expr_depth--;
}

void eval(VAL *v)
{
    operand(v, 0);
}

double eval_num(void)
{
    VAL v;

    operand(&v, 0);
    need_num(&v);
    return v.num;
}

void eval_str(VAL *v)
{
    expr(v, 0);
    need_str(v);
}

int eval_byte(void)
{
    return to_byte(eval_num());
}
