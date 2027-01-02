"""Due prove del canto della Nenia, due secondi e mezzo l'una. Uso: python3 canto.py CARTELLA. Solo numpy e ffmpeg.
Ogni prova si sente tre volte, come in tre canti dello stesso scontro: ogni volta mezzo tono più su."""
import os,sys,wave,subprocess,importlib.util
import numpy as np
HERE=os.path.dirname(os.path.abspath(__file__))
sp=importlib.util.spec_from_file_location("pesc",os.path.join(HERE,"strumenti.py")); M=importlib.util.module_from_spec(sp); sp.loader.exec_module(M)
R,rng_of,secs,smooth,rms,low,high,bell,ring,drift,hz=M.RATE,M.rng_of,M.secs,M.smooth,M.rms,M.low,M.high,M.bell,M.ring,M.drift,M.hz
VOWELS={"a":((850,.9,1.),(1250,.9,.6),(2900,.5,.22)),"o":((470,.9,1.),(840,.8,.55),(2700,.5,.12)),"u":((340,.9,1.),(700,.8,.3),(2500,.5,.06)),"e":((520,.9,1.),(2100,.5,.4),(2900,.5,.2))}
def track(points,n):
    """(tempo, valore) → una curva morbida."""
    t=secs(n); ts,vs=zip(*points); i=np.clip(np.searchsorted(ts,t,"right")-1,0,len(ts)-2); a=np.array(ts)[i]; b=np.array(ts)[i+1]; u=smooth((t-a)/(b-a)); return np.array(vs)[i]*(1-u)+np.array(vs)[i+1]*u
def sing(pitch,force,vowels,rng,vibrato=.35,breath=.12,size=1.,rough=0.):
    """Una gola sola: armoniche pesate dalle vocali, che cambiano mentre canta; vibrato che arriva tardi, e fiato."""
    n=len(pitch); t=secs(n); late=smooth((t-.5)/.6); p=pitch+vibrato*late*np.sin(2*np.pi*(5.3*t+.25*drift(n,2,rng)))+.07*drift(n,5,rng)+rough*drift(n,38,rng)
    f=hz(p); ph=2*np.pi*np.cumsum(f)/R; o=np.zeros(n); air=np.zeros(n); w=[track([(a,1. if v==k else 0.) for a,v in vowels],n) for k in VOWELS]
    for h in range(1,26):
        fh=f*h; amp=sum(wk*sum(l*np.exp(-.5*(np.log2(np.maximum(fh,1)/(f0*size))/(width*.32))**2) for f0,width,l in VOWELS[k]) for wk,k in zip(w,VOWELS))
        o+=np.sin(ph*h+h*h*.4)/h**.55*(amp+.05/h)*(fh<8000)
    x=rng.standard_normal(n)
    for wk,k in zip(w,VOWELS): air+=wk*sum(l*ring(x,bell(f0*size,.3)) for f0,_,l in VOWELS[k])
    return (o/rms(o)+breath*air/rms(air)*(1+.5*drift(n,20,rng)))*force
def pipe(pitch,force,rng):
    """Il flauto doppio dei funerali: canna stretta, un poco nasale."""
    n=len(pitch); t=secs(n); f=hz(pitch+.05*drift(n,4,rng)); ph=2*np.pi*np.cumsum(f)/R; o=sum(np.sin(ph*h+h)*l*low(2600)(f*h) for h,l in((1,1.),(2,.25),(3,.55),(4,.12),(5,.3),(7,.12))); return o*force
L=2.5
def solo(k):
    """1. Una voce sola. Prende fiato, sale, si spezza in alto e scivola giù senza arrivare in fondo; sotto, il flauto fermo."""
    n=int((L+.5)*R); rng=rng_of("solo",k); t=secs(n); up=k
    p=track([(0,64+up),(.28,64+up),(.5,71+up),(.95,72+up),(1.05,71+up),(1.35,71.5+up),(1.6,67+up),(1.95,67+up),(2.15,65+up),(2.55,64.5+up),(3.1,63+up)],n)
    a=track([(0,0),(.16,.25),(.5,.9),(.98,1.),(1.04,.35),(1.15,.9),(1.55,.8),(1.95,.75),(2.25,.6),(2.55,.25),(2.85,0),(3.1,0)],n)
    o=sing(p,a,[(0,"u"),(.3,"u"),(.55,"a"),(1.3,"a"),(1.7,"o"),(2.2,"o"),(2.6,"u"),(3.1,"u")],rng,.38,.10,1.06,.05)
    for m,l in((52+up,.26),(59+up,.20)): o+=pipe(np.full(n,float(m)),l*track([(0,0),(.35,1),(2.1,1),(2.7,0),(3.1,0)],n),rng_of("tibia",k,m))
    gasp=ring(rng.standard_normal(n),bell(1500,.6)); return o+.25*gasp/rms(gasp)*np.exp(-.5*((t-.12)/.05)**2)
