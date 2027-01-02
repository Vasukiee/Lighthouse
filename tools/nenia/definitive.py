"""Le figure definitive della Nenia per il gioco: lo stesso scheletro di scatti.py, flauti interi, e per ogni figura due immagini:
il corpo, senza luce, e la mappa della luce (occhi e crepe, ognuna con il suo numero).
Uso: blender -b --factory-startup -P definitive.py -- moto|fine CARTELLA PARTE QUANTE DA A (ventiquattresimi degli scatti; per la fine 0 1)."""
import bpy,sys,math,time,os
import numpy as np
from mathutils import Vector,Euler
HERE=os.path.dirname(os.path.abspath(__file__)); a=sys.argv[sys.argv.index("--")+1:]; SHOT,OUT,PART,OF=a[0],a[1],int(a[2]),int(a[3]); FROM,TO=int(a[4]),int(a[5]); T0=time.time()
def say(*q): print("##",round(time.time()-T0,1),*q,flush=True)
bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene; exec(open(HERE+"/viso.py").read())
def fabric(name,c,rough=.8,lace=False,bump=.25):
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree; b=n.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(*c,1); b.inputs["Roughness"].default_value=rough; b.inputs["Sheen Weight"].default_value=.5; b.inputs["Sheen Roughness"].default_value=.4
    w=n.nodes.new("ShaderNodeTexNoise"); w.inputs["Scale"].default_value=160; w.inputs["Detail"].default_value=3; u=n.nodes.new("ShaderNodeBump"); u.inputs["Strength"].default_value=bump; u.inputs["Distance"].default_value=.002; n.links.new(w.outputs[0],u.inputs["Height"]); n.links.new(u.outputs[0],b.inputs["Normal"])
    if lace:
        t=n.nodes.new("ShaderNodeTexImage"); t.image=bpy.data.images.load(HERE+"/pizzo.png"); tr=n.nodes.new("ShaderNodeBsdfTransparent"); mx=n.nodes.new("ShaderNodeMixShader"); ad=n.nodes.new("ShaderNodeMath"); ad.operation="MAXIMUM"; ad.inputs[1].default_value=.42
        n.links.new(t.outputs["Alpha"],ad.inputs[0]); n.links.new(ad.outputs[0],mx.inputs[0]); n.links.new(tr.outputs[0],mx.inputs[1]); n.links.new(b.outputs[0],mx.inputs[2]); n.links.new(mx.outputs[0],n.nodes["Material Output"].inputs[0])
    return m
SKIN=wax("mani",flat=True); BLACK=fabric("veste",(.030,.027,.034)); LACE=fabric("velo",(.055,.048,.062),.7,True); BONE=fabric("osso",(.62,.52,.38),.45,False,.1)
def tube(pts,rs,m,order=3):
    cu=bpy.data.curves.new("t","CURVE"); cu.dimensions="3D"; cu.bevel_depth=1; cu.bevel_resolution=8; cu.use_fill_caps=True; sp=cu.splines.new("NURBS"); sp.points.add(len(pts)-1); sp.use_endpoint_u=True; sp.order_u=order; sp.resolution_u=10
    for p,q,r in zip(sp.points,pts,rs): p.co=(*q,1); p.radius=r
    o=bpy.data.objects.new("t",cu); S.collection.objects.link(o); cu.materials.append(m); return o
def ball(c,r,m): bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=20,location=c); o=bpy.context.object; o.scale=(r,r,r) if not hasattr(r,"__len__") else r; bpy.ops.object.shade_smooth(); o.data.materials.append(m); return o
def tint(o):
    if o.type=="MESH": l=o.data.color_attributes.new("tinta","FLOAT_COLOR","POINT"); l.data.foreach_set("color",np.tile((.74,.62,.50,1.),len(o.data.vertices)))
