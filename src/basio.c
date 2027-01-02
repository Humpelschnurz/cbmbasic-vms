/*
 * BASIO.C - Ein-/Ausgabe und alles, was vom Betriebssystem abhaengt
 */
#include "bas.h"
#include <signal.h>
#include <math.h>
#ifdef ON_VMS
#include <unixio.h>
#include <iodef.h>
#include <descrip.h>
#include <dvidef.h>
extern int sys$gettim();
extern int sys$assign();
extern int sys$qiow();
extern int lib$wait();
extern int lib$getdvi();
#else
#include <sys/types.h>
#include <sys/time.h>
#include <termios.h>
#include <sys/ioctl.h>
extern int read(int fd, char *buf, unsigned long n);
extern int isatty(int fd);
#endif

#define OBUF_SIZE 256

volatile int brk_flag = 0;
int out_col = 0;

static char obuf[OBUF_SIZE];
static int olen = 0;
static int is_term = 0;

static FILE *redir = NULL;      /* Ziel von PRINT#, NULL = Bildschirm */
static int screen_col = 0;

static UCH *cap_buf = NULL;     /* Ausgabe in den Speicher */
static int cap_len = 0;
static int cap_max = 0;
static int cap_col = 0;

#ifdef ON_VMS
/* Ausgabe auf das Terminal geht direkt an den Terminaltreiber. Die
   C-Laufzeitbibliothek stellt den Zeilenvorschub VOR die Zeile und nur den
   Wagenruecklauf dahinter; der Cursor bliebe nach PRINT "X" also am
   Anfang der Zeile X stehen statt wie beim CBM in der naechsten. */
static unsigned short out_chan = 0;

/* 1 = seit der letzten Ausgabe wurde nichts gelesen. Ueber DECnet liegt
   sie dann evtl. noch bei VMS, siehe out_push */
static int unsent = 0;

/* 1 = nach einer Eingabezeile fehlt noch der Zeilenvorschub */
static int lf_owed = 1;

static void set_dev(struct dsc$descriptor_s *d, char *name)
{
    d->dsc$w_length = strlen(name);
    d->dsc$b_dtype = DSC$K_DTYPE_T;
    d->dsc$b_class = DSC$K_CLASS_S;
    d->dsc$a_pointer = name;
}

static void term_write(char *buf, int len)
{
    unsigned short iosb[4];

    int func;

    /* Laeuft der Schirmspeicher mit, soll der Treiber keine Umbrueche
       einfuegen: er kennt die Cursorposition dann nicht */
    func = scr_live() ? IO$_WRITEVBLK | IO$M_NOFORMAT : IO$_WRITEVBLK;
    (void)sys$qiow(0, out_chan, func, iosb, 0, 0,
                   buf, len, 0, 0, 0, 0);
    unsent = 1;
}

/* Ueber DECnet sammelt VMS die Ausgabe, bis ein Paket voll ist. Eine
   Frage nach dem Tastaturpuffer schickt sie sofort ab. */
static void out_push(void)
{
    unsigned short iosb[4];
    unsigned int count[2];

    if (out_chan != 0)
        (void)sys$qiow(0, out_chan, IO$_SENSEMODE | IO$M_TYPEAHDCNT, iosb,
                       0, 0, count, 8, 0, 0, 0, 0);
    unsent = 0;
}
#endif

/* Schon gelesene, noch nicht verarbeitete Tasten */
#define KEY_BLOCK 80
#define KEY_WAIT  2             /* Sekunden, danach CTRL/C pruefen */
static char key_buf[KEY_BLOCK];
static volatile int key_pos = 0;
static volatile int key_len = 0;

static void on_break(int sig)
{
    key_len = 0;
    signal(SIGINT, on_break);   /* VMS setzt den Handler zurueck */
    brk_flag = 1;
    scr_lost();
}

/* Sekunden seit dem letzten Aufruf mit restart = 1 */
#define DAY_TICKS 5184000.0
static double clock_base = 0.0;

