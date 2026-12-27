/*
 * BASNET.C - Geraet 7: Verbindung zwischen zwei BASIC-Programmen
 *
 * Auf einem Knoten hat jede Seite eine temporaere Mailbox und schreibt in
 * die der anderen, das braucht nur TMPMBX. Wer unter einem Namen wartet,
 * ist an der Nachrichtengroesse seiner Mailbox zu finden, sie haengt vom
 * Namen ab. Unter Unix, fuer Tests, stehen dort Sockets.
 *
 * Auf einem anderen Knoten startet DECnet ueber TASK=CBMNET den dortigen
 * Interpreter als Vermittler (CBMBASIC /NET, siehe net_serve). Er meldet
 * sich vor Ort an und reicht die Nachrichten durch. Das braucht NETMBX.
 *
 * Erstes Zeichen jeder Nachricht:
 *   H Mailbox Name   Anmeldung        J Name   dasselbe an den Vermittler
 *   Y angenommen     N abgelehnt, dahinter evtl. der Grund
 *   D Daten          B Ende: der Absender hat geschlossen
 * Ueber DECnet legt auf, wer das B liest; der Absender wartet darauf, sonst
 * gingen seine letzten Daten verloren.
 */
#include "bas.h"
#ifdef ON_VMS
#include <iodef.h>
#include <descrip.h>
#include <dvidef.h>
#else
#include <sys/types.h>
#endif

#define MSG_MAX   200           /* laengste Nachricht mit Kennzeichen */
#define RING      4096          /* empfangen, noch nicht gelesen */
#define SLOTS     8             /* Nachrichten unterwegs ueber DECnet */
#define JOIN_SIZE 799           /* Nachrichtengroesse beim Anmelden */
#define WAIT_SIZE 800           /* beim Warten: von hier an 900 Werte */
#define MAX_FOUND 8
#define JOIN_MS   10000L        /* so lange auf Antwort warten */
#define CLOSE_MS  5000L
#define SERVE_MS  900000L

#define IOSB volatile unsigned short

struct net_s {
    int used;
    int state;                  /* NET_... */
    int remote;                 /* 1 = ueber DECnet */
    int size;
    char name[NET_NAME + 1];
    char box[24];               /* eigene Mailbox */
    int in, out;                /* Kanaele, 0 = keiner */
    unsigned int peer;          /* Prozess auf der anderen Seite */
    int ending;                 /* 1 = Leseauftrag gescheitert */
    int missing;                /* so oft fehlte die Gegenseite */
    long checked;               /* io_ms der letzten Pruefung */
    char reason[NET_NAME + 30];
    int head, len;
    UCH ring[RING];
    int pending;                /* 1 = Leseauftrag laeuft */
    IOSB iosb[4];
    char buf[MSG_MAX + 1];
    IOSB oiosb[SLOTS][4];
    char obuf[SLOTS][MSG_MAX];
};

static NET *pool[MAX_NETS];
static int active = 0;          /* so viele Eintraege sind belegt */
static char why[80];            /* Grund des letzten Fehlschlags */

/* ---- Betriebssystem ---- */

#ifdef ON_VMS
extern int sys$assign();
extern int sys$cantim();
extern int sys$clref();
extern int sys$crembx();
extern int sys$dassgn();
extern int sys$device_scan();
extern int sys$getdviw();
extern int sys$getmsg();
extern int sys$qio();
extern int sys$qiow();
extern int sys$setimr();
extern int sys$setrwm();
extern int sys$wflor();

#define FLAG_IO   10            /* Ereignisflags */
#define FLAG_TIME 11
#define TIMER_ID  77
#define QUOTA     2000          /* so viele Bytes fasst die Mailbox */

static void set_desc(struct dsc$descriptor_s *d, char *text, int len)
{
    d->dsc$w_length = len;
    d->dsc$b_dtype = DSC$K_DTYPE_T;
    d->dsc$b_class = DSC$K_CLASS_S;
    d->dsc$a_pointer = text;
}

static void vms_reason(int status)
{
    struct dsc$descriptor_s d;
    unsigned short len;

    len = 0;
    set_desc(&d, why, 60);
    (void)sys$getmsg(status, &len, &d, 1, 0);
    why[len] = 0;
}