def hand(w,toward,normal,l=.150,spread=.0205,curl=.02,thumb=1):
    """Mano da bambola di cera: dita lunghe, con le giunture a sfera."""
    made=[]; w=Vector(w); d=(Vector(toward)-w).normalized(); n=Vector(normal).normalized(); side=d.cross(n).normalized()
    made.append(tube([w-d*.01,w+d*.035,w+d*.085],[.021,.030,.024],SKIN))
    for i in range(4):
        o=i-1.5; k=w+d*.088+side*o*spread; L_=l*(.82,1.,.95,.74)[i]*.66; tip=k+d*L_+side*o*spread*.45-n*curl; mid=k.lerp(tip,.48)+n*.010
        made+=[tube([w+d*.03+side*o*.013,w.lerp(k,.6)+side*o*.010+n*.005,k+n*.004],[.013,.012,.0112],SKIN),tube([k+n*.004,k.lerp(mid,.5)+n*.006,mid],[.0108,.0098,.0092],SKIN),tube([mid,mid.lerp(tip,.55)+n*.002,tip],[.0092,.0078,.0045],SKIN),ball(k+n*.004,.0122,SKIN),ball(mid,.0104,SKIN)]
    b=w+d*.02+side*thumb*.022; made+=[tube([b,w+d*.06+side*thumb*.048,w+d*.112+side*thumb*.052-n*curl],[.014,.0115,.006],SKIN)]; return made
def grid(size,center,n,m,turn=0.,hole=None):
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=n,y_subdivisions=int(n*size[1]/size[0]),size=1,location=center); o=bpy.context.object; o.scale=(size[0],size[1],1); o.rotation_euler=(0,0,turn); bpy.ops.object.transform_apply(location=False,scale=True,rotation=True); o.data.materials.append(m)
    if hole:
        import bmesh; b=bmesh.new(); b.from_mesh(o.data); bmesh.ops.delete(b,geom=[v for v in b.verts if (v.co.x-hole[0])**2+(v.co.y-hole[1])**2<hole[2]**2],context="VERTS"); b.to_mesh(o.data); b.free()
    bpy.ops.object.transform_apply(location=True); [setattr(f,"use_smooth",True) for f in o.data.polygons]; return o
def drape(o,pins,mass=.4,stiff=.05,friction=30,frames=80):
    m=o.modifiers.new("c","CLOTH"); c=m.settings; c.quality=5; c.mass=mass; c.tension_stiffness=18; c.compression_stiffness=18; c.shear_stiffness=6; c.bending_stiffness=stiff; c.air_damping=1.; m.collision_settings.distance_min=.008; m.collision_settings.collision_quality=2; m.collision_settings.friction=friction
    if pins: g=o.vertex_groups.new(name="p"); g.add([v.index for v in o.data.vertices if pins(v.co)],1.,"REPLACE"); c.vertex_group_mass="p"
    m.point_cache.frame_end=frames+40
def freeze(o):
    dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data=me; [setattr(f,"use_smooth",True) for f in me.polygons]
def solid(o,t=.008): bpy.context.view_layer.objects.active=o; o.modifiers.new("k","COLLISION"); o.collision.thickness_outer=t; o.collision.cloth_friction=30; return o
def run(a,b):
    for f in range(a,b+1): S.frame_set(f)
bpy.ops.mesh.primitive_plane_add(size=14,location=(0,0,0)); floor=solid(bpy.context.object); floor.hide_render=True