#ifdef ON_VMS
static double elapsed(int restart)
{
    static unsigned int start[2];
    unsigned int now[2];        /* 64 Bit in Schritten von 100 ns */

    (void)sys$gettim(now);
    if (restart) {
        start[0] = now[0];
        start[1] = now[1];
    }
    return (((double)now[1] - (double)start[1]) * 4294967296.0 +
            ((double)now[0] - (double)start[0])) / 10000000.0;
}
#else
static double elapsed(int restart)
{
    static struct timeval start;
    struct timeval now;

    gettimeofday(&now, NULL);
    if (restart)
        start = now;
    return (double)(now.tv_sec - start.tv_sec) +
           (double)(now.tv_usec - start.tv_usec) / 1000000.0;
}
#endif

/* Zeilen des Terminals */
static int term_page(void)
{
    int n;
#ifdef ON_VMS
#ifdef DVI$_TT_PAGE
    static struct dsc$descriptor_s dev;
    unsigned int val;
    int item;

    set_dev(&dev, "SYS$OUTPUT");
    item = DVI$_TT_PAGE;
    val = 0;
    n = 0;
    if (lib$getdvi(&item, 0, &dev, &val, 0, 0) & 1)
        n = (int)val;
#else
    n = 24;
#endif
#else
    struct winsize ws;

    n = ioctl(1, TIOCGWINSZ, &ws) == 0 ? ws.ws_row : 0;
#endif
    return n > 4 ? n : 24;
}

/* Millisekunden seit dem ersten Aufruf, in Schritten von 10. Anders als
   TI laesst sich diese Uhr nicht stellen. */
long io_ms(void)
{
    static int first = 1;
#ifdef ON_VMS
    static unsigned int start[2];
    unsigned int now[2];

    (void)sys$gettim(now);
    if (first) {
        first = 0;
        start[0] = now[0];
        start[1] = now[1];
    }
    return (long)((((double)now[1] - (double)start[1]) * 4294967296.0 +
                   ((double)now[0] - (double)start[0])) / 100000.0) * 10;
#else
    static struct timeval start;
    struct timeval now;

    gettimeofday(&now, NULL);
    if (first) {
        first = 0;
        start = now;
    }
    return ((now.tv_sec - start.tv_sec) * 1000L +
            (now.tv_usec - start.tv_usec) / 1000) / 10 * 10;
#endif
}

void io_init(void)
{
    is_term = (isatty(1) == 1);
#ifdef ON_VMS
    if (is_term) {
        static struct dsc$descriptor_s dev;

        set_dev(&dev, "SYS$OUTPUT");
        if (!(sys$assign(&dev, &out_chan, 0, 0) & 1))
            out_chan = 0;       /* dann doch ueber stdout */
    }
#endif
    mem_init(is_term ? term_page() : 25);
    signal(SIGINT, on_break);
    (void)atexit(io_end);
    (void)elapsed(1);
}

/* ---- TI und TI$: Uhr in 1/60 Sekunden, 0 beim Start ---- */

double clock_ticks(void)
{
    double t;

    t = floor((elapsed(0) + clock_base) * 60.0);
    return t - floor(t / DAY_TICKS) * DAY_TICKS;
}

void clock_ticks_set(double t)
{
    clock_base = t / 60.0;
    (void)elapsed(1);
}

/* HHMMSS, braucht 7 Byte */
void clock_text(char *buf)
{
    long s;

    s = (long)(clock_ticks() / 60.0);
    sprintf(buf, "%02ld%02ld%02ld", s / 3600, s / 60 % 60, s % 60);
}

void clock_set(UCH *s, int len)
{
    int i;
    long h, m;

    if (len != 6)
        error(E_QUANT);
    for (i = 0; i < 6; i++)
        if (!IS_DIGIT(s[i]))
            error(E_QUANT);
    h = (s[0] - '0') * 10 + (s[1] - '0');
    m = (s[2] - '0') * 10 + (s[3] - '0');
    clock_base = (double)(h * 3600 + m * 60 +
                          (s[4] - '0') * 10 + (s[5] - '0'));
    (void)elapsed(1);
}

