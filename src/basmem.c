/*
 * BASMEM.C - PEEK, POKE, WAIT: nachgebildeter Speicher eines CBM 8032
 *
 * Der Schirmspeicher ab 32768 laeuft bei jeder Ausgabe mit. Das Terminal
 * bleibt unberuehrt, bis das erste Mal in den Schirmspeicher geschrieben
 * wird. Dann wird der Schirm einmal neu gezeichnet (live = 1), und ab da
 * stehen Terminal und Schirmspeicher Zeile fuer Zeile uebereinander.
 */
#include "bas.h"

#define SCREEN  32768L
#define COLS    80
#define CELLS   2000            /* 25 Zeilen zu 80 Zeichen */
#define ROM     36864L          /* ab hier kein RAM mehr   */
#define PROG    1025L

static UCH mem[65536];

/* Was PRINT an die Stelle geschrieben hat, 0 = per POKE entstanden */
static UCH shown[CELLS];

static int row = 0;             /* Cursor des CBM */
static int col = 0;
static int rvs = 0;
static int rows = 25;           /* sichtbare Zeilen */

static int live = 0;
static volatile int lost = 0;
static int region = 0;          /* Rollbereich ist gesetzt */
static int t_row = -1;          /* Cursor des Terminals, -1 = unbekannt */
static int t_col = 0;
static int t_rvs = 0;

/* Zeileneditor: 1 = Zeile setzt die Zeile darueber fort. Der CBM 8032
   kennt nur Zeilen zu 80 Zeichen, hier duerfen sie laenger sein. */
static UCH linked[25];
static int wrapped = 0;         /* gerade in diese Zeile umgebrochen */
static int editing = 0;
static int mark_row = 0;        /* hier begann die Eingabe */
static int mark_col = 0;

static int stale = 1;           /* Programmtext im Speicher veraltet */
static long prog_end = PROG + 2;
static int blank_phase = 0;

/* Grafikzeichen 64 bis 127: Ersatz in ASCII oder, mit 128 dazu, im
   Liniensatz des VT100 */
static UCH graph[64] = {
    'q'+128, '*',     'x'+128, 'q'+128, 'p'+128, 'o'+128, 'r'+128, 'x'+128,
    'x'+128, 'k'+128, 'm'+128, 'j'+128, 'm'+128, '\\',    '/',     'l'+128,
    'k'+128, 'O',     's'+128, '*',     'x'+128, 'l'+128, 'X',     'o',
    '*',     'x'+128, '`'+128, 'n'+128, 'a'+128, 'x'+128, '{'+128, '#',
    ' ',     '#',     's'+128, 'o'+128, 's'+128, 'x'+128, 'a'+128, 'x'+128,
    'a'+128, '#',     'x'+128, 't'+128, '.',     'm'+128, 'k'+128, 's'+128,
    'l'+128, 'v'+128, 'w'+128, 'u'+128, 'x'+128, 'x'+128, 'x'+128, 'o'+128,
    'o'+128, 's'+128, 'j'+128, '.',     '\'',    'j'+128, '\'',    '#'
};

void mem_init(int page)
{
    int i;

    memset((char *)mem, 0, sizeof(mem));
    memset((char *)mem + SCREEN, ' ', CELLS);
    memset((char *)shown, 0, sizeof(shown));
    memset((char *)linked, 0, sizeof(linked));
    mem[0] = 0x4C;              /* USR: JMP $C373, ILLEGAL QUANTITY */
    mem[1] = 0x73;
    mem[2] = 0xC3;
    mem[49] = 128;              /* oberstes RAM: 32768 */
    mem[53] = 128;
    mem[213] = COLS - 1;
    mem[225] = 24;
    mem[227] = 9;
    mem[59468L] = 12;
    /* ROM: nur soweit Programme daran die Maschine erkennen */
    for (i = 0xB0; i < 0xE8; i++)
        memset((char *)mem + i * 256L, 0xAA, 256);
    memset((char *)mem + 0xE900L, 0xAA, 0x1700);
    for (i = 0x90; i < 0xB0; i++)       /* leere Sockel */
        memset((char *)mem + i * 256L, i, 256);
    mem[50003L] = 160;          /* BASIC 4 */
    mem[0xFFFCL] = 0x16;
    mem[0xFFFDL] = 0xFD;
    row = 0;
    col = 0;
    rvs = 0;
    stale = 1;
    if (page > 0)
        rows = page < 25 ? page : 25;
}

