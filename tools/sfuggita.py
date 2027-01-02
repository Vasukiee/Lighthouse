"""Disegna la Sfuggita, la Nemesi del Pescatore, in tutte le sue pose, e la scrive in game/art: nemesi_sfuggita_corpo.png,
_occhi.png e .json, più il ritratto del bestiario.
Uso: python3 tools/sfuggita.py, poi un import del progetto. Servono numpy e Pillow.

È una figura sola che si piega: una spina dalla coda alla testa, con le scaglie che la seguono, le pinne, la bocca e gli occhi.
Ogni posa è una spina, quanto è aperta la bocca, quanto sono larghe le pupille, quanto sono dritte le pinne.
Il segnale del duello si legge già dalla sagoma: tirata è lunga, bassa e a bocca chiusa; quando trema è inarcata e spalancata."""
import json
import math
import os
import numpy as np
from PIL import Image, ImageDraw

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "art")
GREYS = {n: tuple(bytes.fromhex(h)) + (255,) for n, h in enumerate(("0d1115","2a333b","46525b","65737d","84939d","a5b1b9","c6d0d5","e8eef1"), 1)}
INK=1; W, H = 136, 88
# Da quanto sta la figura dall'angolo della cella, e dov'è il punto che il gioco muove: sta nella testa, da lì si misura la
# distanza dal faro.
ORIGIN = (6, 3)
FEET = [111, 48]
BAYER=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16-.47
def new(): return np.zeros((H,W),int)
def curve(pts,n=400):
    """Catmull-Rom per i punti (x,y,su,giù)."""
    p=np.array(pts,float); p=np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]]); out=[]
    k=len(p)-3
    for i in range(n+1):
        t=i/n*k; j=min(int(t),k-1); t-=j; a,b,c,d=p[j:j+4]
        out.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return np.array(out)
def body(lay,pts,scale=(6,4.5),dark=0.0,bare=(),seed=1,belly=.25,scales_to=1.0,base=3.5,amp=2.0):
    c=curve(pts); d=np.gradient(c[:,:2],axis=0); d/=np.hypot(d[:,0],d[:,1])[:,None]; L=np.concatenate([[0],np.cumsum(np.hypot(*np.diff(c[:,:2],axis=0).T))])
    rng=np.random.default_rng(seed); worn=rng.random((60,40))
    for y in range(H):
        for x in range(W):
            q=(x-c[:,0])**2+(y-c[:,1])**2; i=int(q.argmin()); nx,ny=-d[i,1],d[i,0]
            v=(x-c[i,0])*nx+(y-c[i,1])*ny; r=c[i,3] if v>0 else c[i,2]
            if i in(0,400):
                u=(x-c[i,0])*d[i,0]+(y-c[i,1])*d[i,1]
                if q[i]>max(r,1)**2 : continue
            if r<=0 or abs(v)>r: continue
            v/=r; s=L[i]
            lit=base-amp*(v+.45)*abs(v+.45)*1.1 - max(0,abs(v)-.86)*4 + (0.5 if -.75<v<-.3 else 0)
            f=i/400
            if f<scales_to:
                row=int(math.floor((v+1)*r/scale[1])); col=(s/scale[0]+.5*(row%2)); cx=col-math.floor(col); ry=(v+1)*r/scale[1]-row
                w=worn[int(col)%60,row%40]
                edge=(cx-.5)**2*1.5+(ry-.35)**2
                if any((x-a)**2+(y-b)**2*1.4<(rr*(.65+.7*w))**2 for a,b,rr in bare): lit=2.1+(2.6 if (x+y*2)%7==0 and v<.3 else 0)
                elif w<.13: lit-=1.3
                else:
                    if cx<.2 or ry>.82: lit-=1.25
                    elif ry<.35 and cx<.6: lit+=.55+ (.9 if w>.9 else 0)
            lit+=dark+BAYER[y%4,x%4]*.9
            lay[y,x]=int(max(2,min(7,round(lit))))
    return c,d
def poly(lay,pts,tone,only=None):
    im=Image.new("L",(W,H)); ImageDraw.Draw(im).polygon([tuple(p) for p in pts],fill=1,outline=1); m=np.array(im)>0
    if only is not None: m&=only
    if callable(tone):
        for y,x in zip(*np.nonzero(m)): lay[y,x]=tone(x,y)
    else: lay[m]=tone
    return m