/* Eine Zahl ueber ein Geraet, -1 = nicht zu haben */
static int device_info(int chan, char *name, int code)
{
    struct { unsigned short len, code; int *buf, *ret; int end; } item;
    struct dsc$descriptor_s dev;
    unsigned short iosb[4];
    int value, status;

    value = 0;
    item.len = 4;
    item.code = code;
    item.buf = &value;
    item.ret = 0;
    item.end = 0;
    if (name != NULL) {
        set_desc(&dev, name, strlen(name));
        status = sys$getdviw(0, 0, &dev, &item, iosb, 0, 0, 0);
    } else {
        status = sys$getdviw(0, chan, 0, &item, iosb, 0, 0, 0);
    }
    return (status & 1) && (iosb[0] & 1) ? value : -1;
}

/* Leseauftrag stellen; fertig ist er, wenn iosb[0] nicht mehr 0 ist */
static void read_start(NET *n)
{
    n->iosb[0] = 0;
    n->pending = (sys$qio(FLAG_IO, n->in, IO$_READVBLK, n->iosb, 0, 0,
                          n->buf, MSG_MAX, 0, 0, 0, 0) & 1);
    if (!n->pending)
        n->ending = 1;
}

/* Laenge der naechsten Nachricht in buf, -1 = keine. Danach read_start */
static int read_done(NET *n, unsigned int *sender)
{
    if (!n->pending || n->iosb[0] == 0)
        return -1;
    n->pending = 0;
    if (!(n->iosb[0] & 1)) {
        n->ending = 1;
        return -1;
    }
    *sender = n->iosb[2] | (unsigned int)n->iosb[3] << 16;
    return n->iosb[1];
}

static int box_create(NET *n)
{
    unsigned short chan;
    int status;

    /* Schutz 0: jeder darf lesen und schreiben */
    status = sys$crembx(0, &chan, n->size, QUOTA, 0, 0, 0);
    if (!(status & 1)) {
        vms_reason(status);
        return 0;
    }
    n->in = chan;
    sprintf(n->box, "%d", device_info(n->in, NULL, DVI$_UNIT));
    read_start(n);
    return 1;
}

/* Kanal zur Mailbox einer anderen Seite, 0 = nicht (mehr) da */
static int box_connect(NET *n, char *box, int size)
{
    struct dsc$descriptor_s dev;
    unsigned short chan;
    char name[32];

    sprintf(name, "_MBA%d:", atoi(box));
    set_desc(&dev, name, strlen(name));
    chan = 0;
    if (!(sys$assign(&dev, &chan, 0, 0) & 1))
        return 0;
    if (device_info(chan, NULL, DVI$_DEVBUFSIZ) != size) {
        (void)sys$dassgn(chan);
        return 0;
    }
    n->out = chan;
    return 1;
}

static int box_write(NET *n, char *data, int len)
{
    unsigned short iosb[4];
    int status;

    /* Eine volle Mailbox darf das Programm nicht anhalten */
    (void)sys$setrwm(1);
    status = sys$qiow(0, n->out, IO$_WRITEVBLK | IO$M_NOW, iosb, 0, 0,
                      data, len, 0, 0, 0, 0);
    (void)sys$setrwm(0);
    return (status & 1) && (iosb[0] & 1);
}

/* Solange wir sie benutzen, bleibt die Mailbox der anderen Seite
   bestehen, aber dann fehlt ihr Besitzer unter den Benutzern */
static int box_gone(NET *n)
{
    return device_info(n->out, NULL, DVI$_REFCNT) < 2;
}

/* Vergeben: das zeigt VMS schon an der Zahl der Benutzer */
static void box_taken(NET *n)
{
    n->checked = io_ms();
}

