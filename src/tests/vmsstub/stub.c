#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <stdarg.h>
#include "vmsstub.h"
#include <sys/time.h>
#include <sys/select.h>
#include <unistd.h>
int sys$gettim(unsigned *t){ struct timeval v; unsigned long long k; gettimeofday(&v,0);
    k=v.tv_sec*10000000ULL+v.tv_usec*10ULL; t[0]=k; t[1]=k>>32; return 1; }
int sys$assign(void *d, unsigned short *c, int a, int b){ static int n=0; *c=++n; return 1; }
/* Geraet 7 gibt es im Nachbau nicht: keine Mailbox */
int sys$crembx(){ return 0; }
int sys$dassgn(){ return 1; }
int sys$device_scan(){ return 0; }
int sys$getdviw(){ return 0; }
int sys$getmsg(){ return 0; }
int sys$setrwm(){ return 1; }
int sys$setimr(){ return 0; }
int sys$cantim(){ return 1; }
int sys$wflor(){ return 1; }
int sys$clref(){ return 1; }
int lib$wait(float *f){ return 1; }
int lib$find_file_end(void *c){ return 1; }
int lib$getdvi(int *i,int c,struct dsc$descriptor_s *d,unsigned *v){
    if(*i==DVI$_DEVCLASS){ int t=d->dsc$w_length>2&&!memcmp(d->dsc$a_pointer,"TX",2); *v=t?DC$_TERM:0; return t; }
    *v= *i==DVI$_TT_PAGE?24: *i==DVI$_TT_DECCRT2?1:1234; return 1; }
/* Anschluss TX...: schreibt nach port.out, der erste Aufruf bleibt eine Weile haengen */
int sys$qio(int ef,int ch,int fn,volatile unsigned short *iosb,int a,int b,char *buf,int n,...){
    static FILE *f; if(!f)f=fopen("port.out","w"); fwrite(buf,1,n,f); fflush(f); iosb[0]=1; return 1; }
/* Kleine Dateitabelle mit Versionen */
#define DIR "DUA0:[TESTS]"
static char tab[20][40]={"ADR.BAS;1","ADR.SEQ;4","DEMO.BAS;3","DEMO.BAS;2","DEMO.BAS;1","MANDEL.BAS;1","SUB.DIR;1","TEST.SEQ;2","TEST.SEQ;1"};
static void txt(struct dsc$descriptor_s *d,char *b){ memcpy(b,d->dsc$a_pointer,d->dsc$w_length); b[d->dsc$w_length]=0; }
static void split(char *s,char *n,char *t,char *v){ char *p=strrchr(s,']'); int k; if(p)s=p+1;
    k=strcspn(s,".;"); memcpy(n,s,k); n[k]=0; s+=k; *t=*v=0;
    if(*s=='.'){ k=strcspn(s,";"); memcpy(t,s,k); t[k]=0; s+=k; } if(*s==';')strcpy(v,s+1); }
static int match(char *p,char *s){ if(!*p)return !*s; if(*p=='*')return match(p+1,s)||(*s&&match(p,s+1));
    return *s&&(*p=='%'||*p==*s)&&match(p+1,s+1); }
int lib$find_file(struct dsc$descriptor_s *sd, struct dsc$descriptor_s *r, unsigned *c, struct dsc$descriptor_s *dd){
    char s[300],n[99],t[99],v[99],d[300],dn[99],dt[99],dv[99],fn[99],ft[99],fv[99]; int first=*c==0;
    txt(sd,s); split(s,n,t,v); txt(dd,d); split(d,dn,dt,dv);
    if(!*n)strcpy(n,dn); if(!*t)strcpy(t,dt); if(!*v)strcpy(v,dv);
    for(;*c<20;++*c){ char *f=tab[*c]; int k,best=1; if(!*f)continue; split(f,fn,ft,fv);
        if(!match(n,fn)||!match(t,ft))continue;
        if(!strcmp(v,"0")){ for(k=0;k<20;k++){ char a[99],b[99],e[99]; split(tab[k],a,b,e); if(!strcmp(a,fn)&&!strcmp(b,ft)&&atoi(e)>atoi(fv))best=0; } if(!best)continue; }
        else if(strcmp(v,"*")&&strcmp(v,fv))continue;
        ++*c; memset(r->dsc$a_pointer,' ',r->dsc$w_length); memcpy(r->dsc$a_pointer,DIR,12); memcpy(r->dsc$a_pointer+12,f,strlen(f)); return 1; }
    return first?RMS$_FNF:RMS$_NMF; }
static int find(char *s){ int k; if(strncmp(s,DIR,12)||!strchr(s,';'))return -1; for(k=0;k<20;k++) if(!strcmp(tab[k],s+12))return k; return -1; }
int lib$delete_file(struct dsc$descriptor_s *d){ char s[300]; int k; txt(d,s); k=find(s); printf("{DEL %s}",s); if(k<0)return RMS$_FNF; tab[k][0]=0; return 1; }
int lib$rename_file(struct dsc$descriptor_s *a,struct dsc$descriptor_s *b){ char s[300],u[300]; int k; txt(a,s); txt(b,u); printf("{REN %s %s}",s,u); k=find(s); if(k<0)return RMS$_FNF; if(find(u)>=0)return RMS$_FEX; strcpy(tab[k],u+12); return 1; }
/* Taste: naechstes Zeichen aus stdin, '~' = keine Taste */
int sys$qiow(int ef,int ch,int fn,unsigned short *iosb,int a,int b,char *buf,int n,...){

    static char *da="";
    if((fn&63)==IO$_WRITEVBLK&&n==3&&!memcmp(buf,"\033[c",3)) da=getenv("STUB_DA")?getenv("STUB_DA"):"\033[?62;1;6c";
    { static char hold[4096]; static int hn=0; static int bundle=-1; if(bundle<0) bundle=getenv("STUB_BUNDLE")!=0; /* wie CTERM: Ausgabe sammeln, bis gelesen wird */
    if((fn&63)==IO$_WRITEVBLK){ if(bundle&&hn+n<512){ memcpy(hold+hn,buf,n); hn+=n; return 1; } if(hn){fwrite(hold,1,hn,stdout);hn=0;} fwrite(buf,1,n,stdout); return 1; }
    if(hn){ fwrite(hold,1,hn,stdout); fflush(stdout); hn=0; } }
    if((fn&63)==IO$_SENSEMODE) return 1;
    if(*da){ *buf=*da++; iosb[1]=1; return 1; }
    if(isatty(0)){ /* Terminal: hoechstens n Zeichen, Wartezeit wie IO$M_TIMED */
        va_list v; int sec,k; fd_set f; struct timeval t; va_start(v,n); sec=va_arg(v,int); va_end(v);
        FD_ZERO(&f); FD_SET(0,&f); t.tv_sec=sec; t.tv_usec=0; iosb[1]=0;
        if(select(1,&f,0,0,&t)>0&&(k=read(0,buf,n))>0) iosb[1]=k; return 1; }
    { int c=getchar(); iosb[1]=(c!='~'&&c!=EOF); *buf=c; return 1; } }
/* Echo wie auf dem Terminal: Text und nur CR */
char *stub_fgets(char *b,int n,FILE *f){
    char *r=fgets(b,n,f); if(r&&f==stdin){ int k=strcspn(b,"\n"); fwrite(b,1,k,stdout); putchar('\r'); } return r; }