/* ---- Bildschirm ---- */

static int text_mode(void)
{
    return mem[59468L] & 2;
}

/* ASCII bzw. CBM-Code in Bildschirmcode */
static int screen_code(int c)
{
    if (c >= 192)
        return c - 128;
    if (c >= 160)
        return c - 64;
    if (c >= 96)
        return c - 32;
    return c >= 64 ? c - 64 : c;
}

/* Darstellung einer Stelle, + 128 = Liniensatz (shown ist nie > 127) */
static int glyph(int at)
{
    int c;

    if (shown[at] != 0)
        return shown[at];
    c = mem[SCREEN + at] & 127;
    if (c < 32)
        return c + ((text_mode() && c >= 1 && c <= 26) ? 96 : 64);
    if (c < 64)
        return c;
    if (text_mode() && c >= 65 && c <= 90)
        return c;
    return graph[c - 64];
}

static void t_goto(int r, int c)
{
    char buf[40];

    if (r == t_row && c == t_col)
        return;
    sprintf(buf, "\033[%d;%dH", r + 1, c + 1);
    out_term(buf);
    t_row = r;
    t_col = c;
}

static void t_attr(int on)
{
    if (on != t_rvs)
        out_term(on ? "\033[7m" : "\033[0m");
    t_rvs = on;
}

static void draw(int at)
{
    char buf[12];
    int g;

    g = glyph(at);
    t_goto(at / COLS, at % COLS);
    t_attr(mem[SCREEN + at] > 127);
    if (shown[at] == 0 && g > 127)
        sprintf(buf, "\033(0%c\033(B", g - 128);
    else
        sprintf(buf, "%c", g);
    out_term(buf);
    if (++t_col >= COLS)
        t_row = -1;             /* der Umbruch haengt vom Terminal ab */
}

/* Terminal mit dem Schirmspeicher in Deckung bringen */
static void go_live(void)
{
    char buf[24];
    int at, r, n;

    out_fresh();
    live = 1;
    lost = 0;
    region = 1;
    sprintf(buf, "\033[1;%dr", rows);
    out_term("\033[0m\033[2J");
    out_term(buf);
    t_rvs = 0;
    t_row = -1;
    for (r = 0; r < rows; r++) {
        for (n = COLS; n > 0; n--)
            if (mem[SCREEN + r * COLS + n - 1] != ' ')
                break;
        for (at = r * COLS; n > 0; n--)
            draw(at++);
    }
}

/* Vor Ausgabe und Eingabe: Cursor und Attribut des Terminals richten */
void scr_fix(void)
{
    if (!live)
        return;
    if (lost)
        t_row = -1;
    t_goto(row, col);
    t_attr(rvs);
    if (lost)
        live = 0;               /* beim naechsten POKE neu zeichnen */
    lost = 0;
}

/* Nach CTRL/C hat der Terminaltreiber evtl. selbst etwas geschrieben */
void scr_lost(void)
{
    lost = 1;
}

void scr_end(void)
{
    char buf[24];

    if (region) {
        sprintf(buf, "\033[0m\033[r\033[%d;1H", rows);
        out_term(buf);
    }
    region = 0;
    live = 0;
}

int scr_live(void)
{
    return live;
}

/* Eine Zeile tiefer, am unteren Rand rollt der Schirm. Liefert dann 1 */
static int down(void)
{
    char *m;
    int n;

    if (row < rows - 1) {
        row++;
        return 0;
    }
    m = (char *)mem + SCREEN;
    n = (rows - 1) * COLS;
    memmove(m, m + COLS, n);
    memset(m + n, ' ', COLS);
    memmove((char *)shown, (char *)shown + COLS, n);
    memset((char *)shown + n, 0, COLS);
    memmove((char *)linked, (char *)linked + 1, rows - 1);
    linked[rows - 1] = 0;
    mark_row--;
    return 1;
}

