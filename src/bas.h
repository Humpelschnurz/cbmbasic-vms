/*
 * BAS.H - gemeinsame Definitionen des CBM-BASIC-V4-Interpreters
 *
 * Sprachumfang: C89 ohne alles, was VAX C V3.x nicht kennt
 * (kein "signed", kein ## oder #, keine String-Verkettung).
 * Externe Namen: eindeutig ohne Gross/Klein, hoechstens 31 Zeichen.
 */
#ifndef BAS_H
#define BAS_H

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <setjmp.h>

/* VMS erkennen: VAX C, DEC C (VAX, AXP) oder GNU C */
#ifdef VMS
#define ON_VMS 1
#else
#ifdef VAXC
#define ON_VMS 1
#else
#ifdef __VMS
#define ON_VMS 1
#endif
#endif
#endif

#ifdef ON_VMS
#define EXIT_GOOD 1             /* SS$_NORMAL */
#else
#define EXIT_GOOD 0
#endif

typedef unsigned char UCH;

#define BAS_VERSION "V1.7"

#define LINE_SIZE   2400        /* Eingabezeile bzw. Zeile in Datei      */
#define MAX_LINENO  63999L
#define MAX_STRING  255
#define MAX_STACK   200         /* FOR- und GOSUB-Ebenen zusammen        */
#define MAX_DEPTH   100         /* Schachtelung in Ausdruecken           */
#define MAX_DIMS    16
#define MAX_ELEMS   4000000L    /* Elemente je Feld                      */

/* ---- Token von BASIC 4.0 (Codes wie im Original-ROM) ---- */
#define T_END     128
#define T_FOR     129
#define T_NEXT    130
#define T_DATA    131
#define T_INPUTN  132
#define T_INPUT   133
#define T_DIM     134
#define T_READ    135
#define T_LET     136
#define T_GOTO    137
#define T_RUN     138
#define T_IF      139
#define T_RESTORE 140
#define T_GOSUB   141
#define T_RETURN  142
#define T_REM     143
#define T_STOP    144
#define T_ON      145
#define T_WAIT    146
#define T_LOAD    147
#define T_SAVE    148
#define T_DEF     150
#define T_VERIFY  149
#define T_POKE    151
#define T_PRINTN  152
#define T_PRINT   153
#define T_CONT    154
#define T_LIST    155
#define T_CLR     156
#define T_CMD     157
#define T_SYS     158
#define T_OPEN    159
#define T_CLOSE   160
#define T_GET     161
#define T_NEW     162
#define T_TAB     163
#define T_TO      164
#define T_FN      165
#define T_SPC     166
#define T_THEN    167
#define T_NOT     168
#define T_STEP    169
#define T_PLUS    170
#define T_MINUS   171
#define T_MUL     172
#define T_DIV     173
#define T_POW     174
#define T_AND     175
#define T_OR      176
#define T_GT      177
#define T_EQ      178
#define T_LT      179
#define T_SGN     180
#define T_INT     181
#define T_ABS     182
#define T_USR     183
#define T_FRE     184
#define T_POS     185
#define T_SQR     186
#define T_RND     187
#define T_LOG     188
#define T_EXP     189
#define T_COS     190
#define T_SIN     191
#define T_TAN     192
#define T_ATN     193
#define T_PEEK    194
#define T_LEN     195
#define T_STRS    196
#define T_VAL     197
#define T_ASC     198
#define T_CHRS    199
#define T_LEFTS   200
#define T_RIGHTS  201
#define T_MIDS    202
#define T_GO      203
#define T_CONCAT  204
#define T_DOPEN   205
#define T_DCLOSE  206
#define T_RECORD  207
#define T_HEADER  208
#define T_COLLECT 209
#define T_BACKUP  210
#define T_COPY    211
#define T_APPEND  212
#define T_DSAVE   213
#define T_DLOAD   214
#define T_CATALOG 215
#define T_RENAME  216
#define T_SCRATCH 217
#define T_DIRECT  218
#define T_LAST    218
#define T_BANK    220            /* aus dem BASIC der CBM 500/600/700 */

/* ---- Fehlernummern, Reihenfolge wie err_text[] in BASMAIN.C ---- */
#define E_NEXT     0
#define E_SYNTAX   1
#define E_RETURN   2
#define E_DATA     3
#define E_QUANT    4
#define E_OVERFLOW 5
#define E_MEMORY   6
#define E_UNDEF    7
#define E_SUBSCR   8
#define E_REDIM    9
#define E_DIVZERO  10
#define E_DIRECT   11
#define E_TYPE     12
#define E_STRLONG  13
#define E_COMPLEX  14
#define E_CONT     15
#define E_NOFILE   16
#define E_LOAD     17
#define E_SAVE     18
#define E_NOTIMPL  19
#define E_UNDEFFN  20
#define E_FILEOPEN 21
#define E_NOTOPEN  22
#define E_NOTINPUT 23
#define E_NOTOUTPUT 24
#define E_MANYFILES 25
#define E_NODEVICE 26
#define E_NONAME   27
#define E_FILEDATA 28
#define E_WRITE    29
#define E_VERIFY   30
#define E_BADDISK  31

