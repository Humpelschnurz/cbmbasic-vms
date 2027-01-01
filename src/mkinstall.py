"""Erzeugt install.com aus den Quellen. Aufruf im Quellverzeichnis."""
import re
fs="license.txt readme.txt liesmich.txt bas.h basmain.c basio.c bastok.c basnum.c basvar.c basexpr.c basexec.c basdir.c basfile.c basnet.c basmem.c bascpu.c bassid.c basvic.c vaxc.opt decc.opt build.com demo.bas mandel.bas address.bas screen.bas silent.bas jingle.bas frogs.bas choir.bas sprites.bas chat.bas sid.txt sid_d.txt sprites.txt sprites_d.txt".split()
head='''$! INSTALL.COM - CBM BASIC V1.7 for VMS: create the sources and build
$! Copyright (c) 2026 Humpelschnurz, MIT License, see LICENSE.TXT
$!   @INSTALL [VAXC|DECC|GNUC]
$ ON WARNING THEN GOTO INST_ABBRUCH
$ Z_SOLL = @@Z@@
$ C_SOLL = @@C@@
$!
$! First check that this file arrived complete
$ WRITE SYS$OUTPUT "Checking INSTALL.COM ..."
$ Z_IST = 0
$ C_IST = 0
$ ICH = F$ENVIRONMENT("PROCEDURE")
$ OPEN/READ/ERROR=INST_ABBRUCH BAS_INST 'ICH'
$INST_LESEN:
$ READ/END_OF_FILE=INST_GELESEN BAS_INST ZEILE
$ Z_IST = Z_IST + 1
$ C_IST = C_IST + F$LENGTH(ZEILE)
$ GOTO INST_LESEN
$INST_GELESEN:
$ CLOSE BAS_INST
$ IF Z_IST .EQ. Z_SOLL .AND. C_IST .EQ. C_SOLL THEN GOTO INST_ANLEGEN
$ WRITE SYS$OUTPUT "INSTALL.COM was damaged in transfer."
$ WRITE SYS$OUTPUT "  Lines:      ",Z_IST," instead of ",Z_SOLL
$ WRITE SYS$OUTPUT "  Characters: ",C_IST," instead of ",C_SOLL
$ WRITE SYS$OUTPUT "Please transfer it again (FTP, ASCII mode)."
$INST_ABBRUCH:
$ SET NOON
$ WRITE SYS$OUTPUT "INSTALL aborted."
$ EXIT 44
$!
$INST_ANLEGEN:
'''
o=head
for f in fs:
    t=open(f).read()
    assert '$$ENDE$$' not in t and t.endswith('\n') and t.isascii() and '\t' not in t
    assert all(len(l)<80 and l==l.rstrip() for l in t.split('\n')),f
    o+='$ WRITE SYS$OUTPUT "%s"\n$ CREATE %s\n$ DECK/DOLLARS="$$ENDE$$"\n%s$$ENDE$$\n'%(f.upper(),f.upper(),t)
o+="$ SET NOON\n$ @BUILD 'P1'\n$ EXIT\n"
o=o.replace('@@Z@@','%06d'%o.count('\n')).replace('@@C@@','000000')
o=o.replace('C_SOLL = 000000','C_SOLL = %06d'%(len(o)-o.count('\n')),1)
open('install.com','w').write(o)
# Gegenprobe
L=o.split('\n')[:-1]
assert 'Z_SOLL = %06d\n'%len(L) in o and 'C_SOLL = %06d\n'%sum(map(len,L)) in o
for n,t in re.findall(r'\$ CREATE (\S+)\n\$ DECK/DOLLARS="\$\$ENDE\$\$"\n(.*?)\$\$ENDE\$\$\n',o,re.S): assert t==open(n.lower()).read()
for x in (o[:o.index('$INST_ANLEGEN')]+'$INST_ANLEGEN:\n',open('build.com').read()):
    lab=re.findall(r'^\$(\w+):$',x,re.M)
    assert len(lab)==len(set(lab)) and set(re.findall(r'(?:GOTO|END_OF_FILE=|/ERROR=)\s*(\w+)',x))<=set(lab)
