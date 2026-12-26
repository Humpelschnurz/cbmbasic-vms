/*
 * BASCPU.C - SYS und USR: ein 6502 fuer kleine Maschinenprogramme
 *
 * Rechnet mit dem Speicher aus BASMEM.C. Das ROM gibt es nicht; von
 * seinen Routinen sind die ueblichen in rom_call() nachgebildet.
 */
#include "bas.h"
#include <math.h>

#define O_BAD 0
#define O_ADC 1
#define O_AND 2
#define O_ASL 3
#define O_BCC 4
#define O_BCS 5
#define O_BEQ 6
#define O_BIT 7
#define O_BMI 8
#define O_BNE 9
#define O_BPL 10
#define O_BRK 11
#define O_BVC 12
#define O_BVS 13
#define O_CLC 14
#define O_CLD 15
#define O_CLI 16
#define O_CLV 17
#define O_CMP 18
#define O_CPX 19
#define O_CPY 20
#define O_DEC 21
#define O_DEX 22
#define O_DEY 23
#define O_EOR 24
#define O_INC 25
#define O_INX 26
#define O_INY 27
#define O_JMP 28
#define O_JSR 29
#define O_LDA 30
#define O_LDX 31
#define O_LDY 32
#define O_LSR 33
#define O_NOP 34
#define O_ORA 35
#define O_PHA 36
#define O_PHP 37
#define O_PLA 38
#define O_PLP 39
#define O_ROL 40
#define O_ROR 41
#define O_RTI 42
#define O_RTS 43
#define O_SBC 44
#define O_SEC 45
#define O_SED 46
#define O_SEI 47
#define O_STA 48
#define O_STX 49
#define O_STY 50
#define O_TAX 51
#define O_TAY 52
#define O_TSX 53
#define O_TXA 54
#define O_TXS 55
#define O_TYA 56

#define M_IMP 0
#define M_IMM 1
#define M_ZP 2
#define M_ZPX 3
#define M_ZPY 4
#define M_IZX 5
#define M_IZY 6
#define M_ABS 7
#define M_ABX 8
#define M_ABY 9
#define M_IND 10
#define M_REL 11
#define M_ACC 12

static UCH op_of[256] = {
    11,35, 0, 0, 0,35, 3, 0,37,35, 3, 0, 0,35, 3, 0,
    10,35, 0, 0, 0,35, 3, 0,14,35, 0, 0, 0,35, 3, 0,
    29, 2, 0, 0, 7, 2,40, 0,39, 2,40, 0, 7, 2,40, 0,
     8, 2, 0, 0, 0, 2,40, 0,45, 2, 0, 0, 0, 2,40, 0,
    42,24, 0, 0, 0,24,33, 0,36,24,33, 0,28,24,33, 0,
    12,24, 0, 0, 0,24,33, 0,16,24, 0, 0, 0,24,33, 0,
    43, 1, 0, 0, 0, 1,41, 0,38, 1,41, 0,28, 1,41, 0,
    13, 1, 0, 0, 0, 1,41, 0,47, 1, 0, 0, 0, 1,41, 0,
     0,48, 0, 0,50,48,49, 0,23, 0,54, 0,50,48,49, 0,
     4,48, 0, 0,50,48,49, 0,56,48,55, 0, 0,48, 0, 0,
    32,30,31, 0,32,30,31, 0,52,30,51, 0,32,30,31, 0,
     5,30, 0, 0,32,30,31, 0,17,30,53, 0,32,30,31, 0,
    20,18, 0, 0,20,18,21, 0,27,18,22, 0,20,18,21, 0,
     9,18, 0, 0, 0,18,21, 0,15,18, 0, 0, 0,18,21, 0,
    19,44, 0, 0,19,44,25, 0,26,44,34, 0,19,44,25, 0,
     6,44, 0, 0, 0,44,25, 0,46,44, 0, 0, 0,44,25, 0
};

