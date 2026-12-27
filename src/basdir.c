/*
 * BASDIR.C - DIRECTORY, CATALOG, SCRATCH, RENAME, DS und DS$
 *
 * Das Betriebssystem steckt in den Funktionen dir_... und file_...
 */
#include "bas.h"

#define NAME_MAX_LEN 256

static int dir_active = 0;
static char dir_full[NAME_MAX_LEN];     /* voller Name der Fundstelle */

#ifdef ON_VMS

#include <types.h>
#include <stat.h>
#include <descrip.h>
#include <rmsdef.h>
#include <dvidef.h>

extern int lib$find_file();
extern int lib$find_file_end();
extern int lib$getdvi();
extern int lib$delete_file();
extern int lib$rename_file();

static unsigned int dir_ctx = 0;
static char dir_spec[NAME_MAX_LEN];

static char dir_def[16];        /* z. B. *.BAS;0 */

static void set_desc(struct dsc$descriptor_s *d, char *s, int len)
{
    d->dsc$w_length = len;
    d->dsc$b_dtype = DSC$K_DTYPE_T;
    d->dsc$b_class = DSC$K_CLASS_S;
    d->dsc$a_pointer = s;
}

/* ext gilt, wenn der Dateityp fehlt. all = 1: alle Versionen */
static void dir_open(char *pattern, char *ext, int all)
{
    char *p;

    sprintf(dir_def, "*%s;%s", ext, all ? "*" : "0");
    strcpy(dir_spec, pattern);
    for (p = dir_spec; *p; p++)
        if (*p == '?')
            *p = '%';
    dir_ctx = 0;
}

/* Naechste Datei: 1 = gefunden, 0 = Ende, -1 = Fehler.
   dir und name haben NAME_MAX_LEN Byte. */
static int dir_next(char *dir, char *name, long *blocks)
{
    char *full;
    struct dsc$descriptor_s spec, res, def;
    struct stat st;
    int status, n;
    char *p, *base;

    full = dir_full;
    set_desc(&spec, dir_spec, strlen(dir_spec));
    set_desc(&res, full, NAME_MAX_LEN - 1);
    set_desc(&def, dir_def, strlen(dir_def));
    status = lib$find_file(&spec, &res, &dir_ctx, &def, 0, 0, 0);
    if (status == RMS$_NMF || status == RMS$_FNF)
        return 0;
    if (!(status & 1))
        return -1;
    n = NAME_MAX_LEN - 1;
    while (n > 0 && full[n - 1] == ' ')
        n--;
    full[n] = 0;
    *blocks = 0;
    if (stat(full, &st) == 0)
        *blocks = ((long)st.st_size + 511) / 512;
    base = full;
    for (p = full; *p; p++)
        if (*p == ']' || *p == '>')
            base = p + 1;
    strcpy(name, base);
    for (p = name; *p; p++)
        if (*p == ';')
            break;
    *p = 0;
    n = base - full;
    memcpy(dir, full, n);
    dir[n] = 0;
    return 1;
}

static void dir_close(void)
{
    if (dir_ctx != 0)
        (void)lib$find_file_end(&dir_ctx);
    dir_ctx = 0;
}

/* RMS-Status in einen Fehlercode der Floppy wandeln */
static int rms_code(int status)
{
    if (status & 1)
        return 0;
    if (status == RMS$_PRV)
        return 26;
    if (status == RMS$_FLK)
        return 60;
    if (status == RMS$_FEX)
        return 63;
    if (status == RMS$_FNF)
        return 62;
    return 25;
}

/* full ist ein voller Name mit Version. Liefert 0 oder Fehlercode */
static int file_delete(char *full)
{
    struct dsc$descriptor_s d;

    set_desc(&d, full, strlen(full));
    return rms_code(lib$delete_file(&d));
}

static int file_rename(char *from, char *to)
{
    struct dsc$descriptor_s d1, d2;

    set_desc(&d1, from, strlen(from));
    set_desc(&d2, to, strlen(to));
    return rms_code(lib$rename_file(&d1, &d2));
}