static int blank_row(int r)
{
    int i;

    for (i = 0; i < COLS; i++)
        if (mem[SCREEN + r * COLS + i] != ' ')
            return 0;
    return 1;
}

/* Leere Zeile r einschieben, die unterste geht verloren */
static void open_row(int r)
{
    char *m;
    char buf[24];
    int n;

    m = (char *)mem + SCREEN + r * COLS;
    n = (rows - 1 - r) * COLS;
    memmove(m + COLS, m, n);
    memset(m, ' ', COLS);
    memmove((char *)shown + (r + 1) * COLS, (char *)shown + r * COLS, n);
    memset((char *)shown + r * COLS, 0, COLS);
    memmove((char *)linked + r + 1, (char *)linked + r, rows - 1 - r);
    linked[r] = 0;
    if (mark_row >= r)
        mark_row++;
    if (live) {
        t_attr(0);
        sprintf(buf, "\033[%d;1H\033[L", r + 1);
        out_term(buf);
        t_row = -1;
    }
}

/* Nur im Schirmspeicher, das Terminal hat das Zeichen schon */
void scr_char(int c)
{
    int at;

    if (col == 0 && !wrapped && !editing) {
        linked[row] = 0;        /* hier beginnt eine neue Ausgabe */
        if (row < 24)
            linked[row + 1] = 0;
    }
    wrapped = 0;
    at = row * COLS + col;
    mem[SCREEN + at] = (UCH)(screen_code(c) | (rvs ? 128 : 0));
    shown[at] = (UCH)c;
    t_col++;
    if (++col >= COLS) {
        t_row = -1;
        col = 0;
        if (editing && row < rows - 1 && !linked[row + 1] &&
            !blank_row(row + 1))
            open_row(row + 1);
        if (down() && live)
            out_term("\033D");
        linked[row] = 1;
        if (!editing && row < 24)
            linked[row + 1] = 0;
        wrapped = 1;
    }
}

void scr_newline(void)
{
    col = 0;
    wrapped = 0;
    (void)down();
    t_row = row;
    t_col = 0;
}

/* Eingabezeile, die das Terminal selbst angezeigt hat */
void scr_typed(char *s)
{
    int was;

    was = live;
    live = 0;                   /* nichts davon noch einmal ausgeben */
    for (; *s; s++)
        if ((UCH)*s >= ' ')
            scr_char((UCH)*s);
    live = was;
    scr_newline();
}

/* Steuerzeichen. Solange das Terminal nicht mitlaeuft, gehen die
   einfachen VT100-Folgen hinaus, sonst richtet scr_fix den Cursor. */
void scr_control(int c)
{
    char *esc;
    int at, i;

    esc = NULL;
    wrapped = 0;
    switch (c) {
    case 147:
        memset((char *)mem + SCREEN, ' ', CELLS);
        memset((char *)shown, 0, sizeof(shown));
        memset((char *)linked, 0, sizeof(linked));
        t_attr(0);              /* sonst fuellen manche Terminals revers */
        out_term("\033[2J\033[H");
        t_attr(rvs);
        row = 0;
        col = 0;
        t_row = 0;
        t_col = 0;
        return;
    case 19:
        row = 0;
        col = 0;
        esc = "\033[H";
        break;
    case 17:
        if (down() && live) {
            t_goto(rows - 1, col);
            out_term("\033D");
        }
        esc = "\033[B";
        break;
    case 145:
        if (row > 0)
            row--;
        esc = "\033[A";
        break;
    case 29:
        if (++col >= COLS) {
            col = 0;
            if (down() && live) {
                t_goto(rows - 1, 0);
                out_term("\033D");
            }
        }
        esc = "\033[C";
        break;
    case 157:
        if (col > 0) {
            col--;
        } else if (row > 0) {
            row--;
            col = COLS - 1;
        }
        esc = "\033[D";
        break;
    case 18:
    case 146:
        rvs = (c == 18);
        t_attr(rvs);
        return;
    case 14:
        mem_poke(59468L, 14);
        return;
    case 142:
        mem_poke(59468L, 12);
        return;
    case 20:                    /* DEL: Rest der Zeile nachziehen */
        if (col == 0)
            return;
        col--;
        at = row * COLS + col;
        for (i = col; i < COLS - 1; i++, at++) {
            mem[SCREEN + at] = mem[SCREEN + at + 1];
            shown[at] = shown[at + 1];
        }
        mem[SCREEN + at] = ' ';
        shown[at] = 0;
        if (live) {
            at = row * COLS + col;
            for (i = col; i < COLS; i++)
                draw(at++);
        }
        esc = "\033[D\033[P";
        break;
    }
    if (esc != NULL && !live)
        out_term(esc);
}