static UCH mode_of[256] = {
     0, 5, 0, 0, 0, 2, 2, 0, 0, 1,12, 0, 0, 7, 7, 0,
    11, 6, 0, 0, 0, 3, 3, 0, 0, 9, 0, 0, 0, 8, 8, 0,
     7, 5, 0, 0, 2, 2, 2, 0, 0, 1,12, 0, 7, 7, 7, 0,
    11, 6, 0, 0, 0, 3, 3, 0, 0, 9, 0, 0, 0, 8, 8, 0,
     0, 5, 0, 0, 0, 2, 2, 0, 0, 1,12, 0, 7, 7, 7, 0,
    11, 6, 0, 0, 0, 3, 3, 0, 0, 9, 0, 0, 0, 8, 8, 0,
     0, 5, 0, 0, 0, 2, 2, 0, 0, 1,12, 0,10, 7, 7, 0,
    11, 6, 0, 0, 0, 3, 3, 0, 0, 9, 0, 0, 0, 8, 8, 0,
     0, 5, 0, 0, 2, 2, 2, 0, 0, 0, 0, 0, 7, 7, 7, 0,
    11, 6, 0, 0, 3, 3, 4, 0, 0, 9, 0, 0, 0, 8, 0, 0,
     1, 5, 1, 0, 2, 2, 2, 0, 0, 1, 0, 0, 7, 7, 7, 0,
    11, 6, 0, 0, 3, 3, 4, 0, 0, 9, 0, 0, 8, 8, 9, 0,
     1, 5, 0, 0, 2, 2, 2, 0, 0, 1, 0, 0, 7, 7, 7, 0,
    11, 6, 0, 0, 0, 3, 3, 0, 0, 9, 0, 0, 0, 8, 8, 0,
     1, 5, 0, 0, 2, 2, 2, 0, 0, 1, 0, 0, 7, 7, 7, 0,
    11, 6, 0, 0, 0, 3, 3, 0, 0, 9, 0, 0, 0, 8, 8, 0
};

#define F_C 1
#define F_Z 2
#define F_I 4
#define F_D 8
#define F_B 16
#define F_U 32
#define F_V 64
#define F_N 128

#define FAC 94                  /* Exponent, 4 Byte Mantisse, Vorzeichen */

static long pc;
static int ra, rx, ry, rs, rp;

static long word(long a)
{
    return mem_peek(a) + 256L * mem_peek((a + 1) & 0xFFFFL);
}

static void push(int v)
{
    mem_poke(256L + rs, v & 255);
    rs = (rs - 1) & 255;
}

static int pull(void)
{
    rs = (rs + 1) & 255;
    return mem_peek(256L + rs);
}

static int set_nz(int v)
{
    v &= 255;
    rp &= ~(F_N | F_Z);
    rp |= v & F_N;
    if (v == 0)
        rp |= F_Z;
    return v;
}

static void flag(int f, int on)
{
    if (on)
        rp |= f;
    else
        rp &= ~f;
}

static void compare(int r, int v)
{
    flag(F_C, r >= v);
    (void)set_nz(r - v);
}

/* ADC, fuer SBC kommt v schon als Einerkomplement */
static void add(int v, int sub)
{
    int c, t, lo, hi;

    c = rp & F_C;
    t = ra + v + c;
    if (!(rp & F_D)) {
        flag(F_V, (~(ra ^ v) & (ra ^ t) & 0x80) != 0);
        flag(F_C, t > 255);
        ra = set_nz(t);
        return;
    }
    lo = (ra & 15) + (v & 15) + c;
    hi = (ra >> 4) + (v >> 4);
    if (sub) {
        flag(F_V, (~(ra ^ v) & (ra ^ t) & 0x80) != 0);
        flag(F_C, t > 255);
        (void)set_nz(t);
        if (lo < 16)
            lo -= 6;
        else
            hi++;
        if (hi < 16)
            hi -= 6;
    } else {
        (void)set_nz(t);
        if (lo > 9) {
            lo += 6;
            hi++;
        }
        flag(F_N, hi & 8);
        flag(F_V, (~(ra ^ v) & (ra ^ (hi << 4)) & 0x80) != 0);
        if (hi > 9)
            hi += 6;
        flag(F_C, hi > 15);
    }
    ra = ((hi & 15) << 4) | (lo & 15);
}