/* Freie Bloecke auf dem Datentraeger von dir, -1 = unbekannt */
static long dir_free(char *dir)
{
    struct dsc$descriptor_s dev;
    int item, n;
    unsigned int val;

    if (dir[0] == 0)
        dir = "SYS$DISK:";
    for (n = 0; dir[n] && dir[n] != ':'; n++)
        ;
    if (dir[n] == ':')
        n++;
    set_desc(&dev, dir, n);
    item = DVI$_FREEBLOCKS;
    val = 0;
    if (!(lib$getdvi(&item, 0, &dev, &val) & 1))
        return -1;
    return (long)val;
}

#else   /* Unix, nur fuer die Entwicklung */

#include <dirent.h>
#include <sys/stat.h>
#include <sys/statvfs.h>

static DIR *dir_ptr = NULL;
static char dir_spec[MAX_STRING + 8];

static int wild(char *p, char *s)
{
    for (; *p; p++, s++) {
        if (*p == '*') {
            for (p++; *s; s++)
                if (wild(p, s))
                    return 1;
            return *p == 0;
        }
        if (*s == 0 || (*p != '?' && *p != *s))
            return 0;
    }
    return *s == 0;
}

static void dir_open(char *pattern, char *ext, int all)
{
    (void)all;                  /* hier gibt es keine Versionen */
    strcpy(dir_spec, *pattern ? pattern : "*");
    if (strchr(dir_spec, '.') == NULL)
        strcat(dir_spec, ext);
    dir_ptr = opendir(".");
}

static int dir_next(char *dir, char *name, long *blocks)
{
    struct dirent *e;
    struct stat st;

    if (dir_ptr == NULL)
        return -1;
    strcpy(dir, "./");
    while ((e = readdir(dir_ptr)) != NULL)
        if (e->d_name[0] != '.' && wild(dir_spec, e->d_name)) {
            strcpy(name, e->d_name);
            strcpy(dir_full, name);
            *blocks = 0;
            if (stat(name, &st) == 0)
                *blocks = (st.st_size + 511) / 512;
            return 1;
        }
    return 0;
}

static void dir_close(void)
{
    if (dir_ptr != NULL)
        closedir(dir_ptr);
    dir_ptr = NULL;
}

static int file_delete(char *full)
{
    return remove(full) == 0 ? 0 : 26;
}

static int file_rename(char *from, char *to)
{
    return rename(from, to) == 0 ? 0 : 26;
}

static long dir_free(char *dir)
{
    struct statvfs v;

    if (statvfs(*dir ? dir : ".", &v) != 0)
        return -1;
    return (long)(v.f_bavail * (v.f_frsize / 512));
}

#endif

static void print_entry(char *name, long blocks)
{
    char num[24];
    char *type, *p;
    int n;

    type = "SEQ";
    for (p = name; *p && *p != '.'; p++)
        ;
    if (strcmp(p, ".BAS") == 0) {
        type = "PRG";
        *p = 0;                 /* so passt der Name zu DLOAD */
    } else if (strcmp(p, ".SEQ") == 0) {
        *p = 0;                 /* so passt der Name zu OPEN */
    } else if (strcmp(p, ".REL") == 0) {
        type = "REL";
        *p = 0;
    } else if (strcmp(p, ".DIR") == 0) {
        type = "DIR";
    }
    sprintf(num, "%-5ld", blocks);
    out_str(num);
    out_char('"');
    out_str(name);
    out_char('"');
    for (n = strlen(name); n < 17; n++)
        out_char(' ');
    out_str(type);
    out_nl();
}

static char dir_now[NAME_MAX_LEN]; /* Verzeichnis der letzten Datei */

