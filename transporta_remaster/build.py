import bpy,bmesh,math,random,os,sys
from mathutils import Vector as V, Matrix as M
os.chdir(os.path.dirname(os.path.abspath(__file__)))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene; random.seed(4)
MT={}; BX=[]
def img(p,data=False):
    i=bpy.data.images.load(os.path.abspath(p)); i.colorspace_settings.name='Non-Color' if data else 'sRGB'; return i
def mat(n,col=(1,1,1),rough=.5,metal=0,tex=None,png=None,alpha=1,emit=0,nrm=None,tile=1.0):
    m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; L=nt.links.new
    lin=[(c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4) for c in col]
    b.inputs['Base Color'].default_value=(*lin,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    def t(p,d=False): k=nt.nodes.new('ShaderNodeTexImage'); k.image=img(p,d); return k
    if tex:
        L(t(f't/{tex}_c.jpg').outputs[0],b.inputs['Base Color'])
        s=nt.nodes.new('ShaderNodeSeparateColor'); L(t(f't/{tex}_r.jpg',True).outputs[0],s.inputs[0]); L(s.outputs['Green'],b.inputs['Roughness']); L(s.outputs['Blue'],b.inputs['Metallic'])
        nrm=f't/{tex}_n.jpg'
    if nrm: q=nt.nodes.new('ShaderNodeNormalMap'); L(t(nrm,True).outputs[0],q.inputs['Color']); L(q.outputs[0],b.inputs['Normal'])
    if png:
        k=t(png); L(k.outputs[0],b.inputs['Base Color'])
        if alpha!=1: L(k.outputs[1],b.inputs['Alpha']); m.surface_render_method='BLENDED'
    if emit: b.inputs['Emission Color'].default_value=(*lin,1); b.inputs['Emission Strength'].default_value=emit
    m['tile']=tile; m.use_backface_culling=False; MT[n]=m
mat('lak',tex='lak',tile=1.1); mat('drevo',tex='drevo',tile=.9); mat('preklizka',tex='preklizka',tile=1.2); mat('nerez',tex='nerez',tile=.5)
mat('ocel',tex='ocel',tile=.7); mat('lino',tex='lino',tile=.6); mat('teraco',tex='teraco',tile=.55); mat('beton',tex='beton',tile=1)
mat('drat',(.40,.25,.12),.45,.35); mat('mriz',(.50,.47,.42),.35,.9); mat('bakelit',(.045,.04,.038),.22); mat('cervena',(.48,.05,.05),.28); mat('slonovina',(.88,.84,.70),.35)
mat('hlinik',(.72,.72,.70),.38,.9); mat('mosaz',(.62,.48,.24),.35,1); mat('lano',(.20,.19,.17),.5,.8); mat('zavazi',(.23,.24,.23),.7,.2); mat('guma',(.05,.05,.05),.85)
mat('kontrolka',(.95,.10,.05),.25,emit=1.2); mat('svetlo',(1,.88,.68),.4,emit=3)
mat('dratosklo',rough=.18,png='t/sklo_c.png',alpha=0,nrm='t/sklo_n.jpg',tile=.2)
for n in('zpchs','nosnost','navod'): mat('st_'+n,rough=.25,png=f't/{n}.png')
for n in('panel_txt','volat_txt','patro'): mat('st_'+n,rough=.6,png=f't/{n}.png',alpha=0)

class G:
    def __init__(s,name,o=(0,0,0),parent=None): s.n=name;s.o=V(o);s.bm=bmesh.new();s.uv=s.bm.loops.layers.uv.new('UVMap');s.m=[];s.p=parent
    def mi(s,m):
        if m not in s.m: s.m.append(m)
        return s.m.index(m)
    def add(s,b,m,proj=True,flip=False,bev=0,seg=2,off=True):
        if bev:
            e=[e for e in b.edges if len(e.link_faces)==2 and e.calc_face_angle(0)>.5]
            bmesh.ops.bevel(b,geom=e,offset=bev,segments=seg,profile=.5,affect='EDGES',clamp_overlap=True)
        b.normal_update(); u=b.loops.layers.uv.verify(); k=s.mi(m)
        if proj:
            t=MT[m]['tile']; o=(random.random(),random.random()) if off else (0,0)
            for f in b.faces:
                n=f.normal; a=max(range(3),key=lambda i:abs(n[i]))
                for l in f.loops:
                    c=l.vert.co; p=(c.y,c.z) if a==0 else (c.x,c.z) if a==1 else (c.x,c.y)
                    if flip: p=(p[1],p[0])
                    l[u].uv=(p[0]/t+o[0],p[1]/t+o[1])
        vm={v:s.bm.verts.new(v.co) for v in b.verts}
        for f in b.faces:
            g=s.bm.faces.new([vm[v] for v in f.verts]); g.material_index=k; g.smooth=True
            for a,c in zip(g.loops,f.loops): a[s.uv].uv=c[u].uv
        b.free()
    def box(s,x0,x1,y0,y1,z0,z1,m='lak',bev=.002,**k):
        BX.append((s.n,m,[sorted((x0,x1)),sorted((y0,y1)),sorted((z0,z1))]))
        b=bmesh.new(); bmesh.ops.create_cube(b,size=1,matrix=M.Translation(((x0+x1)/2,(y0+y1)/2,(z0+z1)/2))@M.Diagonal((abs(x1-x0),abs(y1-y0),abs(z1-z0),1))); s.add(b,m,bev=bev,**k)
    def cyl(s,a,c,r,m,r2=None,n=20,bev=0,**k):
        a=V(a);c=V(c);d=c-a; b=bmesh.new()
        bmesh.ops.create_cone(b,cap_ends=True,segments=n,radius1=r,radius2=r if r2 is None else r2,depth=d.length,matrix=M.Translation((a+c)/2)@d.to_track_quat('Z','Y').to_matrix().to_4x4()); s.add(b,m,bev=bev,**k)
    def ball(s,c,r,m,sc=(1,1,1),n=20):
        b=bmesh.new(); bmesh.ops.create_uvsphere(b,u_segments=n,v_segments=n//2,radius=r,matrix=M.Translation(c)@M.Diagonal((*sc,1))); s.add(b,m)
    def quad(s,o,u,v,m):   # štítek s celou texturou
        o,u,v=V(o),V(u),V(v); b=bmesh.new(); f=b.faces.new([b.verts.new(p) for p in(o,o+u,o+u+v,o+v)]); l=b.loops.layers.uv.verify()
        for q,t in zip(f.loops,((0,0),(1,0),(1,1),(0,1))): q[l].uv=t
        s.add(b,m,proj=False)
    def prism(s,pts,z0,z1,m,bev=.0015,xf=None):   # profil v xy tažený po z
        b=bmesh.new(); f=b.faces.new([b.verts.new((x,y,z0)) for x,y in pts]); r=bmesh.ops.extrude_face_region(b,geom=[f]); bmesh.ops.translate(b,verts=[v for v in r['geom'] if isinstance(v,bmesh.types.BMVert)],vec=(0,0,z1-z0)); bmesh.ops.recalc_face_normals(b,faces=b.faces)
        if xf: b.transform(xf); bmesh.ops.recalc_face_normals(b,faces=b.faces)
        s.add(b,m,bev=bev)
    def angle(s,x,y,sx,sy,z0,z1,w=.05,t=.006): # úhelník, roh v x,y, ramena směrem sx,sy
        s.prism([(x,y),(x+sx*w,y),(x+sx*w,y+sy*t),(x+sx*t,y+sy*t),(x+sx*t,y+sy*w),(x,y+sy*w)],z0,z1,'lak')
    def screw(s,p,n,r=.005,m='ocel'):
        p,n=V(p),V(n); s.cyl(p,p+n*.0025,r,m,r2=r*.75,n=12); a=n.orthogonal().normalized(); a.rotate(M.Rotation(random.random()*3,3,n)); c=n.cross(a)
        b=bmesh.new(); q=p+n*.0027; b.faces.new([b.verts.new(q+a*i*r*.7+c*j*r*.12) for i,j in((-1,-1),(1,-1),(1,1),(-1,1))]); s.add(b,'guma')
    def frame(s,x0,x1,y0,y1,z0,z1,w,m='lak',bev=.002):
        s.box(x0,x0+w,y0,y1,z0,z1,m,bev); s.box(x1-w,x1,y0,y1,z0,z1,m,bev); s.box(x0+w,x1-w,y0,y1,z0,z0+w,m,bev,flip=True); s.box(x0+w,x1-w,y0,y1,z1-w,z1,m,bev,flip=True)
    def wire(s,o,u,v,W,H,p=.035,r=.0014):   # pletivo tkané z drátů (skutečná geometrie)
        o,u,v=V(o),V(u),V(v); n=u.cross(v); k=s.mi('drat'); nu=round(W/p); nv=round(H/p); pu=W/nu; pv=H/nv
        def run(a,b,steps,st,c,ph):
            prev=None
            for i in range(steps+1):
                q=c+a*(i*st)+n*(r*.95*(1 if (i+ph)%2 else -1)); ring=[s.bm.verts.new(q+b*(r*math.cos(t))+n*(r*math.sin(t))) for t in(.5,2.6,4.7)]
                if prev:
                    for j in range(3): f=s.bm.faces.new((prev[j],ring[j],ring[(j+1)%3],prev[(j+1)%3])); f.material_index=k; f.smooth=True
                prev=ring
        for i in range(1,nu): run(v,u,nv,pv,o+u*(i*pu),i)
        for j in range(1,nv): run(u,v,nu,pu,o+v*(j*pv),j+1)
    def done(s,wn=True):
        me=bpy.data.meshes.new(s.n); s.bm.transform(M.Translation(-s.o)); s.bm.to_mesh(me); s.bm.free()
        for m in s.m: me.materials.append(MT[m])
        ob=bpy.data.objects.new(s.n,me); sc.collection.objects.link(ob); ob.location=s.o-(s.p.location if s.p else V())
        if s.p: ob.parent=s.p
        me.set_sharp_from_angle(angle=math.radians(38))
        if wn: w=ob.modifiers.new('wn','WEIGHTED_NORMAL'); w.keep_sharp=True
        return ob
def empty(n,loc=(0,0,0),p=None):
    e=bpy.data.objects.new(n,None); sc.collection.objects.link(e); e.location=loc; e.parent=p; return e
ROOT=empty('Transporta_TOV_250_REMASTER'); X=.85; F=-.80; R=1.12; H=3.0

# ===== podesta =====
g=G('podlaha',parent=ROOT)
for i in range(4):
    for j in range(2): g.box(-1.198+i*.6,-.602+i*.6,-2.02+j*.58,-1.444+j*.58,-.03,0,'teraco',.0015)
g.box(-1.2,1.2,-2.022,-.862,-.16,-.002-.028,'beton',.004); g.box(-1.2,1.2,-.862,-.785,-.16,.004,'beton',.006)
g.done()
# ===== rám šachty =====
g=G('sachta_ram',parent=ROOT)
g.box(-X,-X+.06,F-.03,F+.03,0,H,bev=.004); g.box(.40,X,F-.03,F+.03,0,H,bev=.005)          # levý sloupek, pravé opláštění
g.box(-.47,-.42,F-.03,F+.03,0,H,bev=.003)
g.box(-.42,.40,F-.03,F+.03,2.10,2.17,bev=.003,flip=True); g.box(-X+.06,.40,F-.028,F+.028,2.93,H-.0005,bev=.003,flip=True); g.box(-.42,.40,F-.02,F+.03,0,.018,'ocel',.002,flip=True)
for z in(0,1.03): g.box(-.79,-.47,F-.022,F+.022,z,z+(.10 if z==0 else .14),bev=.002,flip=True)
for sx in(-1,1): g.angle(sx*X,R,-sx,-1,0,H,.055)
for sx in(-1,1):
    for z in(0,.98,1.98,H-.045):
        g.box(sx*(X+.0012),sx*(X-.0045),F+.0295,R-.002,z+.0005,z+.0445,bev=.0015,flip=True); g.box(sx*(X-.004),sx*(X-.04),F+.0295,R-.008,z+.001,z+.007,bev=.001,flip=True)
        for y in(F+.10,R-.10): g.screw((sx*(X+.0012),y,z+.024),(sx,0,0),.008)
for z in(0,.98,1.98,H-.045): g.box(-X+.02,X-.02,R-.0045,R+.0012,z+.0005,z+.0445,bev=.0015,flip=True)
# rámečky výplní z trubky, příchytky
def pan(a,b,z0,z1,ax,c):
    P=lambda s,z:(c,s,z) if ax=='x' else (s,c,z)
    for q in(((a,z0),(b,z0)),((b,z0),(b,z1)),((b,z1),(a,z1)),((a,z1),(a,z0))): g.cyl(P(*q[0]),P(*q[1]),.0065,'lak',n=10)
    for s,z in((a,z0),(b,z0),(a,z1),(b,z1)): g.ball(P(s,z),.0065,'lak',n=10)
    for s in(a,b):
        for z in(z0+.2,z1-.2):
            p=V(P(s,z)); g.box(p.x-.011,p.x+.011,p.y-.011,p.y+.011,z-.014,z+.014,bev=.002)
PAN=[]
for z0,z1 in((.06,.965),(1.04,1.965),(2.04,2.94)):
    for sx in(-1,1): pan(F+.045,R-.06,z0,z1,'x',sx*(X-.018)); PAN.append(((sx*(X-.018),F+.045,z0),(0,1,0),R-.105-F,z1-z0))
    pan(-X+.07,X-.07,z0,z1,'y',R-.018); PAN.append(((-X+.07,R-.018,z0),(1,0,0),2*X-.14,z1-z0))
for z0,z1 in((.112,1.018),(1.182,2.918)): pan(-.778,-.482,z0,z1,'y',F); PAN.append(((-.778,F,z0),(1,0,0),.296,z1-z0))
# nadsvětlík
x0,x1,z0,z1=-.42,.40,2.17,2.93
for y in(F-.022,F+.010): g.frame(x0,x1,y,y+.012,z0,z1,.022,bev=.0025)
g.box(x0+.01,x1-.01,F-.009,F-.003,z0+.01,z1-.01,'dratosklo',0,off=False)
# hloubka: tenké hrany opláštění, šrouby
for z in(.12,.85,1.95,2.85): g.screw((.43,F-.03,z),(0,-1,0),.006); g.screw((.82,F-.03,z),(0,-1,0),.006)
g.done()
g=G('sachta_pletivo',parent=ROOT)
for o,u,w,h in PAN: g.wire(o,u,(0,0,1),w,h)
g.done(False)
# ===== přivolávač + návod =====
g=G('privolavac',parent=ROOT); y=F-.03
g.box(.58,.67,y-.003,y,1.18,1.42,'nerez',.001); g.quad((.58,y-.0034,1.18),(.09,0,0),(0,0,.24),'st_volat_txt')
g.cyl((.625,y,1.365),(.625,y-.007,1.365),.0125,'hlinik',bev=.0015,n=28); g.ball((.625,y-.006,1.365),.0095,'kontrolka',(1,.6,1))
g.cyl((.625,y,1.255),(.625,y-.008,1.255),.0165,'bakelit',bev=.002,n=28); g.cyl((.625,y-.007,1.255),(.625,y-.016,1.255),.0115,'bakelit',bev=.002,n=28)
for a in(.592,.658):
    for z in(1.192,1.408): g.screw((a,y-.003,z),(0,-1,0),.004)
g.box(.545,.705,y-.002,y,1.52,1.744,'slonovina',.0005); g.quad((.545,y-.0024,1.52),(.16,0,0),(0,0,.224),'st_navod')
g.done()
# ===== šachetní dveře (počátek v pantu) =====
HX=-.415; D0,D1=F-.068,F-.032
drz=empty('sachetni_dvere_PANT',(HX,F-.05,0),ROOT)
g=G('sachetni_dvere',(HX,F-.05,0),drz); a,b=-.410,.392
g.box(a,a+.075,D0,D1,.022,2.095,bev=.004); g.box(b-.075,b,D0,D1,.022,2.095,bev=.004)
for z,w in((.022,.27),(.98,.075),(2.015,.08)): g.box(a+.075,b-.075,D0+.001,D1-.001,z,z+w,bev=.003,flip=True)
g.box(a+.11,b-.11,D0-.002,D0+.004,.065,.255,bev=.003,flip=True)   # prolis spodního plechu
for z0,z1 in((.292,.98),(1.055,2.015)):
    for yy in(D0+.004,D1-.014): g.frame(a+.075,b-.075,yy,yy+.010,z0,z1,.016,bev=.003)
    g.box(a+.08,b-.08,-.0032+(D0+D1)/2,.0032+(D0+D1)/2,z0+.005,z1-.005,'dratosklo',0,off=False)
for z in(.25,1.12,1.88):    # panty
    for i,dz in enumerate((-.036,0,.036)): g.cyl((HX,F-.073,z+dz-.0172),(HX,F-.073,z+dz+.0172),.0085,'lak',bev=.0015,n=16)
    g.ball((HX,F-.073,z+.054),.007,'ocel',n=12)
for s,yy in((-1,D0),(1,D1)):   # cedulky a madla
    if s<0: g.box(-.115,.095,yy-.0015,yy,1.0035,1.0315,'slonovina',.0004); g.quad((-.115,yy-.0019,1.0035),(.21,0,0),(0,0,.028),'st_nosnost')
    else: g.box(-.115,.095,yy,yy+.0015,1.0035,1.0315,'slonovina',.0004); g.quad((.095,yy+.0019,1.0035),(-.21,0,0),(0,0,.028),'st_nosnost')
    g.box(.337,.375,yy,yy+s*.003,.955,1.085,'hlinik',.001)
    g.cyl((.356,yy,1.03),(.356,yy+s*.026,1.03),.008,'hlinik'); g.ball((.356,yy+s*.040,1.03),.023,'bakelit',(1,.8,1),24); g.cyl((.356,yy+s*.022,1.03),(.356,yy+s*.030,1.03),.015,'bakelit',bev=.002)
    for z in(.965,1.075): g.screw((.356,yy+s*.003,z),(0,s,0),.004)
g.quad((.20,D0-.0006,.98),(.075,0,0),(0,0,.075),'st_patro')
# zavírač – litý hliník
yy=D0-.045; sx0=HX+.20
g.box(sx0-.07,sx0+.07,D0-.012,D0,2.03,2.085,'hlinik',.003); g.cyl((sx0,yy,1.965),(sx0,yy,2.075),.040,'hlinik',bev=.006,n=36); g.cyl((sx0,yy,2.075),(sx0,yy,2.088),.030,'hlinik',bev=.003,n=32); g.cyl((sx0,yy,2.088),(sx0,yy,2.118),.011,'ocel',n=6)
g.cyl((sx0-.08,yy,1.995),(sx0+.08,yy,1.995),.026,'hlinik',bev=.005,n=28); g.cyl((sx0+.08,yy,1.995),(sx0+.087,yy,1.995),.012,'ocel',n=6)
for q in(-.055,.055): g.screw((sx0+q,D0-.012,2.058),(0,-1,0),.006)
g.done()

# ===== vodítka, závaží =====
g=G('voditka',parent=ROOT)
for sx in(-1,1):
    x=sx*(X-.045); T=[(0,-.035),(0,.035),(-sx*.007,.035),(-sx*.009,.005),(-sx*.055,.004),(-sx*.055,-.004),(-sx*.009,-.005),(-sx*.007,-.035)]
    g.prism([(x+p,q) for p,q in T],0,H,'ocel',.0008)
    for z in(.98,1.98): g.box(sx*(X-.006),x,-.05,.05,z+.046,z+.054,'ocel',.001); g.box(x-.004,x+.004,-.049,.049,z-.01,z+.055,'ocel',.001)
for sx in(-1,1): g.prism([(sx*.42+p*sx,.93+q) for p,q in((0,-.025),(0,.025),(-.006,.025),(-.006,.004),(-.04,.004),(-.04,-.004),(-.006,-.004),(-.006,-.025))],0,H,'ocel',.0008)
g.done()
g=G('protizavazi',(0,.93,0),ROOT)
for sx in(-1,1): g.box(sx*.335,sx*.365,.885,.975,.35,1.85,'ocel',.002)
for i in range(13): g.box(-.332,.332,.875+random.uniform(-.002,.002),.985,.40+i*.095,.492+i*.095,'zavazi',.006)
g.box(-.3635,.3635,.891,.969,.34,.398,'ocel',.003,flip=True); g.box(-.3635,.3635,.891,.969,1.76,1.848,'ocel',.003,flip=True)
for x in(-.06,-.02,.02,.06): g.cyl((x,.93,1.83),(x,.93,1.93),.011,'ocel',n=12); g.cyl((x,.93,1.9),(x,.93,H),.0055,'lano',n=8)
g.done()

# ===== kabina =====
KAB=empty('KABINA',(0,0,0),ROOT); W=.64; f,r=-.66,.66
g=G('kabina_nosny_ram',parent=KAB)
U=lambda sx:[(sx*.755,-.05),(sx*.755,.05),(sx*.70,.05),(sx*.70,.043),(sx*.747,.043),(sx*.747,-.043),(sx*.70,-.043),(sx*.70,-.05)]
for sx in(-1,1):
    g.prism(U(sx),-.12,2.62,'ocel',.001)
    for z in(-.06,2.55):   # vodicí čelisti
        g.box(sx*.735,sx*.79,-.045,.045,z-.05,z+.05,'zavazi',.004); g.box(sx*.75,sx*.795,.006,.018,z-.06,z+.06,'mosaz',.001); g.box(sx*.75,sx*.795,-.018,-.006,z-.06,z+.06,'mosaz',.001)
for s in(-1,1): g.box(-.755,.755,s*.05,s*.058,2.50,2.62,'ocel',.0015,flip=True); g.box(-.755,.755,s*.05,s*.058,-.16,-.04,'ocel',.0015,flip=True)
for sx in(-1,1):
    for yy in(f+.03,r-.03): g.box(sx*.60,sx*.64,yy-.02,yy+.02,-.075,-.035,'ocel',.002)
g.box(-.10,.10,-.07,.07,2.62,2.632,'ocel',.002)
for x in(-.06,-.02,.02,.06): g.cyl((x,0,2.632),(x,0,2.72),.011,'ocel',n=12); g.cyl((x,0,2.632),(x,0,2.648),.017,'ocel',n=6); g.cyl((x,0,2.7),(x,0,H),.0055,'lano',n=8)
for sx in(-1,1): g.box(sx*.40,sx*.72,-.02,.02,2.53,2.535,'ocel',.001)
g.box(.30,.52,.20,.40,2.40,2.50,'zavazi',.004); g.cyl((.52,.3,2.45),(.60,.3,2.45),.012,'guma'); g.done()   # svorkovnice
g=G('kabina_podlaha',parent=KAB)
g.box(-W-.02,W+.02,f,r,-.04,-.008,'ocel',.002); g.box(-W+.012,W-.012,f+.045,r-.012,-.008,0,'lino',.001,off=False); g.box(-W+.012,W-.012,f,f+.045,-.008,.0025,'hlinik',.001)
for i in range(5): g.box(-W+.03,W-.03,f+.007+i*.007,f+.010+i*.007,.0025,.004,'hlinik',0)
g.done()
g=G('kabina_steny',parent=KAB)
wz0,wz1,wy0,wy1=1.15,1.80,-.24,.30; Z=2.30
def wall(sx,y0,y1,z0,z1): g.box(sx*(W-.012),sx*W,y0,y1,z0,z1,'drevo',.0004,off=False); g.box(sx*W,sx*(W+.014),y0,y1,z0,z1,'preklizka',.0008,off=False)
wall(1,f+.03,r,0,Z)
for q in((f+.03,r,0,wz0),(f+.03,r,wz1,Z),(f+.03,wy0,wz0,wz1),(wy1,r,wz0,wz1)): wall(-1,*q)
g.box(-W+.012,W-.012,r-.012,r-.0005,.0005,Z-.0005,'drevo',.0004,off=False); g.box(-W-.014,W+.014,r,r+.014,0,Z,'preklizka',.0008,off=False)
for x in(-.215,.215): g.box(x-.012,x+.012,r-.0155,r-.012,.10,Z-.04,'hlinik',.0012)
for sx in(-1,1):
    for yy in((-.02 if sx>0 else .36),): g.box(sx*(W-.012),sx*(W-.0155),yy-.012,yy+.012,.10,Z-.04,'hlinik',.0012)
    g.box(sx*(W-.012),sx*(W-.030),r-.030,r-.012,0,Z,'hlinik',.003)
    g.box(sx*(W-.012),sx*(W-.018),f+.03,r-.012,0,.10,'nerez',.001,off=False); g.box(sx*(W-.045),sx*(W+.016),f-.002,f+.035,0,Z+.02,'lak',.004)
    for z in(.25,1.05,1.9):   # venkovní příchytky
        for yy in(f+.12,r-.1): g.box(sx*(W+.014),sx*(W+.020),yy-.05,yy+.05,z-.015,z+.015,'ocel',.001); g.screw((sx*(W+.020),yy,z),(sx,0,0),.006)
g.box(-W+.012,W-.012,r-.018,r-.012,0,.10,'nerez',.001,off=False); g.box(-W-.018,W+.018,f-.004,f+.037,2.17,Z+.022,'lak',.004,flip=True)
for x in(-.43,0,.43):
    for z in(.14,2.24): g.screw((x,r-.012,z),(0,-1,0),.005,'hlinik')
# madlo na zadní stěně
g.cyl((-.46,r-.062,.92),(.46,r-.062,.92),.014,'drevo',n=20)
for x in(-.40,.40): g.cyl((x,r-.012,.92),(x,r-.062,.92),.008,'hlinik',n=14); g.cyl((x,r-.012,.92),(x,r-.017,.92),.022,'hlinik',bev=.001)
g.done()
g=G('kabina_nouzove_okno',(-W,.03,1.475),KAB)
for x in(-W+.012,-W-.024): 
    b=[(wy0-.02,wy0+.022,wz0-.02,wz1+.02),(wy1-.022,wy1+.02,wz0-.02,wz1+.02),(wy0+.022,wy1-.022,wz0-.02,wz0+.022),(wy0+.022,wy1-.022,wz1-.022,wz1+.02)]
    for p in b: g.box(x,x+.010,*p,'hlinik',.002)
g.box(-W-.006,-W+.0,wy0,wy1,wz0,wz1,'dratosklo',0,off=False)
for yy in(wy0,wy1):
    for z in(wz0,wz1): g.screw((-W+.022,yy,z),(1,0,0),.005,'hlinik')
g.done()
g=G('kabina_strop',parent=KAB)
g.box(-W-.014,W+.014,f+.03,r+.014,Z,Z+.03,'preklizka',.002); g.box(-W+.012,W-.012,f+.035,r-.012,Z-.006,Z,'slonovina',.001)
for i in range(6): g.box(-.5,-.2,.25+i*.035,.262+i*.035,Z-.009,Z-.006,'guma',.0005)
g.cyl((0,0,Z-.006),(0,0,Z-.03),.135,'hlinik',bev=.005,n=48); g.ball((0,0,Z-.028),.118,'svetlo',(1,1,.42),40)
for i in range(3): t=i*2.094; g.cyl((.128*math.cos(t),.128*math.sin(t),Z-.03),(.128*math.cos(t),.128*math.sin(t),Z-.04),.006,'mosaz',n=10)
g.done()
# ovládací panel
g=G('kabina_panel',parent=KAB); x=W-.012; ph,pw=.83,.15; pz=.98; py=-.42; top=pz+ph
g.box(x-.003,x,py,py+pw,pz,top,'nerez',.001)
P=lambda u,d:(x-.003,py+pw-u,top-d)
g.quad((x-.0034,py+pw,pz),(0,-pw,0),(0,0,ph),'st_panel_txt')
N=V((-1,0,0))
def btn(u,d,m,R1=.0145,r1=.0105,h=.011):
    c=V(P(u,d)); g.cyl(c,c+N*.007,R1,'bakelit',bev=.0018,n=28); g.cyl(c+N*.006,c+N*(.007+h),r1,m,bev=.0022,n=28)
for i in range(14): btn(.095,.045+i*.046,'bakelit')
btn(.095,.725,'cervena',.0165,.0125); btn(.095,.778,'slonovina',.0145,.011)
for u in(.012,.138):
    for d in(.014,.40,.816): g.screw(P(u,d),N,.0048)
# smaltovaný štítek ZPCHS
g.box(x-.0022,x,py+.0,py+.15,1.86,1.957,'cervena',.0006); g.quad((x-.0026,py+.15,1.86),(0,-.15,0),(0,0,.097),'st_zpchs')
g.done()
# shrnovací mříž (počátek u levé strany – zavírání = měřítko X)
g=G('kabina_mriz',(-W+.05,f+.055,0),KAB); xa,xb=-W+.055,W-.055; n=10; st=(xb-xa)/n; gy=f+.055
g.box(-W+.045,W-.045,gy-.016,gy+.016,2.135,2.168,'ocel',.002,flip=True); g.box(-W+.045,W-.045,gy-.008,gy+.008,.002,.010,'mosaz',.001,flip=True)
for i in range(n+1): 
    c=xa+i*st; w=.012 if 0<i<n else .02
    g.box(c-w/2,c+w/2,gy-.004,gy+.004,.014,2.13,'mriz',.0015)
def bar(p,q,yy):
    p,q=V(p),V(q); d=(q-p); L=d.length; b=bmesh.new(); bmesh.ops.create_cube(b,size=1,matrix=M.Translation((p+q)/2+V((0,yy,0)))@M.Rotation(-math.atan2(d.z,d.x),4,'Y')@M.Diagonal((L+.014,.0025,.013,1))); g.add(b,'mriz',bev=.0008,seg=1)
for zc in(.32,1.07,1.82):
    for i in range(n):
        h=.12; bar((xa+i*st,gy,zc-h),(xa+(i+1)*st,gy,zc+h),-.0062); bar((xa+i*st,gy,zc+h),(xa+(i+1)*st,gy,zc-h),.0062)
    for i in range(n+1):
        for h in(-.12,.12): g.cyl((xa+i*st,gy-.010,zc+h),(xa+i*st,gy+.010,zc+h),.0048,'mosaz',n=10)
g.box(xb-.018,xb+.006,gy+.004,gy+.034,.98,1.12,'bakelit',.005); g.done()

AL=.315; BR=V((.05,F-.075,2.125))
g=G('zavirac_konzole',parent=ROOT); g.box(BR.x-.03,BR.x+.03,F-.036,F-.029,2.108,2.150,'hlinik',.002); g.box(BR.x-.013,BR.x+.013,BR.y-.013,F-.034,2.130,2.136,'hlinik',.0015); g.cyl(BR+V((0,0,-.012)),BR+V((0,0,.016)),.006,'ocel',n=12); g.done()
arms=[]
for nm,dz in(('zavirac_rameno_1',2.108),('zavirac_rameno_2',2.119)):
    g=G(nm,parent=ROOT); g.box(0,AL,-.009,.009,-.003,.003,'hlinik',.0015)
    for q in(0,AL): g.cyl((q,0,-.0045),(q,0,.0045),.014,'hlinik',bev=.0015,n=20)
    g.cyl((AL,0,-.008),(AL,0,.008),.006,'ocel',n=12) if nm[-1]=='1' else None
    o=g.done(); o.rotation_mode='QUATERNION'; o.location.z=dz; arms.append(o)
def pose(ang):
    c,sn=math.cos(ang),math.sin(ang); hx,hy=HX,F-.05; lx,ly=.20,D0-.045-hy
    p=V((hx+c*lx-sn*ly,hy+sn*lx+c*ly)); q=BR.xy; d=q-p; L=d.length; assert L<2*AL,L
    n=V((-d.y,d.x))/L; h=math.sqrt(AL*AL-L*L/4); e=(p+q)/2-n*h
    if ((p+q)/2+n*h).y<e.y: e=(p+q)/2+n*h
    return p,q,e
# animace dveří: otevřít a zavřít
drz.rotation_mode='QUATERNION'
from mathutils import Quaternion as Q
prev=[None,None]
for fr in range(1,111,3) :
    t=min(1,(fr-1)/33) if fr<=70 else max(0,1-(fr-70)/39); t=t*t*(3-2*t); ang=math.radians(-95)*t
    drz.rotation_quaternion=Q((0,0,1),ang); drz.keyframe_insert('rotation_quaternion',frame=fr)
    p,q,e=pose(ang)
    for i,(o,a) in enumerate(zip(arms,(p,q))):
        o.location.x,o.location.y=a; k=Q((0,0,1),math.atan2(e.y-a.y,e.x-a.x))
        if prev[i] and prev[i].dot(k)<0: k.negate()
        prev[i]=k; o.rotation_quaternion=k; o.keyframe_insert('location',frame=fr); o.keyframe_insert('rotation_quaternion',frame=fr)
sc.name='dvere_otevrit_zavrit'; sc.frame_set(1); sc.frame_end=109
# překryté rovnoběžné plochy (z-fighting)
bad=0
for i,(n1,m1,a) in enumerate(BX):
    for n2,m2,b in BX[i+1:]:
        for ax in range(3):
            o=[min(a[k][1],b[k][1])-max(a[k][0],b[k][0]) for k in range(3) if k!=ax]
            if min(o)>.004 and o[0]*o[1]>2e-5:
                for sd in(0,1):
                    if abs(a[ax][sd]-b[ax][sd])<2e-4: bad+=1; print('ZF',n1,m1,n2,m2,'xyz'[ax],round(a[ax][sd],4),[[round(v,3) for v in w] for w in b]) if bad<25 else 0
print('ZFIGHT',bad)
tr=0
dg=bpy.context.evaluated_depsgraph_get()
for o in sc.objects:
    if o.type=='MESH': e=o.evaluated_get(dg).to_mesh(); e.calc_loop_triangles(); t=len(e.loop_triangles); tr+=t; print(f'{o.name:26}{t}')
print('TRI',tr)
bpy.ops.export_scene.gltf(filepath='../transporta_TOV250_REMASTER.glb',export_format='GLB',export_apply=True,export_tangents=False,export_image_format='AUTO',export_animations=True,export_animation_mode='ACTIVE_ACTIONS',export_extras=False)
print('SIZE',os.path.getsize('../transporta_TOV250_REMASTER.glb')/1e6)
