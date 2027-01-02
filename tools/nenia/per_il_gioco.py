"""I suoni della Nenia per il gioco: due tracce della giostra, il carillon che si scarica e tre canti. Uso: python3 per_il_gioco.py CARTELLA_MUS CARTELLA_GAME.
I .npy vengono da giostra_intera.py. Mono a 22050, come gli altri brani; i cicli lunghi un numero intero di campioni."""
import sys,os,subprocess,wave
import numpy as np
import musica as M, canto_giostra as G
O,A=sys.argv[1:]; os.makedirs(A+"/musica/nenia",exist_ok=True); H=22050
def half(x,loop):
    n=len(x)//2; X=np.fft.rfft(x[:2*n] if loop else np.concatenate([x[:2*n],np.zeros(2*n)])); k=n if loop else 2*n; f=np.fft.irfft(X[:k//2+1]*(np.fft.rfftfreq(k,1/H)<10400),k)/ (len(X)*2-2)*k; return f[:n]
def ogg(x,p): subprocess.run(["ffmpeg","-loglevel","error","-y","-f","f32le","-ar",str(H),"-ac","1","-i","-","-map_metadata","-1","-fflags","+bitexact","-flags:a","+bitexact","-c:a","libvorbis","-q:a","3",p],input=x.astype("<f4").tobytes(),check=True)
for n,db in(("calma",-26.),("piena",-25.)):
    x=np.load(f"{O}/{n}.npy"); x=half(x,True); ogg(np.tanh(x*10**((db+(24 if n=="calma" else 23))/20)/.5)*.5,f"{A}/musica/nenia/{n}.ogg"); print(n,len(x),round(len(x)/H,2),"s")
x=half(np.load(O+"/fine.npy"),False); ogg(x*10**(-2/20),f"{A}/musica/nenia/fine.ogg")
for k in(1,2,3):
    y=half(G.chant(k,True),False); y=y[:int(3.9*H)]; n=int(.5*H); y[-n:]*=.5+.5*np.cos(np.pi*np.arange(n)/n); y[:40]*=np.linspace(0,1,40); y*=min(1,.49/np.abs(y).max()); w=wave.open(f"{A}/canto_{k}.wav","wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(H); w.writeframes(np.round(y*32767).astype("<i2").tobytes()); w.close(); print("canto",k,round(len(y)/H,2),"s picco",round(float(np.abs(y).max()),2))