/* 1 = in obuf steht etwas aus POKE in den Schirmspeicher */
static int poked = 0;

void out_poked(void)
{
    poked = 1;
}

/* Gesammelt ausgeben: unter VMS kostet jeder Schreibzugriff ein QIO */
static void out_write(void)
{
    poked = 0;
    sid_flush();                /* Ton und Text in ihrer Reihenfolge */
    if (olen > 0)
        vic_flush();
#ifdef ON_VMS
    if (out_chan != 0) {
        if (olen > 0)
            term_write(obuf, olen);
        olen = 0;
        return;
    }
#endif
    if (olen > 0)
        fwrite(obuf, 1, olen, stdout);
    olen = 0;
}

void out_flush(void)
{
    scr_fix();
    out_write();
    fflush(stdout);
}

/* Ausgabe in eine Datei lenken (Spalte col) oder mit NULL zurueck auf den
   Schirm. Liefert die zuletzt erreichte Spalte. */
int out_redirect(FILE *fp, int col)
{
    int old;

    old = out_col;
    if (fp != NULL) {
        screen_col = out_col;
        out_col = col;
    } else if (redir != NULL) {
        out_col = screen_col;
    }
    redir = fp;
    return old;
}

/* Ausgabe in buf sammeln, mit NULL beenden. Liefert dann die Laenge. */
int out_capture(UCH *buf, int max)
{
    int n;

    n = cap_len;
    if (buf != NULL) {
        cap_col = out_col;
        out_col = 0;
    } else {
        out_col = cap_col;
    }
    cap_buf = buf;
    cap_max = max;
    cap_len = 0;
    return n;
}

/* Nach einer Tastatureingabe steht der Schirm wieder in Spalte 0 */
void out_home(void)
{
    if (redir != NULL)
        screen_col = 0;
    else
        out_col = 0;
}

static void out_raw(int c)
{
    if (cap_buf != NULL) {
        if (cap_len < cap_max)
            cap_buf[cap_len++] = (UCH)c;
        return;
    }
    if (redir != NULL) {
        putc(c, redir);
        return;
    }
#ifdef ON_VMS
    if (lf_owed && out_chan != 0) {
        lf_owed = 0;
        obuf[olen++] = '\n';    /* nach dem Lesen ist obuf leer */
    }
#endif
    if (olen >= OBUF_SIZE)
        out_write();
    obuf[olen++] = (char)c;
}

/* Vor GET: Text sofort zeigen. Nach POKE in den Schirm wartet er auf
   out_tick: oft ist eine Figur gerade geloescht und noch nicht neu
   gezeichnet, sie waere sonst kaum zu sehen. */
void out_get(void)
{
    if (!poked)
        out_fresh();
}

/* Ausgabe zeigen, Cursor weg von der letzten Eingabezeile */
void out_fresh(void)
{
#ifdef ON_VMS
    if (lf_owed && out_chan != 0) {
        lf_owed = 0;
        obuf[olen++] = '\n';
    }
#endif
    out_flush();
}

void out_nl(void)
{
    if (cap_buf != NULL) {
        out_raw(13);
        out_col = 0;
        return;
    }
    if (redir != NULL) {
        putc('\n', redir);
        out_col = 0;
        return;
    }
    scr_control(146);           /* RETURN schaltet RVS aus */
    scr_fix();
#ifdef ON_VMS
    if (out_chan != 0)
        out_raw('\r');
#endif
    out_raw('\n');
    scr_newline();
    if (is_term)
        out_flush();
    else
        out_write();
    out_col = 0;
}

void out_char(int c)
{
    if (cap_buf == NULL && redir == NULL) {
        scr_fix();
        out_raw(c);
        scr_char(c);
    } else {
        out_raw(c);
    }
    out_col++;
}

void out_str(char *s)
{
    while (*s)
        out_char(*s++);
}

