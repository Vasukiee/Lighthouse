"""La giostra intera: due tracce lunghe uguali che ricominciano senza stacco, calma e piena, più il carillon che si scarica.
Uso: python3 giostra_intera.py CARTELLA calma|piena|fine|monta. Sessantaquattro battute: tema, risposta, il giro nuovo, la ninna nanna da sola, e di nuovo.
Calma e piena stanno sempre allo stesso punto: il gioco passa dall'una all'altra dopo il primo canto. A ogni canto dopo basta alzarla di
mezzo tono con la velocità: una giostra caricata troppo corre anche."""
import sys,os,subprocess
import numpy as np
import musica as M
from musica import E,EM,C_,B7,F_,AM,G_
A=(M.TUNE,M.CHORD)
B=([[(0,2,81),(2,1,84),(3,3,88)],[(0,2,83),(2,1,79),(3,3,76)],[(0,2,77),(2,1,81),(3,3,84)],[(0,2,83),(2,2,75)],[(0,1,84),(1,1,83),(2,1,84),(3,3,91)],[(0,1,83),(1,1,81),(2,1,83),(3,3,86)],[(0,3,87),(3,1,90),(4,1,87),(5,1,84)],[(0,4,83)]],[AM,EM,F_,B7,C_,G_,B7,B7])
# tema, tema, nuovo, tema; poi la ninna nanna (solo carillon), tema, nuovo, tema
FORM=[(A,"t"),(A,"t"),(B,"n"),(A,"t"),(A,"solo"),(A,"t"),(B,"n"),(A,"t")]; WHOLE=sum(M.LONG)*E*len(FORM); TAIL=3.5; TOTAL=WHOLE+TAIL
TOP={EM:76,C_:79,B7:75,F_:77,AM:81,G_:79}; UNDER={EM:71,C_:72,B7:69,F_:69,AM:72,G_:74}                # due voci per terze e seste, mai in semitono con l'accordo
def parts(full):
    box,cel,piz,bas,acc,tic,bell,hi,lo,cel2=[],[],[],[],[],[],[],[],[],[]; t=0; r=np.random.default_rng(3)
    for q,((tune,road),how) in enumerate(FORM):
        solo=how=="solo"
        for b in range(8):
            c=road[b]; n=M.LONG[b]
            for s,d,m in tune[b]:
                box.append((t+s*E+r.uniform(0,.008),d*E+.5,m,(98 if s==0 else 80)-(14 if solo else 0))); full and not solo and cel.append((t+s*E+.012,d*E+.3,m-12,70))
            if not solo:
                cel2+=[(t+(s+.5)*E,.3,c[1+(s%3)]+24,46) for s in range(n)]; bas.append((t,E*1.6,c[0],100)); piz+=[(t+s*E,.25,m,84) for s in(2,4) if s<n for m in c[1:]]; acc+=[(t,n*E*.97,c[1],66),(t,n*E*.97,c[3],58)]
            tic+=[(t+s*E,.1,76 if s%2==0 else 77,(90 if s==0 else 52)-(20 if solo else 0)) for s in range(0,n,1 if full and not solo else 2)]
            if full and not solo:
                b%2==0 and bell.append((t,2.5,c[0]+24,84)); hi.append((t,n*E,TOP[c],1. if how=="n" else .85)); lo.append((t,n*E,UNDER[c],.9))
            t+=n*E
    W=M.wobble; P=[(W(M.play(10,box,TOTAL)),1.,.55),(M.play(45,piz,TOTAL),.50,.35),(M.play(32,bas,TOTAL),.60,.15),(M.filt(W(M.play(21,acc,TOTAL),.005,1.3),M.hi(250)),.20,.4),(M.play(0,tic,TOTAL,True),.16,.5),(W(M.play(8,cel2+(cel if full else []),TOTAL),.003),.42,.7)]
    if full: P+=[(M.play(14,bell,TOTAL),.40,.8),(M.throat(hi,TOTAL,"auoeaoua","intera1",5),.52,.9),(M.throat(lo,TOTAL,"ouaoeuoa","intera2",4,.98),.36,.9)]
    return P
def loop(x): n=round(WHOLE*M.R); y=x[:n].copy(); y[:len(x)-n]+=x[n:]; return y             # le code dell'ultima battuta rientrano dall'inizio
def main(out,what):
    if what in("calma","piena"): x=loop(M.mix(parts(what=="piena"),TOTAL)); np.save(f"{out}/{what}.npy",x*M.level(x,-24. if what=="calma" else -23.)); print(what,round(len(x)/M.R,2),"s, giunta",round(float(abs(x[0]-x[-1])/np.abs(np.diff(x)).max()),3))
    elif what=="fine": x,_=M.slows(0,7.); np.save(f"{out}/fine.npy",x*M.level(x[:3*M.R],-25.))
    else:
        import canto as V
        c,f,e=(np.load(f"{out}/{n}.npy") for n in("calma","piena","fine")); up=lambda x,k:np.interp(np.arange(0,len(x)-1,2**(k/12)),np.arange(len(x)),x); s=sum(M.LONG)*E; o=np.zeros(int(80*M.R)); at=0.
        def put(x,d): nonlocal_[0]=nonlocal_[0]; M.put(o,nonlocal_[0],M.edge(x,0,d)); nonlocal_[0]+=d
        nonlocal_=[0.]; R=M.R
        # Come in uno scontro: calma, canto, piena mezzo tono su, canto, piena un tono su, e cade.
        put(c[:int(2*s*R)],2*s); M.put(o,nonlocal_[0],M.chant(1)*.62); nonlocal_[0]+=3.25; p=up(f[int(2*s*R):],1); put(p,2*s/2**(1/12)); M.put(o,nonlocal_[0],M.chant(2)*.62); nonlocal_[0]+=3.25; p=up(f[int(5*s*R):],2); put(p,2.5*s/2**(2/12)); M.put(o,nonlocal_[0],up(e,2)); nonlocal_[0]+=7
        o=M.soft(o[:int(nonlocal_[0]*R)]); M.save(o,out+"/scontro.wav"); H=os.path.dirname(os.path.abspath(__file__)); subprocess.check_call(["ffmpeg","-loglevel","error","-y","-i",out+"/scontro.wav","-b:a","192k",H+"/../../129-nenia-giostra-intera.mp3"]); print("scontro",round(len(o)/R,1),"picco",round(float(abs(o).max()),2),[round(20*np.log10(np.sqrt(np.mean(o[i*R:(i+1)*R]**2))+1e-6)) for i in range(0,len(o)//R)])
if __name__=="__main__": main(sys.argv[1],sys.argv[2])