def line(lay,pts,tone,over=True):
    for (a,b),(c,d) in zip(pts,pts[1:]):
        n=max(abs(c-a),abs(d-b),1); n=int(math.ceil(n))
        for i in range(n+1):
            x,y=round(a+(c-a)*i/n),round(b+(d-b)*i/n)
            if 0<x<W-1 and 0<y<H-1: lay[y,x]=tone(i) if callable(tone) else tone
def fin(lay,root,tips,tones=(2,3,4),torn=.5,seed=0):
    """Una pinna: raggi da `root` (due estremi) alle punte, e pelle strappata in mezzo."""
    rng=np.random.default_rng(seed); n=len(tips); (ax,ay),(bx,by)=root; R=[(ax+(bx-ax)*i/(n-1),ay+(by-ay)*i/(n-1)) for i in range(n)]
    for i in range(n-1):
        k=1-torn*rng.random(); k2=1-torn*rng.random()
        a,b=R[i],R[i+1]; p=[a[0]+(tips[i][0]-a[0])*k,a[1]+(tips[i][1]-a[1])*k]; q=[b[0]+(tips[i+1][0]-b[0])*k2,b[1]+(tips[i+1][1]-b[1])*k2]
        m=[(p[0]+q[0])/2*.8+(a[0]+b[0])/2*.2,(p[1]+q[1])/2*.8+(a[1]+b[1])/2*.2]
        poly(lay,[a,p,m,q,b],lambda x,y:tones[0] if (x+y)%2 else tones[1])
    for i in range(n): line(lay,[R[i],tips[i]],tones[2] if i%2==0 else tones[1]+0)
def outline(lay):
    o=lay.copy(); f=lay>1
    for y,x in zip(*np.nonzero(lay==0)):
        for i,j in((0,1),(1,0),(0,-1),(-1,0)):
            if 0<=y+i<H and 0<=x+j<W and f[y+i,x+j]: o[y,x]=1;break
    return o
def over(a,b): a[b>0]=b[b>0]; return a
HOOKS={"G":["...8","...8","...7","...7","8..7","67.7",".66."],"U":[".66.","67.7","8..7","...7","...7","...8","...8"],"M":["..8","..7","..7","8.7","66."],"N":["66.","8.7","..7","..7","..8"],"giu":["..7","..7","7.6","66."],"giug":["...7","...7","...7","7..6","66.5",".55."],"su":["66.","7.6","..7","..7"],"sug":[".55.","66.5","7..6","...7","...7","...7"],"rotto":[".7",".7","76"]}
def hook(lay,x,y,kind,flip=False):
    for j,row in enumerate(HOOKS[kind]):
        row=row[::-1] if flip else row
        for i,ch in enumerate(row):
            if ch!="." and 0<=y+j<H and 0<=x+i<W: lay[y+j,x+i]=int(ch)
TURQ={"t":(63,208,200,255),"c":(150,240,232,255),"d":(28,128,130,255),"k":(9,20,24,255)}
def eye(e,cx,cy,r,pupil,look=(1,0),clip=None):
    for y in range(H):
        for x in range(W):
            q=math.hypot(x-cx,y-cy)
            if q<=r and (clip is None or clip[y,x]):
                c=TURQ["d"] if q>r-1.1 else TURQ["t"]
                if math.hypot(x-cx-look[0],y-cy-look[1])<=pupil: c=TURQ["k"]
                e.putpixel((x,y),c)
    hx,hy=round(cx-r*.42),round(cy-r*.42); e.putpixel((hx,hy),TURQ["c"]) if clip is None or clip[hy,hx] else None
def image(lay):
    im=Image.new("RGBA",(W,H),(0,0,0,0))
    for y,x in zip(*np.nonzero(lay)): im.putpixel((int(x),int(y)),GREYS[int(lay[y,x])])
    return im
def socket(lay,cx,cy,r,t=(5,2)):
    for y in range(H):
        for x in range(W):
            q=math.hypot(x-cx,y-cy)
            if q<=r: lay[y,x]=1
            elif q<=r+1.6: lay[y,x]=t[0] if (x-cx)+(y-cy)<0 else t[1]

