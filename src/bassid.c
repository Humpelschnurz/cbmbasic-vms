/*
 * BASSID.C - BANK 15: die Register des SID 6581 der CBM 500/600/700
 *
 * Jeder POKE auf ein Register geht als Textzeile an das Ziel, auf das der
 * logische Name CBM$SID zeigt, einen Terminalanschluss oder eine Datei.
 * Ausserdem bekommt ein Terminal, das den Ton selbst spielt (SIDTERM), die
 * Werte als unsichtbare Steuerfolge im Ausgabestrom. Beides: SID.TXT.
 */
#include "bas.h"
#ifdef ON_VMS
#include <descrip.h>
#include <iodef.h>
#include <dvidef.h>
extern int sys$assign();
extern int sys$qio();
extern int lib$getdvi();
#endif

#define CLASS_TERM 66           /* DC$_TERM */
#define SID_BASE 55808L         /* $DA00 */
#define SID_REGS 25             /* 0 bis 24 sind beschreibbar */
#define SBUF 1024

/* Ziel: noch nicht nachgesehen, keins, Datei, Anschluss */
#define T_UNKNOWN 0
#define T_NONE    1
#define T_FILE    2
#define T_PORT    3

static int target = T_UNKNOWN;
static char target_name[MAX_STRING + 1];
static int brief = 0;           /* CBM$SID_FORMAT = SHORT */
static FILE *fp = NULL;
static int written = 0;         /* Datei wurde schon angelegt */

/* Ton im Terminalstrom: ESC _ S @ Zeit Daten ESC \ */
#define TBUF 200
static int term = -1;           /* -1 = noch nicht entschieden */
static int begun = 0;           /* 1 = Register des Terminals sind auf 0 */
static char tbuf[TBUF + 32];
static int tlen = 0;            /* 0 = keine Folge begonnen */
static long tms = 0;            /* Zeitpunkt der begonnenen Folge */
static UCH sent[32];            /* was das Terminal zuletzt bekam */

static UCH reg[32];
static int bank = 0;
static unsigned long noise = 1;

static char sbuf[SBUF];         /* wartet auf den Anschluss */
static int slen = 0;

#ifdef ON_VMS
/* Ausgabe nebenher: ein angehaltener Anschluss soll das Programm nicht
   blockieren. xbuf und iosb gehoeren dem Treiber, solange iosb[0] = 0. */
static unsigned short chan = 0;
static volatile unsigned short iosb[4];
static char xbuf[SBUF];
static int started = 0;

static int port_busy(void)
{
    return started && iosb[0] == 0;
}

static void port_send(void)
{
    if (slen == 0 || port_busy())
        return;
    memcpy(xbuf, sbuf, slen);
    iosb[0] = 0;
    /* Ereignisflag 5: Flag 0 benutzt die Bildschirmausgabe */
    started = sys$qio(5, chan, IO$_WRITEVBLK | IO$M_NOFORMAT, iosb, 0, 0,
                      xbuf, slen, 0, 0, 0, 0) & 1;
    slen = 0;
}

static void set_name(struct dsc$descriptor_s *d, char *name)
{
    d->dsc$w_length = strlen(name);
    d->dsc$b_dtype = DSC$K_DTYPE_T;
    d->dsc$b_class = DSC$K_CLASS_S;
    d->dsc$a_pointer = name;
}

/* 1 = name ist ein Terminalanschluss und jetzt zugewiesen */
static int port_open(char *name)
{
    static struct dsc$descriptor_s dev;
    unsigned int val;
    int item;

    set_name(&dev, name);
    item = DVI$_DEVCLASS;
    val = 0;
    if (!(lib$getdvi(&item, 0, &dev, &val, 0, 0) & 1) || val != CLASS_TERM)
        return 0;
    if (!(sys$assign(&dev, &chan, 0, 0) & 1))
        error(E_NODEVICE);      /* belegt oder kein Zugriffsrecht */
    return 1;
}
#else
static int port_busy(void)
{
    return 0;
}

static void port_send(void)
{
    slen = 0;
}

static int port_open(char *name)
{
    return name == NULL;
}
#endif

