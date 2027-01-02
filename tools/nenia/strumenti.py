#!/usr/bin/env python3
"""Gli strumenti comuni, nati con il brano del Pescatore: qui ci sono ancora le sue due bozze. Uso: python3 brani.py CARTELLA. Solo numpy; ffmpeg per l'mp3.
Come gli altri brani: 22050 Hz mono, -26 LUFS, ciclo chiuso (code, stanza e acqua rientrano dall'inizio), semi fissi."""
import os, subprocess, sys, wave, zlib
import numpy as np
RATE=22050; TARGET=-26.0
def hz(m): return 440.0*2.0**((np.asarray(m,float)-69)/12)
def rng_of(*k): return np.random.default_rng(zlib.crc32(repr(k).encode()))
def secs(n): return np.arange(n)/RATE
def smooth(u): u=np.clip(u,0,1); return .5-.5*np.cos(np.pi*u)
def rms(x): return np.sqrt(np.mean(x*x))+1e-12
def low(f0,o=2): return lambda f:1/np.sqrt(1+(f/f0)**(2*o))
def high(f0,o=2): return lambda f:1/np.sqrt(1+(f0/np.maximum(f,1e-3))**(2*o))
def bell(f0,w): return lambda f:np.exp(-.5*(np.log2(np.maximum(f,1)/f0)/w)**2)
def ring(x,g): return np.fft.irfft(np.fft.rfft(x)*g(np.fft.rfftfreq(len(x),1/RATE)),len(x))
def drift(n,rate,rng):
    p=rng.uniform(-1,1,int(n/RATE*rate)+4); x=secs(n)*rate; i=x.astype(int); u=smooth(x-i)
    return p[i]*(1-u)+p[i+1]*u
def put(out,at,x):
    np.add.at(out,(int(at*RATE)+np.arange(len(x)))%len(out),x)
def room(seed,length=4.5):
    rng=rng_of("stanza",seed); n=int(length*RATE); t=secs(n); o=np.zeros(n)
    for f0,w,rt,l in((190,.5,2.4,.4),(420,.6,3.2,1.),(950,.6,2.5,.7),(2000,.5,1.2,.18)):
        x=ring(rng.standard_normal(n),bell(f0,w)); o+=l*x/rms(x)*np.exp(-6.9*t/rt)
    o*=smooth(t/.045)*(1-smooth((t-length+.8)/.8)); o=np.concatenate([np.zeros(int(.03*RATE)),o])
    f=np.fft.rfftfreq(len(o),1/RATE); return o/np.sqrt(np.mean(np.abs(np.fft.rfft(o))[(f>200)&(f<900)]**2))
def wet(x,ir): return np.fft.irfft(np.fft.rfft(x)*np.fft.rfft(ir,len(x)),len(x))
def water(N,swells,seed):
    """Acqua contro lo scafo: larghe ondate lente, un numero intero in un giro."""
    o=np.zeros(N); u=np.arange(N)/N
    for i,(f0,w,l) in enumerate(((260,.45,1.),(520,.4,.6),(1100,.4,.22))):
        b=ring(rng_of("acqua",seed,i).standard_normal(N),bell(f0,w))
        o+=l*b/rms(b)*(.35+.65*(.5+.5*np.sin(2*np.pi*(swells*u+.13*i)))**2)
    return o
def line(notes,n,glide=.10):
    """(attesa, durata, altezza, forza) → altezza e forza in ogni istante, legate."""
    t=secs(n); p=np.full(n,float(notes[0][2])); a=np.zeros(n)
    for i,(at,dur,m,v) in enumerate(notes):
        if i: p+=(m-notes[i-1][2])*smooth((t-at+glide/2)/glide)
        a=np.maximum(a,v*smooth((t-at+.03)/.16)*(1-smooth((t-at-dur+.02)/.22)))
    return p,a
# --- strumenti ---
def viola(notes,rng):
    """Arco vecchio su corda grave: attacco lento, vibrato che arriva tardi, un po' di crine."""
    n=int((max(a+d for a,d,_,_ in notes)+1.)*RATE); p,a=line(notes,n); t=secs(n)
    late=np.zeros(n)
    for at,dur,_,_ in notes: late+=smooth((t-at-.45)/.9)*(t>=at)*(t<at+dur)
    k=np.ones(int(.08*RATE)); late=np.convolve(late,k/k.sum(),"same")
    p=p+.16*late*np.sin(2*np.pi*(4.6*t+.3*np.cumsum(drift(n,1,rng))/RATE))+.05*drift(n,2,rng)
    f=hz(p); turn=2*np.pi*np.cumsum(f)/RATE; o=np.zeros(n)
    for h in range(1,26):
        fh=f*h; body=.35+1.1*bell(290,.35)(fh)+.9*bell(480,.3)(fh)+.5*bell(1150,.35)(fh)
        o+=np.sin(turn*h+h*h*.7)/h**.8*body*low(2300,1.5)(fh)*(fh<5200)*a**(1+.035*h)
    hair=ring(rng.standard_normal(n),lambda q:bell(1500,.8)(q)); return o+.05*hair/rms(hair)*a*(1+.4*drift(n,9,rng))
