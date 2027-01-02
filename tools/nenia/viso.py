"""Il viso della Nenia: una maschera di cera, scolpita a formule. Eseguito dentro reale.py."""
import bpy,math
import numpy as np
from mathutils import Vector,Euler
def wax(name="cera",tone=(.74,.62,.50),flat=False):
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree; b=n.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value=.42; b.inputs["Subsurface Weight"].default_value=.35; b.inputs["Subsurface Radius"].default_value=(.02,.010,.006); b.inputs["Specular IOR Level"].default_value=.45
    at=n.nodes.new("ShaderNodeVertexColor"); at.layer_name="tinta"; no=n.nodes.new("ShaderNodeTexNoise"); no.inputs["Scale"].default_value=26; no.inputs["Detail"].default_value=8; mx=n.nodes.new("ShaderNodeMix"); mx.data_type="RGBA"; mx.blend_type="MULTIPLY"; mx.inputs[0].default_value=.30
    (n.links.new(at.outputs[0],mx.inputs[6]) if not flat else setattr(mx.inputs[6],"default_value",(*tone,1))); n.links.new(no.outputs[0],mx.inputs[7]); n.links.new(mx.outputs[2],b.inputs["Base Color"])
    bu=n.nodes.new("ShaderNodeBump"); bu.inputs["Strength"].default_value=.10; bu.inputs["Distance"].default_value=.003; n2=n.nodes.new("ShaderNodeTexNoise"); n2.inputs["Scale"].default_value=70; n2.inputs["Detail"].default_value=6; n.links.new(n2.outputs[0],bu.inputs["Height"]); n.links.new(bu.outputs[0],b.inputs["Normal"]); return m