/* Alle Dateien zu einem Muster; ext gilt, wenn der Dateityp fehlt */
static void list_pass(char *pattern, char *ext)
{
    static char last[NAME_MAX_LEN], name[NAME_MAX_LEN];
    long blocks;
    int r;

    strcpy(last, dir_now);
    if (dir_active)             /* nach einem Abbruch aufraeumen */
        dir_close();
    dir_open(pattern, ext, 0);
    dir_active = 1;
    while ((r = dir_next(dir_now, name, &blocks)) == 1 && !brk_flag) {
        if (strcmp(dir_now, last) != 0) {
            strcpy(last, dir_now);
            out_str("0 ");
            out_pchar(18);
            out_char('"');
            out_str(dir_now);
            out_char('"');
            out_pchar(146);
            out_nl();
        }
        print_entry(name, blocks);
    }
    dir_close();
    dir_active = 0;
    if (r < 0)
        error(E_NOFILE);
}

/* Nennt das Muster einen Dateityp? Punkte im Verzeichnis zaehlen nicht */
static int has_type(char *pattern)
{
    int typed;

    typed = 0;
    for (; *pattern; pattern++) {
        if (*pattern == '.')
            typed = 1;
        if (*pattern == ']' || *pattern == '>' || *pattern == '/')
            typed = 0;
    }
    return typed;
}

/* Verzeichnis im CBM-Format ausgeben. Ohne Dateityp im Muster kommen
   erst die Programme (.BAS), dann die Datendateien (.SEQ, .REL). */
void list_directory(char *pattern)
{
    char num[24];
    long avail;

    ds_set(0, 0);
    dir_now[0] = 0;
    list_pass(pattern, ".BAS");
    if (!has_type(pattern) && !brk_flag)
        list_pass(pattern, ".SEQ");
    if (!has_type(pattern) && !brk_flag)
        list_pass(pattern, ".REL");
    if (brk_flag)
        return;
    avail = dir_free(dir_now);
    if (avail >= 0) {
        sprintf(num, "%ld", avail);
        out_str(num);
        out_str(" BLOCKS FREE.");
        out_nl();
    }
}

/* ---- DS und DS$: Ergebnis des letzten Diskettenbefehls ---- */

int ds_code = 0;
static int ds_track = 0;
static char ds_text[56] = "";   /* Meldung von Geraet 7 */

void ds_set(int code, int track)
{
    ds_text[0] = 0;
    ds_code = code;
    ds_track = track % 100;
}

/* 74 mit eigenem Text. Kommas trennen in DS$ die Felder. */
void ds_say(char *text)
{
    int i, c;

    ds_set(74, 0);
    ds_text[0] = ' ';
    for (i = 1; i < (int)sizeof(ds_text) - 1 && *text; i++) {
        c = *text++;
        ds_text[i] = (char)(IS_LOWER(c) ? c - 'a' + 'A' :
                            c == ',' ? ' ' : c);
    }
    ds_text[i] = 0;
}

void ds_message(char *buf)
{
    char *t;

    if (ds_text[0]) {
        sprintf(buf, "%02d,%s,%02d,00", ds_code, ds_text, ds_track);
        return;
    }
    switch (ds_code) {
    case 0:  t = " OK"; break;
    case 1:  t = " FILES SCRATCHED"; break;
    case 25: t = " WRITE ERROR"; break;
    case 26: t = " WRITE PROTECT ON"; break;
    case 33: t = " SYNTAX ERROR"; break;
    case 31: t = " SYNTAX ERROR"; break;
    case 50: t = " RECORD NOT PRESENT"; break;
    case 51: t = " OVERFLOW IN RECORD"; break;
    case 52: t = " FILE TOO LARGE"; break;
    case 70: t = " NO CHANNEL"; break;
    case 73: t = " CBM DOS V2.5 VMS"; break;
    case 74: t = " DRIVE NOT READY"; break;
    case 60: t = " WRITE FILE OPEN"; break;
    case 62: t = " FILE NOT FOUND"; break;
    case 63: t = " FILE EXISTS"; break;
    case 64: t = " FILE TYPE MISMATCH"; break;
    default: t = " DISK ERROR"; break;
    }
    sprintf(buf, "%02d,%s,%02d,00", ds_code, t, ds_track);
}

