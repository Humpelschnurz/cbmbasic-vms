"""Sprites ohne und mit Terminal: python3 sprites.py CBMBASIC CBMVMS (Nachbau aus tests/vmsstub)."""
import os,pty,re,select,subprocess,sys,time
exe,vms=[os.path.abspath(a) for a in sys.argv[1:3]]
bad=0
def ok(n,g):
    global bad; print('ok  ' if g else 'FEHL',n); bad|=not g
def calc(t):
    r=subprocess.run([exe],input=t+'\n',capture_output=True,text=True,timeout=20)
    return r.stdout.split('RUN\n')[-1].split('READY.\n',1)[1].split('\n\nREADY')[0].strip()
S='10 FOR I=832 TO 894:POKE I,255:NEXT:BANK 15:V=55296:FOR I=0 TO 7:POKE 54264+I,13:NEXT\n'
def hit(l,reg=30): return calc(S+'20 '+l+'\n30 PRINT PEEK(V+%d)\nRUN'%reg)
# ---- Register und Zusammenstoesse
ok('Register lesen',calc(S+'20 POKE V,7:POKE V+39,5:PRINT PEEK(V);PEEK(V+39);PEEK(V+47);PEEK(54264);PEEK(V+22)\nRUN')=='7  245  255  13  192')
ok('Rasterzeile',calc(S+'20 FOR R=0 TO 255 STEP 51\n30 IF PEEK(V+18)<>R THEN 30\n40 NEXT:WAIT V+17,128:WAIT V+17,128,128:PRINT"OK"\nRUN')=='OK')
ok('kein Sprite an',hit('POKE V+1,0')=='0')
ok('aufeinander',hit('POKE V+21,3')=='3')
ok('Kante an Kante',hit('POKE V+2,24:POKE V+21,3')=='0')
ok('ein Punkt',hit('POKE V+2,23:POKE V+3,20:POKE V+21,3')=='3')
ok('untereinander',hit('POKE V+3,21:POKE V+21,3')=='0')
ok('doppelt breit',hit('POKE V+2,47:POKE V+29,1:POKE V+21,3')=='3' and hit('POKE V+2,48:POKE V+29,1:POKE V+21,3')=='0')
ok('doppelt hoch',hit('POKE V+3,41:POKE V+23,1:POKE V+21,3')=='3' and hit('POKE V+3,42:POKE V+23,1:POKE V+21,3')=='0')
ok('neuntes Bit',hit('POKE V+2,0:POKE V+16,2:POKE V+21,3')=='0')
ok('drei Sprites',hit('POKE V+4,100:POKE V+14,110:POKE V+21,133')=='132')
# Loecher: Sprite 1 mit Muster 14, nur die linke Spalte gesetzt
H='BANK 0:FOR I=896 TO 958:POKE I,0:NEXT:FOR I=0 TO 20:POKE 896+3*I,%d:NEXT:BANK 15:POKE 54265,14:'
ok('Loch trifft nicht',hit(H%128+'POKE V,1:POKE V+2,0:POKE V+21,3')=='0')
ok('Punkt trifft',hit(H%128+'POKE V,0:POKE V+2,23:POKE V+21,3')=='3')
ok('mehrfarbig paarweise',hit(H%128+'POKE V,1:POKE V+28,2:POKE V+21,3')=='3')
ok('Lesen loescht',calc(S+'20 POKE V+21,3:A=PEEK(V+30):POKE V+2,99:B=PEEK(V+30):PRINT A;B\nRUN')=='3  0')
T='PRINT CHR$(147):BANK 0:POKE 32768+80*3+10,81:BANK 15:'       # Punkte (64,74) bis (67,81)
def txt(x,y): return hit(T+'POKE V,%d:POKE V+1,%d:POKE V+21,1'%(x,y),31)[-1]
ok('Text',txt(60,70)=='1' and txt(67,81)=='1' and txt(68,74)=='0' and txt(40,74)=='0' and txt(41,74)=='1' and txt(64,82)=='0' and txt(64,53)=='0' and txt(64,54)=='1')
ok('Schreiben ins Leere',calc('10 BANK 15:POKE 55326,9:POKE 55350,9:POKE 50000,1:PRINT"OK"\nRUN')=='OK')
ok('andere Terminals',b'_V' not in subprocess.run([exe],input=(S+'20 POKE V+21,1\nRUN\n').encode(),capture_output=True).stdout)

# ---- Steuerfolgen, am Nachbau mit Terminal
def term(lines,secs=3,env={}):
    pid,fd=pty.fork()
    if pid==0:
        import termios
        a=termios.tcgetattr(0); a[0]&=~termios.ICRNL; a[1]&=~termios.OPOST; a[3]&=~(termios.ECHO|termios.ICANON|termios.ISIG); termios.tcsetattr(0,0,a)
        os.environ.update(env); os.execv(vms,[vms])
    out=b''
    def rd(t):
        nonlocal out
        e=time.time()+t
        while time.time()<e:
            if select.select([fd],[],[],.02)[0]:
                try: out+=os.read(fd,9999)
                except OSError: return
    rd(.3)
    for l in lines: os.write(fd,l.encode()+b'\r'); rd(.1)
    rd(secs); os.write(fd,b'\x1a'); rd(.5); os.close(fd); os.waitpid(pid,0)
    return [m.decode() for m in re.findall(rb'\x1b_(.*?)\x1b\\',out)]
P=S.strip().split('\n')
f=term(P+['20 POKE V,100:POKE V+1,90:POKE V+39,1:POKE V+21,1','30 FOR K=1 TO 40:POKE V,100+K:T=TI','40 IF TI<T+2 THEN 40','50 NEXT','60 BANK 0:POKE 832,0:BANK 15:POKE V+32,3','RUN'])
v=[x for x in f if x[0]=='V']
state={}; ptr={}; blocks={}; times=[]
for x in v:
    if x=='VR': continue
    assert re.fullmatch(r'V@[0-9A-F]{4}(M[0-9A-F]{128}|P[0-7][0-9A-F]{2}|[0-9A-F]{4})+',x),x
    assert len(x)<=210
    times.append(int(x[2:6],16)); i=6
    while i<len(x):
        if x[i]=='M': blocks[int(x[i+1:i+3],16)]=x[i+3:i+129]; i+=129
        elif x[i]=='P': ptr[int(x[i+1])]=int(x[i+2:i+4],16); i+=4
        else: state[int(x[i:i+2],16)]=int(x[i+2:i+4],16); i+=4
ok('Endzustand',state=={0:140,1:90,21:1,39:1} and ptr=={i:13 for i in range(8)})
ok('Muster geaendert',list(blocks)==[13] and blocks[13]=='00'+'FF'*62)
ok('hoechstens 50 Bilder/s',len(times)>20 and all((b-a)%65536>=20 for a,b in zip(times[:-1],times[1:-1])))     # das letzte kommt bei READY sofort
ok('am Ende alles weg',f and v[-1]=='VR' and not any(x[0]=='S' for x in f))
ok('fremdes Terminal',not term(P+['20 POKE V+21,1','RUN'],1,{'STUB_DA':'\x1b[?1;2c'}))
f=term(P+['20 POKE V+21,1:POKE 55808,1:POKE V,9:POKE 55809,1:FOR K=1 TO 60:POKE V,K:POKE 55808,K:NEXT','RUN'],2)
t=[int(x[2:6],16) for x in f if x[1]=='@']
ok('Uhr von Ton und Sprites laeuft vorwaerts',any(x[0]=='S' for x in f) and any(x[0]=='V' for x in f) and t==sorted(t))
sys.exit(bad)
