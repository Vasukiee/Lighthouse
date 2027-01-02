"""Due prove di musica per la Nenia, scritte da zero: A "La giostra", un carillon che zoppica; B "Il coro", archi e voci in una lingua che non c'è.
Uso: python3 musica.py CARTELLA. Strumenti da GeneralUser GS (vedi tools/disco.py), le voci sono quelle di canto.py.
La musica è in mi minore; ogni canto la porta mezzo tono più su, come il canto 121, che così ci sta dentro intonato."""
import os,sys,struct,subprocess,tempfile,glob
import numpy as np
import canto as V
BANK=glob.glob("/var/lib/flatpak/runtime/com.valvesoftware.Steam.CompatibilityTool.Proton-GE/x86_64/stable/active/files/files/share/soundfonts/GeneralUser-GS.sf2")[0]
R=44100; E=3.25/18                                                       # un ottavo: tre battute da sei durano quanto il silenzio del canto
def vl(n):
    o=[n&127]
    while n:=n>>7: o.append(n&127|128)
    return bytes(reversed(o))
def play(prog,notes,total,drums=False,bank=0,bend=None):
    """(quando, quanto, nota, forza) in secondi → suono."""
    ch=9 if drums else 0; ev=[(0,0,bytes((0xB0|ch,0,bank))),(0,1,bytes((0xC0|ch,prog)))]
    for at,d,m,v in notes: a=max(0,round(at*960)); ev+=[(a,3,bytes((0x90|ch,int(m),int(np.clip(v,1,127))))),(max(a+20,round((at+d)*960)),2,bytes((0x80|ch,int(m),0)))]
    for at,x in bend or (): q=int(np.clip(8192+x*4096,0,16383)); ev.append((round(at*960),2,bytes((0xE0|ch,q&127,q>>7))))
    ev.sort(key=lambda e:(e[0],e[1])); tr=b"\x00\xff\x51\x03"+(1000000).to_bytes(3,"big"); now=0
    for t,_,d in ev: tr+=vl(t-now)+d; now=t
    tr+=vl(960*3)+b"\xff\x2f\x00"
    with tempfile.TemporaryDirectory() as f:
        open(f+"/a.mid","wb").write(b"MThd"+struct.pack(">IHHH",6,0,1,960)+b"MTrk"+struct.pack(">I",len(tr))+tr); subprocess.run(["fluidsynth","-ni","-q","-R0","-C0","-g","0.5","-r",str(R),"-T","raw","-O","s16","-F",f+"/a.raw",BANK,f+"/a.mid"],check=True,capture_output=True); x=np.fromfile(f+"/a.raw","<i2").reshape(-1,2).mean(1)/32768
    n=int(total*R); return np.pad(x,(0,max(0,n-len(x))))[:n]
def rms(x): a=np.abs(x)>.02*np.abs(x).max(); return np.sqrt(np.mean(x[a]**2))+1e-9
def filt(x,g): return np.fft.irfft(np.fft.rfft(x)*g(np.maximum(np.fft.rfftfreq(len(x),1/R),1)),len(x))
lo=lambda f0:lambda f:1/np.sqrt(1+(f/f0)**4); hi=lambda f0:lambda f:1/np.sqrt(1+(f0/f)**4)
def hall(x,t=2.4,seed=1):
    n=int(t*R); r=np.random.default_rng(seed); ir=r.standard_normal(n)*np.exp(-6.9*np.arange(n)/R/t)*np.minimum(1,np.arange(n)/(.02*R)); ir=filt(ir,lambda f:lo(4200)(f)*hi(180)(f)); m=len(x)+n; y=np.fft.irfft(np.fft.rfft(x,m)*np.fft.rfft(ir,m),m)[:len(x)]; return y*rms(x)/rms(y)
def wobble(x,depth=.0035,rate=.9):
    """Un disco vecchio: l'altezza ondeggia appena."""
    t=np.arange(len(x))/R; depth*=.3; return np.interp(t+depth*np.sin(2*np.pi*rate*t)+depth*.12*np.sin(2*np.pi*3.1*t),t,x)   # una quindicina di centesimi: storto, non stonato
def throat(notes,total,vowels,key,many=4,size=1.05):
    """Un coro di donne: tante gole quasi insieme. vowels: una lettera per nota."""
    n=int((total+.2)*V.R); o=np.zeros(n)
    for i in range(many):
        r=V.rng_of("coro",key,i); off=r.uniform(-.02,.03); p=[(0,notes[0][2])]; a=[(0,0.)]; w=[(0,vowels[0])]
        for j,(at,d,m,v) in enumerate(notes):
            at=max(.02,at+off); p+=[(at,p[-1][1]),(at+.07,m)]; a+=[(at,a[-1][1]*.5),(at+.10,v),(at+max(.12,d*.8),v*.85),(at+max(.14,d*.97),.12*v)]; w+=[(at,w[-1][1]),(at+.09,vowels[j%len(vowels)])]
        for L_ in(p,a,w):
            for k in range(1,len(L_)):
                if L_[k][0]<=L_[k-1][0]: L_[k]=(L_[k-1][0]+.004,L_[k][1])
            L_.append((max(total+1,L_[-1][0]+.5),L_[-1][1] if L_ is not a else 0.))
        o+=V.sing(V.track(p,n)+r.uniform(-.07,.07),V.track(a,n),w,r,.28,.12,size*r.uniform(.95,1.06),.03)
    y=np.interp(np.arange(int(total*R))/R,np.arange(n)/V.R,o); return y
