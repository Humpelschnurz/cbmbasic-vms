/*
 * BASNUM.C - Gleitkomma-Arithmetik
 *
 * CBM BASIC rechnet mit 32 Bit Mantisse und Betraegen bis 1.70141183E+38
 * (2^127). Jedes Ergebnis wird darauf gerundet und der Bereich VOR der
 * Operation geprueft. Damit rechnen VAX (D_FLOAT) und AXP (G_FLOAT oder
 * IEEE) gleich, und auf der VAX gibt es keinen Hardware-Overflow-Trap.
 */
#include "bas.h"
#include <math.h>
#include <time.h>

#define TWO32   4294967296.0
#define LN_MAX  88.02969        /* ln(2^127) */
#define PI      3.14159265358979324

/*
 * Schneller Weg ohne frexp und ldexp, wenn das Zahlenformat bekannt ist:
 * EXPO liefert den Exponenten wie frexp, CUT rundet auf 32 Bit Mantisse.
 * Beide Wege liefern dieselben Ergebnisse. fl_init prueft das Format und
 * laesst sonst alles ueber fl_fix laufen.
 */
typedef union {
    double d;
    unsigned int l[2];
    unsigned short w[4];
} FBITS;

#ifdef ON_VMS
#ifdef __ALPHA
#ifdef __IEEE_FLOAT
#define FMT_IEEE 1
#else
#define FMT_G 1
#endif
#else
#ifdef CC$gfloat
#if CC$gfloat
#define FMT_G 1
#else
#define FMT_D 1
#endif
#else
#define FMT_D 1
#endif
#endif
#else
#define FMT_IEEE 1
#endif

#ifdef FMT_IEEE
#define ONE_WORD 1
#define ONE_BITS 0x3FF00000
#define EXPO(u) ((int)((u).l[1] >> 20 & 2047) - 1022)
static void fl_cut(FBITS *u)
{
    unsigned int lo;

    lo = u->l[0];
    u->l[0] = lo & 0xFFE00000;
    if (lo & 0x00100000) {
        u->l[0] += 0x00200000;
        if (u->l[0] == 0)
            u->l[1]++;
    }
}
#else
#define ONE_WORD 0
#ifdef FMT_G
#define ONE_BITS 0x4010
#define EXPO(u) ((int)((u).w[0] >> 4 & 2047) - 1024)
#define KEEP 0xFFE0
#define HALF 0x0010
#else
#define ONE_BITS 0x4080
#define EXPO(u) ((int)((u).w[0] >> 7 & 255) - 128)
#define KEEP 0xFF00
#define HALF 0x0080
#endif
/* VAX-Formate: das hoechstwertige Wort steht vorn */
static void fl_cut(FBITS *u)
{
    unsigned int lo;

    lo = u->w[2];
    u->l[1] = lo & KEEP;
    if (lo & HALF) {
        lo = (lo & KEEP) + HALF + HALF;
        u->w[2] = (unsigned short)lo;
        if (lo > 0xFFFF && ++u->w[1] == 0)
            ++u->w[0];
    }
}
#endif

static int fast = 0;

/* Bereich, in dem Summe und Produkt sicher darstellbar bleiben */
#define FAST_LOW  (-60)
#define FAST_HIGH 60
#define IN_RANGE(e) ((e) >= FAST_LOW && (e) <= FAST_HIGH)

static void fl_init(void)
{
    FBITS u;

    u.d = 1.0;
    fast = sizeof(u) == 8 && u.l[ONE_WORD] == ONE_BITS &&
           u.l[1 - ONE_WORD] == 0;
}

/* f * 2^e auf 32 Bit runden, Bereich pruefen */
static double fl_fix(double f, int e)
{
    int k, neg;

    if (f == 0.0)
        return 0.0;
    f = frexp(f, &k);
    e += k;
    neg = (f < 0.0);
    if (neg)
        f = -f;
    f = floor(f * TWO32 + 0.5);
    if (f >= TWO32) {
        f = TWO32 / 2.0;
        e++;
    }
    if (e > 127)
        error(E_OVERFLOW);
    if (e < -127)
        return 0.0;
    f = ldexp(f, e - 32);
    return neg ? -f : f;
}

