"""Disegna le navi del cimitero e le scrive in game/art. Uso: python3 tools/navi.py, poi un import del progetto.

navi.png: le tre navi in grande, una per numero di lune, intere: in gioco il mare le taglia.
navi_squarci.png: lo squarcio di ognuna, una colonna per nave: cinque misure al buio, poi le stesse con la luce dentro.
navi_mare.png: le stesse navi piccole e scure, per il campo: chiusa, con il bottino, con gli occhi, affondata.
Stampa anche i punti che ui/ship_picture.gd deve conoscere: il centro dello squarcio, gli occhi e i portelli."""
import json, math, os, random
from PIL import Image, ImageDraw

ART = os.path.join(os.path.dirname(__file__), "..", "game", "art")
HOLE = (96, 48)

# --- Piccole, per il campo ---

PAL = {"1":"0d1115","2":"2a333b","3":"46525b","4":"65737d","5":"84939d","6":"a5b1b9","7":"c6d0d5","8":"e8eef1","o":"a5682c","y":"f2b45c","w":"fff0c8"}
SW, SH, SSEA = 64, 42, 36
IDX = {k:i+1 for i,k in enumerate(PAL)}; INV = {v:k for k,v in IDX.items()}
def rgb(h): return tuple(int(h[i:i+2],16) for i in (0,2,4))

def srot(pts, a, c):
    s, k = math.sin(a), math.cos(a)
    return [(c[0]+(x-c[0])*k-(y-c[1])*s, c[1]+(x-c[0])*s+(y-c[1])*k) for x,y in pts]

# scafo: punti (prua a sinistra); alberi: (x alla coperta, altezza, inclinazione, pennoni, vela strappata)
SMALL = {
 1: dict(a=-9, c=(32,34), hull=[(17,28),(22,29),(36,29),(45,27),(44,35),(41,40),(23,40),(19,35)], deck=29,
         masts=[(31,15,-0.10,[(0.62,6)],0)], hole=(29,33,6,4), ports=[], spar=(18,28,10,25)),
 2: dict(a=8, c=(32,34), hull=[(10,25),(15,27),(40,27),(41,23),(51,22),(50,32),(46,41),(17,41),(12,33)], deck=27,
         masts=[(22,20,0.05,[(0.45,8),(0.8,5)],1),(35,11,0.22,[],0)], hole=(26,32,8,5), ports=[(18,31),(38,31),(43,31)], spar=(11,25,2,20)),
 3: dict(a=-6, c=(32,34), hull=[(4,21),(9,24),(41,25),(42,19),(50,18),(51,14),(60,13),(58,28),(54,41),(13,41),(7,31)], deck=25,
         masts=[(15,17,-0.12,[(0.5,7)],0),(28,23,0.03,[(0.42,10),(0.75,7)],1),(40,9,0.30,[],0)], hole=(25,31,10,6),
         ports=[(13,29),(18,29),(38,30),(43,30),(48,26),(53,22)], spar=(5,21,-4,15)),
}
def line(d, p, q, c, w=1): d.line([p,q], fill=IDX[c], width=w)