def pluck(m,v,rng,ring_s=5.):
    """Corda di budello presa piano."""
    f=hz(m); n=int(ring_s*RATE); t=secs(n); o=np.zeros(n); base=2.2*(220/f)**.4
    for k in range(1,16):
        fk=f*k*np.sqrt(1+6e-5*k*k)
        if fk>4200: break
        o+=np.sin(np.pi*k*.31)/k**1.15*low(900+600*v,1.4)(fk)*np.exp(-t/(base/(1+.3*(k-1))))*np.sin(2*np.pi*fk*t+(0 if k==1 else rng.uniform(-.8,.8)))
    return v*o*smooth(t/.012)*(1-smooth((t-ring_s+.5)/.5))
def voice(notes,rng,dark=1.):
    """Uomini che cantano a bocca chiusa."""
    n=int((max(a+d for a,d,_,_ in notes)+1.)*RATE); p,a=line(notes,n,.18); t=secs(n); o=np.zeros(n)
    for s in range(3):
        q=p+.07*(s-1)+.09*np.sin(2*np.pi*((4.3+.35*s)*t+rng.uniform()))*smooth((t-.5)/1.5)+.08*drift(n,1.7,rng)
        f=hz(q); turn=2*np.pi*np.cumsum(f)/RATE
        for h in range(1,18):
            fh=f*h; o+=np.sin(turn*h+rng.uniform(0,6))/h**1.25*(.25+1.3*bell(310,.42)(fh)+.75*bell(720,.34)(fh)+.16*bell(2300,.3)(fh))*low(2000*dark,1.5)(fh)
    air=ring(rng.standard_normal(n),bell(700,.7)); return (o+.05*air/rms(air))*a**1.15
def buoy(m,v,rng):
    """La campana di una boa, lontana: il battaglio la prende quando vuole il mare."""
    n=int(9*RATE); t=secs(n); f=hz(m); o=np.zeros(n)
    for r,l,d in((.5,.5,4.2),(1,1.,3.2),(1.19,.55,2.3),(1.5,.4,1.8),(2,.55,1.5),(2.52,.2,.8),(3.01,.15,.6)):
        for b in(-.4,.5): o+=.5*l*np.exp(-t/d)*np.sin(2*np.pi*(f*r+b)*t+rng.uniform(0,6))
    return v*o*smooth(t/.006)*(1-smooth((t-8)/1))
# --- brani ---
E_=.54; BAR=6*E_
def lenza():
    """I. «La lenza»: una ballata di mare in sei ottavi, per viola sola e corde pizzicate che dondolano."""
    N=int(36*BAR*RATE); mel=np.zeros(N); plk=np.zeros(N)
    A=[(0,2,62),(2,1,64),(3,3,65),(6,2,64),(8,1,62),(9,3,57),(12,2,60),(14,1,62),(15,2,64),(17,1,60),(18,5.2,62)]
    A2=[(0,2,62),(2,1,64),(3,2,65),(5,1,67),(6,3,69),(9,2,67),(11,1,65),(12,2,64),(14,1,60),(15,2,62),(17,1,64),(18,5.2,62)]
    B1=[(0,3,69),(3,3,72),(6,2,70),(8,1,69),(9,3,67),(12,2,65),(14,1,67),(15,2,69),(17,1,65),(18,5,64)]
    B2=[(0,3,65),(3,2,64),(5,1,62),(6,3,60),(9,3,57),(12,2,58),(14,1,60),(15,2,62),(17,1,64),(18,5.4,62)]
    for j,(bar,ph,v,up) in enumerate(((4,A,.72,0),(10,A2,.82,0),(17,B1,.92,0),(21,B2,.80,0),(29,A,.60,-12))):
        rng=rng_of("viola",j); notes=[]
        for i,(s,d,m) in enumerate(ph):
            # Il primo ottavo di ogni mezza battuta pesa un po' di più, e la mano non è un orologio.
            late=rng.uniform(-.015,.035); notes.append((max(0,s*E_+late),d*E_*.97,m+up,v*(1 if s%3==0 else .86)))
        put(mel,bar*BAR,viola(notes,rng))
    Dm,Am,C,F,Gm,Bb=(50,57,62,65),(45,57,60,64),(48,55,60,64),(53,57,60,65),(43,55,58,62),(46,53,58,62)
    D5=(50,57,62,57)
    ch=[D5,D5,D5,Am]+[Dm,Am,C,Dm]+[D5,Am]+[Dm,F,C,Dm]+[D5,Bb,Am]+[F,Gm,Dm,Am]+[Dm,F,Bb,Dm]+[D5,Bb,C,D5]+[Dm,Am,C,Dm]+[D5,Am,D5]
    assert len(ch)==36
    for b,c in enumerate(ch):
        rng=rng_of("corde",b); sparse=b in(8,16,27,34)
        for e,i,v in((0,0,.62),(2,1,.36),(3,2,.46),(5,3 if b%2 else 1,.32)):
            if sparse and e in(2,5): continue
            put(plk,b*BAR+e*E_+rng.uniform(0,.03)+.02,pluck(c[i],v*rng.uniform(.88,1.08),rng))
    return N,[(mel,1.,.40),(plk,.55,.45),(water(N,18,"lenza"),.24,0)]
