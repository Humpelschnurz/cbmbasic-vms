"""Zufallstest des Bildschirmeditors: python3 editor.py PROGRAMM SAAT (braucht pyte).
Nach CTRL/C zeichnet BASIC den Schirm neu; er muss gleich bleiben."""
import random
import sys,os,pty,select,time,termios,struct,fcntl,pyte
exe=sys.argv[1]
def vms(e):
    if 'vms' in e:
        a=termios.tcgetattr(0); a[0]&=~termios.ICRNL; a[1]&=~termios.OPOST; a[3]&=~(termios.ECHO|termios.ICANON); termios.tcsetattr(0,0,a)
class T:
    def __init__(s,rows=30,cols=100):
        s.pid,s.fd=pty.fork()
        if s.pid==0:
            os.environ['ASAN_OPTIONS']='detect_leaks=0'; time.sleep(.1); vms(exe); os.chdir('/tmp/e1d'); os.execv(exe,[exe])
        fcntl.ioctl(s.fd,termios.TIOCSWINSZ,struct.pack('HHHH',rows,cols,0,0))
        s.sc=pyte.Screen(cols,rows); s.st=pyte.ByteStream(s.sc); s.rd(.5)
    def rd(s,t=.12):
        e=time.time()+t
        while time.time()<e:
            if select.select([s.fd],[],[],.02)[0]:
                try: s.st.feed(os.read(s.fd,9999))
                except OSError: return
    def k(s,x,t=.12): os.write(s.fd,x.encode('latin1')); s.rd(t)
    def show(s,m=''):
        print('---',m,'cur',s.sc.cursor.y,s.sc.cursor.x); print('\n'.join(l.rstrip() for l in s.sc.display).rstrip())
os.makedirs('/tmp/e1d',exist_ok=True)
U,D,R,L='\x1b[A','\x1b[B','\x1b[C','\x1b[D'
seed=int(sys.argv[2]); random.seed(seed)

R_,C_=random.choice([(24,80),(30,100),(25,80),(50,132)])
t=T(R_,C_); keys=[U]*4+[D]*3+[R]*4+[L]*4+['\x7f']*4+['\x1b[2~']*4+['\x1b[3~']*2+['\x1b[1~','\x15']
for i in range(40):
    s=''.join(random.choice(keys) if random.random()<.5 else random.choice(['ab','x','REM '+'0123456789'*random.randrange(1,17),' ']) for _ in range(random.randrange(1,12)))
    if random.random()<.12: s+=random.choice(['\r','\rLIST\r','\x0310 REM '+'Q'*random.choice((60,73,74,150))+'\r'])
    t.k(s,.03)
t.k(U,.2); t.k('',.2)
A=[l.rstrip() for l in t.sc.display]; ca=(t.sc.cursor.y,t.sc.cursor.x)
t.k('\x03',.3); t.k(L+R,.3)
B=[l.rstrip() for l in t.sc.display]
n=min(R_,25)
ok = A[:n]==B[:n] or A[1:n]==B[:n-1]
print(seed,R_,C_,ca,'ok' if ok else 'ABWEICHUNG')
if not ok:
    for x,y in zip(A,B): print(('  ' if x==y else '! ')+x[:90].ljust(90)+'|'+y[:90])
os.write(t.fd,b'\x03'); os.write(t.fd,b'\rBYE\r')