/* ---- SCRATCH und RENAME ---- */

typedef struct found_s {
    struct found_s *next;
    char full[1];
} FOUND;

static FOUND *found = NULL;
static int found_count = 0;

static void drop_found(void)
{
    FOUND *f;

    while ((f = found) != NULL) {
        found = f->next;
        free((char *)f);
    }
    found_count = 0;
}

/* Fundstellen an die Liste haengen. Liefert die Anzahl, -1 = Fehler */
static int collect(char *pattern, char *ext, int all)
{
    static char name[NAME_MAX_LEN];
    FOUND **pp, *f;
    char *p;
    long blocks;
    int n, r;

    for (pp = &found; *pp; pp = &(*pp)->next)
        ;
    if (dir_active)
        dir_close();
    dir_open(pattern, ext, all);
    dir_active = 1;
    n = 0;
    while ((r = dir_next(dir_now, name, &blocks)) == 1) {
        for (p = name; *p && *p != '.'; p++)
            ;
        if (strcmp(p, ".DIR") == 0)
            continue;           /* Verzeichnisse nie anfassen */
        f = (FOUND *)malloc(sizeof(FOUND) + strlen(dir_full));
        if (f == NULL)
            error(E_MEMORY);
        strcpy(f->full, dir_full);
        f->next = NULL;
        *pp = f;
        pp = &f->next;
        n++;
    }
    dir_close();
    dir_active = 0;
    found_count += n;
    return r < 0 ? -1 : n;
}

/* Dateien zu pattern sammeln, all = 1: alle Versionen. Ohne Dateityp
   kommen .BAS, .SEQ und .REL in Frage; passt mehr als einer, bleibt
   unklar, was gemeint ist: Fehler 64. */
static int find_files(char *pattern, int all)
{
    static char *types[] = { ".BAS", ".SEQ", ".REL" };
    int i, n, kinds;

    drop_found();
    kinds = 0;
    for (i = 0; i < (has_type(pattern) ? 1 : 3); i++) {
        n = collect(pattern, types[i], all);
        if (n < 0)
            return 33;
        if (n > 0)
            kinds++;
    }
    if (kinds > 1)
        return 64;
    return found_count == 0 ? 62 : 0;
}

/* Anfang des Dateinamens hinter dem Verzeichnis */
static char *base_name(char *full)
{
    char *p, *base;

    base = full;
    for (p = full; *p; p++)
        if (*p == ']' || *p == '>' || *p == ':' || *p == '/')
            base = p + 1;
    return base;
}

/* Rueckfrage im Direktmodus, in Programmen immer 1 */
int you_sure(void)
{
    static char answer[LINE_SIZE];
    int n;

    if (cur != NULL)
        return 1;
    out_str("ARE YOU SURE? ");
    out_flush();
    n = read_line(stdin, answer);
    out_home();
    return n > 0 && !brk_flag && (answer[0] == 'Y' || answer[0] == 'y');
}

/* Alle Versionen der passenden Dateien loeschen. Im Direktmodus vorher
   zeigen, was wegfaellt, und fragen. */
void scratch_files(char *pattern)
{
    FOUND *f;
    int code, r, n;

    code = find_files(pattern, 1);
    if (code != 0) {
        /* wie beim CBM: nichts gefunden ist kein Fehler */
        ds_set(code == 62 ? 1 : code, 0);
        drop_found();
        return;
    }
    if (cur == NULL) {
        for (f = found; f; f = f->next) {
            out_str(base_name(f->full));
            out_nl();
        }
        if (!you_sure()) {
            ds_set(0, 0);
            drop_found();
            return;
        }
    }
    n = 0;
    for (f = found; f; f = f->next) {
        r = file_delete(f->full);
        if (r == 0)
            n++;
        else
            code = r;
    }
    if (code != 0)
        ds_set(code, n);
    else
        ds_set(1, n);
    drop_found();
}

