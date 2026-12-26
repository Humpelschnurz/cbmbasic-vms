/*
 * BASFILE.C - logische Dateien: OPEN, CLOSE, DOPEN, INPUT#, GET#, PRINT#,
 *             CMD, RECORD, Befehlskanal 15 und ST
 *
 * Geraete: 0 Tastatur, 3 Bildschirm, 4 und 5 Drucker, 7 ein anderes
 * BASIC-Programm (BASNET.C), 1, 2 und 8 bis 15 Dateien. Das CR des CBM am
 * Satzende ist in der Datei ein Zeilenende.
 *
 * Fehler der Floppy (Geraet ab 8) stehen wie beim Original nur in DS und
 * DS$; die Datei gilt als offen, liefert aber nichts (K_DEAD).
 *
 * Relative Dateien (.REL): 16 Byte Kopf "CBMREL nnn     \n" mit der
 * Satzlaenge, dahinter die Saetze, mit Nullbytes aufgefuellt.
 */
#include "bas.h"

#define MAX_FILES 10            /* wie beim CBM */
#define REL_HEAD  16
#define MAX_REC   254

#define K_KEY     1
#define K_SCREEN  2
#define K_IN      3
#define K_OUT     4
#define K_REL     5
#define K_CMDCH   6             /* Befehlskanal */
#define K_DEAD    7
#define K_NET     8

#define ST_NOWRITE 1           /* ST wie am IEEE-Bus */
#define ST_NOREAD  2
#define ST_GONE    (-128)

typedef struct {
    int lf;                     /* logische Dateinummer, 0 = frei */
    int kind;
    int dev;
    int sa;
    int col;                    /* Spalte fuer Komma und TAB( */
    FILE *fp;
    NET *net;
    int reclen;                 /* ab hier nur relative Dateien */
    long recs;                  /* vorhandene Saetze */
    long rec;                   /* laufender Satz ab 1 */
    int pos;                    /* Position im Satz ab 0 */
    long bufrec;                /* Satz in buf, 0 = keiner */
    int last;                   /* letztes belegtes Byte in buf */
    UCH buf[MAX_REC];
} FREC;

static FREC files[MAX_FILES];
static FREC *out_rec = NULL;    /* laufendes PRINT# */
static FREC *cmd_rec = NULL;    /* CMD lenkt PRINT und LIST hierher */

static UCH capture[LINE_SIZE];  /* PRINT# an .REL, 15 und Netz */

static char msg[80];            /* Meldung auf dem Befehlskanal */
static int msg_pos = 0;         /* 0 = noch nicht abgeholt */

int io_status = 0;              /* ST: 64 = Ende, 66 = dahinter gelesen */

static FREC *find_file(int lf)
{
    int i;

    for (i = 0; i < MAX_FILES; i++)
        if (files[i].lf == lf)
            return &files[i];
    return NULL;
}

static FREC *need_file(int lf)
{
    FREC *f;

    f = (lf == 0) ? NULL : find_file(lf);
    if (f == NULL)
        error(E_NOTOPEN);
    return f;
}

/* ---- CMD ---- */

static void cmd_end(void)
{
    if (cmd_rec != NULL && cmd_rec->kind != K_SCREEN)
        cmd_rec->col = out_redirect((FILE *)NULL, 0);
    cmd_rec = NULL;
}

void file_cmd(int lf)
{
    FREC *f;

    cmd_end();
    f = need_file(lf);
    if (f->kind != K_SCREEN && f->kind != K_OUT)
        error(E_NOTOUTPUT);
    cmd_rec = f;
    if (f->kind == K_OUT)
        (void)out_redirect(f->fp, f->col);
}

/* ---- Schliessen ---- */

static int close_rec(FREC *f)
{
    int bad;

    if (f == cmd_rec)
        cmd_end();
    bad = 0;
    f->lf = 0;
    if (f->net != NULL) {
        net_close(f->net);
        f->net = NULL;
    }
    if (f->fp != NULL) {
        bad = ferror(f->fp);
        if (fclose(f->fp) != 0)
            bad = 1;
        f->fp = NULL;
    }
    return bad && (f->kind == K_OUT || f->kind == K_REL);
}

void file_close(int lf)
{
    FREC *f;

    f = (lf == 0) ? NULL : find_file(lf);
    if (f == NULL || !close_rec(f))
        return;
    if (f->dev < 8)
        error(E_WRITE);
    ds_set(25, 0);
}

