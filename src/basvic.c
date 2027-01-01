/*
 * BASVIC.C - BANK 15: die Sprites des VIC-II im CBM 500
 *
 * BASIC haelt die Register und rechnet die Zusammenstoesse selbst aus. Das
 * Bild der Sprites zeichnet das Terminal (SIDTERM im eigenen Fenster). Es
 * bekommt hoechstens alle 1/50 s, was sich geaendert hat, als unsichtbare
 * Steuerfolge im Ausgabestrom. Protokoll und Register: SPRITES.TXT.
 */
#include "bas.h"

#define VIDEO   53248L          /* $D000: Bildspeicher, 1 KB */
#define VIC     55296L          /* $D800: Register           */
#define POINTER 1016            /* Spritezeiger im Bildspeicher */
#define REGS    47
#define BLOCKS  256             /* zu 64 Byte, zusammen 16 KB */
#define FRAME   20              /* ms */
#define VBUF    200

#define R_MSB    16
#define R_ENABLE 21
#define R_TALL   23
#define R_MULTI  28
#define R_WIDE   29
#define R_SPRSPR 30
#define R_SPRTXT 31

int vic_on = 0;                 /* ein Sprite ist eingeschaltet */

static UCH vreg[REGS];
static UCH video[1024];

/* was das Terminal hat */
static UCH vsent[REGS];
static UCH psent[8];
static UCH known[BLOCKS];       /* 1 = Muster steht in msent */
static UCH msent[BLOCKS * 64];
static int used = 0;            /* es hat schon etwas bekommen */

static int dirty = 0;
static long since = 0;          /* erste noch nicht gesendete Aenderung */

/* Zusammenstoesse. Gerechnet wird erst, wenn ein Programm danach fragt. */
static int hit_spr = 0;
static int hit_txt = 0;
static int want_spr = 0;
static int want_txt = 0;

static int raster = 0;

static char vbuf[VBUF + 16];
static int vlen = 0;
static long vic_ms = 0;

static void mark(void)
{
    if (!dirty) {
        dirty = 1;
        since = io_ms();
    }
}

/* POKE in die unteren 16 KB, solange ein Sprite zu sehen ist */
void vic_memory(void)
{
    mark();
}

/* ---- Zusammenstoesse ---- */

static int spr_x(int i)
{
    int x;

    x = vreg[2 * i] + (vreg[R_MSB] >> i & 1) * 256;
    return x >= 480 ? x - 504 : x;      /* 504 Punkte je Rasterzeile */
}

/* 24 Punkte der Rasterzeile y ab Spalte x0, Bit 23 ist der linke */
static long spr_bits(int i, int x0, int y)
{
    UCH *p;
    long v, w;
    int n, k;

    y -= vreg[2 * i + 1];
    if (y >= 0 && (vreg[R_TALL] >> i & 1))
        y /= 2;
    if (y < 0 || y > 20)
        return 0;
    p = mem_block(video[POINTER + i]) + 3 * y;
    v = ((long)p[0] << 16) + ((long)p[1] << 8) + p[2];
    if (vreg[R_MULTI] >> i & 1) {
        v = (v | v >> 1) & 0x555555L;
        v |= v << 1;
    }
    n = x0 - spr_x(i);
    if (vreg[R_WIDE] >> i & 1) {
        w = 0;
        for (k = 0; k < 24; k++, n++) {
            w <<= 1;
            if (n >= 0 && n < 48)
                w |= v >> (23 - n / 2) & 1;
        }
        return w;
    }
    if (n <= -24 || n >= 24)
        return 0;
    return n >= 0 ? v << n & 0xFFFFFFL : v >> -n;
}

static int spr_width(int i)
{
    return vreg[R_WIDE] >> i & 1 ? 48 : 24;
}

static int spr_height(int i)
{
    return vreg[R_TALL] >> i & 1 ? 42 : 21;
}