int has_wild(char *s)
{
    for (; *s; s++)
        if (*s == '*' || *s == '?' || *s == '%' || *s == ';')
            return 1;
    return 0;
}

/* Hat name den Dateityp ext? */
int has_ext(char *name, char *ext)
{
    char *p;

    for (p = base_name(name); *p && *p != '.'; p++)
        ;
    for (; *ext; p++, ext++)
        if (*p != *ext && !(IS_LOWER(*p) && *p - 'a' + 'A' == *ext))
            return 0;
    return *p == 0 || *p == ';';
}

/* "@0:NAME": Ueberschreiben und Laufwerk ueberlesen */
char *clean_name(char *s)
{
    if (*s == '@')
        s++;
    if (*s == ':')
        s++;
    else if (IS_DIGIT(s[0]) && s[1] == ':')
        s += 2;
    return s;
}

/* Erste Datei zum Muster; full hat NAME_MAX_LEN Byte. 0 = keine */
int dir_first(char *pattern, char *ext, char *full)
{
    int n;

    drop_found();
    n = collect(pattern, ext, 0);
    if (n > 0)
        strcpy(full, found->full);
    drop_found();
    return n > 0;
}

static char target[NAME_MAX_LEN * 3];

/* Zielnamen ohne Version nach target; fehlender Typ und fehlendes
   Verzeichnis kommen von full. Liefert 0 oder den Fehlercode; 63, wenn es
   die Datei schon gibt. Die Liste found bleibt erhalten. */
static int make_target(char *full, char *to)
{
    FOUND *list;
    char *p;
    int n, count;

    target[0] = 0;
    if (base_name(to) == to) {
        n = base_name(full) - full;
        memcpy(target, full, n);
        target[n] = 0;
    }
    strcat(target, to);
    if (!has_type(to)) {
        for (p = base_name(full); *p && *p != '.'; p++)
            ;
        n = strlen(target);
        while (*p && *p != ';')
            target[n++] = *p++;
        target[n] = 0;
    }
    if (strlen(target) > NAME_MAX_LEN - 8)
        return 33;
    list = found;
    count = found_count;
    found = NULL;
    n = collect(target, ".", 0);
    drop_found();
    found = list;
    found_count = count;
    return n < 0 ? 33 : n > 0 ? 63 : 0;
}

/* Alle Versionen umbenennen */
void rename_file(char *from, char *to)
{
    static char full[NAME_MAX_LEN * 3];
    FOUND *f;
    char *p;
    int code;

    if (has_wild(from) || has_wild(to)) {
        ds_set(33, 0);
        return;
    }
    code = find_files(from, 1);
    if (code == 0)
        code = make_target(found->full, to);
    for (f = found; f && code == 0; f = f->next) {
        strcpy(full, target);
        for (p = f->full; *p && *p != ';'; p++)
            ;
        strcat(full, p);        /* Versionsnummer behalten */
        code = file_rename(f->full, full);
    }
    ds_set(code, 0);
    drop_found();
}

/* Inhalt von full an out haengen. 0 oder Fehlercode */
static int append_data(char *full, FILE *out)
{
    FILE *in;
    int c, bad;

    in = fopen(full, "r");
    if (in == NULL)
        return 26;
    while ((c = getc(in)) != EOF)
        putc(c, out);
    bad = ferror(in) || ferror(out);
    fclose(in);
    return bad ? 25 : 0;
}

/* Programmdateien von VMS sind keine Textdateien und gingen beim
   Kopieren ueber C kaputt */
static int is_binary(char *full)
{
    return has_ext(full, ".EXE") || has_ext(full, ".OBJ") ||
           has_ext(full, ".OLB");
}