/* DCLOSE ohne Nummer: alle Dateien auf der Floppy */
void file_close_disk(void)
{
    int i;

    for (i = 0; i < MAX_FILES; i++)
        if (files[i].lf != 0 && files[i].dev >= 8)
            if (close_rec(&files[i]))
                ds_set(25, 0);
}

void file_close_all(void)
{
    int i;

    for (i = 0; i < MAX_FILES; i++)
        if (files[i].lf != 0)
            (void)close_rec(&files[i]);
    io_status = 0;
}

/* ---- Oeffnen ---- */

static FREC *new_file(int lf, int dev, int sa)
{
    FREC *f;

    if (lf == 0)
        error(E_NOTINPUT);
    if (find_file(lf) != NULL)
        error(E_FILEOPEN);
    f = find_file(0);
    if (f == NULL)
        error(E_MANYFILES);
    io_status = 0;
    f->fp = NULL;
    f->net = NULL;
    f->col = 0;
    f->dev = dev;
    f->sa = sa;
    f->kind = K_DEAD;
    return f;
}

/* Kopf einer relativen Datei pruefen. want = gewuenschte Satzlaenge oder
   0. Liefert 0 oder den Fehlercode. */
static int rel_open(FREC *f, int want)
{
    char head[REL_HEAD + 1];
    int len;

    if (fread(head, 1, REL_HEAD, f->fp) != REL_HEAD)
        return 64;
    head[REL_HEAD] = 0;
    if (strncmp(head, "CBMREL ", 7) != 0)
        return 64;
    len = atoi(head + 7);
    if (len < 1 || len > MAX_REC)
        return 64;
    if (want != 0 && want != len)
        return 50;
    f->kind = K_REL;
    f->reclen = len;
    fseek(f->fp, 0L, 2);
    f->recs = (ftell(f->fp) - REL_HEAD) / len;
    f->rec = 1;
    f->pos = 0;
    f->bufrec = 0;
    return 0;
}

/* Datei auf der Floppy oeffnen. mode = 'R', 'W', 'A'; type = 'S', 'P',
   'U' oder 0; reclen > 0 = relative Datei. Ergebnis steht in DS. */
static void open_disk(FREC *f, char *name, int mode, int type, int reclen)
{
    char *ext;
    int code;

    ext = (type == 'P') ? ".BAS" : ".SEQ";
    code = 0;
    if (reclen > 0) {
        if (reclen > MAX_REC) {
            ds_set(51, 0);
            return;
        }
        f->fp = open_file(name, "r+", ".REL");
        if (f->fp == NULL) {
            f->fp = open_file(name, "w+", ".REL");
            if (f->fp == NULL) {
                ds_set(26, 0);
                return;
            }
            fprintf(f->fp, "CBMREL %03d     \n", reclen);
            fseek(f->fp, 0L, 0);
        }
        code = rel_open(f, reclen);
    } else if (mode == 'W') {
        f->fp = open_file(name, "w", ext);
        f->kind = K_OUT;
        if (f->fp == NULL)
            code = has_wild(name) ? 33 : 26;
    } else if (mode == 'A') {
        f->fp = open_file(name, "r", ext);
        if (f->fp == NULL) {
            code = 62;
        } else {
            fclose(f->fp);
            f->fp = open_file(name, "a", ext);
            f->kind = K_OUT;
            if (f->fp == NULL)
                code = 26;
        }
    } else {
        if (!has_ext(name, ".REL")) {
            f->fp = open_file(name, "r", ext);
            f->kind = K_IN;
        }
        if (f->fp == NULL && type == 0) {
            f->fp = open_file(name, "r+", ".REL");
            if (f->fp != NULL)
                code = rel_open(f, 0);
        }
        if (f->fp == NULL && type == 0)
            f->fp = open_file(name, "r", ".BAS");
        if (f->fp == NULL)
            code = 62;
    }
    if (code != 0) {
        if (f->fp != NULL)
            fclose(f->fp);
        f->fp = NULL;
        f->kind = K_DEAD;
    }
    ds_set(code, 0);
}