def voices(k):
    """2. Lei chiama, e dal velo rispondono: voci basse che salgono tutte insieme fino a lei, di più quanti più sono."""
    n=int((L+.5)*R); rng=rng_of("voci",k); up=k
    p=track([(0,69+up),(.12,69+up),(.3,72+up),(.62,71+up),(.95,67+up),(1.3,67+up),(2.3,71+up),(3.1,71+up)],n); a=track([(0,0),(.1,.7),(.35,1.),(.8,.7),(1.1,.28),(1.5,.3),(2.25,.8),(2.5,.7),(2.68,0),(3.1,0)],n)
    o=sing(p,a,[(0,"a"),(.6,"a"),(1.,"o"),(1.8,"o"),(2.3,"a"),(3.1,"a")],rng,.3,.12,1.06,.05); crowd=np.zeros(n); many=(3,6,10)[k]
    for i in range(many):
        g=rng_of("gola",k,i); to=(47,52,55,59,64,67)[i%6]+up+g.uniform(-.25,.25); at=.75+.45*g.random(); start=to-g.uniform(4,8)
        q=track([(0,start),(at,start),(2.2+g.uniform(-.1,.1),to),(3.1,to)],n); v=track([(0,0),(at,0),(at+.5,.35),(2.35,1.),(2.55,.9),(2.72+.08*g.random(),0),(3.1,0)],n)
        crowd+=sing(q,v,[(0,"u"),(1.4,"u"),(2.3,"o"),(3.1,"o")],g,.2,.35,g.uniform(.82,1.),.18)
    return o+.95*crowd/np.sqrt(many)*(1+.12*k)
def finish(x,strength=-15.5):
    x=ring(x,lambda f:high(110)(f)*low(6500)(f)); wet=M.wet(np.concatenate([x,np.zeros(int(1.6*R))]),M.room("grotta",2.2)); x=np.concatenate([x,np.zeros(int(1.6*R))])+.22*wet*rms(x)/rms(wet)
    k=int(.05*R); g=10**(strength/20)/np.sqrt(np.convolve(x*x,np.ones(k)/k,"same").max()); return x*min(g,10**(-7/20)/np.abs(x).max())
def main(folder):
    os.makedirs(folder,exist_ok=True)
    for num,name,make in((120,"una-voce",solo),(121,"rispondono",voices)):
        o=np.zeros(int(16.5*R)); ph=lambda y:ring(y,high(300,3))
        for k in range(3): x=finish(make(k)); i=int((.5+5.2*k)*R); o[i:i+len(x)]+=x[:len(o)-i]; kk=int(.05*R); pk=lambda y:round(20*np.log10(np.sqrt(np.convolve(y*y,np.ones(kk)/kk,"same").max())),1); print(name,k+1,"forza",pk(x),"sul telefono",pk(ph(x)),"picco",round(20*np.log10(np.abs(x).max()),1),"durata vera",round(np.nonzero(np.abs(x)>.03*np.abs(x).max())[0][-1]/R,2))
        water=M.water(len(o),4,"nenia"); o+=.006*water/rms(water); p=f"{folder}/{name}.wav"; d=np.clip(np.round(o*32767),-32768,32767).astype("<i2")
        with wave.open(p,"wb") as w: w.setnchannels(1);w.setsampwidth(2);w.setframerate(R);w.writeframes(d.tobytes())
        subprocess.check_call(["ffmpeg","-loglevel","error","-y","-i",p,"-b:a","160k",os.path.join(HERE,f"../../{num}-nenia-canto-{num-119}-{name}.mp3")]); subprocess.check_call(["ffmpeg","-loglevel","error","-y","-i",p,"-lavfi","showspectrumpic=s=1000x330:scale=log:stop=5000:legend=0",f"{folder}/{name}.png"])
if __name__=="__main__": main(sys.argv[1])