/* ---- Datentypen ---- */
#define V_NUM 0                 /* A   */
#define V_INT 1                 /* A%  */
#define V_STR 2                 /* A$  */

typedef struct line_s {
    struct line_s *next;
    long no;
    UCH text[1];                /* Token-Text, mit 0 abgeschlossen */
} LINE;

typedef struct {
    int type;                   /* V_NUM oder V_STR */
    int len;
    double num;
    UCH s[MAX_STRING + 1];
} VAL;

typedef struct {
    UCH *p;
    int len;
} STR;

#define SYS_TI 1                /* TI und TI$ */
#define SYS_ST 2
#define SYS_DS 3                /* DS und DS$ */

typedef struct {                /* Ziel einer Zuweisung */
    int type;
    int sys;                    /* SYS_TI, SYS_ST: np und sp sind NULL */
    double *np;
    STR *sp;
} LVAL;

/* ---- BASMAIN.C ---- */
extern LINE *prog;              /* erste Programmzeile                  */
extern LINE *cur;               /* laufende Zeile, NULL = Direktmodus   */
extern UCH *tp;                 /* Textzeiger                           */
extern void error(int nr);      /* error(int nr): kehrt nicht zurueck   */
extern void back_to_ready(void);
extern void cold_start(void);   /* wie Einschalten, kehrt nicht zurueck */

/* ---- BASIO.C ---- */
extern volatile int brk_flag;   /* CTRL/C gedrueckt */
extern int out_col;
extern void io_init(void);
extern void out_flush(void);
extern void out_fresh(void);
extern void out_char(int c);
extern void out_pchar(int c);
extern void out_str(char *s);
extern void out_nl(void);
extern int  read_line(FILE *fp, char *buf);
extern int  get_key(void);
extern void short_wait(void);
extern void out_term(char *s);  /* nur ans Terminal, am Schirm vorbei */
extern int  out_is_term(void);
extern void io_end(void);
extern long io_ms(void);
extern int  out_is_sidterm(void);
extern void out_sync(void);
extern void out_tone(char *s);
extern void out_tick(void);
extern void out_get(void);
extern void out_poked(void);
extern void key_poll(void);
extern int  key_down(void);
extern int  key_ended(void);
extern FILE *open_file(char *name, char *mode, char *ext);
extern int  out_redirect(FILE *fp, int col);
extern int  out_capture(UCH *buf, int max);
extern void out_home(void);
extern double clock_ticks(void);
extern void clock_ticks_set(double t);
extern void clock_text(char *buf);
extern void clock_set(UCH *s, int len);

/* ---- BASMEM.C ---- */
extern void mem_init(int page);
extern void mem_stale(void);
extern void mem_ready(void);
extern int  mem_peek(long a);
extern void mem_poke(long a, int v);
extern long mem_addr(double x);
extern UCH *mem_block(int n);
extern void mem_wait(long a, int mask, int flip);
extern void scr_char(int c);
extern void scr_newline(void);
extern void scr_typed(char *s);
extern void scr_control(int c);
extern void scr_fix(void);
extern void scr_lost(void);
extern void scr_end(void);
extern int  scr_live(void);
extern int  scr_text(int from, char *buf);
extern void scr_where(int *r, int *c);
extern void scr_edit(int on);
extern void scr_key(int c);
extern int  scr_line(char *buf, int max);
extern void key_put(int c);
extern int  key_take(void);
extern int  key_count(void);

/* ---- BASSID.C ---- */
extern void bank_set(int n);
extern int  bank_peek(long a);
extern void bank_poke(long a, int v);
extern void sid_tick(void);
extern void sid_flush(void);
extern void sid_quiet(void);
extern void sid_ready(void);
extern void sid_reset(void);
extern int  sid_term(void);

/* ---- BASVIC.C ---- */
extern int  vic_on;
extern void vic_memory(void);
extern void vic_flush(void);
extern void vic_tick(void);
extern int  vic_peek(long a);
extern int  vic_poke(long a, int v);
extern void vic_reset(void);

/* ---- BASCPU.C ---- */
extern void cpu_sys(long a);
extern double cpu_usr(double x);

/* ---- BASTOK.C ---- */
extern void crunch(char *src, UCH *dst);
extern void list_line(LINE *l, FILE *fp);
extern void store_line(LINE **head, long no, UCH *text);
extern void free_lines(LINE *l);
extern LINE *find_line(long no);
extern long scan_lineno(UCH **pp);

/* Was an einer Stelle des Programmtextes steht, merkt sich der
   Interpreter: Konstante, Variable, Feld oder Sprungziel. Ungueltig wird
   alles, sobald sich Text oder Variablenspeicher aendert (cache_drop). */