from mathutils import Matrix
H=Vector((.01,-.16,1.06)); SC=1.62; proxy=[]
for c,q in(((0,.03,.20),(.27,.27,.24)),((0,.02,.48),(.19,.16,.26)),((0,-.02,.72),(.17,.12,.13)),((-.17,-.02,.755),(.075,.075,.07)),((.17,-.02,.755),(.075,.075,.07)),((-.15,-.28,.12),(.14,.20,.12)),((.15,-.28,.12),(.14,.20,.12)),((-.235,-.08,.60),(.062,.075,.16)),((.235,-.08,.60),(.062,.075,.16))): o=ball(c,q,BLACK); o.hide_render=True; solid(o); proxy.append(o)
gown=grid((2.15,2.25),(0,-.02,.855),105,BLACK,.4,(0,.0,.075)); drape(gown,lambda c:(c.x**2+(c.y+.02)**2)<.105**2,.5,.08); run(1,55); freeze(gown); say("veste")
for o in proxy: bpy.data.objects.remove(o)
def empty(p): e=bpy.data.objects.new("e",None); e.location=p; e.rotation_mode="XYZ"; S.collection.objects.link(e); return e
def tie(o,e): bpy.context.view_layer.update(); o.parent=e; o.matrix_parent_inverse=e.matrix_world.inverted()
def curves(): return [o for o in S.objects if o.type=="CURVE"]
# testa: un viso per ogni espressione, tutti attaccati allo stesso perno
neck=empty(H); skull=ball(H+Vector((0,.060,.022)),(.138,.178,.214),BLACK); skull.hide_render=True; tie(skull,neck)
FACES={}
for key in((0,0),(.5,.5),(1,1),(0,.55),(0,1)): f=face(H,0,0,0,SC,*key,6,1.,True); tie(f,neck); FACES[key]=f
# mani: rigide, ognuna sul suo polso
HANDS={}
for k in(-1,1):
    w=Vector((.150*k,-.345,.770)); old=set(S.objects); e=empty(w); hand(w,(H[0]+.100*k,-.345,H[2]-.03),(0,-1,.05),l=.185,spread=.026,curl=-.008,thumb=-k)
    for o in set(S.objects)-old-{e}: tie(o,e)
    HANDS[k]=(e,w,tube([(.235*k,-.12,.50),(.22*k,-.28,.60),w],[.050,.040,.028],SKIN))
throat=tube([(0,-.02,.78),(0,-.05,.86),(H[0],H[1]+.05,H[2]-.05)],[.062,.056,.060],SKIN)
PIPES=[]
for i in range(10):
    an=math.radians(-78+156*i/9); d=Vector((math.sin(an),.0,math.cos(an))); q=Vector((H[0],.06,H[2]-.02)); L_=.27+.035*((i*7)%3); old=set(S.objects); e=empty(q+d*(.25+L_*.5))
    tube([q+d*.25,q+d*(.25+L_*.5),q+d*(.25+L_)],[.0095,.0105,.0125],BONE); tube([q+d*(.25+L_),q+d*(.265+L_),q+d*(.285+L_)],[.013,.018,.024],BONE)
    for j in range(5): ball(q+d*(.29+L_*.13*j)+Vector((0,-.0095,0)),(.0042,.003,.0042),BLACK)
    for o in set(S.objects)-old-{e}: tie(o,e)
    PIPES.append((e,e.location.copy(),d))
# --- le pose. p testa avanti, r di lato, y voltata, z su; L e R le mani (x, y, z, giro); b busto di lato, f avanti; s i flauti; o bocca e occhi; c crepe
REST=dict(p=.14,r=.08,y=0.,z=0.,L=(0,0,0,0),R=(0,0,0,0),b=0.,f=0.,s=0.,o=(0,0,2),go=0.)
OUTW=dict(L=(-.17,-.03,-.04,-.5),R=(.17,-.03,-.04,.5))
MOVES=[(0,{}),(16,dict(r=.60,p=.02)),(32,dict(r=-.52)),(40,dict(r=-.40)),(42,dict(r=-.58)),(44,dict(r=-.44)),
 (54,dict(r=-.12,b=-.06,R=(.10,-.04,.10,.35),p=.10)),(62,dict(r=.26,b=.17,f=.06,R=(.17,-.20,-.47,.25),p=.22,go=.55)),(74,dict(r=.06,b=.02,f=0.,R=(0,0,0,0),p=.14,go=1.)),
 (80,dict(r=.16,b=-.06,L=(-.10,-.04,.10,-.35))),(88,dict(r=-.26,b=.17,f=.06,L=(.02,-.22,-.47,-.2),p=.22,go=1.55)),(100,dict(r=-.05,b=.02,f=0.,L=(0,0,0,0),p=.14,go=2.)),
 (108,dict(y=.75,p=.04)),(118,dict(y=-.62,r=.14)),
 (126,dict(y=0.,r=0.,p=.46,z=-.05,s=-.07,f=.05,**OUTW)),
 (138,dict(p=-.26,z=.05,s=.13,f=-.03,o=(1,1,2),L=(.015,-.012,.085,0),R=(-.015,-.012,.085,0))),(146,dict(L=(.01,-.014,.03,0),R=(-.01,-.014,.03,0),o=(1,1,3),r=.26)),(156,dict(L=(0,-.012,-.03,0),R=(0,-.012,-.03,0),o=(1,1,4),r=-.22)),(168,dict(L=(0,-.01,-.085,0),R=(0,-.01,-.085,0),r=.32,y=.12)),(180,dict(r=0.,y=0.,p=-.34,s=.17)),
 (198,dict(p=.32,z=0.,s=0.,f=0.,o=(0,0,4),L=(0,0,0,0),R=(0,0,0,0))),(216,dict(r=.42,p=.12)),
 (234,dict(r=-.72,y=.5,p=-.12,b=.12,s=.05,**OUTW)),(240,dict(r=.50,y=-.3,b=-.08)),(246,dict(r=0.,y=0.,p=0.,b=0.,s=0.,o=(0,1,4),L=(0,0,0,0),R=(0,0,0,0)))]