static int shift(int op, int v)
{
    int c;

    c = rp & F_C;
    if (op == O_ASL || op == O_ROL) {
        flag(F_C, v & 128);
        v <<= 1;
        if (op == O_ROL)
            v |= c;
    } else {
        flag(F_C, v & 1);
        v >>= 1;
        if (op == O_ROR && c)
            v |= 128;
    }
    return set_nz(v);
}

/* ---- Gleitkommaregister bei 94 ---- */

static void fac_put(double x)
{
    int i, e, b;
    double m;

    for (i = 0; i < 6; i++)
        mem_poke((long)(FAC + i), 0);
    if (x == 0.0)
        return;
    m = frexp(x < 0.0 ? -x : x, &e);
    if (e < -127)
        return;
    mem_poke((long)FAC, e + 128);
    for (i = 1; i < 5; i++) {
        m *= 256.0;
        b = (int)m;
        m -= b;
        mem_poke((long)(FAC + i), b);
    }
    mem_poke((long)(FAC + 5), x < 0.0 ? 255 : 0);
}

static double fac_get(void)
{
    double m;
    int i, e;

    e = mem_peek((long)FAC);
    if (e == 0)
        return 0.0;
    m = 0.0;
    for (i = 4; i > 0; i--)
        m = (m + mem_peek((long)(FAC + i))) / 256.0;
    m = ldexp(m, e - 128);
    return mem_peek((long)(FAC + 5)) & 128 ? -m : m;
}

/* ---- ROM ---- */

static char rom_line[LINE_SIZE];
static int rom_pos = -1;

/* Sprung ins ROM ausfuehren, danach geht es weiter wie nach RTS */
static void rom_call(void)
{
    char buf[40];
    long a;
    int c;

    switch (pc) {
    case 0xFFD2L:               /* Zeichen ausgeben */
    case 0xF266L:
        out_pchar(ra);
        flag(F_C, 0);
        break;
    case 0xFFCFL:               /* Zeichen einer Eingabezeile */
        if (rom_pos < 0) {
            out_flush();
            if (read_line(stdin, rom_line) < 0)
                back_to_ready();
            out_home();
            rom_pos = 0;
        }
        c = (UCH)rom_line[rom_pos++];
        if (c == 0) {
            c = 13;
            rom_pos = -1;
        }
        ra = set_nz(c);
        break;
    case 0xFFE4L:               /* Taste */
        out_get();
        c = get_key();
        if (c == -2)
            back_to_ready();
        if (c < 0)
            short_wait();
        ra = set_nz(c < 0 ? 0 : c);
        break;
    case 0xFFE1L:               /* STOP-Taste: siehe cpu_run */
        ra = set_nz(255);
        break;
    case 0xFFCCL:
    case 0xFFEAL:
        break;
    case 0xFFE7L:
        file_close_all();
        break;
    case 0xBB1DL:               /* Text bei A/Y ausgeben */
        for (a = ra + 256L * ry; (c = mem_peek(a)) != 0;) {
            out_pchar(c);
            a = (a + 1) & 0xFFFFL;
            if (brk_flag)
                break;
        }
        break;
    case 0xBADFL:
        out_nl();
        break;
    case 0xD531L:
        out_char(' ');
        break;
    case 0xC92DL:               /* FAC nach 17/18, A und Y */
        a = mem_addr(fac_get());
        ry = (int)(a & 255);
        ra = (int)(a >> 8);
        mem_poke(17L, ry);
        mem_poke(18L, ra);
        break;
    case 0xC2EAL:               /* FAC als ganze Zahl nach 97/98 */
        c = to_int16(fac_get()) & 0xFFFF;
        mem_poke(97L, c >> 8);
        mem_poke(98L, c & 255);
        break;
    case 0xC4BCL:               /* A/Y nach FAC */
        c = ra * 256 + ry;
        fac_put(c > 32767 ? c - 65536.0 : (double)c);
        break;
    case 0xC373L:
        error(E_QUANT);
        break;
    case 0xFD16L:
        cold_start();
        break;
    default:
        if (out_col != 0)
            out_nl();
        sprintf(buf, "ROM $%04lX (%ld)", pc, pc);
        out_str(buf);
        out_nl();
        error(E_NOTIMPL);
    }
    pc = pull();
    pc = (pc + 256L * pull() + 1) & 0xFFFFL;
}