#define C_NUM  1                /* Konstante, np zeigt auf num      */
#define C_VAR  2                /* einfache Variable                */
#define C_ARR  3                /* Feld, end steht hinter der ( */
#define C_LINE 4                /* Zeilennummer eines Sprungs       */

typedef struct {
    UCH *p;                     /* Stelle im Text, NULL = frei */
    UCH *end;                   /* wie es dahinter weitergeht  */
    int kind;
    int type;
    double num;
    double *np;
    STR *sp;
    char *ref;                  /* Feld oder Zeile */
} CACHE;

#define CACHE_SIZE 1024
#define CACHE_AT(q) (&cache[(int)((unsigned long)(q) & (CACHE_SIZE - 1))])
extern CACHE cache[];
extern void cache_drop(void);
extern CACHE *cache_new(UCH *p, int kind);

/* ---- BASNUM.C ---- */
extern double fl_add(double a, double b);
extern double fl_mul(double a, double b);
extern double fl_div(double a, double b);
extern double fl_pow(double a, double b);
extern double fl_exp(double a);
extern double fl_func(int tok, double a);
extern double scan_num(UCH **pp);
extern double scan_snum(UCH **pp);
extern void fmt_num(double x, char *buf);
extern void rnd_init(void);

/* ---- BASVAR.C ---- */
extern void clear_vars(void);
extern void get_lval(LVAL *lv);
extern void dim_var(void);
extern void def_func(void);
extern double call_func(void);
extern void clear_funcs(void);
extern long bytes_free(void);
extern void set_num(LVAL *lv, double x);
extern void set_str(LVAL *lv, UCH *s, int len);

/* ---- BASEXPR.C ---- */
extern int  skip_blanks(void);
/* naechstes Zeichen ohne Leerzeichen, tp bleibt darauf stehen */
#define peekc() (*tp == ' ' ? skip_blanks() : (int)*tp)
extern void expect(int c);
extern void eval(VAL *v);
extern double eval_num(void);
extern void eval_str(VAL *v);
extern int  eval_byte(void);
extern int  to_int16(double x);
extern int  to_byte(double x);
extern int  expr_depth;

/* ---- BASFILE.C ---- */
extern int  io_status;
extern void file_open(int lf, int dev, int sa, char *spec);
extern void file_close(int lf);
extern void file_close_all(void);
extern void file_close_disk(void);
extern void file_dopen(int lf, char *name, int mode, int reclen);
extern void file_record(int lf, long rec, int byte);
extern void file_position(int sa, long rec, int byte);
extern void file_cmd(int lf);
extern void file_out_abort(void);
extern void file_out(int lf);
extern void file_out_end(void);
extern void file_line(int lf, char *buf);
extern int  file_char(int lf);

/* ---- BASNET.C ---- */
#define NET_NAME 31             /* laengster Name */
#define MAX_NETS 10

#define NET_WAIT  1             /* noch niemand da */
#define NET_JOIN  2             /* wartet auf Antwort, nur intern */
#define NET_ASKED 3             /* nur im Vermittler */
#define NET_LINK  4             /* verbunden */
#define NET_GONE  5             /* Gegenseite weg */

typedef struct net_s NET;

extern NET *net_open(char *spec, int offer);
extern char *net_reason(void);
extern int  net_state(NET *n);
extern void net_poll(NET *n);
extern int  net_count(NET *n);
extern int  net_look(NET *n, int i);
extern void net_drop(NET *n, int count);
extern int  net_put(NET *n, UCH *data, int len);
extern void net_close(NET *n);
extern void net_arm(void);
extern void net_pause(int ms);
extern void net_tick(void);
extern void net_end(void);
extern void net_serve(void);

/* ---- BASDIR.C ---- */
extern int  ds_code;
extern void ds_set(int code, int track);
extern void ds_say(char *text);
extern void ds_message(char *buf);
extern void list_directory(char *pattern);
extern int  you_sure(void);
extern void scratch_files(char *pattern);
extern void rename_file(char *from, char *to);
extern void copy_file(char *from, char *to);
extern void concat_file(char *from, char *to);
extern void ds_command(char *s, int len);
extern char *clean_name(char *s);
extern int  has_wild(char *s);
extern int  has_ext(char *name, char *ext);
extern int  dir_first(char *pattern, char *ext, char *full);

/* ---- BASEXEC.C ---- */
extern UCH *skip_stmt(UCH *p);
extern void reset_run(void);
extern void purge_direct(void);
extern void run_loop(void);
extern void load_prog(char *name);

#define IS_DIGIT(c) ((c) >= '0' && (c) <= '9')
#define IS_UPPER(c) ((c) >= 'A' && (c) <= 'Z')
#define IS_LOWER(c) ((c) >= 'a' && (c) <= 'z')

#endif