/* 1 = zwei Sprites haben einen gemeinsamen Punkt */
static int touching(int i, int j)
{
    int x0, x1, y0, y1, a, x, y;

    x0 = spr_x(i);
    x1 = x0 + spr_width(i);
    a = spr_x(j);
    if (a + spr_width(j) < x1)
        x1 = a + spr_width(j);
    if (a > x0)
        x0 = a;
    y0 = vreg[2 * i + 1];
    y1 = y0 + spr_height(i);
    a = vreg[2 * j + 1];
    if (a + spr_height(j) < y1)
        y1 = a + spr_height(j);
    if (a > y0)
        y0 = a;
    for (x = x0; x < x1; x += 24)
        for (y = y0; y < y1; y++)
            if (spr_bits(i, x, y) & spr_bits(j, x, y))
                return 1;
    return 0;
}

static void check_sprites(void)
{
    int i, j;

    for (i = 0; i < 7; i++)
        for (j = i + 1; j < 8; j++)
            if ((vreg[R_ENABLE] >> i & vreg[R_ENABLE] >> j & 1) &&
                touching(i, j))
                hit_spr |= 1 << i | 1 << j;
}

/* Der Schirm hat 80 Spalten: eine Stelle ist 4 Punkte breit und 8 hoch.
   Jede nicht leere Stelle zaehlt ganz, ihre Schrift kennt nur das
   Terminal. */
static int on_text(int i)
{
    int r, c, r0, r1, c0, c1, k, v;

    c0 = spr_x(i) - 24;
    c1 = (c0 + spr_width(i) + 3) / 4;
    c0 = c0 < 0 ? 0 : c0 / 4;
    r0 = vreg[2 * i + 1] - 50;
    r1 = (r0 + spr_height(i) + 7) / 8;
    r0 = r0 < 0 ? 0 : r0 / 8;
    if (c1 > 80)
        c1 = 80;
    if (r1 > 25)
        r1 = 25;
    for (r = r0; r < r1; r++)
        for (c = c0; c < c1; c++) {
            v = mem_peek(32768L + 80 * r + c);
            if (v == 32 || v == 96)
                continue;
            for (k = 0; k < 8; k++)
                if (spr_bits(i, 24 + 4 * c, 50 + 8 * r + k) & 0xF00000L)
                    return 1;
        }
    return 0;
}

static void check_text(void)
{
    int i;

    for (i = 0; i < 8; i++)
        if ((vreg[R_ENABLE] >> i & 1) && on_text(i))
            hit_txt |= 1 << i;
}

/* ---- Steuerfolge: ESC _ V @ Zeit Gruppen ESC \ ---- */

static void v_end(void)
{
    if (vlen == 0)
        return;
    strcpy(vbuf + vlen, "\033\\");
    vlen = 0;
    used = 1;
    out_tone(vbuf);
}

static void v_add(char *s)
{
    if (vlen + (int)strlen(s) > VBUF)
        v_end();
    if (vlen == 0) {
        sprintf(vbuf, "\033_V@%04lX", vic_ms & 0xFFFFL);
        vlen = strlen(vbuf);
    }
    strcpy(vbuf + vlen, s);
    vlen += strlen(s);
}

static void send_block(int b)
{
    char buf[140];
    UCH *p;
    int i;

    p = mem_block(b);
    if (known[b] && memcmp((char *)p, (char *)msent + b * 64, 63) == 0)
        return;
    memcpy((char *)msent + b * 64, (char *)p, 63);
    known[b] = 1;
    sprintf(buf, "M%02X", b);
    for (i = 0; i < 63; i++)
        sprintf(buf + 3 + 2 * i, "%02X", p[i]);
    v_add(buf);
}

/* Nur was das Aussehen der Sprites bestimmt */
static int shows(int r)
{
    return r <= R_MSB || r == R_ENABLE || r == R_TALL ||
           (r >= 27 && r <= R_WIDE) || r == 37 || r == 38 || r >= 39;
}