/* Vom Schirmspeicher ans Terminal, auch waehrend CMD */
void out_term(char *s)
{
    if (!is_term)
        return;
#ifdef ON_VMS
    if (lf_owed && out_chan != 0) {
        lf_owed = 0;
        obuf[olen++] = '\n';
    }
#endif
    while (*s) {
        if (olen >= OBUF_SIZE)
            out_write();
        obuf[olen++] = *s++;
    }
}

/* Bisherigen Text hinausschicken, bevor ein neuer Ton beginnt */
void out_sync(void)
{
    if (olen > 0) {
        out_write();
        fflush(stdout);
    }
}

/* Steuerfolge fuer den Ton in einem Stueck ans Terminal. NOFORMAT, sonst
   zaehlt der Treiber ihre Zeichen als Spalten und bricht die Zeile um. */
void out_tone(char *s)
{
#ifdef ON_VMS
    unsigned short iosb[4];

    if (out_chan == 0)
        return;
    (void)sys$qiow(0, out_chan, IO$_WRITEVBLK | IO$M_NOFORMAT, iosb, 0, 0,
                   s, strlen(s), 0, 0, 0, 0);
    out_push();
#else
    fputs(s, stdout);
    fflush(stdout);
#endif
}

int out_is_term(void)
{
    return is_term;
}

/* Der Cursor ist wie beim CBM nur bei Eingaben zu sehen */
static int cursor_on = 0;       /* beim Start sicherheitshalber zeigen */

static void cursor(int on)
{
    if (on == cursor_on || !is_term)
        return;
    out_term(on ? "\033[?25h" : "\033[?25l");
    cursor_on = on;
}

/* Beim Verlassen, auch wenn DCL das Programm nach CTRL/Y beendet */
void io_end(void)
{
    net_end();
    sid_reset();
    scr_end();
    cursor(1);
    out_write();
    fflush(stdout);
}

/* Hin und wieder aufrufen: zeigt, was ohne Zeilenende ausgegeben wurde,
   aber hoechstens alle 1/30 s, denn jedes Schreiben kostet ein QIO */