/* Zusaetze ",S,W" oder ",L,"+CHR$(n) vom Namen trennen */
static void split_name(char *s, int *mode, int *type, int *reclen)
{
    char *p;
    int c, dir;

    dir = 0;
    for (p = s; *p && (dir || *p != ','); p++) {
        if (*p == '[')
            dir = 1;
        if (*p == ']')
            dir = 0;
    }
    *mode = 0;
    *type = 0;
    *reclen = 0;
    while (*p == ',') {
        *p++ = 0;
        while (*p == ' ')
            p++;
        c = *p;
        if (IS_LOWER(c))
            c = c - 'a' + 'A';
        if (c == 'R' || c == 'W' || c == 'A')
            *mode = c;
        else if (c == 'S' || c == 'P' || c == 'U')
            *type = c;
        while (*p && *p != ',')
            p++;
        if (c == 'L' && *p == ',') {
            *reclen = p[1] & 0xFF;
            return;
        }
    }
}

void file_open(int lf, int dev, int sa, char *spec)
{
    FREC *f;
    char *name;
    int mode, type, reclen;

    f = new_file(lf, dev, sa);
    if (dev == 0 || dev == 3) {
        f->kind = (dev == 0) ? K_KEY : K_SCREEN;
        f->lf = lf;
        return;
    }
    if (dev == 4 || dev == 5) {
        /* Der Drucker ist eine Datei. Unter VMS kann der logische Name
           CBM$PRINTER auf ein Geraet zeigen. */
        name = getenv("CBM$PRINTER");
        if (name != NULL && strlen(name) < MAX_STRING)
            f->fp = fopen(name, "w");
        else
            f->fp = open_file("CBMPRINT", "w", ".LIS");
        if (f->fp == NULL)
            error(E_NODEVICE);
        f->kind = K_OUT;
        f->lf = lf;
        return;
    }
    if (dev == 7) {
        if (*spec == 0)
            error(E_NONAME);
        if (sa > 1)
            error(E_QUANT);
        out_fresh();            /* das Verbinden kann dauern */
        f->net = net_open(spec, sa == 0);
        if (f->net != NULL) {
            f->kind = K_NET;
            ds_set(0, 0);
        } else {
            ds_say(net_reason());
            io_status = ST_GONE;
        }
        f->lf = lf;
        return;
    }
    if (dev > 15 || dev == 6)
        error(E_NODEVICE);
    if (dev >= 8 && sa == 15) {
        f->kind = K_CMDCH;
        f->lf = lf;
        msg_pos = 0;
        if (*spec)
            ds_command(spec, (int)strlen(spec));
        return;
    }
    name = clean_name(spec);
    split_name(name, &mode, &type, &reclen);
    if (*name == 0)
        error(E_NONAME);
    if (mode == 0)
        mode = (sa == 1 || (dev < 3 && sa == 2)) ? 'W' : 'R';
    open_disk(f, name, mode, type, reclen);
    if (dev < 8 && f->kind == K_DEAD)
        error(mode == 'R' ? E_NOFILE : E_WRITE);
    f->lf = lf;
}

/* DOPEN# und APPEND#: mode = 'R', 'W' oder 'A' */
void file_dopen(int lf, char *name, int mode, int reclen)
{
    FREC *f;

    f = new_file(lf, 8, 2 + (lf & 7));
    open_disk(f, name, mode, 0, reclen);
    f->lf = lf;
}

/* ---- relative Dateien ---- */

static void rel_position(FREC *f, long rec, int byte)
{
    if (byte < 1)
        byte = 1;
    f->rec = rec < 1 ? 1 : rec;
    f->pos = byte - 1;
    if (byte > f->reclen) {
        f->pos = 0;
        ds_set(51, 0);
    } else {
        ds_set(f->rec > f->recs ? 50 : 0, 0);
    }
}

void file_record(int lf, long rec, int byte)
{
    FREC *f;

    f = need_file(lf);
    if (f->kind != K_REL) {
        ds_set(f->kind == K_DEAD ? 70 : 64, 0);
        return;
    }
    rel_position(f, rec, byte);
}

/* "P"-Befehl: die Datei steht ueber ihre Sekundaeradresse fest */
void file_position(int sa, long rec, int byte)
{
    int i;

    for (i = 0; i < MAX_FILES; i++)
        if (files[i].lf != 0 && files[i].kind == K_REL &&
            (files[i].sa & 15) == (sa & 15)) {
            rel_position(&files[i], rec, byte);
            return;
        }
    ds_set(70, 0);
}