/* Alle, die mit dieser Nachrichtengroesse noch allein sind */
static int box_list(int size, char list[][24])
{
    static char pattern[] = "*MBA*";
    struct dsc$descriptor_s want, found;
    unsigned int context[2];
    unsigned short len;
    char name[65], *p;
    int k;

    k = 0;
    context[0] = context[1] = 0;
    set_desc(&want, pattern, sizeof(pattern) - 1);
    set_desc(&found, name, 64);
    while (k < MAX_FOUND &&
           (sys$device_scan(&found, &len, &want, 0, context) & 1)) {
        name[len] = 0;
        p = strrchr(name, 'A');
        if (p != NULL && device_info(0, name, DVI$_DEVBUFSIZ) == size &&
            device_info(0, name, DVI$_REFCNT) == 1)
            sprintf(list[k++], "%d", atoi(p + 1));
    }
    return k;
}

static void hang_up(int chan)
{
    (void)sys$dassgn(chan);     /* bricht auch laufende Auftraege ab */
}

/* DECnet: name = Knoten"Benutzer Passwort"::"TASK=..." oder SYS$NET */
static int link_open(NET *n, char *name)
{
    struct dsc$descriptor_s d;
    unsigned short chan;
    int i, status;

    set_desc(&d, name, strlen(name));
    status = sys$assign(&d, &chan, 0, 0);
    if (!(status & 1)) {
        vms_reason(status);
        return 0;
    }
    n->in = n->out = chan;
    for (i = 0; i < SLOTS; i++)
        n->oiosb[i][0] = 1;
    read_start(n);
    return 1;
}

static int link_write(NET *n, char *data, int len)
{
    int i;

    for (i = 0; i < SLOTS; i++)
        if (n->oiosb[i][0] != 0 && !(n->oiosb[i][0] & 1))
            n->ending = 1;      /* eine fruehere ging verloren */
    for (i = 0; i < SLOTS && n->oiosb[i][0] == 0; i++)
        ;
    if (n->ending || i == SLOTS)
        return 0;
    memcpy(n->obuf[i], data, len);
    n->oiosb[i][0] = 0;
    if (sys$qio(FLAG_IO, n->out, IO$_WRITEVBLK, n->oiosb[i], 0, 0,
                n->obuf[i], len, 0, 0, 0, 0) & 1)
        return 1;
    n->oiosb[i][0] = 1;
    n->ending = 1;
    return 0;
}

/* Warten, bis etwas ankommt, hoechstens ms Millisekunden */
void net_pause(int ms)
{
    int delta[2];

    delta[0] = -10000 * ms;
    delta[1] = -1;
    if (sys$setimr(FLAG_TIME, delta, 0, TIMER_ID, 0) & 1)
        (void)sys$wflor(FLAG_IO, 1 << FLAG_IO | 1 << FLAG_TIME);
    (void)sys$cantim(TIMER_ID, 0);
}

/* Vor dem Nachsehen aufrufen: was danach ankommt, beendet net_pause */
void net_arm(void)
{
    (void)sys$clref(FLAG_IO);
}
#else
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/time.h>
#include <sys/select.h>
#include <dirent.h>
#include <errno.h>
#include <signal.h>
extern int close(int fd);
extern int dup2(int a, int b);
extern int execl(const char *path, const char *arg, ...);
extern int fork(void);
extern int getpid(void);
extern int unlink(const char *path);
extern void _exit(int status);

/* Kanal = Dateinummer + 1 */

static void set_name(struct sockaddr_un *a, int size, char *box)
{
    memset((char *)a, 0, sizeof(*a));
    a->sun_family = AF_UNIX;
    sprintf(a->sun_path, "/tmp/cbmnet%d.%s", size, box);
}

static void read_start(NET *n)
{
    n->pending = 1;
}

static int read_done(NET *n, unsigned int *sender)
{
    int k;

    *sender = 0;
    if (!n->pending)
        return -1;
    k = (int)recv(n->in - 1, n->buf, MSG_MAX, MSG_DONTWAIT);
    if (k == 0 || (k < 0 && errno != EAGAIN)) {
        n->ending = 1;
        return -1;
    }
    if (k > 0)
        n->pending = 0;
    return k;
}

static int box_create(NET *n)
{
    static int count = 0;
    struct sockaddr_un a;

    sprintf(n->box, "%d.%d", getpid(), ++count);
    set_name(&a, n->size, n->box);
    unlink(a.sun_path);
    n->in = socket(AF_UNIX, SOCK_DGRAM, 0) + 1;
    if (n->in > 0 &&
        bind(n->in - 1, (struct sockaddr *)&a, sizeof(a)) == 0) {
        read_start(n);
        return 1;
    }
    strcpy(why, "NO SOCKET");
    return 0;
}