void out_tick(void)
{
    static double since = -1.0;
    double now;

    sid_tick();
    vic_tick();
    if (!is_term)
        return;
    cursor(0);
#ifdef ON_VMS
    if (olen == 0 && !unsent) {
#else
    if (olen == 0) {
#endif
        since = -1.0;
        return;
    }
    now = clock_ticks();
    if (since < 0.0 || now < since) {
        since = now;
    } else if (now - since >= 2.0) {
        out_write();
        fflush(stdout);
#ifdef ON_VMS
        out_push();
#endif
        since = -1.0;
    }
}

/* Zeichen aus PRINT: CBM-Steuerzeichen in VT100-Folgen umsetzen */
void out_pchar(int c)
{
    if (redir != NULL || cap_buf != NULL) {  /* unveraendert */
        if (c == 13)
            out_nl();
        else
            out_char(c);
        return;
    }
    switch (c) {
    case 13:  out_nl(); break;
    case 147: scr_control(c); out_col = 0; break;
    case 19:  scr_control(c); out_col = 0; break;
    case 29:  scr_control(c); out_col++; break;
    case 20:
    case 157: scr_control(c); if (out_col > 0) out_col--; break;
    case 17: case 145: case 18: case 146: case 14: case 142:
        scr_control(c);
        break;
    case 7:   out_term("\007"); break;
    default:
        if ((c >= 32 && c < 127) || c >= 160)
            out_char(c);
        break;
    }
}

/* ---- GET: Taste ohne Warten. -1 = keine, -2 = Eingabe zu Ende ---- */

#ifdef ON_VMS
static unsigned short in_chan = 0;

/* 1 = die Tastatur ist zugewiesen */
static int in_open(void)
{
    static struct dsc$descriptor_s dev;

    if (in_chan == 0) {
        set_dev(&dev, "SYS$INPUT");
        if (!(sys$assign(&dev, &in_chan, 0, 0) & 1))
            in_chan = 0;
    }
    return in_chan != 0;
}

static int new_key(void)
{
    unsigned short iosb[4];
    unsigned int noterm[2];
    char ch;
    int status;

    if (!in_open())
        return -2;
    noterm[0] = 0;              /* kein Zeichen beendet das Lesen */
    noterm[1] = 0;
    ch = 0;
    iosb[1] = 0;
    unsent = 0;                 /* auch Lesen schickt die Ausgabe ab */
    /* Wartezeit 0: liefert nur, was schon getippt ist */
    status = sys$qiow(0, in_chan,
                      IO$_READLBLK | IO$M_TIMED | IO$M_NOECHO | IO$M_NOFILTR,
                      iosb, 0, 0, &ch, 1, 0, noterm, 0, 0);
    if (!(status & 1) || iosb[1] == 0)
        return -1;
    return ch & 0xFF;
}

void short_wait(void)
{
    float sec;

    vic_tick();
    sec = 0.02;
    (void)lib$wait(&sec);
}
#else
static int new_key(void)
{
    struct termios old, raw;
    char ch;
    int n;

    if (tcgetattr(0, &old) != 0)
        return -1;
    raw = old;
    raw.c_lflag &= ~(ICANON | ECHO);
    raw.c_iflag &= ~ICRNL;
    raw.c_cc[VMIN] = 0;
    raw.c_cc[VTIME] = 0;
    tcsetattr(0, TCSANOW, &raw);
    n = read(0, &ch, 1);
    tcsetattr(0, TCSANOW, &old);
    return n == 1 ? (ch & 0xFF) : -1;
}

void short_wait(void)
{
    struct timeval tv;

    vic_tick();
    tv.tv_sec = 0;
    tv.tv_usec = 20000;
    (void)select(0, NULL, NULL, NULL, &tv);
}
#endif

/* Naechste Taste, die schon getippt ist */
static int raw_key(void)
{
    if (key_pos < key_len)
        return key_buf[key_pos++] & 0xFF;
    return new_key();
}

/* Getippte Tasten wandern wie beim CBM in den Tastaturpuffer */

#define KEY_HOLD 6.0            /* so lange gilt eine Taste als gedrueckt */

static int last_key = 255;
static double last_tick = 0.0;
static int key_eof = 0;

/* Pfeiltasten schicken ESC [ A oder ESC O A */
static int esc_key(void)
{
    int c, d;

    short_wait();               /* der Rest ist evtl. noch unterwegs */
    c = raw_key();
    if (c < 0)
        return 27;
    if (c == '[' || c == 'O') {
        d = raw_key();
        switch (d) {
        case 'A': return 145;
        case 'B': return 17;
        case 'C': return 29;
        case 'D': return 157;
        }
        key_put(27);
        key_put(c);
        return d;
    }
    key_put(27);
    return c;
}

/* ---- Ist das Terminal SIDTERM? ---- */

#define ASK_SECS 2              /* so lange auf die Antwort warten */

#ifdef ON_VMS
static void ask_send(void)
{
    unsigned short iosb[4];

    if (out_chan != 0)
        (void)sys$qiow(0, out_chan, IO$_WRITEVBLK | IO$M_NOFORMAT, iosb,
                       0, 0, "\033[c", 3, 0, 0, 0, 0);
}

/* Naechstes Zeichen vom Terminal, -1 = keins gekommen */
static int ask_key(void)
{
    unsigned short iosb[4];
    unsigned int noterm[2];
    char ch;
    int status;

    if (out_chan == 0)
        return -1;
    noterm[0] = 0;
    noterm[1] = 0;
    ch = 0;
    iosb[1] = 0;
    status = sys$qiow(0, out_chan,
                      IO$_READLBLK | IO$M_TIMED | IO$M_NOECHO | IO$M_NOFILTR,
                      iosb, 0, 0, &ch, 1, ASK_SECS, noterm, 0, 0);
    if (!(status & 1) || iosb[1] == 0)
        return -1;
    return ch & 0xFF;
}
#else
static void ask_send(void)
{
    fputs("\033[c", stdout);
    fflush(stdout);
}

static int ask_key(void)
{
    struct termios old, raw;
    char ch;
    int n;

    if (tcgetattr(0, &old) != 0)
        return -1;
    raw = old;
    raw.c_lflag &= ~(ICANON | ECHO);
    raw.c_iflag &= ~ICRNL;
    raw.c_cc[VMIN] = 0;
    raw.c_cc[VTIME] = ASK_SECS * 10;
    tcsetattr(0, TCSANOW, &raw);
    n = read(0, &ch, 1);
    tcsetattr(0, TCSANOW, &old);
    return n == 1 ? (ch & 0xFF) : -1;
}
#endif

/* Fragt das Terminal nach seinem Typ (ESC [ c). Das versteht jedes
   Terminal ab VT100, und SIDTERM antwortet mit ESC [ ? 62;1;6 c. Wer
   sonst so antwortet, ist ein VT200 und ueberliest die Tonfolgen.
   Schon getippte Tasten kommen in den Tastaturpuffer. */
int out_is_sidterm(void)
{
    char buf[40];
    int c, n;
    long end;

    if (!is_term)
        return 0;
    out_sync();
    ask_send();
    end = io_ms() + ASK_SECS * 1000L;
    n = 0;
    while (!brk_flag && io_ms() <= end) {
        c = ask_key();
        if (c < 0)
            break;
        if (c == 27) {
            n = 1;
        } else if (n == 0) {
            key_put(c == 127 || c == 8 ? 20 : c);
        } else if ((n == 1 && c != '[') || (n == 2 && c != '?')) {
            n = 0;              /* Pfeiltaste, nicht die Antwort */
        } else if (n > 2 && c == 'c') {
            buf[n - 3] = 0;
            return strcmp(buf, "62;1;6") == 0;
        } else {
            if (n > 2)
                buf[n - 3] = (char)c;
            if (++n >= 40)
                n = 0;
        }
    }
    return 0;
}

/* Holt hoechstens eine neue Taste */
void key_poll(void)
{
    int c;

    if (isatty(0) == 1) {
        c = raw_key();
        if (c == 27)
            c = esc_key();
        else if (c == 127 || c == 8)
            c = 20;             /* DEL */
        if (c == -2)
            key_eof = 1;
        if (c <= 0)
            return;
    } else {                    /* Datei oder Kommandoprozedur */
        if (key_count() > 0)
            return;
        c = getc(stdin);
        if (c == EOF) {
            key_eof = 1;
            return;
        }
        if (c == '\n')
            c = 13;
    }
    key_put(c);
    last_key = c;
    last_tick = clock_ticks();
}

int key_ended(void)
{
    return key_eof && key_count() == 0;
}

/* PEEK(151): Taste ohne SHIFT oder 255. Ein Terminal meldet kein
   Loslassen, deshalb gilt sie fuer eine Zehntelsekunde. */
int key_down(void)
{
    double t;

    key_poll();
    t = clock_ticks() - last_tick;
    if (t < 0.0 || t > KEY_HOLD)
        last_key = 255;
    return IS_LOWER(last_key) ? last_key - 32 : last_key;
}

int get_key(void)
{
    if (key_count() == 0)
        key_poll();
    if (key_ended())
        return -2;
    return key_take();
}

/* ---- Zeileneditor wie beim CBM ---- */

/* Auf Tasten warten und alles holen, was schon getippt ist.
   0 = nichts gekommen, -1 = Eingabe zu Ende */
static int key_fill(void)
{
#ifdef ON_VMS
    unsigned short iosb[4];
    unsigned int noterm[2];
    int status, func;

    key_pos = 0;
    key_len = 0;
    if (!in_open())
        return -1;
    noterm[0] = 0;
    noterm[1] = 0;
    iosb[1] = 0;
    func = IO$_READLBLK | IO$M_TIMED | IO$M_NOECHO | IO$M_NOFILTR;
    status = sys$qiow(0, in_chan, func, iosb, 0, 0, key_buf, 1, KEY_WAIT,
                      noterm, 0, 0);
    if (!(status & 1))
        return -1;
    if (iosb[1] == 0)
        return 0;
    iosb[1] = 0;
    status = sys$qiow(0, in_chan, func, iosb, 0, 0, key_buf + 1,
                      KEY_BLOCK - 1, 0, noterm, 0, 0);
    /* CTRL/C beendet das Lesen nicht: was jetzt da ist, kam danach */
    key_len = 1 + ((status & 1) ? iosb[1] : 0);
    return 1;
#else
    struct termios old, raw;
    int n;

    key_pos = 0;
    key_len = 0;
    if (tcgetattr(0, &old) != 0)
        return -1;
    raw = old;
    raw.c_lflag &= ~(ICANON | ECHO);
    raw.c_iflag &= ~ICRNL;
    raw.c_cc[VMIN] = 0;
    raw.c_cc[VTIME] = KEY_WAIT * 10;
    tcsetattr(0, TCSANOW, &raw);
    n = read(0, key_buf, KEY_BLOCK);
    tcsetattr(0, TCSANOW, &old);
    if (n > 0)
        key_len = n;
    return n > 0;
#endif
}

/* Taste holen und die Folgen von VT100 und VT200 in CBM-Codes umsetzen.
   0 = keine Bedeutung, -1 = CTRL/C oder Eingabe zu Ende */
static int edit_key(void)
{
    int c, n, i;

    c = key_take();
    if (c >= 0)
        return c;
    while (key_pos >= key_len) {
        out_flush();
        if (key_fill() < 0)
            key_eof = 1;
        net_tick();             /* INPUT haelt keine Anmeldung auf */
        if (brk_flag || key_eof)
            return -1;
    }
    c = key_buf[key_pos++] & 0xFF;
    if (c == 27) {
        c = 0;
        for (i = 0; i < 5 && (c = raw_key()) < 0; i++)
            short_wait();       /* der Rest ist evtl. noch unterwegs */
        if (c == '[')
            c = 155;
        else if (c == 'O')
            c = 143;
        else
            return 0;
    }
    if (c == 155 || c == 143) {
        n = 0;
        for (i = 0; i < 12; i++) {
            c = raw_key();
            if (c < 0) {
                short_wait();
                continue;
            }
            if (IS_DIGIT(c))
                n = n * 10 + c - '0';
            else if (c == ';')
                n = 0;
            else if (c >= '@')
                break;
        }
        switch (c) {
        case 'A': return 145;
        case 'B': return 17;
        case 'C': return 29;
        case 'D': return 157;
        case 'H': return 19;
        }
        return c == '~' && n >= 1 && n <= 3 ? 256 + n : 0;
    }
    switch (c) {
    case 127: case 8: return 20;
    case 9:   return ' ';
    case 21: case 24: return 21;        /* CTRL/U, CTRL/X */
    case 26:                            /* CTRL/Z */
#ifndef ON_VMS
    case 4:
#endif
        key_eof = 1;
        return -1;
    case 10: case 13: return c;
    }
    return c < ' ' || (c > 127 && c < 160) ? 0 : c;
}

/* Eine Zeile auf dem Schirm bearbeiten. RETURN liest die Zeile, auf der
   der Cursor steht. Ergebnis wie bei read_line */
static int edit_line(char *buf)
{
    static int last = 0;
    FILE *to;
    int c, n, column;

    to = redir;                 /* CMD lenkt die Eingabe nicht um */
    column = out_col;
    if (to != NULL)
        redir = NULL;
    n = -1;
    vic_flush();
    cursor(1);
    out_fresh();
    scr_edit(1);
    while ((c = edit_key()) >= 0) {
        if (c == 10 && last == 13) {    /* LF nach CR */
            last = 0;
            continue;
        }
        last = c;
        if (c == 13 || c == 10) {
            n = scr_line(buf, LINE_SIZE);
            break;
        }
        if (c == 257) {
            scr_key(19);
        } else if (c == 258) {
            scr_key(148);
        } else if (c == 259) {
            scr_key(29);
            scr_key(20);
        } else if (c != 0) {
            scr_key(c);
        }
    }
    scr_edit(0);
    if (n == -1) {
        buf[0] = 0;
#ifdef ON_VMS
        lf_owed = 1;
#endif
        scr_newline();
        out_col = 0;
    } else {
#ifdef ON_VMS
        /* Der Zeilenvorschub folgt mit der naechsten Ausgabe. Nach BYE
           kommt er von DCL. */
        scr_control(146);
        scr_fix();
        out_raw('\r');
        out_write();
        scr_newline();
        out_col = 0;
        lf_owed = 1;
#else
        out_nl();
#endif
    }
    redir = to;
    if (to != NULL) {
        out_col = column;
        screen_col = 0;
    }
    return n;
}

/* Tastaturpuffer als Eingabe: 13 schliesst die Zeile ab, gelesen wird sie
   wie beim CBM vom Schirm. 1 = fertig, 0 = Rest kommt von der Tastatur;
   *len Zeichen stehen schon in buf. */
static int buffer_line(char *buf, int *len)
{
    int r0, c0, r, c, k;

    scr_where(&r0, &c0);
    while ((k = key_take()) >= 0) {
        if (k == 13) {
            scr_where(&r, &c);
            *len = scr_text(r == r0 ? c0 : 0, buf);
            out_nl();
            return 1;
        }
        out_pchar(k);
    }
    scr_where(&r, &c);
    k = r == r0 ? c0 : 0;
    *len = scr_text(k, buf);
    while (*len < c - k)
        buf[(*len)++] = ' ';
    buf[*len] = 0;
    out_flush();
    return 0;
}

/* Zeile ohne Zeilenende lesen: Laenge, -1 = Dateiende, -2 = zu lang */
int read_line(FILE *fp, char *buf)
{
    int n, c, had;

    if (fp == stdin && is_term && isatty(0) == 1)
        return edit_line(buf);
    had = 0;
    if (fp == stdin && key_count() > 0 && buffer_line(buf, &had))
        return had;
    if (fp == stdin && is_term && !cursor_on) {
        cursor(1);
        out_write();
        fflush(stdout);
    }
#ifdef ON_VMS
    if (fp == stdin)
        lf_owed = 1;            /* RETURN bewegt nur an den Zeilenanfang */
#endif
    if (fgets(buf + had, LINE_SIZE - had, fp) == NULL) {
        buf[0] = 0;
        if (brk_flag)
            clearerr(fp);       /* CTRL/C ist kein Dateiende */
        return -1;
    }
    if (fp == stdin && isatty(0) == 1)
        scr_typed(buf + had);
    n = strlen(buf);
    if (n == LINE_SIZE - 1 && buf[n - 1] != '\n') {
        while ((c = getc(fp)) != EOF && c != '\n')
            ;
        return -2;
    }
    while (n > 0 && (buf[n - 1] == '\n' || buf[n - 1] == '\r'))
        buf[--n] = 0;
    return n;
}

/* Datei oeffnen, fehlenden Dateityp ergaenzen. Beim Lesen sind
   Platzhalter erlaubt, es gilt die erste passende Datei. */
FILE *open_file(char *name, char *mode, char *ext)
{
    static char fn[MAX_STRING * 2];
    char *p, *base;

    if (has_wild(name)) {
        if (mode[0] != 'r' || strlen(name) > MAX_STRING ||
            !dir_first(name, ext, fn))
            return NULL;
        return fopen(fn, mode);
    }

    base = name;
    for (p = name; *p; p++)
        if (*p == ']' || *p == '>' || *p == ':' || *p == '/')
            base = p + 1;
    if (*base == 0 || strlen(name) > MAX_STRING)
        return NULL;
    strcpy(fn, name);
    for (p = base; *p; p++)
        if (*p == '.' || *p == ';')
            break;
    if (*p == 0)
        strcat(fn, ext);
    return fopen(fn, mode);
}