/* Aenderungen jetzt abschicken */
void vic_flush(void)
{
    char buf[8];
    int i;

    if (!dirty)
        return;
    dirty = 0;
    if (want_spr)
        check_sprites();
    if (want_txt)
        check_text();
    /* Vorbereitungen gehen erst mit dem ersten Sprite hinaus */
    if ((vreg[R_ENABLE] == 0 && vsent[R_ENABLE] == 0) || !sid_term())
        return;
    sid_flush();                /* die Zeit darf nicht zuruecklaufen */
    out_sync();
    vic_ms = io_ms();
    for (i = 0; i < 8; i++)
        if (vreg[R_ENABLE] >> i & 1)
            send_block(video[POINTER + i]);
    for (i = 0; i < 8; i++)
        if (video[POINTER + i] != psent[i]) {
            psent[i] = video[POINTER + i];
            sprintf(buf, "P%d%02X", i, psent[i]);
            v_add(buf);
        }
    for (i = 0; i < REGS; i++)
        if (shows(i) && vreg[i] != vsent[i]) {
            vsent[i] = vreg[i];
            sprintf(buf, "%02X%02X", i, vsent[i]);
            v_add(buf);
        }
    v_end();
}

/* Hin und wieder waehrend des Programmlaufs. Ein Bild lang sammeln, damit
   X und Y zusammen ankommen. */
void vic_tick(void)
{
    if (dirty && io_ms() - since >= FRAME)
        vic_flush();
}

/* ---- PEEK und POKE ---- */

/* -1 = hier ist kein VIC */
int vic_peek(long a)
{
    int r, v;

    if (a >= VIDEO && a < VIDEO + 1024)
        return video[(int)(a - VIDEO)];
    if (a < VIC || a >= VIC + 64)
        return -1;
    r = (int)(a - VIC);
    switch (r) {
    case 17:
    case 18:                    /* Rasterzeile: jede kommt an die Reihe */
        raster = (raster + 61) % 312;
        if (r == 18)
            return raster & 255;
        return (vreg[17] & 127) | (raster > 255 ? 128 : 0);
    case R_SPRSPR:              /* Lesen loescht, was gemerkt war */
        want_spr = 1;
        check_sprites();
        v = hit_spr;
        hit_spr = 0;
        return v;
    case R_SPRTXT:
        want_txt = 1;
        check_text();
        v = hit_txt;
        hit_txt = 0;
        return v;
    case 22:
        return vreg[r] | 0xC0;
    case 24:
        return vreg[r] | 1;
    }
    if (r >= REGS)
        return 255;
    return r >= 32 ? vreg[r] | 0xF0 : vreg[r];
}

/* 1 = war fuer den VIC */
int vic_poke(long a, int v)
{
    int r;

    if (a >= VIDEO && a < VIDEO + 1024) {
        r = (int)(a - VIDEO);
        if (r >= POINTER && r < POINTER + 8 && video[r] != v)
            mark();
        video[r] = (UCH)v;
        return 1;
    }
    if (a < VIC || a >= VIC + 64)
        return 0;
    r = (int)(a - VIC);
    if (r >= REGS || r == R_SPRSPR || r == R_SPRTXT)
        return 1;
    if (r >= 32)
        v &= 15;
    if (vreg[r] != v && shows(r))
        mark();
    vreg[r] = (UCH)v;
    vic_on = vreg[R_ENABLE] != 0;
    return 1;
}

/* NEW, SYS 64790 und Programmende: alle Sprites weg */
void vic_reset(void)
{
    memset((char *)vreg, 0, sizeof(vreg));
    memset((char *)video, 0, sizeof(video));
    memset((char *)vsent, 0, sizeof(vsent));
    memset((char *)psent, 0, sizeof(psent));
    memset((char *)known, 0, sizeof(known));
    vic_on = 0;
    dirty = 0;
    hit_spr = 0;
    hit_txt = 0;
    want_spr = 0;
    want_txt = 0;
    if (used) {
        sid_flush();
        out_sync();
        out_tone("\033_VR\033\\");
    }
    used = 0;
}