/* Text anhaengen; ist der Puffer voll, auf den Anschluss warten */
static void put(char *s)
{
    int n;

    if (target == T_FILE) {
        if (fp == NULL) {
            fp = fopen(target_name, written ? "a" : "w");
            if (fp == NULL) {
                target = T_UNKNOWN;
                error(E_NODEVICE);
            }
            written = 1;
        }
        fputs(s, fp);
        putc('\n', fp);
        return;
    }
    n = strlen(s);
    while (slen + n + 2 > SBUF) {
        port_send();
        if (brk_flag)
            return;
        if (slen > 0)
            short_wait();
    }
    strcpy(sbuf + slen, s);
    slen += n;
    sbuf[slen++] = '\r';
    sbuf[slen++] = '\n';
    port_send();
}

static int says(char *s, char *word)
{
    if (s == NULL)
        return 0;
    for (; *word; s++, word++)
        if (*s != *word && *s != *word - 'A' + 'a')
            return 0;
    return 1;
}

/* ---- Ton im Terminalstrom ---- */

static void term_add(char *s)
{
    long now;

    now = io_ms();
    if (tlen > 0 && (now != tms || tlen + (int)strlen(s) > TBUF))
        sid_flush();
    if (tlen == 0) {
        out_sync();
        tms = now;
        sprintf(tbuf, "\033_S@%04lX", now & 0xFFFFL);
        tlen = strlen(tbuf);
    }
    strcpy(tbuf + tlen, s);
    tlen += strlen(s);
}

/* Begonnene Folge abschicken */
void sid_flush(void)
{
    if (tlen == 0)
        return;
    strcpy(tbuf + tlen, "\033\\");
    tlen = 0;
    out_tone(tbuf);
}

/* Alle Register des Terminals auf 0 */
static void term_reset(void)
{
    sid_flush();
    out_sync();
    memset((char *)sent, 0, sizeof(sent));
    out_tone("\033_SR\033\\");
}

static void find_term(void)
{
    char *s;

    s = getenv("CBM$SID_TERM");
    if (!out_is_term() || says(s, "N"))
        term = 0;
    else if (says(s, "Y") || says(s, "J") ||
             says(getenv("CBM$SID"), "TERMINAL"))
        term = 1;
    else
        term = out_is_sidterm();
}

/* 1 = das Terminal versteht Ton und Sprites */
int sid_term(void)
{
    if (term < 0)
        find_term();
    return term;
}

static void term_write(int r, int v)
{
    char buf[8];

    if (!sid_term())
        return;
    if (!begun) {
        begun = 1;
        term_reset();
    }
    /* Gleiche Werte aendern nur bei den Tasten-Registern etwas */
    if (sent[r] == v && r != 4 && r != 11 && r != 18)
        return;
    sent[r] = (UCH)v;
    sprintf(buf, "%02X%02X", r, v);
    term_add(buf);
}

/* Beim ersten Registerzugriff nachsehen, wohin es gehen soll */
static void find_target(void)
{
    char *s;

    target = T_NONE;
    s = getenv("CBM$SID");
    if (s == NULL || *s == 0 || strlen(s) > MAX_STRING || says(s, "TERMINAL"))
        return;
    strcpy(target_name, s);
    s = getenv("CBM$SID_FORMAT");
    brief = (s != NULL && (says(s, "S") || says(s, "K")));
    target = T_UNKNOWN;         /* falls port_open abbricht */
    target = port_open(target_name) ? T_PORT : T_FILE;
    put("; CBM BASIC SID 1");
    put("R");
}

/* ---- lesbare Erklaerung hinter dem Registerwert ---- */