def far_eye(L,E,cx,cy,r,pupil,body,look=(1,0)):
    """L'occhio dall'altra parte: se ne vede solo ciò che sporge dal profilo."""
    f=new(); socket(f,cx,cy,r+.6,(5,3)); f[body>0]=0; over(L,outline(f)); eye(E,cx,cy,r,pupil,look,(body==0))
def threads(L,*ps):
    for p in ps: line(L,p,lambda i:6 if i%5 else 3)

GAPE=[(84,40),(92,33),(104,30),(116,31),(123,37),(124,47),(121,58),(114,67),(103,71),(92,68),(85,59),(82,49)]
CENTRE=(103,50)
# Gli ami: dove stanno sul labbro (0-1, dal muso in alto girando verso la gola), quale, se specchiato.
TOP=[(86,38,"M",0),(91,33,"G",1),(98,30,"M",0),(103,29,"G",0),(110,29,"M",1),(115,31,"G",1),(120,36,"M",0)]
LOW=[(84,55,"N",0),(89,61,"U",1),(96,65,"N",0),(102,65,"U",0),(109,64,"N",1),(115,58,"U",1)]
SPINE=[(3,13,1,1),(12,23,4,4),(26,33,7,7),(44,38,11,12),(64,39,17,18),(84,38,21,22),(104,36,15,20)]
def fish(spine=SPINE,gape=1.0,long=1.0,pupil=2.8,fins=1.0,head=(0,0),eye_up=0,at=(-4,0),side=1.0,wave=0.0,threads_dx=0,look=(1,0),far=(0,0),drop=1.0):
    """La gola. `gape`: quanto è spalancata la bocca. `long`: quanto è tirata in avanti. `fins`: da 0, piegate, a 1, dritte.
    `head`: di quanto si sposta la testa. Tutto si sposta di `at`."""
    ax,ay=at[0]+ORIGIN[0],at[1]+ORIGIN[1]; hx,hy=head
    P=lambda x,y:(x+ax,y+ay)
    sp=[(x+ax+(hx if k>=len(spine)-2 else 0)*.9,y+ay,u,d) for k,(x,y,u,d) in enumerate(spine)]
    c=curve(sp); d=np.gradient(c[:,:2],axis=0); d/=np.hypot(d[:,0],d[:,1])[:,None]
    def on(f,v,out=0.0):
        """Un punto sul dorso (v<0) o sul ventre, a `out` quadretti dal corpo; f da 0, coda, a 1, testa."""
        q=int(f*400); nx,ny=-d[q,1],d[q,0]; r=(c[q,3] if v>0 else -c[q,2])*abs(v); r+=out if v>0 else -out
        return (c[q,0]+nx*r,c[q,1]+ny*r)
    L=new(); E=Image.new("RGBA",(W,H),(0,0,0,0)); back=new()
    def ribs(f0,f1,v,tall,lean,n,seed,tones):
        """Una pinna lungo il corpo: raggi alti `tall`, piegati all'indietro di `lean`."""
        rng=np.random.default_rng(seed); roots=[];tips=[]
        for m in range(n):
            f=f0+(f1-f0)*m/(n-1); a=on(f,v*.8); q=int(f*400)
            h=tall[m]*(.35+.65*fins); b=on(f,v,h); back_by=lean*(2.2-1.2*fins)*h/10
            roots.append(a); tips.append((b[0]-d[q,0]*back_by,b[1]-d[q,1]*back_by))
        for m in range(n-1):
            k1,k2=1-.45*rng.random(),1-.45*rng.random(); a,b=roots[m],roots[m+1]
            p=[a[0]+(tips[m][0]-a[0])*k1,a[1]+(tips[m][1]-a[1])*k1]; q=[b[0]+(tips[m+1][0]-b[0])*k2,b[1]+(tips[m+1][1]-b[1])*k2]
            mid=[(p[0]+q[0])*.4+(a[0]+b[0])*.1,(p[1]+q[1])*.4+(a[1]+b[1])*.1]
            poly(back,[a,p,mid,q,b],lambda x,y:tones[0] if (x+y)%2 else tones[1])
        for m in range(n): line(back,[roots[m],tips[m]],tones[2] if m%2==0 else tones[1])
    ribs(.06,.66,-1,[4,6,8,11,12,13,15,17,18],5,9,4,(2,3,5))
    ribs(.14,.62,1,[6,8,10,12,13,12],6,6,5,(2,3,4))
    over(L,outline(back))
    b=new(); body(b,sp,bare=tuple((x+ax,y+ay,r) for x,y,r in ((46,42,6),(64,27,5),(30,33,3))),scales_to=.7)
    far_eye(L,E,119+ax+hx+far[0],25+ay+hy+eye_up+far[1],5.4,pupil*.85,b,look)
    over(L,outline(b))
    gill=c[int(.745*400)]; gx0,gy0=gill[0],gill[1]
    for t,o in ((1,0),(6,-1),(2,-4)): line(L,[(gx0-2+o,gy0-gill[2]+2),(gx0+1+o,gy0-8),(gx0+o,gy0+6),(gx0-5+o,gy0+gill[3]-3)],t)
    cx,cy=CENTRE
    def M(x,y,k=1.0,kx=None):
        kx=k if kx is None else kx
        return (cx+(x-cx)*kx*(1+(long-1)*(1 if x>cx else .1))+ax+hx+(1-gape)*4, cy+(y-cy)*k*gape-(1-gape)*3+ay+hy)
    def grown(t,tx): return [((lambda p:(p[0]+tx*np.sign(x-cx)*min(1,abs(x-cx)/12),p[1]+t*np.sign(y-cy)*min(1,abs(y-cy)/10)))(M(x,y))) for x,y in GAPE]
    lip=new(); poly(lip,grown(4.2,3.2),lambda x,y:5 if (x-cx-ax-hx)*.6+(y-cy-ay-hy)<-12*max(gape,.3) else 4 if (x-cx-ax-hx)*.6+(y-cy-ay-hy)<4 else 3 if (x+y)%2 else 2); over(L,outline(lip)); poly(L,[M(x,y) for x,y in GAPE],1)
    if gape>.45:
        for k,t in((.66,2),(.56,1),(.40,2),(.30,1)): poly(L,[(lambda p:(p[0]-4*gape,p[1]+4*gape))(M(x,y,k)) for x,y in GAPE],t)
    few=gape<=.45
    for x,y,kind,f in (TOP[0::3] if few else TOP):
        p=M(x+1,y-1); hook(L,round(p[0]-1),round(p[1]+(0 if gape>.45 else -2)),kind,f)
    for x,y,kind,f in (LOW[1::3] if few else LOW):
        p=M(x+1,y+6); n=len(HOOKS[kind]); hook(L,round(p[0]-1),round(p[1]-n+(0 if gape>.45 else 2)),kind,f)
    bot=max(p[1] for p in grown(4.2,3.2)); t=threads_dx
    for x0,l,w in ((84,20,-6),(99,10,-3),(114,15,3),(91,12,-4)):
        y0=bot-3-abs(x0-101)*.25; x0=x0+ax+hx
        line(L,[(x0,y0),(x0+w*.6+t*.3,y0+l*.35*drop),(x0+w*.3+t*.7,y0+l*.7*drop),(x0+w+t,y0+l*drop)],lambda i:6 if i%5 else 3)
    f2=new(); q=int(.60*400); r0=(c[q,0],c[q,1]+6); r1=(c[q,0]+5,c[q,1]+12); s_=.45+.55*fins
    fin(f2,(r0,r1),[(r0[0]-20,r0[1]+2+6*s_),(r0[0]-20+3*s_,r0[1]+4+12*s_),(r0[0]-15+2*s_,r0[1]+5+18*s_),(r0[0]-8+3*s_,r0[1]+6+19*s_)],(3,4,6),.3,7); over(L,outline(f2))
    ex,ey=88+ax+hx,25+ay+hy+eye_up
    socket(L,ex,ey,6.8); eye(E,ex,ey,6.4,pupil,look)
    return L,E


