/* Nur fuer Tests unter Linux: Nachbildung der benutzten VMS-Aufrufe */
#ifndef STUB_H
#define STUB_H
#define DSC$K_DTYPE_T 14
#define DSC$K_CLASS_S 1
struct dsc$descriptor_s { unsigned short dsc$w_length;
    unsigned char dsc$b_dtype, dsc$b_class; char *dsc$a_pointer; };
#define IO$_WRITEVBLK 48
#define IO$_READLBLK 33
#define IO$M_NOECHO 64
#define IO$M_TIMED 128
#define IO$M_NOFILTR 512
#define IO$M_NOFORMAT 256
#define DVI$_TT_PAGE 178
#define DVI$_DEVCLASS 4
#define DVI$_TT_DECCRT2 200
#define IO$_SENSEMODE 39
#define IO$M_TYPEAHDCNT 64
#define DC$_TERM 66
#define DC$_DISK 1
#define RMS$_NMF 99018
#define RMS$_FNF 98962
#define RMS$_PRV 98970
#define RMS$_FLK 98954
#define RMS$_FEX 98930
#define DVI$_FREEBLOCKS 42
#define IO$_READVBLK 49
#define IO$M_NOW 64
#define DVI$_UNIT 12
#define DVI$_DEVBUFSIZ 8
#define DVI$_REFCNT 30
#endif