END_=264
def mixed(a,b,u):
    if isinstance(a,tuple): return tuple(p+(q-p)*u for p,q in zip(a,b))
    return a+(b-a)*u
KEYS=[]; now=dict(REST)
for t,ch in MOVES: now={**now,**ch}; KEYS.append((t,dict(now)))
def state(t):
    """Uno scatto: in un disegno è già oltre la posa, in due torna al suo posto, poi sta fermo."""
    i=max(j for j,(k,_) in enumerate(KEYS) if k<=t); k,b=KEYS[i]; a_=KEYS[i-1][1] if i else b; d=t-k; u=(.62,1.20,1.14,.95,.97,1.)[min(5,d)] if i else 1.; s={n:(b[n] if n=="o" else mixed(a_[n],b[n],u)) for n in b}
    if b["o"]!=a_["o"] and d<2 and (b["o"][0]!=a_["o"][0]): s["o"]=(.5,.5,2 if b["o"][2]==2 else 4)
    if 138<=t<196: h=math.sin(t*2.9)*.022; s["r"]+=h; s["y"]+=math.sin(t*4.1)*.02; s["s"]+=.012*math.sin(t*3.7)
    return s
OFF=72
def pose(f,key=True):
    """Mette i perni dove li vuole il fotogramma f."""
    s=state(max(FROM,f-OFF+FROM)) if SHOT=="moto" else {**REST,"p":0.,"r":0.,"o":(0,1)}; bx=lambda z:Vector((s["b"]*z*z,-s["f"]*z*z,0))
    neck.location=H+bx(1.)+Vector((0,0,s["z"])); neck.rotation_euler=(s["p"],s["r"],s["y"])
    for k in(-1,1):
        e,w,arm=HANDS[k]; h=s["L"] if k<0 else s["R"]; e.location=w+bx(.8)+Vector(h[:3]); e.rotation_euler=(0,h[3],0)
    for e,q,d in PIPES: e.location=q+bx(1.)+d*s["s"]+Vector((0,0,s["z"]*.5)); e.rotation_euler=(0,s["r"]*.10,0)
    if gown.data.shape_keys: K=gown.data.shape_keys.key_blocks; K["lato"].value=s["b"]; K["avanti"].value=s["f"]
    if key:
        for e in[neck]+[HANDS[k][0] for k in HANDS]+[p[0] for p in PIPES]: e.keyframe_insert("location",frame=f); e.keyframe_insert("rotation_euler",frame=f)
        for n in("lato","avanti"): gown.data.shape_keys.key_blocks[n].keyframe_insert("value",frame=f)
    return s
def flesh(s):
    """Braccia, gola e viso giusti per questo disegno."""
    for k in(-1,1):
        e,w,arm=HANDS[k]; W_=e.matrix_world.translation; el=Vector((.235*k+s["b"]*.25,-.12,.50)); mid=(el+W_)/2+Vector((.030*k,-.045,-.03)); pts=arm.data.splines[0].points
        for p,q in zip(pts,(el,mid,W_)): p.co=(*q,1)
    N_=neck.matrix_world@(neck.matrix_world.inverted()@neck.matrix_world.translation); pts=throat.data.splines[0].points; q=neck.matrix_world.to_3x3()@Vector((0,.05,-.05))+neck.matrix_world.translation
    for p,c in zip(pts,(Vector((s["b"]*.6,-.02,.78)),(Vector((s["b"]*.7,-.03,.80))+q)/2,q)): p.co=(*c,1)
    for key,f in FACES.items(): f.hide_render=key!=tuple(s["o"][:2])