def glow(name,c,e):
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree; n.nodes.clear(); o=n.nodes.new("ShaderNodeOutputMaterial"); q=n.nodes.new("ShaderNodeEmission"); q.inputs[0].default_value=(*c,1); q.inputs[1].default_value=e; n.links.new(q.outputs[0],o.inputs[0]); return m
VIOLET=(.42,.07,.95)
def face(c,pitch,yaw,roll,s,sing=0.,opened=0.,cuts=0,new=1.,split=False):
    """c è il centro della testa, guarda verso -Y. cuts: crepe di luce sulle guance."""
    R=Euler((pitch,roll,yaw)).to_matrix(); nu,nv=420,420; bpy.ops.mesh.primitive_grid_add(x_subdivisions=nu,y_subdivisions=nv,size=2); o=bpy.context.object; o.name="viso"; me=o.data
    n=len(me.vertices); co=np.empty(n*3); me.vertices.foreach_get("co",co); co=co.reshape(-1,3); th=co[:,0]*math.pi*.80; ph=co[:,1]*math.pi*.5
    x=np.cos(ph)*np.sin(th); y=-np.cos(ph)*np.cos(th); z=np.sin(ph)                           # una sfera aperta dietro, aperta bene davanti
    low=np.clip(-z,0,1); X=x*.078*(1-.36*low**2.2); Z=np.where(z>0,z*.128,z*(.122+.020*sing)); Y=y*np.where(y<0,.098,.110)*(1-.10*low**2)
    g=lambda cx,cz,rx,rz,p=2.:np.exp(-np.abs((X-cx)/rx)**p-np.abs((Z-cz)/rz)**p); A=np.abs(X); G=lambda cx,cz,rx,rz,p=2.:np.exp(-np.abs((A-cx)/rx)**p-np.abs((Z-cz)/rz)**p)
    jaw=-.016*sing; h=np.zeros(n)
    h+=.020*np.exp(-(X/.0085)**2)*np.clip((.030-Z)/.055,0,1)*(Z<.032)*np.clip((Z+.040)/.008,0,1)        # la canna del naso
    h+=.011*g(0,-.030,.0095,.0085)+.0065*G(.0115,-.033,.0062,.0065)-.006*G(.0065,-.0405,.0040,.0028)      # punta, ali, narici
    h+=.0062*G(.033,.029,.026,.0075)+.004*g(0,.032,.02,.012)                                              # arcate
    h-=.0150*G(.031,.006,.0205,.0155)                                                                     # orbite
    lid=G(.031,.003,.0165,.0115,2.4); h+=.0115*lid                                                        # il globo sotto la palpebra
    sag=.003-.0062*(1-((A-.031)/.0165)**2); line=np.exp(-((Z-(sag-.0022))/.0011)**2)*(np.abs(A-.031)<.0165); h-=.0030*line*(1-opened)
    crease=np.exp(-((Z-(.0135-.10*(A-.031)**2/.0165))/.0013)**2)*(np.abs(A-.031)<.018); h-=.0016*crease
    h+=.0085*G(.052,-.018,.016,.013)-.0085*G(.043,-.055,.013,.022)-.0035*G(.024,-.043,.006,.016)          # zigomi, guance, la piega del naso
    up=-.0605; lo=-.0725+jaw*1.6; h+=.0052*g(0,up,.021,.0048)-.0022*g(0,-.050,.0036,.006)+.0016*G(.006,up+.001,.006,.004)+.0066*g(0,lo,.0175,.0052)
    mid=(up+lo)/2-.0004; seam=np.exp(-((Z-mid+.0010*np.cos(X*170))/.0011)**2)*(A<.0235); h-=.0042*seam*(1-min(1,sing*3)); h-=.0045*g(0,lo-.0115,.017,.0045); h+=.0080*g(0,-.100+jaw*1.3,.017,.012)
    hole=np.zeros(n)
    if sing: hole=np.exp(-np.abs(X/(.0135-.001*sing))**2.2-np.abs((Z-mid+.002)/(.0040+.0175*sing))**2.4); h-=.060*np.clip(hole-.38,0,1)*min(1,sing*1.5)
    k=np.clip((-y+.05)/.5,0,1); Y=Y-h*k
    eye=(np.abs((A-.031)/.0150)**2+np.abs((Z-.0035)/(.0005+.0085*opened))**2<1)&(opened>.05)
    P=np.stack([X,Y,Z],1)
    # Le crepe: dal basso della palpebra giù per la guancia, spezzate come nella cera.
    crack=np.zeros(n); which=np.zeros(n,int); rng=np.random.default_rng(7); C=[(-1,.030,0),(1,.028,0),(-1,.045,1),(1,.043,1),(-1,.018,2),(1,.056,1)]
    for i,(sd,x0,t) in enumerate(C[:cuts]):
        top=(-.012,-.016,-.020)[t]; length=(.066,.052,.040)[t]*(new if i==cuts-1 else 1); zs=np.linspace(0,1,9); xs=sd*(x0-.008*zs)+np.cumsum(rng.normal(0,.0011,9)); q=(top-Z)/length; inside=(q>0)&(q<1); cx=np.interp(q,zs,xs); wd=.0017*(1-.75*np.clip(q,0,1)); d=np.abs(X-cx); one=np.where(inside,np.exp(-(d/wd)**2),0); which[one>crack]=i; crack=np.maximum(crack,one)
    P[:,1]+=(0 if split else .0045)*crack*k
    W=(R@Vector((0,0,0))); P=(np.array(R)@(P*s).T).T+np.array(c); me.vertices.foreach_set("co",P.ravel())
    col=np.ones((n,4)); base=np.array([.80,.69,.565]); col[:,:3]=base
    shade=.55*G(.031,.004,.021,.016)+.30*G(.043,-.052,.016,.022)+.28*g(0,-.043,.014,.006)+.65*line*(1-opened); col[:,:3]*=(1-np.clip(shade,0,.9)[:,None]*np.array([.55,.70,.62])); lips=np.clip(g(0,up,.020,.0045)+g(0,lo,.017,.005),0,1); col[:,:3]*=1-lips[:,None]*np.array([.30,.52,.45])
    la=me.color_attributes.new("tinta","FLOAT_COLOR","POINT"); la.data.foreach_set("color",col.ravel())
    for m in(wax(),glow("luce",VIOLET,5.),glow("crepa",(.42,.06,.95),3.),glow("gola",(.002,.001,.003),1.)): me.materials.append(m)
    lp=np.empty(len(me.polygons)*4,int); me.polygons.foreach_get("vertices",lp); lp=lp.reshape(-1,4); idx=np.zeros(len(lp),int); idx[crack[lp].min(1)>.35]=2; idx[hole[lp].min(1)>.52]=3; idx[(line[lp].min(1)>.30)&(opened<.05)]=2; idx[eye[lp].all(1)]=3; iris=((A-.0305)**2+((Z-.004)*1.0)**2<.0042**2)&eye; idx[iris[lp].all(1)]=1
    if split:                                                            # posti: 0 cera, 1 occhi, 2 palpebre, 3 gola, da 4 in poi una crepa per posto
        for _ in range(6): me.materials.append(me.materials[0])
        lid2=(line[lp].min(1)>.30)&(opened<.05); cr=crack[lp].min(1)>.35; idx[cr]=4+which[lp[cr][:,0]]; idx[lid2]=2
    me.polygons.foreach_set("material_index",idx); me.polygons.foreach_set("use_smooth",np.ones(len(lp),bool)); me.update(); return o