def mix(a,b,t): return [tuple(p+(q-p)*t for p,q in zip(u,v)) for u,v in zip(a,b)]
STRETCHED=[(3,38,1,1),(15,40,3,3),(30,42,6,6),(47,43,10,10),(64,43,14,14),(82,42,16,16),(98,43,12,12)]
ARCHED=[(21,5,1,1),(17,17,4,4),(23,29,7,7),(39,38,11,12),(60,40,18,18),(82,38,22,22),(104,35,15,20)]
def waved(sp,f,n,amp,phase=0.0):
    """Un'onda che corre verso la coda: la testa quasi ferma."""
    out=[]
    for i,(x,y,u,d) in enumerate(sp):
        k=(1-i/(len(sp)-1))**1.3; out.append((x,y+amp*k*math.sin(2*math.pi*(f/n)+i*1.1+phase),u,d))
    return out
def tirata(f):
    return fish(waved(STRETCHED,f,4,4),gape=.17,long=1.0,pupil=2.2,fins=.1,head=(-4,-1),eye_up=5,far=(-7,3),at=(0,0),threads_dx=-10+2*math.sin(f*1.57),drop=.7)
def trema(f):
    dx,dy=((0,0),(1,-1),(0,1),(-1,0))[f]
    return fish(ARCHED,gape=1.06,pupil=4.0,fins=1.0,at=(-3+dx,-1+dy),threads_dx=(0,3,-3,2)[f])