static int box_connect(NET *n, char *box, int size)
{
    struct sockaddr_un a;
    int fd;

    set_name(&a, size, box);
    fd = socket(AF_UNIX, SOCK_DGRAM, 0);
    if (fd < 0)
        return 0;
    if (connect(fd, (struct sockaddr *)&a, sizeof(a)) != 0) {
        close(fd);
        return 0;
    }
    n->out = fd + 1;
    return 1;
}

static int box_write(NET *n, char *data, int len)
{
    return send(n->out - 1, data, len, MSG_DONTWAIT | MSG_NOSIGNAL) >= 0;
}

static int box_gone(NET *n)
{
    return !box_write(n, "K", 1) && errno != EAGAIN;
}

static void box_taken(NET *n)
{
    struct sockaddr_un a;

    n->checked = io_ms();
    if (n->box[0] == 0)
        return;
    set_name(&a, n->size, n->box);
    unlink(a.sun_path);
}

static int box_list(int size, char list[][24])
{
    char prefix[20];
    struct dirent *e;
    DIR *d;
    int k;

    k = 0;
    sprintf(prefix, "cbmnet%d.", size);
    d = opendir("/tmp");
    while (d != NULL && k < MAX_FOUND && (e = readdir(d)) != NULL)
        if (strncmp(e->d_name, prefix, strlen(prefix)) == 0)
            sprintf(list[k++], "%.23s", e->d_name + strlen(prefix));
    if (d != NULL)
        closedir(d);
    return k;
}

static void hang_up(int chan)
{
    close(chan - 1);
}

/* Fuer Tests laeuft der Vermittler auf demselben Rechner. Den Knoten
   NOWHR gibt es nicht, und das Passwort muss PASS heissen. */
static int link_open(NET *n, char *name)
{
    char *p;
    int pair[2];

    if (strcmp(name, "SYS$NET") == 0) {
        n->in = n->out = 4;
        read_start(n);
        return 1;
    }
    p = strchr(name, ' ');
    if (strncmp(name, "NOWHR", 5) == 0 ||
        (p != NULL && strncmp(p, " PASS\"", 6) != 0)) {
        strcpy(why, "login information invalid at remote node");
        return 0;
    }
    if (socketpair(AF_UNIX, SOCK_SEQPACKET, 0, pair) != 0)
        return 0;
    signal(SIGCHLD, SIG_IGN);
    fflush(stdout);
    if (fork() == 0) {
        close(pair[0]);
        dup2(pair[1], 3);
        for (pair[0] = 4; pair[0] < 64; pair[0]++)
            close(pair[0]);
        execl("/proc/self/exe", "cbmbasic", "/NET", (char *)NULL);
        _exit(1);
    }
    close(pair[1]);
    n->in = n->out = pair[0] + 1;
    read_start(n);
    return 1;
}

static int link_write(NET *n, char *data, int len)
{
    return box_write(n, data, len);
}

void net_pause(int ms)
{
    struct timeval t;
    fd_set f;
    int i, top;

    FD_ZERO(&f);
    top = 0;
    for (i = 0; i < MAX_NETS; i++)
        if (pool[i] != NULL && pool[i]->used && pool[i]->pending &&
            !pool[i]->ending) {
            FD_SET(pool[i]->in - 1, &f);
            if (pool[i]->in > top)
                top = pool[i]->in;
        }
    t.tv_sec = 0;
    t.tv_usec = ms * 1000L;
    (void)select(top, &f, (fd_set *)NULL, (fd_set *)NULL, &t);
}

void net_arm(void)
{
}
#endif

/* ---- ab hier auf jedem System gleich ---- */

static int put_msg(NET *n, char *data, int len)
{
    return n->remote ? link_write(n, data, len) : box_write(n, data, len);
}