static void rel_seek(FREC *f, long rec)
{
    fseek(f->fp, REL_HEAD + (rec - 1) * f->reclen, 0);
}

/* Laufenden Satz in buf holen, 0 = nicht vorhanden */
static int rel_load(FREC *f)
{
    if (f->rec > f->recs)
        return 0;
    if (f->bufrec != f->rec) {
        rel_seek(f, f->rec);
        if (fread((char *)f->buf, 1, f->reclen, f->fp) !=
            (unsigned)f->reclen)
            return 0;
        f->bufrec = f->rec;
        f->last = f->reclen - 1;
        while (f->last > 0 && f->buf[f->last] == 0)
            f->last--;
    }
    return 1;
}

static void rel_write(FREC *f, UCH *data, int len)
{
    static UCH empty[MAX_REC];
    int code;

    code = 0;
    if (f->rec > f->recs) {     /* leere Saetze: CHR$(255) am Anfang */
        empty[0] = 255;
        rel_seek(f, f->recs + 1);
        while (f->recs < f->rec) {
            if (fwrite((char *)empty, 1, f->reclen, f->fp) !=
                (unsigned)f->reclen) {
                ds_set(52, 0);
                return;
            }
            f->recs++;
        }
    }
    if (!rel_load(f)) {
        ds_set(25, 0);
        return;
    }
    if (len > f->reclen - f->pos) {
        len = f->reclen - f->pos;
        code = 51;
    }
    memcpy((char *)f->buf + f->pos, (char *)data, len);
    memset((char *)f->buf + f->pos + len, 0, f->reclen - f->pos - len);
    rel_seek(f, f->rec);
    if (fwrite((char *)f->buf, 1, f->reclen, f->fp) !=
        (unsigned)f->reclen ||
        fflush(f->fp) != 0)
        code = 25;
    f->bufrec = 0;
    f->rec++;
    f->pos = 0;
    ds_set(code, 0);
}

static int rel_char(FREC *f)
{
    int c;

    if (!rel_load(f)) {
        ds_set(50, 0);
        io_status = 66;
        return -1;
    }
    c = f->buf[f->pos];
    if (f->pos >= f->last) {    /* Satzende */
        io_status = 64;
        f->rec++;
        f->pos = 0;
    } else {
        f->pos++;
    }
    return c;
}

/* ---- Verbindung zu einem anderen Programm ---- */

/* Alles abschicken; wartet, bis jemand da ist und Platz hat */
static void net_write(FREC *f, UCH *data, int len)
{
    int k;

    while (len > 0) {
        net_arm();
        net_poll(f->net);
        if (net_state(f->net) == NET_GONE) {
            io_status = ST_GONE;
            return;
        }
        k = net_put(f->net, data, len);
        data += k;
        len -= k;
        if (k > 0)
            continue;
        if (brk_flag)
            return;
        out_tick();
        net_tick();
        net_pause(net_state(f->net) == NET_WAIT ? 100 : 20);
    }
}

/* Ein Zeichen, ohne zu warten */
static int net_char(FREC *f)
{
    int c;

    net_poll(f->net);
    if (net_count(f->net) > 0) {
        c = net_look(f->net, 0);
        net_drop(f->net, 1);
        return c;
    }
    switch (net_state(f->net)) {
    case NET_GONE: io_status = ST_GONE; break;
    case NET_LINK: io_status = ST_NOREAD; break;
    default:       io_status = ST_NOREAD | ST_NOWRITE; break;
    }
    return -1;
}

/* Bis zum CR lesen und darauf warten. Bei CTRL/C bleibt der Anfang der
   Zeile liegen, CONT liest sie noch einmal. */
static void net_line(FREC *f, char *buf)
{
    int i, n;

    out_fresh();
    i = 0;
    for (;;) {
        net_arm();
        net_poll(f->net);
        n = net_count(f->net);
        while (i < n && net_look(f->net, i) != 13)
            i++;
        if (i >= LINE_SIZE) {
            net_drop(f->net, i);
            error(E_STRLONG);
        }
        if (i < n || net_state(f->net) == NET_GONE)
            break;
        if (brk_flag) {
            buf[0] = 0;
            return;
        }
        out_tick();
        net_tick();
        net_pause(100);
    }
    for (n = 0; n < i; n++)
        buf[n] = (char)net_look(f->net, n);
    buf[i] = 0;
    if (i < net_count(f->net))
        net_drop(f->net, i + 1);
    else {
        net_drop(f->net, i);
        io_status = i > 0 ? 64 : ST_GONE;
    }
}