void copy_file(char *from, char *to)
{
    FILE *out;
    int code;

    if (has_wild(from) || has_wild(to)) {
        ds_set(33, 0);
        return;
    }
    code = find_files(from, 0);
    if (code == 0 && is_binary(found->full))
        code = 64;
    if (code == 0)
        code = make_target(found->full, to);
    if (code == 0) {
        out = fopen(target, "w");
        if (out == NULL) {
            code = 26;
        } else {
            code = append_data(found->full, out);
            if (fclose(out) != 0)
                code = 25;
        }
    }
    ds_set(code, 0);
    drop_found();
}

/* CONCAT "A" TO "B": A ans Ende von B haengen */
void concat_file(char *from, char *to)
{
    static char dest[NAME_MAX_LEN];
    FILE *out;
    int code;

    if (has_wild(from) || has_wild(to)) {
        ds_set(33, 0);
        return;
    }
    code = find_files(to, 0);
    if (code == 0) {
        strcpy(dest, found->full);
        code = find_files(from, 0);
    }
    if (code == 0 && (is_binary(dest) || is_binary(found->full) ||
                      has_ext(dest, ".REL") || has_ext(found->full, ".REL")))
        code = 64;
    if (code == 0 && strcmp(dest, found->full) == 0)
        code = 33;
    if (code == 0) {
        out = fopen(dest, "a");
        if (out == NULL) {
            code = 26;
        } else {
            code = append_data(found->full, out);
            if (fclose(out) != 0)
                code = 25;
        }
    }
    ds_set(code, 0);
    drop_found();
}

/* ---- Befehlskanal: PRINT#15,"S0:NAME" ---- */

/* Bis zum Trennzeichen sep abschneiden, liefert den Rest oder NULL */
static char *cut(char *s, int sep)
{
    for (; *s; s++)
        if (*s == sep) {
            *s = 0;
            return s + 1;
        }
    return NULL;
}

/* s hat len Zeichen und dahinter ein Nullbyte; der P-Befehl darf auch
   innen Nullbytes enthalten */
void ds_command(char *s, int len)
{
    char *arg, *old, *next;
    int c;

    while (*s == ' ')
        s++, len--;
    c = *s;
    if (IS_LOWER(c))
        c = c - 'a' + 'A';
    if (c == 'P') {             /* P, Kanal, Satz low, Satz high, Byte */
        if (len < 3)
            ds_set(31, 0);
        else
            file_position(s[1] & 0xFF, (long)(s[2] & 0xFF) +
                          (len > 3 ? 256L * (s[3] & 0xFF) : 0L),
                          len > 4 ? (s[4] & 0xFF) : 1);
        return;
    }
    if (c == 'I' || c == 'V' || c == 0) {
        ds_set(0, 0);
        return;
    }
    if (c == 'U' && (s[1] == 'I' || s[1] == 'J' || s[1] == ':')) {
        ds_set(73, 0);
        return;
    }
    if (c == 'N' || c == 'D') { /* formatieren, duplizieren: nie */
        ds_set(26, 0);
        return;
    }
    arg = cut(s, ':');          /* S0:, SCRATCH0:, S: */
    if (arg == NULL || *arg == 0 || (c != 'S' && c != 'R' && c != 'C')) {
        ds_set(31, 0);
        return;
    }
    if (c == 'S') {
        int code, n;

        n = 0;
        code = 1;
        while (arg != NULL && code == 1) {
            next = cut(arg, ',');
            arg = clean_name(arg);
            if (*arg == 0) {
                code = 33;
                break;
            }
            scratch_files(arg);
            code = ds_code;
            n += ds_track;
            arg = next;
        }
        ds_set(code, n);
        return;
    }
    old = cut(arg, '=');
    if (old == NULL || *old == 0 || *arg == 0) {
        ds_set(31, 0);
        return;
    }
    if (c == 'R') {
        rename_file(clean_name(old), arg);
        return;
    }
    next = cut(old, ',');
    copy_file(clean_name(old), arg);
    while (next != NULL && ds_code == 0) {
        old = next;
        next = cut(old, ',');
        concat_file(clean_name(old), arg);
    }
}