static NET *net_new(char *name)
{
    NET *n;
    int i;

    for (i = 0; i < MAX_NETS; i++)
        if (pool[i] == NULL || !pool[i]->used)
            break;
    if (i == MAX_NETS)
        return NULL;
    /* Der Speicher bleibt belegt: VMS koennte noch hineinschreiben */
    if (pool[i] == NULL)
        pool[i] = (NET *)malloc(sizeof(NET));
    n = pool[i];
    if (n == NULL)
        return NULL;
    memset((char *)n, 0, sizeof(NET));
    n->used = 1;
    active++;
    strcpy(n->name, name);
    return n;
}

static void drop_channels(NET *n)
{
    if (n->in != 0 && !n->remote)
        box_taken(n);
    if (n->out != 0 && n->out != n->in)
        hang_up(n->out);
    if (n->in != 0)
        hang_up(n->in);
    n->in = n->out = 0;
    n->pending = 0;
}

static void net_free(NET *n)
{
    drop_channels(n);
    n->used = 0;
    active--;
}

/* Anmeldung "Mailbox Name" bei einem, der wartet oder schon hat */
static void hello(NET *n, char *text, unsigned int sender)
{
    char *p;
    int old, fits;

    p = strchr(text, ' ');
    if (p == NULL)
        return;
    *p++ = 0;
    fits = n->state == NET_WAIT && strcmp(p, n->name) == 0;
    old = n->out;
    if (!box_connect(n, text, JOIN_SIZE))
        return;
    if (fits && box_write(n, "Y", 1)) {
        n->peer = sender;
        n->state = NET_LINK;
        box_taken(n);
        return;
    }
    if (!fits)
        (void)box_write(n, "N", 1);
    hang_up(n->out);
    n->out = old;
}

static void take(NET *n, int len, unsigned int sender)
{
    int c, i;

    c = n->buf[0];
    n->buf[len] = 0;
    if (c == 'H' && !n->remote) {
        hello(n, n->buf + 1, sender);
    } else if (c == 'J' && n->remote && n->state == NET_JOIN) {
        strncpy(n->reason, n->buf + 1, NET_NAME);
        n->state = NET_ASKED;
    } else if (n->state == NET_JOIN) {
        if (c == 'Y') {
            n->peer = sender;
            n->state = NET_LINK;
            if (!n->remote)
                box_taken(n);
        } else if (c == 'N') {
            strncpy(n->reason, n->buf + 1, sizeof(n->reason) - 1);
            n->state = NET_GONE;
        }
    } else if (n->state == NET_LINK &&
               (n->remote || sender == n->peer)) {
        if (c == 'B') {
            n->state = NET_GONE;
        } else if (c == 'D') {
            for (i = 1; i < len; i++) {
                n->ring[(n->head + n->len) % RING] = (UCH)n->buf[i];
                n->len++;
            }
        }
    }
}

/* Alles abholen, was da ist und in den Ring passt. Wartet nie */
void net_poll(NET *n)
{
    unsigned int sender;
    int len;
    long now;

    if (n->in == 0)
        return;
    while (n->state != NET_GONE && RING - n->len >= MSG_MAX) {
        len = read_done(n, &sender);
        if (len < 0) {
            if (n->ending)
                n->state = NET_GONE;
            break;
        }
        if (len > 0)
            take(n, len, sender);
        if (n->state != NET_GONE)
            read_start(n);
    }
    if (n->state == NET_GONE) {
        drop_channels(n);
        return;
    }
    if (n->remote || n->state != NET_LINK)
        return;
    /* Ist die Gegenseite ohne Abschied verschwunden? Es gilt erst beim
       zweiten Mal und wenn alles gelesen ist, was noch da war. */
    now = io_ms();
    if (now - n->checked >= 1000L) {
        n->checked = now;
        n->missing = box_gone(n) ? n->missing + 1 : 0;
        if (n->missing >= 2 && RING - n->len >= MSG_MAX)
            n->state = NET_GONE;
    }
}

/* Hin und wieder aufrufen: nimmt Anmeldungen an und lehnt ab, wer zu
   spaet kommt */
void net_tick(void)
{
    int i;

    if (active == 0)
        return;
    for (i = 0; i < MAX_NETS; i++)
        if (pool[i] != NULL && pool[i]->used)
            net_poll(pool[i]);
}