def mix(parts,total):
    o=np.zeros(int(total*R))
    for x,level,wet in parts: g=level/rms(x); o+=g*(x+wet*hall(x))
    return o
EM,C_,B7,F_,AM,G_,D_=(40,52,55,59),(36,55,60,64),(35,54,57,63),(41,53,57,60),(45,52,57,60),(43,55,59,62),(38,54,57,62)
# --- A. La giostra -----------------------------------------------------------------------------------------------------
TUNE=[[(0,3,83),(3,1,88),(4,1,87),(5,1,88)],[(0,3,91),(3,1,90),(4,1,88),(5,1,87)],[(0,2,88),(2,2,84),(4,1,81),(5,1,84)],[(0,2,83),(2,1,87),(3,1,90)],
      [(0,3,83),(3,1,88),(4,1,87),(5,1,88)],[(0,3,89),(3,1,88),(4,1,84),(5,1,81)],[(0,2,87),(2,2,90),(4,1,81),(5,1,83)],[(0,4,88)]]
CHORD=[EM,EM,C_,B7,EM,F_,B7,EM]; LONG=[6,6,6,4,6,6,6,4]                 # la quarta battuta perde un passo: la giostra zoppica
def giostra(bars,key,full,total,first=0):
    box,cel,piz,bas,acc,tic,bell,lead,vow=[],[],[],[],[],[],[],[],"auoeaoua"; t=0; r=np.random.default_rng(3+first)
    for b in range(first,first+bars):
        k=b%8; c=CHORD[k]; n=LONG[k]
        for s,d,m in TUNE[k]: box.append((t+s*E+r.uniform(0,.008),d*E+.5,m+key,98 if s==0 else 80)); full and cel.append((t+s*E+.012,d*E+.3,m+key-12,70))
        if not full and b>=first+2 or full: [cel.append((t+(s+.5)*E,.3,c[1+(s%3)]+key+24,46)) for s in range(n)]
        bas.append((t,E*1.6,c[0]+key,100)); [piz.append((t+s*E,.25,m+key,84)) for s in(2,4) if s<n for m in c[1:]]; acc.append((t,n*E*.97,c[1]+key,66)); acc.append((t,n*E*.97,c[3]+key,58))
        tic+=[(t+s*E,.1,76 if s%2==0 else 77,90 if s==0 else 52) for s in range(0,n,1 if full else 2)]
        if full and k%2==0: bell.append((t,2.5,c[0]+key+24,84))
        if full: m={EM:76,C_:79,B7:75,F_:77}[c]; lead.append((t,n*E,m+key-(0 if k%2 else 0),1.)); 
        t+=n*E
    P=[(wobble(play(10,box,total)),1.,.55),(play(45,piz,total),.50,.35),(play(32,bas,total),.60,.15),(filt(wobble(play(21,acc,total),.005,1.3),hi(250)),.20,.4),(play(0,tic,total,True),.16,.5),(wobble(play(8,cel,total),.003),.42,.7)]
    if full: P+=[(play(14,bell,total),.40,.8),(throat(lead,total,vow,"g%d"%key,5),.52,.9),(throat([(a,d,m-12 if m-12>60+key else m-5,v) for a,d,m,v in lead],total,vow[::-1],"h%d"%key,4,.98),.36,.9)]
    return mix(P,total),t
def slows(key,total,tail=7.):
    """La molla finisce: resta il carillon, sempre più lento, e si ferma prima dell'ultima nota."""
    t=0; out=[]; step=E*1.05
    for k in(4,5,6):
        for s,d,m in TUNE[k]: out.append((t,1.6,m+key,86-4*len(out))); t+=d*step; step*=1.075
    return mix([(wobble(play(10,out,total),.008,.7),.9,.9)],total),t