def nuota(f):
    return fish(waved([(3,24,1,1),(13,29,4,4),(27,35,7,7),(45,39,11,12),(64,40,17,17),(83,39,20,20),(102,38,15,17)],f,4,6),gape=.5,pupil=2.8,fins=.55,head=(-2,-1),eye_up=1,at=(-3,1),threads_dx=-5+3*math.sin(f*1.57))
def scatta(f):
    if f==0: return fish([(26,10,1,1),(22,20,4,4),(28,30,7,7),(42,37,12,13),(60,40,18,18),(78,39,21,21),(96,37,15,19)],gape=.5,pupil=3.2,fins=.9,head=(-8,-1),at=(-2,0),threads_dx=-2)
    g=(0,.6,.85,1.0)[f]
    return fish(waved(STRETCHED,f,4,3),gape=g,long=1.0+.05*f,pupil=3.0,fins=.1,head=(-4,-2),eye_up=2,far=(-3,2) if g<.8 else (0,0),at=(0,0),threads_dx=-14,drop=.6)
def strappa(f):
    t=(0,.7,1,.6)[f]; back=[(10,58,1,1),(14,50,4,4),(24,44,7,7),(40,42,12,12),(60,41,18,18),(80,36,21,22),(98,28,15,20)]
    return fish(mix(ARCHED,back,t),gape=1.06-.15*t,pupil=4.0-.8*t,fins=1.0,head=(-6*t,-7*t),at=(-3-2*t,2),threads_dx=10*t,look=(1,-1*t))
def secca(f):
    g=(.50,.62,.86,.66)[f]; lift=(0,0,1,0)[f]
    sp=[(2,62,1,1),(13,62,3,3),(27,60,6,6),(45,57,11,10),(64,54,17,14),(83,51,20,17),(101,47,15,18)]
    return fish(waved(sp,f,4,1.2),gape=g,pupil=1.8,fins=.25,head=(-3,9-lift),eye_up=3,at=(-2,1-lift),look=(0,-3),threads_dx=(8,8,7,8)[f],drop=.35)
def corre(f):
    return fish(waved(STRETCHED,f,4,8),gape=.6,pupil=3.2,fins=.15,head=(-4,-2),eye_up=3,far=(-4,3),at=(0,0),threads_dx=-14+3*math.sin(f*1.57),drop=.6)
def colpisce(f):
    if f==0: return fish(ARCHED,gape=.9,pupil=3.4,fins=1.0,head=(-8,-4),at=(-3,1),threads_dx=4)
    if f==1: return fish(mix(ARCHED,STRETCHED,.45),gape=1.12,pupil=3.4,fins=.7,head=(-3,-2),at=(-3,0),threads_dx=-6)
    if f==2: return fish(waved(STRETCHED,1,4,3),gape=1.1,pupil=2.4,fins=.2,head=(-3,-2),at=(0,0),threads_dx=-14,drop=.6)
    if f==3: return fish(waved(STRETCHED,2,4,3),gape=.14,pupil=2.0,fins=.2,head=(-3,1),eye_up=5,far=(-7,3),at=(0,0),threads_dx=10,drop=.7)
    return fish(waved(STRETCHED,3,4,4),gape=.35,pupil=2.4,fins=.4,head=(-4,-1),eye_up=4,far=(-6,3),at=(0,0),threads_dx=2,drop=.9)