static int name_size(char *s)
{
    long h;

    for (h = 0; *s; s++)
        h = (h * 31 + (*s & 0xFF)) % 9001;
    return WAIT_SIZE + (int)(h % 900);
}

/* Auf Antwort warten. 1 = verbunden */
static int wait_reply(NET *n, long ms)
{
    long end;

    end = io_ms() + ms;
    for (;;) {
        net_arm();
        net_tick();             /* evtl. wartet dieses Programm selbst */
        net_poll(n);
        if (n->state != NET_JOIN)
            return n->state == NET_LINK;
        if (brk_flag || io_ms() >= end)
            return 0;
        net_pause(100);
    }
}

static NET *join_here(char *name)
{
    static char list[MAX_FOUND][24];
    char text[NET_NAME + 30];
    NET *n;
    int i, count;

    strcpy(why, "NOBODY OFFERS THIS NAME");
    count = box_list(name_size(name), list);
    for (i = 0; i < count && !brk_flag; i++) {
        n = net_new(name);
        if (n == NULL)
            return NULL;
        n->size = JOIN_SIZE;
        n->state = NET_JOIN;
        if (box_create(n) && box_connect(n, list[i], name_size(name))) {
            sprintf(text, "H%s %s", n->box, name);
            if (box_write(n, text, (int)strlen(text))) {
                if (wait_reply(n, JOIN_MS))
                    return n;
                if (n->state == NET_JOIN)
                    strcpy(why, "NO ANSWER");
            }
        }
        net_free(n);
    }
    return NULL;
}

/* where = Knoten, Knoten Benutzer Passwort oder Knoten"Benutzer Passwort" */
static NET *join_there(char *where, char *name)
{
    char part[3][33], text[160], *p;
    NET *n;
    int i, k, c;

    p = where;
    for (i = 0; i < 3; i++) {
        while (*p == ' ' || *p == '"')
            p++;
        for (k = 0; (c = *p & 0xFF) != 0 && c != ' ' && c != '"'; p++) {
            if (k == 32 || c < ' ' || c > 126)
                break;
            part[i][k++] = (char)(IS_LOWER(c) ? c - 'a' + 'A' : c);
        }
        part[i][k] = 0;
    }
    while (*p == ' ' || *p == '"')
        p++;
    if (*p || part[0][0] == 0) {
        strcpy(why, "INVALID NODE OR USER");
        return NULL;
    }
    n = net_new(name);
    if (n == NULL)
        return NULL;
    n->remote = 1;
    n->state = NET_JOIN;
    if (part[1][0])
        sprintf(text, "%s\"%s %s\"::\"TASK=CBMNET\"", part[0], part[1],
                part[2]);
    else
        sprintf(text, "%s::\"TASK=CBMNET\"", part[0]);
    if (link_open(n, text)) {
        sprintf(text, "J%s", name);
        if (link_write(n, text, (int)strlen(text)) &&
            wait_reply(n, 3 * JOIN_MS))
            return n;
        strcpy(why, n->reason[0] ? n->reason :
               n->state == NET_JOIN ? "NO ANSWER" :
               "CBMNET.COM DOES NOT RUN THERE");
    }
    net_free(n);
    return NULL;
}

/* spec = [Knoten::]Name. offer = 1: unter dem Namen warten, 0: sich dort
   anmelden. NULL = Fehlschlag, Grund in net_reason */
NET *net_open(char *spec, int offer)
{
    char name[NET_NAME + 1], *p, *s;
    NET *n;
    int k, c;

    why[0] = 0;
    s = spec;
    for (p = spec; *p; p++)
        if (p[0] == ':' && p[1] == ':')
            s = p + 2;
    p = s;
    while (*p == ' ')
        p++;
    for (k = 0; (c = *p & 0xFF) != 0 && k < NET_NAME; p++)
        name[k++] = (char)(IS_LOWER(c) ? c - 'a' + 'A' : c);
    while (k > 0 && name[k - 1] == ' ')
        k--;
    name[k] = 0;
    if (k == 0 || *p) {
        strcpy(why, "INVALID NAME");
        return NULL;
    }
    if (s != spec) {
        if (offer) {
            strcpy(why, "NO NODE ALLOWED HERE");
            return NULL;
        }
        s[-2] = 0;
        return join_there(spec, name);
    }
    if (!offer)
        return join_here(name);
    n = net_new(name);
    if (n == NULL)
        return NULL;
    n->size = name_size(name);
    if (!box_create(n)) {
        net_free(n);
        return NULL;
    }
    n->state = NET_WAIT;
    return n;
}