gown.shape_key_add(name="Basis")
for n,ax,sg in(("lato",0,1),("avanti",1,-1)):
    kb=gown.shape_key_add(name=n); kb.slider_min=-1; kb.slider_max=1
    for v,q in zip(gown.data.vertices,kb.data): z=max(0,v.co.z); c=v.co.copy(); c[ax]+=sg*z*z; q.co=c
crown=H+Vector((0,.045,.240)); LONG_=2.4; veil=grid((2.1,LONG_),(crown[0],crown[1]+LONG_/2-.165,crown[2]+.004),100,LACE); pin=lambda c:(c.x-crown[0])**2+(c.y-crown[1])**2<.050**2
g=veil.vertex_groups.new(name="p"); ids=[v.index for v in veil.data.vertices if pin(v.co)]; g.add(ids,1.,"REPLACE"); pose(1,False); bpy.context.view_layer.update()
neck.location=H; neck.rotation_euler=(0,0,0); bpy.context.view_layer.update(); hk=veil.modifiers.new("h","HOOK"); hk.object=neck; hk.vertex_group="p"; hk.matrix_inverse=neck.matrix_world.inverted()
drape(veil,None,.35,.03,30,OFF+END_); veil.modifiers["c"].settings.vertex_group_mass="p"; veil.modifiers["c"].settings.quality=8; solid(skull); solid(gown,.006)
for f in range(1,OFF+END_+2): pose(f)
for ac in bpy.data.actions:
    try: cs=ac.fcurves
    except AttributeError: cs=[c for l in ac.layers for st in l.strips for bag in st.channelbags for c in bag.fcurves]
    for c in cs:
        for k in c.keyframe_points: k.interpolation="LINEAR"
w=bpy.data.worlds.new("w"); S.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[1].default_value=.22
def sun(rot,e,c=(1,1,1),ang=.2): l=bpy.data.lights.new("s","SUN"); l.energy=e; l.angle=ang; l.color=c; o=bpy.data.objects.new("s",l); o.rotation_euler=rot; S.collection.objects.link(o)
sun((math.radians(50),0,math.radians(-46)),4.2,(1,.92,.80)); sun((math.radians(72),0,math.radians(128)),1.5,(.66,.72,1.)); sun((math.radians(60),0,math.radians(190)),2.,(.8,.7,1.))
cam=bpy.data.cameras.new("c"); cam.type="ORTHO"; cam.ortho_scale=2.30; co=bpy.data.objects.new("c",cam); S.collection.objects.link(co); tl=math.radians(80); co.rotation_euler=(tl,0,0); co.location=Vector((0,0,.80))+Vector((0,-math.sin(tl),math.cos(tl)))*6; S.camera=co
S.render.engine="CYCLES"; pf=bpy.context.preferences.addons["cycles"].preferences; pf.compute_device_type="HIP"; pf.get_devices(); gpu=[d for d in pf.devices if d.type=="HIP"]; [setattr(d,"use",d.type=="HIP") for d in pf.devices]; S.cycles.device="GPU" if gpu else "CPU"; S.cycles.samples=30; S.cycles.transparent_max_bounces=16; S.render.film_transparent=True; S.view_settings.view_transform="Standard"; S.render.resolution_x=1120; S.render.resolution_y=880; S.render.image_settings.color_mode="RGBA"

