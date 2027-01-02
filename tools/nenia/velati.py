"""Chi si rialza: una sagoma sotto un velo di pizzo, che cammina a scatti e alla fine sparisce lasciandolo vuoto.
Chi si alza è la caduta al contrario, a strappi: la stoffa spinta da sotto il pavimento esplode.
Uso: blender -b --factory-startup -P velati.py -- SAGOMA CARTELLA. Sagome: uomo, granchio, cane. 24 al secondo, una figura ogni due."""
import json
src=open(__file__.replace("velati.py","scatti.py")).read()
head=src[src.index("import bpy"):src.index("from mathutils import Matrix")].replace("SHOT,OUT,PART,OF=a[0],a[1],int(a[2]),int(a[3]); LAST=int(a[4]) if len(a)>4 else 10**6;","WHO,OUT=a[0],a[1];")
exec(head)
COL=dict(uomo=(.75,.88,1.),granchio=(1.,.48,.06),cane=(1.,.10,.05))[WHO]
# Sotto non c'è la creatura: ci sono mani di cera, le stesse di lei, che camminano. Gli occhi stanno dentro, e filtrano.
if WHO=="uomo":
    P=[((0,.10,.30),(.17,.16,.34)),((0,.06,.68),(.23,.15,.17)),((.03,-.17,.86),(.100,.135,.135)),((-.24,-.06,.52),(.06,.09,.26)),((.24,-.06,.52),(.06,.09,.26))]; EYES_=[(-.012,-.255,.865),(.068,-.255,.855)]; SIZE=(2.35,2.35)
    PAWS=[((-.25,-.20,.42),(-.27,-.36,.05),(-.32,-.66,.0)),((.25,-.20,.42),(.29,-.30,.05),(.37,-.58,.0))]
elif WHO=="granchio":
    P=[((0,0,.26),(.44,.26,.16)),((.02,.03,.44),(.20,.17,.18)),((-.46,-.06,.40),(.11,.12,.15)),((.46,-.06,.36),(.12,.12,.15)),((-.42,.05,.14),(.14,.18,.14)),((.42,.05,.14),(.14,.18,.14))]; EYES_=[(-.20,-.215,.31),(-.07,-.235,.32),(.07,-.235,.31),(.20,-.215,.32)]; SIZE=(2.5,1.95)
    PAWS=[((-.46,-.10,.24),(-.54,-.30,.05),(-.74,-.50,.0)),((.46,-.10,.24),(.54,-.30,.05),(.74,-.50,.0)),((-.20,-.10,.22),(-.22,-.36,.05),(-.28,-.64,.0)),((.20,-.10,.22),(.22,-.36,.05),(.28,-.64,.0))]
else:
    P=[((-.04,0,.46),(.40,.11,.12)),((.10,0,.60),(.16,.10,.10)),((.44,-.04,.58),(.17,.085,.085)),((.62,-.06,.50),(.13,.055,.05)),((.30,0,.20),(.05,.07,.22)),((-.34,0,.22),(.06,.08,.24)),((-.46,0,.50),(.08,.05,.05))]; EYES_=[(.46,-.095,.615),(.555,-.10,.585)]; SIZE=(2.4,1.75)
    PAWS=[((.30,-.06,.24),(.36,-.17,.05),(.58,-.30,.0)),((.18,.04,.24),(.20,-.05,.05),(.42,-.16,.0)),((-.34,-.06,.24),(-.32,-.18,.05),(-.10,-.32,.0)),((-.44,.04,.24),(-.46,-.06,.05),(-.26,-.18,.0))]
root=bpy.data.objects.new("r",None); S.collection.objects.link(root)
def tied(o): bpy.context.view_layer.update(); o.parent=root; o.matrix_parent_inverse=root.matrix_world.inverted(); return o
for c,r in P: o=tied(ball(c,r,BLACK)); solid(o); o.hide_render=True
mats=glow("occhio",COL,26.)
for c in EYES_:                                                            # nel gioco gli occhi li mette il gioco: qui solo se non sono figure definitive
    if "definitive" not in a: tied(ball(c,.017,mats))