/* BRK: der CBM landet im Monitor, hier bleibt es bei der Anzeige */
static void show_break(int op)
{
    char buf[60];

    if (out_col != 0)
        out_nl();
    out_str(op == O_BRK ? "B*" : "?*");
    out_nl();
    out_str("     PC  IRQ  SR AC XR YR SP");
    out_nl();
    sprintf(buf, ".; %04lX E455 %02X %02X %02X %02X %02X",
            pc, rp | F_B | F_U, ra, rx, ry, rs);
    out_str(buf);
    out_nl();
    back_to_ready();
}

/* Genau einen Befehl ausfuehren */
static void step(void)
{
    long ea;
    int code, op, mode, v;

    code = mem_peek(pc);
    pc = (pc + 1) & 0xFFFFL;
    op = op_of[code];
    mode = mode_of[code];
    if (op == O_BRK || op == O_BAD)
        show_break(op);
    ea = 0;
    v = 0;
    switch (mode) {
    case M_IMM:
        ea = pc++;
        break;
    case M_ZP:
        ea = mem_peek(pc++);
        break;
    case M_ZPX:
        ea = (mem_peek(pc++) + rx) & 255;
        break;
    case M_ZPY:
        ea = (mem_peek(pc++) + ry) & 255;
        break;
    case M_IZX:
        v = (mem_peek(pc++) + rx) & 255;
        ea = mem_peek((long)v) + 256L * mem_peek((long)((v + 1) & 255));
        break;
    case M_IZY:
        v = mem_peek(pc++);
        ea = mem_peek((long)v) + 256L * mem_peek((long)((v + 1) & 255));
        ea += ry;
        break;
    case M_ABS:
        ea = word(pc);
        pc += 2;
        break;
    case M_ABX:
        ea = word(pc) + rx;
        pc += 2;
        break;
    case M_ABY:
        ea = word(pc) + ry;
        pc += 2;
        break;
    case M_IND:                 /* mit dem Fehler des 6502 bei $xxFF */
        ea = word(pc);
        ea = mem_peek(ea) +
             256L * mem_peek((ea & 0xFF00L) | ((ea + 1) & 255));
        pc += 2;
        break;
    case M_REL:
        v = mem_peek(pc++);
        ea = pc + (v > 127 ? v - 256 : v);
        break;
    }
    ea &= 0xFFFFL;
    pc &= 0xFFFFL;
    switch (op) {
    case O_LDA: ra = set_nz(mem_peek(ea)); break;
    case O_LDX: rx = set_nz(mem_peek(ea)); break;
    case O_LDY: ry = set_nz(mem_peek(ea)); break;
    case O_STA: mem_poke(ea, ra); break;
    case O_STX: mem_poke(ea, rx); break;
    case O_STY: mem_poke(ea, ry); break;
    case O_ADC: add(mem_peek(ea), 0); break;
    case O_SBC: add(mem_peek(ea) ^ 255, 1); break;
    case O_AND: ra = set_nz(ra & mem_peek(ea)); break;
    case O_ORA: ra = set_nz(ra | mem_peek(ea)); break;
    case O_EOR: ra = set_nz(ra ^ mem_peek(ea)); break;
    case O_CMP: compare(ra, mem_peek(ea)); break;
    case O_CPX: compare(rx, mem_peek(ea)); break;
    case O_CPY: compare(ry, mem_peek(ea)); break;
    case O_BIT:
        v = mem_peek(ea);
        flag(F_Z, (v & ra) == 0);
        flag(F_N, v & 128);
        flag(F_V, v & 64);
        break;
    case O_ASL: case O_LSR: case O_ROL: case O_ROR:
        if (mode == M_ACC)
            ra = shift(op, ra);
        else
            mem_poke(ea, shift(op, mem_peek(ea)));
        break;
    case O_INC: mem_poke(ea, set_nz(mem_peek(ea) + 1)); break;
    case O_DEC: mem_poke(ea, set_nz(mem_peek(ea) - 1)); break;
    case O_INX: rx = set_nz(rx + 1); break;
    case O_INY: ry = set_nz(ry + 1); break;
    case O_DEX: rx = set_nz(rx - 1); break;
    case O_DEY: ry = set_nz(ry - 1); break;
    case O_TAX: rx = set_nz(ra); break;
    case O_TAY: ry = set_nz(ra); break;
    case O_TXA: ra = set_nz(rx); break;
    case O_TYA: ra = set_nz(ry); break;
    case O_TSX: rx = set_nz(rs); break;
    case O_TXS: rs = rx; break;
    case O_PHA: push(ra); break;
    case O_PLA: ra = set_nz(pull()); break;
    case O_PHP: push(rp | F_B | F_U); break;
    case O_PLP: rp = pull() & ~(F_B | F_U); break;
    case O_CLC: flag(F_C, 0); break;
    case O_SEC: flag(F_C, 1); break;
    case O_CLI: flag(F_I, 0); break;
    case O_SEI: flag(F_I, 1); break;
    case O_CLD: flag(F_D, 0); break;
    case O_SED: flag(F_D, 1); break;
    case O_CLV: flag(F_V, 0); break;
    case O_BPL: if (!(rp & F_N)) pc = ea; break;
    case O_BMI: if (rp & F_N) pc = ea; break;
    case O_BVC: if (!(rp & F_V)) pc = ea; break;
    case O_BVS: if (rp & F_V) pc = ea; break;
    case O_BCC: if (!(rp & F_C)) pc = ea; break;
    case O_BCS: if (rp & F_C) pc = ea; break;
    case O_BNE: if (!(rp & F_Z)) pc = ea; break;
    case O_BEQ: if (rp & F_Z) pc = ea; break;
    case O_JMP: pc = ea; break;
    case O_JSR:
        push((int)((pc - 1) >> 8 & 255));
        push((int)((pc - 1) & 255));
        pc = ea;
        break;
    case O_RTS:
        pc = pull();
        pc = (pc + 256L * pull() + 1) & 0xFFFFL;
        break;
    case O_RTI:
        rp = pull() & ~(F_B | F_U);
        pc = pull();
        pc = pc + 256L * pull();
        break;
    }
}

/* Unterprogramm ab a ausfuehren, bis es zurueckkehrt */
static void cpu_run(long a)
{
    int n;

    mem_ready();
    pc = a;
    rs = 0xFA;
    rp = 0;
    rom_pos = -1;
    push(0xFF);                 /* Rueckkehr nach $FFFF beendet */
    push(0xFE);
    n = 0;
    while (pc != 0xFFFFL) {
        if (pc >= 0xB000L && (pc < 0xE800L || pc > 0xE8FFL))
            rom_call();
        else
            step();
        if (++n >= 2000) {
            n = 0;
            out_tick();
        }
        if (brk_flag)
            return;             /* run_loop meldet BREAK */
    }
}

void cpu_sys(long a)
{
    ra = 0;
    rx = 0;
    ry = 0;
    cpu_run(a);
}

/* USR(X): X und Ergebnis stehen im FAC, bei 0 liegt JMP */
double cpu_usr(double x)
{
    fac_put(x);
    ra = 0;
    rx = 0;
    ry = 0;
    cpu_run(0L);
    return fac_get();
}