/* ---- Ausgabe: zwischen file_out und file_out_end geht PRINT in die
   Datei. Wie beim Original endet damit auch ein CMD. ---- */

void file_out(int lf)
{
    FREC *f;

    cmd_end();
    f = need_file(lf);
    if (f->kind == K_KEY || f->kind == K_IN)
        error(E_NOTOUTPUT);
    io_status = 0;
    if (f->kind == K_SCREEN)
        return;
    out_rec = f;
    if (f->kind == K_OUT)
        (void)out_redirect(f->fp, f->col);
    else
        out_capture(capture, LINE_SIZE - 1);
}

void file_out_end(void)
{
    FREC *f;
    int len;

    f = out_rec;
    out_rec = NULL;
    if (f == NULL)
        return;
    if (f->kind == K_OUT) {
        f->col = out_redirect((FILE *)NULL, 0);
        return;
    }
    len = out_capture((UCH *)NULL, 0);
    if (f->kind == K_NET) {
        net_write(f, capture, len);
    } else if (f->kind == K_DEAD && f->dev == 7) {
        io_status = ST_GONE;
    } else if (f->kind == K_REL) {
        rel_write(f, capture, len);
    } else if (f->kind == K_CMDCH) {
        if (len > 0 && capture[len - 1] == 13)
            len--;
        capture[len] = 0;
        msg_pos = 0;
        ds_command((char *)capture, len);
    }
}

/* Nach einem Fehler: alles zurueck auf den Schirm, nichts ausfuehren */
void file_out_abort(void)
{
    if (out_rec != NULL) {
        if (out_rec->kind == K_OUT)
            out_rec->col = out_redirect((FILE *)NULL, 0);
        else
            (void)out_capture((UCH *)NULL, 0);
    }
    out_rec = NULL;
    cmd_end();
}

/* ---- Eingabe ---- */

static FREC *input_file(int lf)
{
    FREC *f;

    cmd_end();
    f = need_file(lf);
    if (f->kind == K_SCREEN || f->kind == K_OUT)
        error(E_NOTINPUT);
    io_status = 0;
    return f;
}

/* Meldung der Floppy; wer sie ganz abholt, setzt sie auf OK zurueck */
static int msg_char(void)
{
    if (msg_pos == 0)
        ds_message(msg);
    if (msg[msg_pos] != 0)
        return msg[msg_pos++] & 0xFF;
    msg_pos = 0;
    ds_set(0, 0);
    io_status = 64;
    return 13;
}

/* Ein Zeichen lesen, -1 = keines */
int file_char(int lf)
{
    FREC *f;
    int c, next;

    f = input_file(lf);
    switch (f->kind) {
    case K_KEY:
        out_get();
        c = get_key();
        if (c == -2)
            io_status = 66;
        return c < 0 ? -1 : c;
    case K_REL:
        return rel_char(f);
    case K_CMDCH:
        return msg_char();
    case K_NET:
        return net_char(f);
    case K_DEAD:
        io_status = f->dev == 7 ? ST_GONE : 66;
        return -1;
    }
    c = getc(f->fp);
    if (c == EOF) {
        io_status = 66;
        return -1;
    }
    next = getc(f->fp);
    if (next == EOF)
        io_status = 64;
    else
        ungetc(next, f->fp);
    return c == '\n' ? 13 : c;
}

/* Einen Satz lesen, buf hat LINE_SIZE Byte */
void file_line(int lf, char *buf)
{
    FREC *f;
    int n, c;

    f = input_file(lf);
    if (f->kind == K_KEY) {
        out_flush();
        n = read_line(stdin, buf);
        out_home();
        if (n == -2)
            error(E_STRLONG);
        if (n == -1)
            io_status = 66;
        return;
    }
    if (f->kind == K_NET) {
        net_line(f, buf);
        return;
    }
    n = 0;
    for (;;) {
        c = file_char(lf);
        if (c < 0 || c == 13)
            break;
        if (n >= LINE_SIZE - 1)
            error(E_STRLONG);
        buf[n++] = (char)c;
        if (io_status != 0)
            break;
    }
    buf[n] = 0;
}