def ship(level, state="chiusa"):
    s = SMALL[level]; a = math.radians(s["a"]); c = s["c"]
    im = Image.new("L",(SW,SH),0); d = ImageDraw.Draw(im)
    R = lambda *p: [tuple(round(v) for v in q) for q in srot(list(p), a, c)]
    # alberi, dietro lo scafo
    for x,h,lean,yards,sail in s["masts"]:
        foot=(x,s["deck"]+2); top=(x+h*lean, s["deck"]-h)
        f,t=R(foot,top); line(d,f,t,"4",2); line(d,(f[0]+1,f[1]),(t[0]+1,t[1]),"3")
        for k,half in yards:
            m=(x+h*lean*k, s["deck"]-h*k)
            l,r=R((m[0]-half,m[1]+1),(m[0]+half,m[1]-1)); 
            if sail:
                drop=h*0.30
                pl=R((m[0]-half+1,m[1]+1),(m[0]+half-2,m[1]),(m[0]+half-4,m[1]+drop*.5),(m[0]+2,m[1]+drop*.45),(m[0]-1,m[1]+drop),(m[0]-half*.5,m[1]+drop*.55),(m[0]-half+1,m[1]+drop*.9))
                d.polygon(pl,fill=IDX["3"]); line(d,pl[0],pl[-1],"4")
            line(d,l,r,"5")
        if len(yards)==0: # albero spezzato: punta scheggiata
            d.point([(t[0],t[1]-1),(t[0]+2,t[1]-2)],fill=IDX["5"])
        else:
            bow,=R((s["hull"][0][0]+1,s["hull"][0][1])); 
            if level>1 and x==s["masts"][0][0]: line(d,t,bow,"2")
    x0,y0,x1,y1=s["spar"]; p,q=R((x0,y0),(x1,y1)); line(d,p,q,"5")
    # scafo: fasciame a strisce che seguono l'inclinazione
    mask=Image.new("L",(SW,SH),0); hp=R(*s["hull"]); ImageDraw.Draw(mask).polygon(hp,fill=1); mp=mask.load(); px=im.load()
    k,sn=math.cos(-a),math.sin(-a)
    for y in range(SH):
        for x in range(SW):
            if not mp[x,y]: continue
            u=c[0]+(x-c[0])*k-(y-c[1])*sn; v=c[1]+(x-c[0])*sn+(y-c[1])*k
            row=int(v)//2; seam=int(v)%4==3
            edge=y==0 or not mp[x,y-1]
            ch="6" if edge else "2" if seam else "4" if v<s["deck"]+5 else "3"
            if not edge and not seam and (int(u)+row*7)%17==0: ch="2"
            if not edge and not seam and (int(u)*5+row*11)%23==0: ch="5"
            px[x,y]=IDX[ch]
    for x,y in s["ports"]:
        (qx,qy),=R((x,y)); d.rectangle([qx,qy,qx+1,qy+1],fill=IDX["1"])
    if state in("bottino","agguato"):
        hx,hy,hw,hh=s["hole"]; (qx,qy),=R((hx,hy)); qy=min(qy,SSEA-hh-1)
        for j in range(hh+1):
            l=[1,0,-1,0,1,0,2][j%7]; r=[0,1,0,2,0,1,-1][j%7]
            for i in range(l,hw+r+1):
                if 0<=qx+i<SW:
                    ch="1"
                    if state=="bottino":
                        e=min(i-l,hw+r-i,j,hh-j); ch="o" if e==0 else "y" if e==1 else "w"
                    px[qx+i,qy+j]=IDX[ch]
        if state=="agguato":
            for ex,ey in {1:[(1,1),(4,3)],2:[(1,1),(5,2),(2,4)],3:[(1,1),(6,1),(3,3),(7,4)]}[level]:
                for o in (0,2): px[qx+ex+o,qy+ey]=IDX["8"]
            for x,y in s["ports"][:{1:0,2:2,3:4}[level]]:
                (ax,ay),=R((x,y)); px[ax,ay]=IDX["8"]; px[ax+1,ay]=IDX["8"]; px[ax,ay+1]=IDX["1"]
    if state=="affondata":
        drop={1:9,2:13,3:17}[level]; im2=Image.new("L",(SW,SH),0); im2.paste(im,(0,drop)); im=im2; px=im.load()
    # il mare taglia lo scafo, con una riga di schiuma a tratti
    for x in range(SW):
        cut=SSEA+(1 if (x//5)%3==0 else 0)
        under=any(px[x,y] for y in range(cut,SH)) or px[x,cut-1]
        for y in range(cut,SH): px[x,y]=0
        if under and (x//3)%4!=1: px[x,cut]=IDX["5"] if (x//3)%4==2 else IDX["3"]
    return im
def rgba(im, pal=None):
    o=Image.new("RGBA",im.size,(0,0,0,0)); p=im.load(); q=o.load()
    for y in range(im.height):
        for x in range(im.width):
            if p[x,y]: q[x,y]=(pal or {k:rgb(v) for k,v in PAL.items()})[INV[p[x,y]]]+(255,)
    return o
# Sul mare: solo sagome scure, gli occhi e il chiarore restano.
NIGHT={k:rgb(v) for k,v in {"1":"07090d","2":"10171e","3":"19232c","4":"212e38","5":"2c3b46","6":"3a4b57","7":"465865","8":"e8eef1","o":"5a3a1c","y":"a5682c","w":"f2b45c"}.items()}

# --- Grandi, per la scelta ---

W, H, SEA = 160, 130, 96      # SEA: la riga dell'acqua a nave ferma
K = 2.2
C = {"out":"070b10","keel":"151d25","d3":"1d2832","d2":"283641","d1":"364753","mid":"465a67","hi":"6b808c","moon":"9db0ba","rope":"2c3a45","sail":"53656f","sail2":"3b4b56","sail3":"71858f","hole":"05070b","rim":"8b9da7"}
C = {k:rgb(v)+(255,) for k,v in C.items()}
def rot(p,a,c):
    s,k=math.sin(a),math.cos(a); x,y=p
    return (c[0]+(x-c[0])*k-(y-c[1])*s, c[1]+(x-c[0])*s+(y-c[1])*k)
# Misure in quadretti della nave piccola (64x42), moltiplicate per K. Prua a sinistra, la luna sta in alto a sinistra.
SHIPS = {
 1: dict(a=-9,c=(32,36),deck=29,hull=[(15,26.5),(18,28.5),(24,29.6),(34,29.6),(41,28.4),(47,26),(46,34),(42,46),(22,46),(18,35)],
   masts=[(30,19,-.10,[(.66,8,.55)])],hole=(27,31,9,5),ports=[],spar=(16,27.5,7,23.5),holes=[(21,33)]),
 2: dict(a=7,c=(32,36),deck=27,hull=[(8,23),(12,26),(20,27.4),(40,27.4),(41,23),(52,21.6),(51,32),(47,50),(16,50),(11,34)],
   masts=[(21,22,.05,[(.46,9.5,.8),(.82,6,.6)]),(36,13,.22,[])],hole=(22,31,12,5.5),ports=[(16,31),(38,31),(43,30.6),(47,30.2)],spar=(9,24,-1,18),holes=[(44,25.5)]),
 3: dict(a=-5,c=(32,36),deck=25,hull=[(2,19),(7,23.4),(16,25.2),(41,25.4),(42,19.4),(51,18.4),(52,13.6),(62,12),(60,30),(55,52),(12,52),(5,32)],
   masts=[(14,19,-.12,[(.5,8,.7)]),(28,25,.03,[(.42,11.5,.9),(.76,8,.7)]),(41,12,.30,[])],hole=(21,30,15,6.5),
   ports=[(10,29),(15,29.3),(39,29.6),(44,29.2),(49,28.8)],spar=(3,20,-7,13.5),holes=[(46,22),(56,16.5),(56,20.5)]),
}
def build(level):
    s=SHIPS[level]; a=math.radians(s["a"]); c=(s["c"][0]*K,s["c"][1]*K); off=(14,SEA-36*K-8)
    def P(x,y):
        q=rot((x*K,y*K),a,c); return (q[0]+off[0],q[1]+off[1])
    R=lambda *p:[tuple(round(v) for v in P(*q)) for q in p]
    rnd=random.Random(level*7)
    im=Image.new("RGBA",(W,H),(0,0,0,0)); d=ImageDraw.Draw(im)
    tops=[]
    for x,h,lean,yards in s["masts"]:
        at=lambda k:(x+h*lean*k, s["deck"]+1-h*k)
        f,t=R(at(0),at(1)); tops.append(t)
        d.line([f,t],fill=C["d2"],width=4); d.line([(f[0]-1,f[1]),(t[0]-1,t[1])],fill=C["hi"],width=1); d.line([(f[0],f[1]),(t[0],t[1])],fill=C["mid"],width=1)
        for k,half,drop in yards:
            m=at(k); hh=h*.34*drop
            n=int(half*2*K); l,r=R((m[0]-half,m[1]+.8),(m[0]+half,m[1]-.8))
            # la vela a brandelli: ogni colonna finisce dove capita
            edge=0
            for i in range(3,n-3):
                u=i/n; X=m[0]-half+2*half*u; Y=m[1]+.8-1.6*u
                base=hh*(0.62+.38*math.sin(u*9+level*2))*(.45 if .52<u<.66 else 1)
                if i%3==0: edge=rnd.uniform(-.35,.3)*hh
                ln=max(1,base+edge)
                p,q=P(X,Y),P(X,Y+ln)
                for yy in range(round(p[1]),round(q[1])+1):
                    xx=round(p[0])
                    hole=math.sin(xx*.55+level)*math.sin(yy*.6+2)>.72
                    if 0<=xx<W and 0<=yy<H and not hole:
                        im.putpixel((xx,yy),C["sail3"] if u<.14 or yy==round(p[1]) else C["sail"] if (i//4)%2 else C["sail2"])
            d.line([l,r],fill=C["hi"],width=1); d.line([(l[0],l[1]+1),(r[0],r[1]+1)],fill=C["d2"],width=1)
        if not yards:
            for o,z in ((0,3),(1,5),(2,2)): d.line([(t[0]+o-1,t[1]),(t[0]+o-1,t[1]-z)],fill=C["hi" if o==0 else "mid"])
    sp=R(s["spar"][:2],s["spar"][2:]); d.line(sp,fill=C["hi"],width=2)
    if len(tops)>1:
        for p,q in ((tops[0],sp[1]),(tops[0],sp[0]),(tops[0],tops[1])):
            mx,my=(p[0]+q[0])/2,(p[1]+q[1])/2+5
            d.line([p,(mx,my),q],fill=C["rope"])
    else: d.line([tops[0],sp[1]],fill=C["rope"]); d.line([tops[0],R((46,26.4))[0]],fill=C["rope"])
    # sartie
    for (x,h,lean,y) in s["masts"][:2]:
        for o in (-3,3.5): d.line(R((x+h*lean*.7,s["deck"]-h*.7),(x+o,s["deck"]+.5)),fill=C["rope"])
    # scafo
    mask=Image.new("L",(W,H),0); ImageDraw.Draw(mask).polygon([P(*q) for q in s["hull"]],fill=1); m=mask.load(); px=im.load()
    k,sn=math.cos(-a),math.sin(-a); xs=[q[0] for q in s["hull"]]; x0,x1=min(xs),max(xs)
    for y in range(H):
        for x in range(W):
            if not m[x,y]: continue
            X,Y=x-off[0]-c[0],y-off[1]-c[1]; u=(c[0]+X*k-Y*sn); v=(c[1]+X*sn+Y*k)
            r=int(v//5); inrow=v-r*5; side=(u/K-x0)/(x1-x0); depth=(v/K-s["deck"])
            edge=not m[x,y-1]
            tone=["mid","d1","d2","d3","keel"]
            t=.5+side*1.3+max(0,depth)*.13+(.35 if (r*37+level)%3==0 else 0)
            col=tone[min(4,int(t+(.5 if (x+y)%2 and (t%1)>.55 else 0)))]
            if inrow<1: col="hi" if t<1.2 else "mid" if t<2.2 else "d1"
            if inrow>=4: col="keel"
            if (int(u)+r*23)%37==0: col="keel"
            if (int(u)+r*23)%37 in(2,35) and 2<=inrow<3: col="hi"
            if edge: col="moon"
            elif not m[x,y-2]: col="hi"
            px[x,y]=C[col]
    # parapetto a pezzi
    for i in range(int((x1-x0)*K/5)):
        u=x0+2+i*5/K
        if rnd.random()<.62:
            q=P(u,0); xx=round(q[0]); col=[y for y in range(H) if 0<=xx<W and m[xx,y]]
            if col: z=rnd.choice([2,3,4]); d.line([(xx,col[0]-1),(xx,col[0]-z)],fill=C["hi"])
    # falle piccole e portelli
    for hx,hy in s["holes"]:
        q=R((hx,hy))[0]; d.polygon([(q[0]-4,q[1]),(q[0]-1,q[1]-3),(q[0]+4,q[1]-1),(q[0]+3,q[1]+3),(q[0]-2,q[1]+3)],fill=C["hole"]); d.line([(q[0]-3,q[1]+4),(q[0]+3,q[1]+4)],fill=C["mid"])
    ports=[]
    for p in s["ports"]:
        q=R(p)[0]; d.rectangle([q[0]-1,q[1]-1,q[0]+4,q[1]+3],fill=C["mid"]); d.rectangle([q[0],q[1],q[0]+3,q[1]+2],fill=C["hole"]); ports.append([q[0]+2,q[1]+1])
    # contorno scuro
    src=im.copy().load()
    for y in range(H):
        for x in range(W):
            if src[x,y][3]==0 and any(0<=x+i<W and 0<=y+j<H and src[x+i,y+j][3] for i,j in((1,0),(-1,0),(0,1),(0,-1))): px[x,y]=C["out"]
    # lo squarcio: cinque misure, buio e con il chiaro dentro
    hx,hy,hw,hh=s["hole"]; cx,cy=P(hx+hw/2,hy+hh/2); frames=[]
    for f in range(1,6):
        g=f/5; dark=Image.new("RGBA",(W,H),(0,0,0,0)); glow=Image.new("RGBA",(W,H),(0,0,0,0)); D=dark.load(); G=glow.load()
        rx,ry=hw*K/2*g,hh*K/2*(.35+.65*g); rr=random.Random(level*13+3)
        ja=[rr.uniform(-6,6)*g for _ in range(80)]; jb=[rr.uniform(-6,6)*g for _ in range(80)]
        for y in range(H):
            w=(y-cy)/ry
            if abs(w)>1: continue
            half=rx*math.sqrt(max(0,1-abs(w)**3)); l=cx-half-ja[y%80]; r=cx+half+jb[y%80]
            for x in range(int(l)-1,int(r)+2):
                if not(0<=x<W) or not m[x,y]: continue
                rim=x<l or x>r-1
                D[x,y]=C["rim"] if rim else C["hole"]
                e=min(1,math.hypot((x-cx)/(rx+1),(y-cy-1)/(ry+1)))
                t=e+(.12 if (x+y)%2 else 0)
                G[x,y]=rgb("6e431d" if rim else "fff0c8" if t<.38 else "f2b45c" if t<.72 else "a5682c" if t<1.0 else "5a3618")+(255,)
        frames.append((dark,glow))
    rr=random.Random(level*5+1); n={1:3,2:5,3:7}[level]; eyes=[]
    for i in range(400):
        e=[round(cx+rr.uniform(-hw*K/2+3,hw*K/2-7)),round(cy+rr.uniform(-hh*K/2+2,hh*K/2-2))]
        if all(abs(e[0]-o[0])>7 or abs(e[1]-o[1])>2 for o in eyes): eyes.append(e)
        if len(eyes)==n: break
    return im,frames,eyes,ports,[round(cx),round(cy)]

if __name__ == "__main__":
    bodies = Image.new("RGBA", (W * 3, H), (0, 0, 0, 0))
    holes = Image.new("RGBA", (HOLE[0] * 3, HOLE[1] * 10), (0, 0, 0, 0))
    sea = Image.new("RGBA", (SW * 4, SH * 3), (0, 0, 0, 0))
    for level in (1, 2, 3):
        body, frames, eyes, ports, mid = build(level)
        bodies.paste(body, ((level - 1) * W, 0))
        x, y = mid[0] - HOLE[0] // 2, mid[1] - HOLE[1] // 2
        for i, pair in enumerate(frames):
            for j, image in enumerate(pair):
                box = image.getbbox()
                assert box is None or (x <= box[0] and y <= box[1] and box[2] <= x + HOLE[0] and box[3] <= y + HOLE[1]), (level, i, box)
                holes.paste(image.crop((x, y, x + HOLE[0], y + HOLE[1])), ((level - 1) * HOLE[0], (i + 5 * j) * HOLE[1]))
        for i, state in enumerate(("chiusa", "bottino", "agguato", "affondata")):
            sea.paste(rgba(ship(level, state), NIGHT), (i * SW, (level - 1) * SH))
        print(level, json.dumps(dict(mid=mid, eyes=eyes, ports=ports)))
    bodies.save(os.path.join(ART, "navi.png"))
    holes.save(os.path.join(ART, "navi_squarci.png"))
    sea.save(os.path.join(ART, "navi_mare.png"))