def boa():
    """II. «La boa»: uomini a bocca chiusa, uno chiama e gli altri rispondono; una campana di boa suona quando vuole il mare."""
    N=int(120*RATE); one=np.zeros(N); all_=np.zeros(N); b=np.zeros(N); low_=np.zeros(N)
    def phrase(ns):
        out=[];t=0
        for d,m,v in ns: out.append((t,d*.98,m,v)); t+=d
        return out
    calls=[(3,[(2.2,50,.7),(1.1,53,.75),(1.1,55,.8),(4.2,57,.9)]),
           (29,[(2.2,60,.85),(1.1,57,.8),(1.1,55,.75),(2.2,53,.75),(1.1,55,.7),(4.2,50,.7)]),
           (71,[(2.2,62,.85),(1.1,64,.85),(2.2,65,.95),(1.1,64,.85),(1.1,60,.75),(4.4,62,.8)]),
           (107,[(2.2,57,.65),(1.1,55,.65),(1.1,53,.6),(5,50,.6)])]
    answers=[(14,[(3.3,(50,57,62)),(2.2,(48,55,64)),(5.5,(50,57,65))]),
             (43.5,[(3.3,(46,53,62)),(3.3,(48,55,64)),(6.6,(50,57,62))]),
             (86,[(3.3,(53,60,65)),(2.2,(48,55,64)),(3.3,(46,53,62)),(6.0,(45,52,57))])]
    for i,(at,ns) in enumerate(calls): put(one,at,voice(phrase(ns),rng_of("uno",i),1.15))
    for i,(at,cs) in enumerate(answers):
        for v in range(3): put(all_,at+.05*v,voice(phrase([(d,c[v],(.8,.7,.75)[v]) for d,c in cs]),rng_of("tutti",i,v),.9))
    for i,(at,m,v) in enumerate(((.6,69,.5),(11.6,69,.35),(13.0,74,.28),(26.0,69,.5),(40.6,74,.4),(41.9,69,.3),(57.5,69,.5),(61.3,74,.4),(65.0,69,.45),(66.2,62,.35),(83.4,69,.45),(102.5,74,.35),(104.1,69,.45),(117.2,62,.35))):
        put(b,at,buoy(m,v,rng_of("boa",i)))
    for i,(at,m) in enumerate(((3,38),(14,38),(19.5,38),(29,45),(38,38),(43.5,46),(46.8,48),(50.1,50),(57.5,50),(64,45),(71,50),(80,43),(86,41),(91.5,46),(95,45),(107,38),(113,45))):
        put(low_,at,pluck(m+12 if m<43 else m,.6,rng_of("corda",i),7)); put(low_,at+1.1,pluck(57,.28,rng_of("corda2",i),6))
    return N,[(one,.85,.5),(all_,1.,.6),(b,.42,.9),(low_,.42,.5),(water(N,15,"boa"),.27,0)]
# --- livello ---
def lufs(x):
    f=np.fft.rfftfreq(len(x),1/RATE); sh=10**(4/20*(1/(1+(1682/np.maximum(f,1))**4)))
    y=np.fft.irfft(np.fft.rfft(x)*sh*high(38)(f),len(x)); part,hop=int(.4*RATE),int(.1*RATE)
    c=np.concatenate([[0],np.cumsum(y*y)]); p=(c[part:]-c[:-part])[::hop]/part
    p=p[-.691+10*np.log10(p+1e-12)>-70]; p=p[p>p.mean()*.1]; return -.691+10*np.log10(p.mean())
def soft(x,knee=.19,top=.315):
    o=np.maximum(np.abs(x)-knee,0); r=top-knee; return np.sign(x)*(np.minimum(np.abs(x),knee)+r*np.tanh(o/r))
def main(folder):
    os.makedirs(folder,exist_ok=True); hall=room("nave")
    for name,make in(("lenza",lenza),("boa",boa)):
        N,parts=make(); mix=np.zeros(N)
        for x,level,w in parts:
            y=x+(w*wet(x,hall) if w else 0); y=ring(y,lambda f:high(75)(f)*(.45+.55*low(1700)(f))*low(6000)(f)); active=np.abs(y)>.02*np.max(np.abs(y))
            mix+=level*y/rms(y[active])
        for _ in range(4): mix*=10**((TARGET-lufs(soft(mix)))/20)
        y=soft(mix); print(name,round(N/RATE,1),"s, LUFS",round(lufs(y),1),"picco",round(float(np.max(np.abs(y))),3),"giunta",round(float(abs(y[0]-y[-1])),4))
        d=np.clip(np.round(y*32767+rng_of("d",name).uniform(-.5,.5,N)),-32768,32767).astype("<i2")
        with wave.open(f"{folder}/{name}.wav","wb") as o: o.setnchannels(1);o.setsampwidth(2);o.setframerate(RATE);o.writeframes(d.tobytes())
if __name__=="__main__": main(sys.argv[1])