def muore(f):
    """Un ultimo strappo, poi la bocca si apre oltre la sua misura, il corpo cede e si disfa dalla coda. Gli ami cadono per ultimi."""
    t=f/11; flat=[(4,66,1,1),(15,66,3,3),(29,65,5,5),(46,63,8,7),(65,61,12,9),(83,59,14,11),(100,57,11,12)]
    g=(1.0,1.1,1.15,1.1,.95,.8,.62,.5,.42,.36,.32,.3)[f]; k=max(0,min(1,(f-2)/5)); pup=(3.4,4.0,4.6,4.9,4.9,4.6,4.2,4,4,4,4,4)[f]
    L,E=fish(mix(ARCHED if f<2 else mix(ARCHED,STRETCHED,min(1,(f-1)/2)),flat,k),gape=g,pupil=pup,fins=max(0,1-k*1.1),head=(-3*k,19*k-3*(1-k)),eye_up=3*k,at=(-3,-1+k),look=(0,0),threads_dx=6*k,drop=1-.7*k)
    # Si disfa: dalla coda verso la testa, a quadretti.
    if f>=5:
        front=-20+(f-4)*19
        for y in range(H):
            for x in range(W):
                if L[y,x]:
                    q=(front-x)/26+BAYER[y%4,x%4]*1.0+.0
                    if q>.0:
                        if not (L[y,x]>=7 and q<.9): L[y,x]=0
                        if L[y,x]==0 or q>.3: E.putpixel((x,y),(0,0,0,0))
    if f>=7:
        for y in range(H):
            for x in range(W):
                p=E.getpixel((x,y))
                if p[3]: E.putpixel((x,y),(TURQ["d"] if (x+y)%2 or f<9 else (0,0,0,0)) if p[1]>100 else p)
    if f>=10: E=Image.new("RGBA",(W,H),(0,0,0,0))
    return L,E
POSES=[("nuota",nuota,4,.9,True),("scatta",scatta,4,.6,False),("tirata",tirata,4,.56,True),("trema",trema,4,.24,True),("strappa",strappa,4,.4,False),("secca",secca,4,.9,True),("corre",corre,4,.32,True),("colpisce",colpisce,5,.8,False),("muore",muore,12,2.0,False)]


def mouth(layer):
    """Dove si attacca la lenza: la punta del labbro, dalla parte del muso."""
    ys,xs=np.nonzero(layer[:,100:]>0); x=xs.max(); return x+100,float(np.median(ys[xs>=x-1]))


def write():
    most=max(n for _,_,n,_,_ in POSES); bodies=Image.new("RGBA",(W*most,H*len(POSES)),(0,0,0,0)); eyes=bodies.copy(); poses={}
    for row,(name,draw,count,length,again) in enumerate(POSES):
        at=[]
        for f in range(count):
            layer,eye_=draw(f); assert not (layer[0].any() or layer[-1].any() or layer[:,0].any() or layer[:,-1].any()),(name,f)
            bodies.paste(image(layer),(f*W,row*H)); eyes.paste(eye_,(f*W,row*H))
            if name!="muore" or f<5: at.append(mouth(layer))
        x,y=np.mean(at,axis=0); poses[name]={"riga":row,"fotogrammi":count,"durata_s":length,"ripete":again,"bocca":[round(float(x))-1,round(float(y))]}
    bodies.save(os.path.join(ART,"nemesi_sfuggita_corpo.png")); eyes.save(os.path.join(ART,"nemesi_sfuggita_occhi.png"))
    with open(os.path.join(ART,"nemesi_sfuggita.json"),"w") as f: json.dump({"cella":[W,H],"piedi":FEET,"pose":poses},f,ensure_ascii=False)
    # Il ritratto del bestiario: lo stesso disegno due volte, come quello del Lungo.
    two=[nuota(0)]*2; box=[min(image(l).getbbox()[k] for l,_ in two) if k<2 else max(image(l).getbbox()[k] for l,_ in two) for k in range(4)]
    w,h=box[2]-box[0],box[3]-box[1]
    for name,pick in (("corpo",lambda t:image(t[0])),("occhi",lambda t:t[1])):
        out=Image.new("RGBA",(w*2,h),(0,0,0,0))
        for k,t in enumerate(two): out.paste(pick(t).crop(box),(k*w,0))
        out.save(os.path.join(ART,"ritratto_sfuggita_%s.png"%name))
    return poses,(w*2,h)


if __name__ == "__main__":
    for name,pose in write()[0].items(): print(name,pose)