/* Text der Cursorzeile ab Spalte from, ohne Leerzeichen am Ende */
int scr_text(int from, char *buf)
{
    int n, at, g;

    n = 0;
    at = row * COLS + from;
    for (; from < COLS; from++, at++) {
        g = glyph(at);
        if (shown[at] == 0 && g > 127)
            g = ' ';
        buf[n++] = (char)g;
    }
    while (n > 0 && buf[n - 1] == ' ')
        n--;
    buf[n] = 0;
    return n;
}

void scr_where(int *r, int *c)
{
    *r = row;
    *c = col;
}

/* ---- Zeileneditor: Eingabe direkt auf dem Schirm ---- */

/* Erste und letzte Zeile der Eingabezeile, in der der Cursor steht */
static int first_row(void)
{
    int r;

    for (r = row; r > 0 && linked[r]; r--)
        ;
    return r;
}

static int last_row(void)
{
    int r;

    for (r = row; r < rows - 1 && linked[r + 1]; r++)
        ;
    return r;
}

void scr_edit(int on)
{
    editing = on;
    if (on) {
        mark_row = row;
        mark_col = col;
        wrapped = 0;
    }
}

/* Zellen from bis to - 1 zeigen */
static void draw_range(int from, int to)
{
    for (; from < to; from++)
        draw(from);
}

/* Stelle hinter dem letzten Zeichen der Eingabezeile */
static int text_end(void)
{
    int at, low;

    low = first_row() * COLS;
    at = (last_row() + 1) * COLS;
    while (at > low && mem[SCREEN + at - 1] == ' ')
        at--;
    return at;
}

/* Taste im Editor. Solange nur am Ende der Zeile getippt wird, bleibt
   das Terminal, wie es ist; sonst laeuft es ab jetzt mit. */
void scr_key(int c)
{
    int at, end, n;

    if (c == 20 && col == 0 && (row == 0 || !linked[row]))
        return;
    if (!live && (c == 17 || c == 29 || c == 145 || c == 157 || c == 19 ||
                  c == 21 || c == 148 || (c == 20 && col == 0) ||
                  (c >= ' ' && c != 146 && c != 147 && col == COLS - 1)))
        go_live();
    if (!live || (c != 20 && c != 21 && c != 148)) {
        out_pchar(c);
        return;
    }
    wrapped = 0;
    end = text_end();
    at = row * COLS + col;
    if (c == 20) {              /* DEL */
        if (--at < end) {
            n = end - at - 1;
            memmove((char *)mem + SCREEN + at,
                    (char *)mem + SCREEN + at + 1, n);
            memmove((char *)shown + at, (char *)shown + at + 1, n);
            mem[SCREEN + end - 1] = ' ';
            shown[end - 1] = 0;
            draw_range(at, end);
        }
        row = at / COLS;
        col = at % COLS;
    } else if (c == 148) {      /* INST */
        if (at >= end)
            return;
        if (end % COLS == 0) {  /* letzte Zeile ist voll */
            n = end / COLS;
            if (n >= rows)
                return;
            if (!blank_row(n))
                open_row(n);
            linked[n] = 1;
        }
        n = end - at;
        memmove((char *)mem + SCREEN + at + 1,
                (char *)mem + SCREEN + at, n);
        memmove((char *)shown + at + 1, (char *)shown + at, n);
        mem[SCREEN + at] = ' ';
        shown[at] = 0;
        draw_range(at, end + 1);
    } else {                    /* CTRL/U: Eingabezeile leeren */
        n = first_row();
        at = n * COLS;
        if (mark_row >= n && mark_row <= last_row())
            at = mark_row * COLS + mark_col;
        row = at / COLS;
        col = at % COLS;
        if (at < end) {
            memset((char *)mem + SCREEN + at, ' ', end - at);
            memset((char *)shown + at, 0, end - at);
            draw_range(at, end);
        }
    }
}