# --- B. Il coro --------------------------------------------------------------------------------------------------------
ROAD=[EM,C_,G_,D_,EM,C_,AM,B7]; HIGH_=[(76,79),(79,76),(74,79),(78,74),(76,83),(84,79),(81,76),(75,78)]
def coro(bars,key,full,total,first=0):
    ost,cel,bas,tim,harp,bell,vio,hi1,hi2=[],[],[],[],[],[],[],[],[]; t=0
    for b in range(first,first+bars):
        k=b%8; c=ROAD[k]; top=[c[1]+12,c[2]+12,c[3]+12]
        for s,i in enumerate((0,1,2,1,2,1)): ost.append((t+s*E,E*.75,top[i]+key,96 if s%3==0 else 72)); cel.append((t+s*E,E*.7,c[1+i]+key,90 if s%3==0 else 66)); harp.append((t+s*E,E*1.2,top[(i+1)%3]+key+12,62))
        bas+=[(t,E*2.8,c[0]+key,104),(t+3*E,E*2.6,c[0]+key+(0 if k%2 else 7),92)]
        if full: tim+=[(t,.5,41,112),(t+3*E,.4,41,84),(t+4*E,.3,45,70),(t+5*E,.3,45,88)]; k%2==0 and bell.append((t,3.,c[0]+key+24,92))
        a,z=HIGH_[k]; w=1. if full else .8; hi1+=[(t,3*E,a+key,w),(t+3*E,(3 if k%2 else 2)*E,z+key,w*.9)]+([] if k%2 else [(t+5*E,E,z+key-(1 if (z-2)%12 in(1,3,5,8,10) else 2),w*.8)]); hi2.append((t,6*E,c[2]+12+key,w))
        full and vio.append((t,6*E*.97,a+key+(12 if a<80 else 0),84)); t+=6*E
    P=[(play(48,[(a,d,m,v) for a,d,m,v in ost],total),.34,.5),(play(45,ost,total),.46,.4),(play(42,cel,total),.52,.3),(play(43,bas,total),.56,.2),(play(6,harp,total),.26,.5),(throat(hi1,total,"aieoauea","i%d"%key,6),.80 if full else .5,.9),(throat(hi2,total,"ouaoeuoa","l%d"%key,5,.97),.46 if full else .3,.9)]
    if full: P+=[(play(47,[(a,d,m,v) for a,d,m,v in tim],total),.62,.5),(play(14,bell,total),.42,.8),(play(40,vio,total),.24,.8)]
    return mix(P,total),t
def level(x,db):
    f=np.fft.rfftfreq(len(x),1/R); y=np.fft.irfft(np.fft.rfft(x)*10**(4/20*(1/(1+(1682/np.maximum(f,1))**4)))*hi(38)(np.maximum(f,1)),len(x)); n=int(.4*R); c=np.concatenate([[0],np.cumsum(y*y)]); p=(c[n:]-c[:-n])[::4410]/n; p=p[p>1e-7]; p=p[p>p.mean()*.1]; return 10**((db+.691-10*np.log10(p.mean()))/20)
def soft(x,top=.5): return np.tanh(x/top)*top
def save(x,p): import wave; w=wave.open(p,"wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes(np.clip(np.round(x*32767),-32768,32767).astype("<i2").tobytes()); w.close()
def chant(k): y=V.finish(V.voices(k)); return np.interp(np.arange(int(len(y)/V.R*R))/R,np.arange(len(y))/V.R,y)
def put(o,at,x): i=int(at*R); n=min(len(x),len(o)-i); o[i:i+n]+=x[:n]
def edge(x,a,b): n=int(.03*R); y=x[int(a*R):int(b*R)].copy(); y[:200]*=np.linspace(0,1,200); y[-n:]*=np.linspace(1,0,n); return y
def main(out):
    os.makedirs(out,exist_ok=True); H=os.path.dirname(os.path.abspath(__file__)); W=3.25; song=chant(1)
    for num,name,fn in((125,"giostra",giostra),(126,"coro",coro)):
        if len(sys.argv)>2 and sys.argv[2]!=name: continue
        calm,t1=fn(8,0,False,14.); big,t2=fn(16,1,True,24.); g=level(big[:int(t2*R)],-20.); end,_=slows(1,7.) ; ge=level(end[:3*R],-23.)
        whole=np.zeros(int((t1+W+t2+6.5)*R)); put(whole,0,edge(calm*g*1.05,0,t1)); put(whole,t1,song); put(whole,t1+W,edge(big*g,0,t2)); put(whole,t1+W+t2,end*ge); whole=soft(whole); save(whole,f"{out}/{name}.wav"); subprocess.check_call(["ffmpeg","-loglevel","error","-y","-i",f"{out}/{name}.wav","-b:a","192k",f"{H}/../../{num}-nenia-musica-{name}.mp3"])
        v=np.zeros(int(14.84*R)); put(v,0,edge(calm*g*1.05,t1-3.5,t1)); put(v,3.5,song); put(v,6.75,edge(big*g,0,3.25)); put(v,10.,end*ge); v[-int(.6*R):]*=np.linspace(1,0,int(.6*R)); save(soft(v),f"{out}/{name}_video.wav")
        print(name,"parti",round(t1,2),round(t2,2),"in tutto",round(len(whole)/R,1),"picco",round(float(np.abs(whole).max()),2),[round(20*np.log10(np.sqrt(np.mean(v[int(i*R/2):int((i+1)*R/2)]**2))+1e-6)) for i in range(29)])
        subprocess.check_call(["ffmpeg","-loglevel","error","-y","-i",f"{out}/{name}.wav","-lavfi","showspectrumpic=s=1400x380:scale=log:stop=8000:legend=0",f"{out}/{name}.png"])
if __name__=="__main__": main(sys.argv[1])