char *net_reason(void)
{
    return why;
}

int net_state(NET *n)
{
    return n->state;
}

int net_count(NET *n)
{
    return n->len;
}

/* Byte an Stelle i des Empfangenen, ohne es abzuholen */
int net_look(NET *n, int i)
{
    return n->ring[(n->head + i) % RING];
}

void net_drop(NET *n, int count)
{
    n->head = (n->head + count) % RING;
    n->len -= count;
}

/* Liefert, wie viele Bytes angenommen wurden, 0 = gerade kein Platz */
int net_put(NET *n, UCH *data, int len)
{
    char text[MSG_MAX];

    if (n->state != NET_LINK)
        return 0;
    if (len > MSG_MAX - 1)
        len = MSG_MAX - 1;
    text[0] = 'D';
    memcpy(text + 1, (char *)data, len);
    return put_msg(n, text, len + 1) ? len : 0;
}

void net_close(NET *n)
{
    long end;
    int said;

    if (n->state == NET_LINK) {
        end = io_ms() + CLOSE_MS;
        said = put_msg(n, "B", 1);
        /* Ueber DECnet legt die Gegenseite auf. Was sie noch schickt,
           will niemand mehr haben. */
        while (n->remote && n->state == NET_LINK && io_ms() < end) {
            net_arm();
            if (!said)
                said = put_msg(n, "B", 1);
            n->len = 0;
            net_poll(n);
            if (n->state == NET_LINK)
                net_pause(said ? 100 : 20);
        }
    }
    n->state = NET_GONE;
    net_free(n);
}

void net_end(void)
{
    int i;

    for (i = 0; i < MAX_NETS; i++)
        if (pool[i] != NULL && pool[i]->used)
            net_close(pool[i]);
}

/* ---- Vermittler: CBMBASIC /NET, von DECnet gestartet ---- */

/* Von a nach b weiterreichen, was geht */
static int pass_on(NET *a, NET *b)
{
    UCH data[MSG_MAX];
    int i, k;

    k = net_count(a);
    if (k > MSG_MAX - 1)
        k = MSG_MAX - 1;
    if (k == 0)
        return 0;
    for (i = 0; i < k; i++)
        data[i] = (UCH)net_look(a, i);
    k = net_put(b, data, k);
    net_drop(a, k);
    return k;
}

void net_serve(void)
{
    NET *far, *near;
    char text[MSG_MAX];
    long end;
    int moved;

    far = net_new("");
    if (far == NULL)
        return;
    far->remote = 1;
    far->state = NET_JOIN;
    if (!link_open(far, "SYS$NET"))
        return;
    (void)wait_reply(far, JOIN_MS);
    if (far->state != NET_ASKED)
        return;
    strcpy(text, far->reason);
    near = net_open(text, 0);
    far->state = NET_LINK;
    if (near == NULL) {
        sprintf(text, "N%s", why);
        (void)put_msg(far, text, (int)strlen(text));
    } else {
        (void)put_msg(far, "Y", 1);
        for (;;) {
            net_arm();
            net_poll(far);
            net_poll(near);
            moved = pass_on(far, near) + pass_on(near, far);
            if (far->state == NET_GONE &&
                (far->len == 0 || near->state == NET_GONE))
                break;
            if (near->state == NET_GONE && near->len == 0)
                break;
            if (moved == 0)
                net_pause(far->len + near->len > 0 ? 20 : 100);
        }
        net_close(near);
        while (far->state == NET_LINK && !put_msg(far, "B", 1)) {
            far->len = 0;
            net_poll(far);
            net_pause(20);
        }
    }
    /* Der Gast legt auf, wenn er das gelesen hat */
    end = io_ms() + SERVE_MS;
    while (far->state == NET_LINK && io_ms() < end) {
        net_arm();
        far->len = 0;
        net_poll(far);
        net_pause(100);
    }
}