/* RETURN: die ganze Eingabezeile, auf der der Cursor steht. Steht er noch
   auf der Zeile, in der die Eingabe begann, zaehlt der Text davor nicht.
   Liefert die Laenge oder -2, wenn sie nicht in max Zeichen passt. */
int scr_line(char *buf, int max)
{
    int r0, r1, at, end, n, g;

    r0 = first_row();
    r1 = last_row();
    at = r0 * COLS;
    end = text_end();
    if (mark_row >= r0 && mark_row <= r1)
        at = mark_row * COLS + mark_col;
    row = r1;
    wrapped = 0;
    buf[0] = 0;
    /* Der Anfang ist schon oben hinausgerollt */
    if (linked[r0] || end - at >= max)
        return -2;
    n = 0;
    for (; at < end; at++) {
        g = glyph(at);
        if (shown[at] == 0 && g > 127)
            g = ' ';
        buf[n++] = (char)g;
    }
    while (n > 0 && buf[n - 1] == ' ')
        n--;
    buf[n] = 0;
    return n;
}

static void poke_screen(int at, int v)
{
    if (mem[SCREEN + at] == v)
        return;
    mem[SCREEN + at] = (UCH)v;
    shown[at] = 0;
    if (at / COLS < rows && out_is_term()) {
        if (live)
            draw(at);
        else
            go_live();
        out_poked();
    }
}

/* ---- Tastaturpuffer: 158 = Anzahl, ab 623 die Zeichen ---- */

void key_put(int c)
{
    if (mem[158] < 10)
        mem[623 + mem[158]++] = (UCH)c;
}

int key_take(void)
{
    int c, i;

    if (mem[158] == 0)
        return -1;
    c = mem[623];
    mem[158]--;
    for (i = 623; i < 632; i++)
        mem[i] = mem[i + 1];
    return c;
}

int key_count(void)
{
    return mem[158];
}

/* ---- Speicher ---- */

/* Programm so ablegen, wie es im CBM ab 1025 steht */
static void put_program(void)
{
    LINE *l;
    long a, n;

    a = PROG;
    for (l = prog; l != NULL; l = l->next) {
        n = strlen((char *)l->text) + 5;
        if (a + n > SCREEN - 2)
            break;
        mem[a] = (UCH)((a + n) & 255);
        mem[a + 1] = (UCH)((a + n) >> 8);
        mem[a + 2] = (UCH)(l->no & 255);
        mem[a + 3] = (UCH)(l->no >> 8);
        memcpy((char *)mem + a + 4, (char *)l->text, (int)n - 4);
        a += n;
    }
    mem[1024] = 0;
    mem[a] = 0;
    mem[a + 1] = 0;
    prog_end = a + 2;
    stale = 0;
}

void mem_stale(void)
{
    cache_drop();
    stale = 1;
}

/* Vor Maschinenprogrammen: Text und Zeiger an ihren Platz */
void mem_ready(void)
{
    int i;

    if (stale)
        put_program();
    for (i = 40; i < 48; i++)
        mem[i] = (UCH)mem_peek((long)i);
}

static int two(long v, long hi)
{
    return (int)((hi ? v >> 8 : v) & 255);
}