double fl_add(double a, double b)
{
    int ea, eb;
    FBITS x, y;

    x.d = a;
    y.d = b;
    if (fast && IN_RANGE(EXPO(x)) && IN_RANGE(EXPO(y))) {
        x.d = a + b;
        if (x.d != 0.0)
            fl_cut(&x);
        return x.d;
    }
    if (a == 0.0)
        return b;
    if (b == 0.0)
        return a;
    (void)frexp(a, &ea);
    (void)frexp(b, &eb);
    if (ea > 125 || eb > 125)
        return fl_fix(ldexp(a, -2) + ldexp(b, -2), 2);
    return fl_fix(a + b, 0);
}

double fl_mul(double a, double b)
{
    int ea, eb;
    FBITS x, y;

    x.d = a;
    y.d = b;
    if (fast && IN_RANGE(EXPO(x)) && IN_RANGE(EXPO(y))) {
        x.d = a * b;
        fl_cut(&x);
        return x.d;
    }

    if (a == 0.0 || b == 0.0)
        return 0.0;
    a = frexp(a, &ea);
    b = frexp(b, &eb);
    return fl_fix(a * b, ea + eb);
}

double fl_div(double a, double b)
{
    int ea, eb;
    FBITS x, y;

    x.d = a;
    y.d = b;
    if (fast && IN_RANGE(EXPO(x)) && IN_RANGE(EXPO(y))) {
        x.d = a / b;
        fl_cut(&x);
        return x.d;
    }

    if (b == 0.0)
        error(E_DIVZERO);
    if (a == 0.0)
        return 0.0;
    a = frexp(a, &ea);
    b = frexp(b, &eb);
    return fl_fix(a / b, ea - eb);
}

double fl_exp(double a)
{
    if (a >= LN_MAX)
        error(E_OVERFLOW);
    if (a <= -LN_MAX)
        return 0.0;
    return fl_fix(exp(a), 0);
}

double fl_pow(double a, double b)
{
    double l;

    if (b == 0.0)
        return 1.0;
    if (a == 0.0)
        return 0.0;
    if (a < 0.0 && floor(b) != b)
        error(E_QUANT);
    l = fl_mul(b, log(fabs(a)));
    if (l >= LN_MAX)
        error(E_OVERFLOW);
    if (l <= -LN_MAX)
        return 0.0;
    l = pow(fabs(a), b);
    if (a < 0.0 && floor(b / 2.0) * 2.0 != b)
        l = -l;
    return fl_fix(l, 0);
}

/* ---- Zufallszahlen: gleiche Folge nach jedem Start, wie beim CBM ---- */
static unsigned long seed;

void rnd_init(void)
{
    seed = 811635157L;
    fl_init();
}

static double fl_rnd(double a)
{
    int e;

    if (a < 0.0)
        seed = (unsigned long)(frexp(-a, &e) * 2147483647.0) + e + 128;
    else if (a == 0.0)
        seed = (unsigned long)time(NULL) * 69069 + (unsigned long)clock();
    seed = (seed * 1664525 + 1013904223) & 0xFFFFFFFF;
    return (double)seed / TWO32;
}

double fl_func(int tok, double a)
{
    double r;

    r = 0.0;
    switch (tok) {
    case T_SGN: return (a > 0.0) ? 1.0 : (a < 0.0) ? -1.0 : 0.0;
    case T_INT: return floor(a);
    case T_ABS: return fabs(a);
    case T_RND: return fl_rnd(a);
    case T_EXP: return fl_exp(a);
    case T_SQR:
        if (a < 0.0)
            error(E_QUANT);
        r = sqrt(a);
        break;
    case T_LOG:
        if (a <= 0.0)
            error(E_QUANT);
        r = log(a);
        break;
    case T_SIN: r = sin(a); break;
    case T_COS: r = cos(a); break;
    case T_TAN: return fl_div(sin(a), cos(a));
    case T_ATN: r = atan(a); break;
    default:    error(E_SYNTAX);
    }
    return fl_fix(r, 0);
}