STEPS=[]
for i,(sh,w_,to) in enumerate(PAWS):
    old=set(S.objects); hand(w_,to,(0,0,1),l=.165,spread=.022,curl=.012,thumb=-1 if w_[0]>0 else 1); tube([sh,(Vector(sh)+Vector(w_))/2+Vector((0,-.05,.05)),w_],[.040,.032,.024],SKIN); e=bpy.data.objects.new("m",None); S.collection.objects.link(e)
    for o in set(S.objects)-old-{e}: o.parent=e
    STEPS.append(e)

SET=56; WALK=72; FALL_=34; HIGH=max(c[2]+r[2] for c,r in P)
def place(f):
    if f<0: return (0,0,0),(0,0,0)
    st=f//18; side=1 if st%2 else -1; d=f%18; k=(.5,1.15,1.)[min(2,d//2)]
    return (.030*side*k,0,.030*(d<4)),(.11*k*(1 if d<8 else .5),.11*side*k,.09*side*k)
for f in range(1,SET+WALK+1):
    p,r=place(f-SET); root.location=p; root.rotation_euler=r; root.keyframe_insert("location",frame=f); root.keyframe_insert("rotation_euler",frame=f)
    for i,e in enumerate(STEPS):                                          # le mani scattano avanti a turno, e battono a terra
        q=f-SET; d=(q%18) if q>=0 else 9; mine=((q//18)+i)%2==0 and q>=0; e.location=(.06 if WHO=="cane" else 0,-.07,.07) if mine and d<3 else (.03 if WHO=="cane" else 0,-.035,0) if mine and d<12 else (0,0,0); e.keyframe_insert("location",frame=f)
veil=grid(SIZE,(0,0,HIGH+.03),84,LACE,.35); r_=np.random.default_rng(2)
import bmesh
# Il bordo è irregolare, ma si taglia: schiacciarci i punti in eccesso bloccava la stoffa.
bm=bmesh.new(); bm.from_mesh(veil.data)
def outside(c): an=math.atan2(c.y,c.x); return math.hypot(c.x/SIZE[0],c.y/SIZE[1])*2>.92+.10*math.sin(an*5+1)+.07*math.sin(an*11)
bmesh.ops.delete(bm,geom=[v for v in bm.verts if outside(v.co)],context="VERTS"); bm.to_mesh(veil.data); bm.free()
drape(veil,None,.35,.03,30,SET+WALK); veil.modifiers["c"].settings.quality=6
exec(src[src.index("w=bpy.data.worlds.new"):src.index("S.frame_set(1); run(1,OFF-1)")])
cam.ortho_scale=2.5; co.location=Vector((.05 if WHO=="cane" else 0,0,.42))+Vector((0,-math.sin(tl),math.cos(tl)))*6; S.render.resolution_x=560; S.render.resolution_y=420; S.cycles.samples=36
from bpy_extras.object_utils import world_to_camera_view as W2
info={}; S.frame_set(1); run(1,SET-1); say("vestito")
def thick(): t=veil.modifiers.new("t","SOLIDIFY"); t.thickness=.003; veil.modifiers.new("s","SUBSURF").render_levels=1
def shot(n): S.render.filepath=f"{OUT}/{WHO}_{n}.png"; bpy.ops.render.render(write_still=True)
thick()
for f in range(WALK):
    S.frame_set(SET+f)
    if f%2: continue
    info[f//2]=[(lambda q:(q.x,1-q.y))(W2(S,co,root.matrix_world@Vector(c))) for c in EYES_]; shot("cammina_%02d"%(f//2))
say("cammina"); [veil.modifiers.remove(veil.modifiers[m]) for m in("t","s")]; freeze(veil)
for o in[o for o in S.objects if o.parent==root or o.parent in STEPS]: bpy.data.objects.remove(o)
drape(veil,None,.35,.02,30,FALL_); thick(); S.frame_set(1)
for f in range(1,FALL_+1):
    S.frame_set(f)
    if f%2==0: shot("cade_%02d"%(f//2-1))
json.dump(info,open(f"{OUT}/{WHO}.json","w")); say("fatto")