static void explain(int r, int v, char *buf)
{
    static char *wave[4] = { " TRIANGLE", " SAWTOOTH", " PULSE",
                             " NOISE" };
    int i, b;
    long f;

    if (r < 21) {
        sprintf(buf, "VOICE %d ", r / 7 + 1);
        buf += strlen(buf);
        b = r - r % 7;
        switch (r - b) {
        case 0:
        case 1:
            /* Hz bei 1 MHz Takt: Wert * 1000000 / 2^24 */
            f = reg[b] + 256L * reg[b + 1];
            sprintf(buf, "FREQUENCY %s: %ld HZ", r == b ? "LOW" : "HIGH",
                    (f * 15625L + 131072L) / 262144L);
            break;
        case 2:
        case 3:
            f = reg[b + 2] + 256L * (reg[b + 3] & 15);
            sprintf(buf, "PULSE WIDTH %s: %ld OF 4095",
                    r == b + 2 ? "LOW" : "HIGH", f);
            break;
        case 4:
            strcpy(buf, v & 1 ? "GATE ON" : "GATE OFF");
            for (i = 0; i < 4; i++)
                if (v & (16 << i))
                    strcat(buf, wave[i]);
            if (v & 2)
                strcat(buf, " SYNC");
            if (v & 4)
                strcat(buf, " RING");
            if (v & 8)
                strcat(buf, " TEST");
            break;
        case 5:
            sprintf(buf, "ATTACK %d DECAY %d", v >> 4, v & 15);
            break;
        case 6:
            sprintf(buf, "SUSTAIN %d RELEASE %d", v >> 4, v & 15);
            break;
        }
        return;
    }
    switch (r) {
    case 21:
    case 22:
        sprintf(buf, "FILTER %s: %d OF 2047", r == 21 ? "LOW" : "HIGH",
                (reg[21] & 7) + 8 * reg[22]);
        break;
    case 23:
        sprintf(buf, "RESONANCE %d FILTER FOR%s%s%s%s", v >> 4,
                v & 1 ? " 1" : "", v & 2 ? " 2" : "", v & 4 ? " 3" : "",
                v & 8 ? " EXT" : "");
        break;
    default:
        sprintf(buf, "VOLUME %d%s%s%s%s", v & 15,
                v & 16 ? " LOW PASS" : "", v & 32 ? " BAND PASS" : "",
                v & 64 ? " HIGH PASS" : "", v & 128 ? " VOICE 3 OFF" : "");
        break;
    }
}

static void sid_write(int r, int v)
{
    char buf[120];

    reg[r] = (UCH)v;
    term_write(r, v);
    if (target == T_UNKNOWN)
        find_target();
    if (target == T_NONE)
        return;
    sprintf(buf, "%02X%02X", r, v);
    if (!brief) {
        strcat(buf, " ; ");
        explain(r, v, buf + strlen(buf));
    }
    put(buf);
}

/* ---- Schnittstelle zum Interpreter ---- */

void bank_set(int n)
{
    if (n > 15)
        error(E_QUANT);
    bank = n;
}

/* Alle Banken ausser 15 zeigen den Speicher des CBM 8032 */
int bank_peek(long a)
{
    int v;

    if (bank != 15)
        return mem_peek(a);
    v = vic_peek(a);
    if (v >= 0)
        return v;
    if (a >= SID_BASE && a < SID_BASE + SID_REGS)
        return 0;               /* diese Register lassen sich nur schreiben */
    if (a == SID_BASE + 27) {   /* Oszillator 3, oft als Zufallszahl */
        noise = (noise * 1103515245L + 12345) & 0x7FFFFFFFL;
        return (int)(noise >> 16 & 255);
    }
    if (a == SID_BASE + 28)
        return 0;
    return 255;
}

void bank_poke(long a, int v)
{
    if (bank != 15)
        mem_poke(a, v);
    else if (a >= SID_BASE && a < SID_BASE + SID_REGS)
        sid_write((int)(a - SID_BASE), v);
    else
        (void)vic_poke(a, v);
}

/* Hin und wieder waehrend des Programmlaufs */
void sid_tick(void)
{
    if (slen > 0)
        port_send();
    if (tlen > 0 && io_ms() != tms)
        sid_flush();
}

/* CTRL/C und STOP: klingende Toene ausklingen lassen. Beim CBM bliebe
   der Ton stehen. */
void sid_quiet(void)
{
    int r;

    for (r = 4; r <= 18; r += 7)
        if (reg[r] & 1)
            sid_write(r, reg[r] & 254);
}

/* READY: Rest hinausschicken, Datei zum Ansehen schliessen */
void sid_ready(void)
{
    int n;

    vic_flush();
    sid_flush();
    if (fp != NULL) {
        fclose(fp);
        fp = NULL;
    }
    for (n = 0; n < 50 && (slen > 0 || port_busy()); n++) {
        port_send();
        if (port_busy())
            short_wait();
    }
}

/* NEW, SYS 64790 und Programmende: Ruhe */
void sid_reset(void)
{
    memset((char *)reg, 0, sizeof(reg));
    bank = 0;
    vic_reset();
    if (begun)
        term_reset();
    /* Laeuft auch beim Verlassen: hier weder warten noch error() */
    if (target == T_FILE && fp == NULL)
        fp = fopen(target_name, "a");
    if (target == T_FILE && fp == NULL)
        return;
    if (target == T_FILE || target == T_PORT) {
        if (slen > SBUF - 3)
            slen = 0;           /* Anschluss haengt */
        put("R");
        sid_ready();
    }
}