static UCH *skip_sp(UCH *p)
{
    while (*p == ' ')
        p++;
    return p;
}

/* Zahl ohne Vorzeichen lesen. Leerzeichen zaehlen nicht, wie im ROM.
   Das Vorzeichen des Exponenten kann Zeichen oder Token sein. */
double scan_num(UCH **pp)
{
    UCH *p;
    double m, f;
    int nd, ex, point, x, xneg, e2, k;

    m = 0.0;
    nd = 0;
    ex = 0;
    point = 0;
    for (p = skip_sp(*pp); ; p = skip_sp(p + 1)) {
        if (*p == '.' && !point) {
            point = 1;
        } else if (IS_DIGIT(*p)) {
            if (nd < 15) {
                m = m * 10.0 + (*p - '0');
                if (m != 0.0)
                    nd++;
                if (point)
                    ex--;
            } else if (!point) {
                ex++;
            }
        } else {
            break;
        }
    }
    if (*p == 'E' || *p == 'e') {
        p = skip_sp(p + 1);
        xneg = 0;
        if (*p == '-' || *p == T_MINUS) {
            xneg = 1;
            p = skip_sp(p + 1);
        } else if (*p == '+' || *p == T_PLUS) {
            p = skip_sp(p + 1);
        }
        x = 0;
        while (IS_DIGIT(*p)) {
            if (x < 1000)
                x = x * 10 + (*p - '0');
            p = skip_sp(p + 1);
        }
        ex += xneg ? -x : x;
    }
    *pp = p;
    if (m == 0.0)
        return 0.0;
    if (ex > 100)
        error(E_OVERFLOW);
    if (ex < -100)
        return 0.0;
    f = frexp(m, &e2);
    for (; ex > 0; ex--) {
        f = frexp(f * 10.0, &k);
        e2 += k;
    }
    for (; ex < 0; ex++) {
        f = frexp(f / 10.0, &k);
        e2 += k;
    }
    return fl_fix(f, e2);
}

/* Zahl mit Vorzeichen, fuer VAL, INPUT und READ */
double scan_snum(UCH **pp)
{
    int neg;
    double x;

    neg = 0;
    *pp = skip_sp(*pp);
    if (**pp == '-' || **pp == '+') {
        neg = (**pp == '-');
        (*pp)++;
    }
    x = scan_num(pp);
    return neg ? -x : x;
}

/* Zahl wie CBM ausgeben: Vorzeichen oder Leerzeichen, 9 Stellen,
   ab 1E+09 und unter .01 in Exponentenform */
void fmt_num(double x, char *buf)
{
    char tmp[40], dig[24];
    char *p;
    int n, e, i;
    long k;

    *buf++ = (x < 0.0) ? '-' : ' ';
    if (x == 0.0) {
        strcpy(buf, "0");
        return;
    }
    if (fabs(x) < 1.0E9) {
        k = (long)fabs(x);
        if ((double)k == fabs(x)) {     /* ganze Zahl */
            sprintf(buf, "%ld", k);
            return;
        }
    }
    sprintf(tmp, "%.8e", fabs(x));
    n = 0;
    for (p = tmp; *p && *p != 'e' && *p != 'E'; p++)
        if (IS_DIGIT(*p) && n < 9)
            dig[n++] = *p;
    e = (*p) ? atoi(p[1] == '+' ? p + 2 : p + 1) : 0;
    while (n > 1 && dig[n - 1] == '0')
        n--;
    if (e >= -2 && e <= 8) {
        if (e < 0) {
            *buf++ = '.';
            for (i = -1; i > e; i--)
                *buf++ = '0';
        }
        for (i = 0; i < n || i <= e; i++) {
            if (i == e + 1 && e >= 0)
                *buf++ = '.';
            *buf++ = (i < n) ? dig[i] : '0';
        }
        *buf = 0;
        return;
    }
    *buf++ = dig[0];
    if (n > 1)
        *buf++ = '.';
    for (i = 1; i < n; i++)
        *buf++ = dig[i];
    sprintf(buf, "E%c%02d", e < 0 ? '-' : '+', e < 0 ? -e : e);
}