cam.ortho_scale=2.30*1.16; S.render.resolution_x=round(1120*1.16); S.render.resolution_y=round(880*1.16); co.location.z+=.085
S.frame_set(1); run(1,OFF-1); say("velo")
def flat(v): return glow("piatto%d"%v,(v/10,)*3,1.)
CODE={1:flat(8),2:flat(8),3:flat(0),**{4+i:flat(1+i) for i in range(6)}}; NIGHT=flat(0)
def shot(name):
    """Il corpo, e la mappa: 8 occhi, da 1 a 6 le crepe, 0 tutto il resto che sta davanti."""
    S.render.filepath=f"{OUT}/{name}.png"; bpy.ops.render.render(write_still=True)
    kept=[(o,i,sl.material) for o in S.objects if o.type in("MESH","CURVE") and not o.hide_render for i,sl in enumerate(o.material_slots)]; shown=[f for f in FACES.values() if not f.hide_render]
    for o,i,m in kept: o.material_slots[i].material=CODE.get(i,NIGHT) if o in shown else NIGHT
    was=S.cycles.samples,S.view_settings.view_transform; S.cycles.samples=1; S.cycles.use_denoising=False; S.view_settings.view_transform="Raw"; S.cycles.pixel_filter_type="BOX"; S.cycles.filter_width=.01; S.render.filepath=f"{OUT}/{name}_luce.png"; bpy.ops.render.render(write_still=True)
    S.cycles.samples,S.view_settings.view_transform=was; S.cycles.pixel_filter_type="BLACKMAN_HARRIS"; S.cycles.filter_width=1.5
    for o,i,m in kept: o.material_slots[i].material=m
    say(name)
for o in(gown,veil): t=o.modifiers.new("t","SOLIDIFY"); t.thickness=.003; o.modifiers.new("s","SUBSURF").render_levels=1
def todo(name):
    if not os.path.exists(f"{OUT}/{name}_luce.png"): shot(name)
if SHOT=="moto":
  for t in range(FROM,TO):
      S.frame_set(OFF+t-FROM)
      if t%2==0 and (t//2)%OF==PART and not os.path.exists(f"{OUT}/lei_{t//2:03d}_luce.png"): s=state(t); flesh(s); shot("lei_%03d"%(t//2))
  sys.exit()
# --- la fine: dentro non c'era nessuno
flesh(pose(OFF,False)); bpy.context.view_layer.update()
for o in(gown,veil): [o.modifiers.remove(o.modifiers[m]) for m in("t","s") if m in o.modifiers]
freeze(veil); dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(gown.evaluated_get(dg)); gown.modifiers.clear(); gown.shape_key_clear(); gown.data=me; bpy.data.objects.remove(skull)
for o in[neck]+[HANDS[k][0] for k in HANDS]+[p[0] for p in PIPES]: o.animation_data_clear()
for o in(gown,veil): drape(o,None,.5,.03,40,90); t=o.modifiers.new("t","SOLIDIFY"); t.thickness=.003
arms=[HANDS[k][2] for k in HANDS]+[throat]; S.frame_set(1); start={e:(e.location.copy(),e.rotation_euler.copy()) for e in[HANDS[k][0] for k in HANDS]+[p[0] for p in PIPES]}
def eyes(key):
    for q,f in FACES.items(): f.hide_render=q!=key
eyes((0,1)); n=0
for f in range(1,40):
    S.frame_set(f); t=f/24; u=min(1,t/.80); k=u*u*(3-2*u); neck.location=H+Vector((0,-.16*k,-(H[2]-.165)*k)); neck.rotation_euler=(-.92*k,.20*k,0)
    for o in arms: o.location=(0,0,-4.9*t*t*.9); o.hide_render=t>.36
    for i,(e,(q,rr)) in enumerate(start.items()):
        late=0. if i<2 else .03*((i*3)%7); d=max(0,t-late); fall=min(q.z-(.05 if i<2 else .07+.03*(i%3)),4.9*d*d*.85); e.location=q-Vector((0,0,fall)); w_=min(1,fall/q.z); e.rotation_euler=(rr[0]+(1.35*w_ if i<2 else 1.25*w_),rr[1]+((i%3)-1)*.9*w_,rr[2])
    if f%2==1:
        if n%OF==PART: todo("fine_%03d"%n)
        n+=1
for key in((0,.55),(0,0)):
    eyes(key)
    if n%OF==PART: todo("fine_%03d"%n)
    n+=1