int mem_peek(long a)
{
    long t;

    if (a > 0xFF && a < SCREEN) {
        if (stale && a >= 1024)
            put_program();
        return mem[a];
    }
    if (a > 0xFF) {
        if (a == 59456L) {      /* Bit 5: Strahlruecklauf, wechselt */
            blank_phase = !blank_phase;
            return blank_phase ? 0xDF : 0xFF;
        }
        return mem[a];
    }
    switch ((int)a) {
    case 40: case 41:
        return two(PROG, a & 1);
    case 42: case 43:
        if (stale)
            put_program();
        return two(prog_end, a & 1);
    case 44: case 45: case 46: case 47:
        if (stale)
            put_program();
        t = SCREEN - bytes_free();
        return two(t < prog_end ? prog_end : t, a & 1);
    case 54: case 55:
        return cur == NULL ? 255 : two(cur->no, a & 1);
    case 141:
        return (int)(clock_ticks() / 65536.0);
    case 142: case 143:
        t = (long)clock_ticks();
        return two(t, 143 - a);
    case 150:
        return io_status & 255;
    case 151:
        return key_down();
    case 158:
        key_poll();
        return mem[158];
    case 159:
        return rvs;
    case 196: case 197:
        return two(SCREEN + row * COLS, a & 1);
    case 198:
        return col;
    case 216:
        return row;
    }
    return mem[a];
}

void mem_poke(long a, int v)
{
    double t;
    int i, old;

    if (a >= SCREEN && a < SCREEN + CELLS) {
        poke_screen((int)(a - SCREEN), v);
        return;
    }
    if (a >= ROM && (a < 0xE800L || a > 0xE8FFL))
        return;                 /* ROM */
    old = mem[a];
    switch (a) {
    case 141: case 142: case 143:
        t = clock_ticks();
        mem[141] = (UCH)(t / 65536.0);
        mem[142] = (UCH)((long)t >> 8 & 255);
        mem[143] = (UCH)((long)t & 255);
        mem[a] = (UCH)v;
        clock_ticks_set(mem[141] * 65536.0 + mem[142] * 256.0 + mem[143]);
        return;
    case 158:
        mem[158] = (UCH)(v > 10 ? 10 : v);
        return;
    case 159:
        rvs = v != 0;
        break;
    case 198:
        col = v < COLS ? v : COLS - 1;
        out_col = col;
        break;
    case 216:
        row = v < rows ? v : rows - 1;
        break;
    case 59464L: case 59466L: case 59467L:
        /* Tongenerator: ein Glockenzeichen, wenn der Ton einsetzt */
        i = mem[59467L] == 16 && mem[59466L] != 0 && mem[59464L] != 0;
        mem[a] = (UCH)v;
        if (!i && mem[59467L] == 16 && mem[59466L] != 0 && mem[59464L] != 0)
            out_term("\007");
        return;
    }
    mem[a] = (UCH)v;
    if (vic_on && a < 16384L)
        vic_memory();
    if ((a == 159 || a == 198 || a == 216) && out_is_term() && !live)
        go_live();
    if (a == 59468L && ((old ^ v) & 2) && live)
        for (i = 0; i < rows * COLS; i++)
            if (shown[i] == 0) {
                old = mem[SCREEN + i] & 127;
                if ((old >= 1 && old <= 26) || (old >= 65 && old <= 90))
                    draw(i);
            }
}

/* Muster n eines Sprites, 63 Byte in den unteren 16 KB */
UCH *mem_block(int n)
{
    return mem + n * 64;
}

/* Adresse wie im ROM: Nachkommastellen fallen weg */
long mem_addr(double x)
{
    if (x < 0.0 || x >= 65536.0)
        error(E_QUANT);
    return (long)x;
}

/* WAIT Adresse, Maske [, Umkehr] */
void mem_wait(long a, int mask, int flip)
{
    long n;

    out_fresh();
    for (n = 0; ((bank_peek(a) ^ flip) & mask) == 0; n++) {
        if (brk_flag)
            return;
        if (key_ended())
            back_to_ready();    /* es kommt keine Taste mehr */
        if (n > 2)
            short_wait();
    }
}
