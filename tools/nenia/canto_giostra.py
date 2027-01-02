"""Il canto della Nenia, secondo giro: la giostra si ferma e la sua melodia la continua lei, da sola.
Lo chiama per_il_gioco.py. Il carillon lontano che la segue è la versione scelta.
Il primo canto (121) era in un'altra melodia e saltava mezzo tono più su di colpo. Qui comincia nella tonalità della musica che si è appena
fermata, canta il tema, e sull'ultima nota sale di mezzo tono: è l'accordo che chiama la musica quando riparte.
Dal velo rispondono le voci, intonate, di più a ogni canto."""
import sys,os,subprocess
import numpy as np
import canto as V, musica as M
from musica import E,R
TOTAL=4.4; VOICES=(3,6,10)
def line(notes,total,glide=.055):
    """(quando, quanto, nota, forza, vocale) → altezza, forza e vocali, legate come le lega una voce."""
    n=int((total+.1)*V.R); p=[(0,notes[0][2])]; a=[(0,0.)]; w=[(0,notes[0][4])]
    for i,(t,d,m,v,o) in enumerate(notes):
        t=max(.01,t); p+=[(max(t-glide/2,p[-1][0]+.004),p[-1][1]),(t+glide/2+.004,m),(max(t+d-glide,t+glide),m)]; same=i>0
        a+=[(max(t,a[-1][0]+.004),a[-1][1]*(.72 if same else 1)),(t+.085,v),(t+max(.1,d*.9),v*.92)]; w+=[(max(t,w[-1][0]+.004),w[-1][1]),(t+.08,o)]
    t,d=notes[-1][0],notes[-1][1]; a+=[(t+d+.28,0.)]; 
    for L in(p,a,w):
        for k in range(1,len(L)):
            if L[k][0]<=L[k-1][0]: L[k]=(L[k-1][0]+.004,L[k][1])
        L.append((total+1,0. if L is a else L[-1][1]))
    return V.track(p,n),V.track(a,n),w
def chant(k,box=False):
    """k: il numero del canto, da 1. Parte nella tonalità di prima, k-1 mezzi toni sopra il mi minore, e finisce in quella dopo."""
    q=k-1; rng=V.rng_of("canto giostra",k)
    tune=[(.0,3*E,71,.85,"a"),(3*E,E,76,.95,"a"),(4*E,E,75,.85,"o"),(5*E,E,76,.9,"a"),(6*E,2*E,79,1.,"a"),(8*E,E,78,.9,"o"),(9*E,2.5*E,71,.95,"a"),(11.5*E,2.4*E,72,1.,"a")]   # quattordici ottavi: due secondi e mezzo, quanto canta nel gioco
    p,a,w=line([(t+.03,d,m+q,v,o) for t,d,m,v,o in tune],TOTAL); lead=V.sing(p,a,w,rng,.24,.13,1.08,.0)
    p2,a2,w2=line([(t+.045,d,m+q-12,v*.5,o) for t,d,m,v,o in tune],TOTAL); lead=lead+.22*V.sing(p2,a2,w2,V.rng_of("ombra",k),.2,.3,.96,.0)
    crowd=np.zeros(len(lead)); many=VOICES[min(k,3)-1]
    for i in range(many):
        g=V.rng_of("velo",k,i); em,b7,c7=(52,59,64,67)[i%4],(54,59,63,69)[i%4],(55,60,64,70)[i%4]; late=.25*g.random()
        p,a,w=line([(5*E+late,4*E-late,em+q,.42,"u"),(9*E,2.5*E,b7+q,.75,"o"),(11.5*E,2.5*E,c7+q,1.,"o")],TOTAL,.12); crowd+=V.sing(p+g.uniform(-.06,.06),a,w,g,.16,.30,g.uniform(.86,1.02),.0)
    x=lead/M.rms(lead)+.62*crowd/M.rms(crowd)*(.8+.1*k); y=V.finish(x,-16.); y=np.interp(np.arange(int(TOTAL*R))/R,np.arange(len(y))/V.R,y)
    if box:
        b=M.wobble(M.play(10,[(t+.0,d+.5,m+12+q,62) for t,d,m,_,_ in tune],TOTAL)); b=b+.8*M.hall(b,2.6); y=y+b/M.rms(b)*M.rms(y)*.34
    return y
def tuned(y,k):
    """Le note che si sentono davvero, per controllarle: in centesimi dalla nota scritta."""
    out=[]
    for t,d,m in((0,3*E,71),(3*E,E,76),(6*E,2*E,79),(8*E,E,78),(9*E,2.5*E,71),(11.5*E,2.4*E,72)):
        s=y[int((t+.07)*R):int((t+d-.03)*R)]; X=np.abs(np.fft.rfft(s*np.hanning(len(s)),1<<18)); f=np.fft.rfftfreq(1<<18,1/R); z=440*2**((m+k-1-69)/12); g=np.linspace(z*2**(-1/12),z*2**(1/12),800); sc=sum(np.interp(g*h,f,X) for h in(1,2,3)); out.append(round(1200*np.log2(g[sc.argmax()]/z)))
    return out
