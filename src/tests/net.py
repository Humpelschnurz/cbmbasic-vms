"""Geraet 7, zwei Programme zugleich. Aufruf: python3 net.py <interpreter>"""
import subprocess,sys,os,tempfile,time,signal
exe=os.path.abspath(sys.argv[1]); os.chdir(tempfile.mkdtemp())
bad=0
def start(prog):
    p=subprocess.Popen([exe],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    p.stdin.write((prog+"\nRUN\n").encode()); p.stdin.flush(); return p
def end(p,t=30):
    p.stdin.close(); p.stdin=None
    try: o=p.communicate(timeout=t)[0].decode()
    except subprocess.TimeoutExpired: p.kill(); return "HAENGT "+p.communicate()[0].decode()
    return o.split('READY.\n',1)[1].split('\nREADY.')[0]
def check(what,got,want):
    global bad
    ok=got==want; bad+=not ok
    print("ok    " if ok else "FEHLER",what,"" if ok else "\n erwartet %r\n bekommen %r"%(want,got))
def pair(what,a,b,wa,wb,gap=.3):
    p=start(a); time.sleep(gap); q=start(b)
    y=end(q); x=end(p)
    check(what+" (1)",x,wa); check(what+" (2)",y,wb)
OFFER='5 OPEN 1,7,0,"%s"\n'; JOIN='5 OPEN 1,7,1,"%s":IF ST THEN PRINT ST;DS$:END\n'
for way in ("","VAX2::","VAX2 USER PASS::",'VAX2"+CHR$(34)+"USER PASS"+CHR$(34)+"::'):
    w="oertlich" if not way else "ueber "+way
    J=JOIN%(way+"T1")
    pair(w+": Frage und Antwort",OFFER%"t1 "+'10 INPUT#1,A$,B:PRINT A$;B;ST:PRINT#1,B*2:INPUT#1,A$:PRINT A$;ST:CLOSE 1',
        J+'10 PRINT#1,"HALLO, 21":INPUT#1,X:PRINT X;ST:PRINT#1,"ENDE":CLOSE 1','HALLO 21  0 \nENDE 0 \n',' 42  0 \n')
    pair(w+": 2000 Zeilen in beide Richtungen",OFFER%"T1"+'10 FOR I=1TO2000:PRINT#1,I;"ABCDEFGHIJ":INPUT#1,A$:IF VAL(A$)<>I THEN PRINT I;A$:END\n20 NEXT:PRINT "GUT":CLOSE 1',
        J+'10 FOR I=1TO2000:INPUT#1,A$:PRINT#1,A$:NEXT:INPUT#1,A$:PRINT ST;A$','GUT\n','-128 \n')
    pair(w+": langsamer Leser, Rest nach CLOSE",OFFER%"T1"+'10 T=TI+90\n20 IF TI<T THEN 20\n30 INPUT#1,A$:IF ST=0 THEN N=N+1:S=S+LEN(A$):GOTO 30\n40 PRINT N;S;ST',
        J+'10 A$="ABCDEFGHIJ":A$=A$+A$+A$+A$:FOR I=1TO300:PRINT#1,A$A$A$:NEXT:CLOSE 1:PRINT "WEG"',' 300  36000 -128 \n','WEG\n')
    pair(w+": einzelne Zeichen, Null, Rest ohne CR",OFFER%"T1"+'10 GET#1,A$:IF ST=3 THEN N=1:GOTO 10\n20 IF ST=2 THEN 10\n30 IF ST=-128 THEN PRINT N;ST;PEEK(150):END\n40 PRINT ASC(A$+CHR$(0));LEN(A$);:GOTO 10',
        J+'10 PRINT#1,CHR$(0)CHR$(255);:PRINT#1:PRINT#1,"X";:CLOSE1',' 0  1  255  1  13  1  88  1  1 -128  128 \n','')
    pair(w+": letzte Zeile ohne CR",OFFER%"T1"+'10 INPUT#1,A$:PRINT A$;ST:INPUT#1,A$:PRINT LEN(A$);ST:PRINT#1,"X":PRINT ST',J+'10 PRINT#1,"OFFEN";:CLOSE 1','OFFEN 64 \n 0 -128 \n-128 \n','')
    # Absturz einer Seite
    p=start(OFFER%"T1"+'10 INPUT#1,A$:PRINT A$:INPUT#1,A$:PRINT ST'); time.sleep(.3)
    q=start(J+'10 PRINT#1,"DA"\n20 GOTO 20'); time.sleep(1); q.kill(); check(w+": Gegenseite abgestuerzt",end(p),'DA\n-128 \n')
    p=start(OFFER%"T1"+'10 PRINT#1,"DA"\n20 GOTO 20'); time.sleep(.3)
    q=start(J+'10 INPUT#1,A$:PRINT A$:INPUT#1,A$:PRINT ST'); time.sleep(1); p.kill(); check(w+": Anbieter abgestuerzt",end(q),'DA\n-128 \n')
    check(w+": niemand da",end(start(J)),'-128 74, NOBODY OFFERS THIS NAME,00,00\n')
check("kein Knoten",end(start(JOIN%"NOWHR::T1")),'-128 74, LOGIN INFORMATION INVALID AT REMOTE NODE,00,00\n')
check("falsches Passwort",end(start(JOIN%"VAX2 A B::T1")),'-128 74, LOGIN INFORMATION INVALID AT REMOTE NODE,00,00\n')
check("ohne Namen",end(start('10 OPEN 1,7')),'?MISSING FILE NAME ERROR IN 10\n')
check("Sekundaeradresse",end(start('10 OPEN 1,7,2,"X"')),'?ILLEGAL QUANTITY ERROR IN 10\n')
check("mit sich selbst",end(start('10 OPEN 1,7,0,"S":OPEN 2,7,1,"S":PRINT#1,"A":PRINT#2,"B":INPUT#1,A$:INPUT#2,B$:PRINT A$B$ST\n20 CLOSE 1:INPUT#2,A$:PRINT ST')),'BA 0 \n-128 \n')
# ein Anbieter, zwei Gaeste
p=start('10 OPEN 1,7,0,"T1":OPEN 2,7,0,"T1":INPUT#1,A$:INPUT#2,B$:IF A$>B$ THEN C$=A$:A$=B$:B$=C$\n20 PRINT A$B$:PRINT#1,"X":PRINT#2,"X"'); time.sleep(.3)
g=[start(JOIN%"T1"+'10 PRINT#1,"%s":INPUT#1,A$:PRINT A$'%c) for c in "AB"]
check("zwei Gaeste",[end(x) for x in g]+[end(p)],["X\n","X\n","AB\n"])
p=start(OFFER%"T1"+'10 INPUT#1,A$:INPUT#1,A$:PRINT A$'); time.sleep(.3)
q=start(JOIN%"T1"+'10 PRINT#1,"A":T=TI+60\n20 IF TI<T THEN 20\n30 PRINT#1,"B"'); time.sleep(.3)
check("besetzt",end(start(JOIN%"T1")),'-128 74, NOBODY OFFERS THIS NAME,00,00\n'); end(q); check("besetzt (1)",end(p),"B\n")
p=start(OFFER%"T1"+'10 INPUT#1,A$'); time.sleep(.5); p.send_signal(signal.SIGINT); check("CTRL/C in INPUT#",end(p),'BREAK IN 10\n')
p=start(OFFER%"T1"+'10 PRINT#1,"X"'); time.sleep(.5); p.send_signal(signal.SIGINT); check("CTRL/C in PRINT#",end(p),'BREAK IN 10\n')
print("Dateien uebrig:",[f for f in os.listdir('/tmp') if f.startswith('cbmnet')])
sys.exit(bad>0)
