"""kit.py region outdir [name...] [--px=100] [--spp=40] : renders the building kit of one region (roofs, masts, towers, pines, ruins):
ground, platforms, what carries them, props. One transparent picture per part, the anchor and the box go to <outdir>/<region>.parts.
Materials, rough blocks, walls and trees come from the first half of land.py."""
import sys,os,json
HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE); ARG=[a for a in sys.argv[1:] if a[:2]!='--']; OPT={a[2:].split('=')[0]:a.split('=')[1] for a in sys.argv[1:] if a[:2]=='--'}
REG,OUT,ONLY=ARG[0],ARG[1],ARG[2:]; PX0=int(OPT.get('px',100)); SPP=int(OPT.get('spp',40)); os.makedirs(OUT,exist_ok=True)
sys.argv=['land.py','main','0','4','20','/dev/null',str(SPP)]; exec(compile(open(HERE+'/land.py').read().split('# ------------------------------------------------------------------ the three pictures')[0],'land.py','exec'))
p=math.radians(8); CP,SP=math.cos(p),math.sin(p)
MO='mossy_rock_2k_jpg/mossy_rock_diff_2k.jpg'; BK='bark_brown_02_2k_jpg/bark_brown_02_diff_2k.jpg'; PL='brown_planks_04_2k_jpg/brown_planks_04_diff_2k.jpg'; FA='Fabric026_2K-JPG/Fabric026_2K_Color.jpg'; ME='Metal035_2K-JPG/Metal035_2K_Color.jpg'
for o in list(C.objects):
    if o.type=='LIGHT': D.objects.remove(o)
# ------------------------------------------------ light and materials of the region
def sky(f,s,tint=(1,1,1),rot=180):
    et.image=D.images.load(E+'hdris/'+f); b=n.nodes['Background']; b.inputs[1].default_value=s; m=n.nodes.new('ShaderNodeMix'); m.data_type='RGBA'; m.blend_type='MULTIPLY'; m.inputs[0].default_value=1; n.links.new(et.outputs[0],m.inputs[6]); m.inputs[7].default_value=(*tint,1); n.links.new(m.outputs[2],b.inputs[0]); mp.inputs['Rotation'].default_value=(0,0,math.radians(rot))
def sun(e,ax,az,col,soft=.03): return bl.sun(e,(math.radians(ax),0,math.radians(az)),soft,col)
def glow(name,col,e):
    m=D.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*[c*.3 for c in col],1); b.inputs['Emission Color'].default_value=(*col,1); b.inputs['Emission Strength'].default_value=e; return m
def plain(name,col,rough=.8,metal=0,thin=False):
    m=D.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*col,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if thin: b.inputs['Transmission Weight'].default_value=.0
    return m
def leafmat(name,c0,c1):
    m=D.materials.new(name); m.use_nodes=True; q=m.node_tree; b=q.nodes['Principled BSDF']; g=q.nodes.new('ShaderNodeNewGeometry'); r=q.nodes.new('ShaderNodeValToRGB'); r.color_ramp.elements[0].color=(*c0,1); r.color_ramp.elements[1].color=(*c1,1); q.links.new(g.outputs['Random Per Island'],r.inputs[0]); q.links.new(r.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.7
    t=q.nodes.new('ShaderNodeBsdfTranslucent'); q.links.new(r.outputs[0],t.inputs[0]); x=q.nodes.new('ShaderNodeMixShader'); x.inputs[0].default_value=.4; o=q.nodes['Material Output']; q.links.new(b.outputs[0],x.inputs[1]); q.links.new(t.outputs[0],x.inputs[2]); q.links.new(x.outputs[0],o.inputs[0]); return m
LAMP=glow('lamp',(1,.27,.03),3.4); WARM=glow('win',(1,.33,.06),1.7); IRON=plain('iron',(.05,.05,.055),.55,.7); GOLD=plain('gold',(.55,.36,.10),.35,.9); ROPE=pmat('rope',FA,None,3,(1.3,1.0,.65),.4,1.3)
if REG=='roofs':
    sky('the_sky_is_on_fire_2k.hdr',.5); sun(7,-64,-28,(1,.58,.3)); sun(2.6,50,30,(1,.84,.74),.3)
    ST=STONE; EA=GROUND; PLA=pmat('pla2',SA,None,.5,(.80,.66,.58),.35,.9,.95,.45); BM=BURNT; WD=WOOD; TI=pmat('tile2',R5,None,1.4,(.52,.50,.62),.5,.95,.7,.2); CL=pmat('cl2',FA,None,2,(.55,.07,.05),1,1.1)
elif REG=='masts':
    sky('dikhololo_night_edit_1k.hdr',1.9,(.66,.88,1.05)); sun(5.0,-50,35,(.55,.80,1.0),.05); sun(2.6,52,-28,(.66,.86,1),.3)
    ST=pmat('st',R5,None,.7,(.72,.85,.90),.3,.95,.45,.3); EA=pmat('ea',GR,None,.42,(.55,.66,.70),.3,.7,.6,.3); PLA=pmat('pl',SA,None,.5,(.6,.72,.76),.3,.8); BM=pmat('bm',WO,None,1.3,(.62,.62,.60),.35,.9,.6,.3); WD=pmat('wd',PL,None,.9,(1.05,1.05,1.0),.45,1.15,.55,.25); TI=pmat('ti',R5,None,1.4,(.45,.6,.68),.5,.8,.5); CL=pmat('cl2',FA,None,2,(3.2,3.6,3.5),.3,2.)
elif REG=='towers':
    sky('winter_lake_01_2k.hdr',.55,(1.0,.80,.58)); sun(5.2,48,-38,(1,.80,.50),.02); sun(1.5,-60,40,(1,.6,.35),.1)
    ST=pmat('st',SA,None,.45,(1.25,.92,.60),.75,1.25,.9,0); EA=pmat('ea',SA,None,.25,(1.5,1.12,.72),.6,1.35,.95); PLA=pmat('pl',SA,None,.5,(1.35,1.05,.72),.6,1.3); BM=pmat('bm',WO,None,1.3,(1.5,1.05,.7),.6,1.2); WD=pmat('wd',PL,None,.9,(1.35,1.05,.75),.6,1.25); TI=pmat('ti',R5,None,1.4,(1.1,.5,.3),.8,1.); CL=pmat('cl2',FA,None,2,(.85,.10,.06),1,1.3)
elif REG=='pines':
    sky('autumn_hockey_2k.hdr',.42,(.72,1.0,.74)); sun(3.6,-38,30,(.95,1,.62),.06); sun(1.3,50,-30,(.85,1,.78),.4)
    ST=pmat('st',MO,None,.6,(.85,.95,.80),.7,1.05,.9,.1); EA=pmat('ea',GR,None,.42,(.62,.66,.48),.6,.8); PLA=pmat('pl',SA,None,.5,(.75,.80,.62),.5,.95); BM=pmat('bm',BK,None,.8,(.95,.90,.75),.6,1.); WD=pmat('wd',PL,None,.9,(.85,.85,.66),.5,1.05); TI=pmat('ti',MO,None,1.2,(.55,.75,.55),.6,.9); CL=pmat('cl2',FA,None,2,(.7,.12,.08),1,1.1)
else:
    sky('dikhololo_night_edit_1k.hdr',1.3,(.72,.55,1.15)); sun(3.0,-52,-30,(.75,.50,1.0),.05); sun(1.5,52,28,(.66,.62,1),.3)
    ST=pmat('st',R5,None,.6,(.72,.66,1.0),.35,1.05,.7,.15); EA=pmat('ea',R5,None,.35,(.50,.44,.75),.4,.75); PLA=pmat('pl',SA,None,.5,(.62,.56,.85),.4,.85); BM=pmat('bm',R5,None,1.,(.45,.4,.65),.4,.7); WD=pmat('wd',PL,None,.9,(.66,.6,.8),.4,.85); TI=pmat('ti',R5,None,1.4,(.5,.42,.8),.5,.8); CL=pmat('cl2',FA,None,2,(.32,.14,.55),1,1.1)
VOID=glow('void',(.55,.18,1),7); VGL=plain('vglass',(.34,.14,.62),.12,.2); VGL.node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value=(.5,.18,1,1); VGL.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=.9
LEAF=leafmat('leaf',(.035,.10,.018),(.16,.26,.05)) if REG!='towers' else leafmat('leaf',(.14,.17,.04),(.30,.28,.08)); DRY=leafmat('dry',(.20,.14,.06),(.42,.30,.13)) if REG!='ruins' else leafmat('dry',(.16,.08,.3),(.38,.2,.6)); MOSS=leafmat('moss',(.05,.10,.02),(.17,.24,.05)); MUSH=plain('mush',(.45,.06,.04),.5)
S_=[rough_box(ST,.09,i) for i in range(10)]; R_=[rough_box(ST,.28,20+i,.5,4) for i in range(8)]; B_=[rough_box(BM,.05,40+i,.1,6) for i in range(5)]; W_=[rough_box(WD,.03,50+i,.05,6) for i in range(5)]; T_=[rough_box(TI,.06,60+i,.1,2) for i in range(4)]; N_=[rough_box(ST,.025,70+i,.03,6) for i in range(5)]; PN=[rough_box(PLA,.012,80+i,.02,8) for i in range(3)]; E_=[rough_box(EA,.24,90+i,.5,4) for i in range(6)]
BL[:]=S_; RUB[:]=R_; BEAM[:]=B_; PLK[:]=W_; TL[:]=T_
# ------------------------------------------------ small builders
def put(ms,x,y,z,w,d,h,rx=0,ry=0,rz=0): return obj(rnd.choice(ms),(x,y,z),(rx,ry,rz),(w,d,h))
def mesh(V,F,mat,smooth=False):
    me=D.meshes.new('m'); me.from_pydata([tuple(map(float,v)) for v in V],[],F); me.materials.append(mat); me.polygons.foreach_set('use_smooth',[smooth]*len(F)); return obj(me)
def cyl(x,y,z,r,h,mat,rot=(0,0,0),r2=None,n=24):
    bpy.ops.mesh.primitive_cone_add(radius1=r,radius2=r if r2 is None else r2,depth=h,location=(x,y,z),rotation=rot,vertices=n); o=bpy.context.object; o.data.materials.append(mat); o.data.polygons.foreach_set('use_smooth',[len(q.vertices)==4 for q in o.data.polygons]); return o
def sph(x,y,z,r,mat,s=(1,1,1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r,location=(x,y,z),segments=24,ring_count=14); o=bpy.context.object; o.scale=s; o.data.materials.append(mat); o.data.polygons.foreach_set('use_smooth',[True]*len(o.data.polygons)); return o
def torus(x,y,z,r,t,mat,rot=(0,0,0)): bpy.ops.mesh.primitive_torus_add(location=(x,y,z),rotation=rot,major_radius=r,minor_radius=t,major_segments=40,minor_segments=8); o=bpy.context.object; o.data.materials.append(mat); return o
def rope(pts,t=.03,mat=None):
    cu=D.curves.new('r','CURVE'); cu.dimensions='3D'; cu.bevel_depth=t; s=cu.splines.new('NURBS'); s.points.add(len(pts)-1); s.use_endpoint_u=True; s.order_u=3
    for i,q in enumerate(pts): s.points[i].co=(*q,1)
    cu.materials.append(mat or ROPE); o=D.objects.new('r',cu); C.objects.link(o); return o
def light(x,y,z,e,col=(1,.45,.15),r=.2): l=D.lights.new('l','POINT'); l.energy=e; l.color=col; l.shadow_soft_size=r; return obj(l,(x,y,z))
def grass(xa,xb,ya,yb,n,h,mat,z=0,lean=.35,w=.012,zf=None):
    V=[];F=[]
    for i in range(n):
        x,y=rnd.uniform(xa,xb),rnd.uniform(ya,yb); H=h*rnd.uniform(.45,1.2); a=rnd.gauss(0,lean)*H; b=rnd.gauss(0,lean)*H; z0=z if zf is None else zf(x,y); k=len(V)
        V+=[(x-w,y,z0-.02),(x+w,y,z0-.02),(x+w*.8+a*.35,y+b*.35,z0+H*.55),(x-w*.8+a*.35,y+b*.35,z0+H*.55),(x+a,y+b,z0+H)]; F+=[[k,k+1,k+2,k+3],[k+3,k+2,k+4]]
    return mesh(V,F,mat)
def leaves(ctr,r,n,size,mat,flat=1.,droop=0):
    V=[];F=[]; g=np.random.default_rng(rnd.randrange(1<<30)); P=g.normal(size=(n,3)); P/=np.linalg.norm(P,axis=1)[:,None]; P*=(g.random((n,1))**.45); A=g.normal(size=(n,3)); A/=np.linalg.norm(A,axis=1)[:,None]; B=np.cross(A,g.normal(size=(n,3))); B/=np.linalg.norm(B,axis=1)[:,None]; A[:,2]-=droop; s=size*g.uniform(.6,1.3,(n,1)); c=np.array(ctr)+P*np.array([r,r,r*flat]); k=0
    for q in range(n): a,b,z=A[q]*s[q],B[q]*s[q]*.42,c[q]; V+=[z-a,z+b,z+a,z-b]; F.append([k,k+1,k+2,k+3]); k+=4
    return mesh(V,F,mat)
def hang(xa,xb,y,z,n,l,mat):
    V=[];F=[]
    for i in range(n):
        x=rnd.uniform(xa,xb); L=l*rnd.uniform(.3,1.2); yy=y+rnd.uniform(-.12,.12); w=rnd.uniform(.01,.022); k=len(V); s=rnd.gauss(0,.03)
        for t in range(5): V+=[(x-w*(1-t*.2)+s*t,yy,z-L*t/4),(x+w*(1-t*.2)+s*t,yy,z-L*t/4)]
        F+=[[k+2*t,k+2*t+1,k+2*t+3,k+2*t+2] for t in range(4)]
    return mesh(V,F,mat)
def crystal(x,y,h,r,lean=(0,0),mat=None):
    V=[];F=[]
    for k,(z,s) in enumerate(((0,.8),(h*.72,1.),(h,.0))):
        for i in range(6): a=i*math.pi/3+.3; V.append((x+math.cos(a)*r*s+lean[0]*z,y+math.sin(a)*r*s+lean[1]*z,z))
    for k in(0,1):
        for i in range(6): j=(i+1)%6; F.append([k*6+i,k*6+j,k*6+6+j,k*6+6+i])
    return mesh(V,F,mat or VGL)
def cloth(x,y,z,w,h,mat,seed=1,torn=.35,wind=.0):
    n=int(w/.03); m=int(h/.03); V=[];F=[]
    for k in range(m+1):
        for i in range(n+1): V.append((x+i*w/n+.04*noise.noise(Vector((i*.09,k*.09,seed)))+wind*(k/m)**1.5,y-.16*abs(noise.noise(Vector((i*.14,k*.025,seed*3))))-.02,z-k*h/m))
    for k in range(m):
        for i in range(n):
            if k<m*(1-torn)+m*torn*(.6+noise.noise(Vector((i*.16,seed*5,0)))+.4*noise.noise(Vector((i*.6,seed*2,0)))): a=k*(n+1)+i; F.append([a,a+1,a+n+2,a+n+1])
    return mesh(V,F,mat,True)
def planks(xa,xb,y0,y1,z,th=.09,w=(.2,.3)):
    x=xa
    while x<xb-.02: q=min(rnd.uniform(*w),xb-x); put(W_,x+q/2,(y0+y1)/2+rnd.gauss(0,.04),z-th/2+rnd.gauss(0,.006),q*.96,(y1-y0)*rnd.uniform(.94,1.04),th,rnd.gauss(0,.01),rnd.gauss(0,.015),rnd.gauss(0,.012)); x+=q
def course(xa,xb,y,z,h,d,ms=None,w=(.4,.75),top=False):
    x=xa
    while x<xb-.02:
        q=rnd.uniform(*w); q=xb-x if xb-x-q<w[0]*.6 else q; put(ms or S_,x+q/2,y+rnd.gauss(0,.015),z+h/2,q*1.02,d*rnd.uniform(.95,1.06),h*1.03,rnd.gauss(0,.01),rnd.gauss(0,.008 if top else .015),rnd.gauss(0,.02)); x+=q
def barrel(x,y,s=1,mat=None):
    V=[];F=[];m=20
    for k,(z,r) in enumerate(((0,.26),(.2,.31),(.43,.33),(.66,.31),(.86,.26),(.86,.0))):
        for i in range(m): a=i*2*math.pi/m; V.append((x+math.cos(a)*r*s,y+math.sin(a)*r*s,z*s))
    for k in range(5):
        for i in range(m): F.append([k*m+i,k*m+(i+1)%m,(k+1)*m+(i+1)%m,(k+1)*m+i])
    mesh(V,F,mat or WD); [torus(x,y,z*s,r*s,.014*s,IRON) for z,r in((.1,.29),(.3,.325),(.57,.325),(.77,.29))]
def crate(x,y,z,s):
    put(W_,x,y,z+s/2,s*.94,s*.94,s*.94)
    for a in(-1,1):
        for b in(-1,1): put(W_,x+a*s*.46,y-s*.47,z+s/2,s*.12,.05,s); put(W_,x,y-s*.47,z+s/2+b*s*.44,s,.055,s*.12)
    put(W_,x,y-s*.47,z+s/2,s*1.2,.04,s*.1,0,.78)
def jug(x,y,s=1,mat=None,k=0):
    pr=[(0,.10),(.02,.14),(.16,.235),(.30,.24),(.42,.17),(.48,.09),(.54,.085),(.57,.12)]; V=[];F=[];m=22
    for z,r in pr: V+=[(x+math.cos(i*2*math.pi/m)*r*s,y+math.sin(i*2*math.pi/m)*r*s,z*s) for i in range(m)]
    for q in range(len(pr)-1): F+=[[q*m+i,q*m+(i+1)%m,(q+1)*m+(i+1)%m,(q+1)*m+i] for i in range(m)]
    return mesh(V,F,mat or TI,True)
def lantern(x,y,z,s=1,mat=None,cord=.3):
    for k in range(5): sph(x,y,z+(k-2)*.055*s,.13*s*(1-.06*(k-2)**2),mat or LAMP,(1,1,.30))
    cyl(x,y,z+.17*s,.07*s,.05*s,BM); cyl(x,y,z-.17*s,.07*s,.05*s,BM); cyl(x,y,z+.2*s+cord/2,.008,cord,BM)
def stonelamp(x,y,s=1):
    for z,w,h in((.05,.5,.10),(.42,.2,.66),(.80,.42,.10),(1.18,.66,.08),(1.27,.4,.1)): put(N_,x,y,z*s,w*s,w*s,h*s)
    for a in(-1,1):
        for b in(-1,1): put(N_,x+a*.14*s,y+b*.14*s,.99*s,.07*s,.07*s,.3*s)
    sph(x,y,.98*s,.09*s,LAMP); light(x,y-.1,1.0*s,9); sph(x,y,1.38*s,.08*s,ST)
def leaftree(x,y,h,seed,lush=1.,leafm=None,thick=1):
    r=random.Random(seed); cu=D.curves.new('t','CURVE'); cu.dimensions='3D'; cu.bevel_depth=1; cu.bevel_resolution=3; tips=[]
    def br(p_,d,l,w,lev):
        q=p_.copy(); s=cu.splines.new('POLY'); s.points.add(6)
        for i in range(7):
            s.points[i].co=(*q,1); s.points[i].radius=w*(1-.6*i/6)*(1.5 if lev==0 and i==0 else 1)
            if i>1 and lev<3 and r.random()<.8: dd=(d+Vector((r.uniform(-1,1),r.uniform(-.7,.7),r.uniform(-.2,.6)))).normalized(); br(q.copy(),dd,l*r.uniform(.4,.65),w*(1-.6*i/6)*.55,lev+1)
            d=(d+Vector((r.gauss(0,.15),r.gauss(0,.12),.05+r.gauss(0,.06)))).normalized(); q=q+d*l/6
        if lev>0: tips.append(q)
    br(Vector((x,y,-.1)),Vector((r.uniform(-.1,.1),0,1)),h*.72,.035*h*thick,0); cu.materials.append(BM); o=D.objects.new('tree',cu); C.objects.link(o)
    if lush:
        for q in tips[:int(40*lush)]: leaves(q,h*.13,int(230*lush),.055+h*.006,leafm or LEAF,.7)
# ------------------------------------------------ parts: name -> (builder, xa, xb, low, high) ; low/high = seen height in metres, 0 = where one stands
PARTS={}
def part(name,xa,xb,lo,hi,loop=0):
    def deco(f): PARTS[name]=(f,xa,xb,lo,hi,loop); return f
    return deco
PER=12.
def per(f):      # a strip that repeats: everything near the seams stands on both sides
    def g():
        for s in(-PER,0,PER): rnd.seed(7); f(s)
    return g
def hills(x,y,amp=.10): a=x*2*math.pi/PER; return amp*(noise.noise(Vector((math.cos(a)*2.2,math.sin(a)*2.2,y*.6)))+.5*noise.noise(Vector((math.cos(a)*6,math.sin(a)*6,y*2))))
def soil(s,xa=-1.5,xb=13.5,zf=None):
    nx,ny=150,28; V=[];F=[]
    for j in range(ny+1):
        for i in range(nx+1): x=-1.5+15*i/nx; y=-1.4+4.0*j/ny; k=min(1,max(0,(abs(y)-.3)/1.)); V.append((x,y,hills(x,y)*k+.012*noise.noise(Vector((x*6,y*6,2)))))
    F=[[j*(nx+1)+i,j*(nx+1)+i+1,(j+1)*(nx+1)+i+1,(j+1)*(nx+1)+i] for j in range(ny) for i in range(nx)]
    if s==0: mesh(V,F,EA,True)
@part('ground',0,PER,-3.3,.55,1)
@per
def _(s):
    soil(s)
    if s==0: put([rough_box(EA,0,3,0,2)],6,-1.0,-2.3,18,.6,4.4)
    def row(z,h,y,ms,w,miss=0,d=.55):
        x=s+(abs(z)*1.7)%1.9; e=x+PER
        while x<e-.05:
            q=min(rnd.uniform(*w),e-x); q=e-x if e-x-q<w[0]*.7 else q
            if rnd.random()>miss: put(ms,x+q/2,y+rnd.gauss(0,.04),z+rnd.gauss(0,.02),q*1.08,d,h*rnd.uniform(.95,1.12),rnd.gauss(0,.05),rnd.gauss(0,.04),rnd.gauss(0,.06))
            x+=q
    if REG=='roofs':
        row(-.17,.34,-1.45,S_,(.45,.95),.0)
        for k in range(6): row(-.58-k*.47,.5,-1.5-k*.04,S_+R_,(.4,.8),.03*k)
    elif REG=='masts':
        for k in range(7): row(-.24-k*.46,.48,-1.45,S_,(.7,1.2),.0)
        if s==0: [torus(x,-1.78,-.7,.16,.03,IRON,(math.pi/2,0,0)) for x in(2.5,8.5)]
    elif REG=='towers':
        row(-.20,.40,-1.45,N_,(.9,1.5),0)
        for k in range(5): row(-.66-k*.52,.52,-1.5,N_ if k<2 else N_+R_,(.7,1.4),.04*k)
    elif REG=='pines':
        for k in range(40): put(E_+R_,s+rnd.uniform(0,PER),-1.35+rnd.gauss(0,.08),-.3-abs(rnd.gauss(0,1.3)),rnd.uniform(.3,1.1),.5,rnd.uniform(.25,.7),rnd.random()*6,rnd.random()*6,0)
        for k in range(20):
            x=s+rnd.uniform(0,PER); q=[(x,-1.3,-.05)]; 
            for t in range(5): q.append((q[-1][0]+rnd.uniform(-.35,.35),-1.62-rnd.random()*.1,q[-1][2]-rnd.uniform(.15,.5)))
            rope(q,rnd.uniform(.025,.07),BM)
        hang(s,s+PER,-1.66,-.02,520,.55,MOSS); grass(s,s+PER,-1.55,-.35,2600,.16,LEAF); grass(s,s+PER,.45,2.4,2600,.28,LEAF)
    else:
        for k in range(46): put(S_+R_,s+rnd.uniform(0,PER),-1.4+rnd.gauss(0,.07),-.25-abs(rnd.gauss(0,1.5)),rnd.uniform(.5,1.6),.55,rnd.uniform(.3,.9),rnd.gauss(0,.2),rnd.gauss(0,.35),0)
        for k in range(9):
            x=s+rnd.uniform(0,PER); q=[(x,-1.72,-.1)]
            for t in range(6): q.append((q[-1][0]+rnd.uniform(-.3,.3),-1.74,q[-1][2]-rnd.uniform(.12,.4)))
            rope(q,.022,VOID)
        for k in range(16): crystal(s+rnd.uniform(0,PER),rnd.choice([-1.3,.8,1.2]),rnd.uniform(.08,.34),rnd.uniform(.03,.07),(rnd.gauss(0,.3),0))
    for k in range(70): y=rnd.choice([rnd.uniform(.6,2.2),rnd.uniform(-1.3,-.5)]); q=rnd.uniform(.03,.12); put(R_,s+rnd.uniform(0,PER),y,q*.25,q*1.3,q,q*.8,rnd.random()*6,rnd.random()*6,0)
    if REG in('roofs','towers'): [grass(s+x-.12,s+x+.12,y-.05,y+.05,16,.2,DRY,0,.5,.006) for x,y in [(rnd.uniform(0,PER),rnd.choice([.6,.9,-1.2])) for _ in range(34)]]
@part('end',-.3,1.3,-3.3,.5)
def _():
    for k in range(34): z=-.2-k*.095; put((N_ if REG=='towers' else S_) if k%3 else R_,rnd.uniform(.15,.55)+abs(rnd.gauss(0,.12)),-1.5+rnd.gauss(0,.08),z,rnd.uniform(.4,.75),.55,rnd.uniform(.3,.5),rnd.gauss(0,.1),rnd.gauss(0,.15),0)
    put(N_ if REG=='towers' else S_,.35,-.9,-.17,.75,1.9,.34); put(S_,.3,.6,-.2,.7,1.3,.34)
    if REG=='pines': hang(0,.9,-1.7,-.02,70,.5,MOSS); grass(0,.9,-1.6,-.5,200,.15,LEAF)
def under(w0,w1,y,n,lo=.9):      # broken underside
    for k in range(n): x=rnd.uniform(w0,w1); put((E_ if REG=='pines' else [])+R_+S_[:3],x,y+rnd.uniform(-.25,.6),-.35-rnd.random()*lo*.45,rnd.uniform(.3,.8),rnd.uniform(.4,.8),rnd.uniform(.3,.7),rnd.random()*6,rnd.random()*6,0)
@part('hang',0,PER,-1.0,.0,1)
@per
def _(s):
    for k in range(64): x=s+rnd.uniform(0,PER); h=rnd.uniform(.1,.75); put(R_+(E_ if REG=='pines' else []),x,-1.3+rnd.uniform(-.2,.5),-h*.45+.1,rnd.uniform(.3,.8),.5,h,rnd.gauss(0,.3),rnd.gauss(0,.4),rnd.random()*6)
    if REG=='pines': hang(s,s+PER,-1.5,-.02,240,.9,MOSS)
# platforms in three pieces: left end, a middle that repeats (3 m), right end
def topd(xa,xb,end=0):
    if REG=='roofs':
        ye,ze=-1.1,-.56; n=6; x=math.floor(xa/.21)*.21-.42; slope=lambda t:(ye*t,ze*(t**.8)-.06)
        # rows of round tiles down a curved slope, every tile a little under the one above it
        while x<xb+.4:
            if (end>=0 or x>xa-.02) and (end<=0 or x<xb+.02):
                q=max(0,(xa+.9-x if end<0 else x-(xb-.9))) if end else 0; lift=lambda t:.17*q*q*t
                for k in range(n):
                    (ya,za),(yb,zb)=slope(k/n),slope((k+1)/n); za+=lift(k/n); zb+=lift((k+1)/n); dy,dz=yb-ya,zb-za; ang=math.atan2(-dy,dz); L=math.hypot(dy,dz)
                    o=cyl(x+rnd.gauss(0,.004),(ya+yb)/2,(za+zb)/2+.02+rnd.gauss(0,.004),.072,L*1.12,TI,(ang,0,0),.060,12); o2=put(T_,x+.105,(ya+yb)/2,(za+zb)/2-.015,.13,L*1.1,.035,math.atan2(dz,dy)+math.pi,0,0)
                yb,zb=slope(1); cyl(x,yb-.02,zb+lift(1)+.01,.088,.05,TI,(math.pi/2,0,0),None,16); cyl(x,yb-.05,zb+lift(1)+.01,.05,.03,TI,(math.pi/2,0,0),None,16)
            x+=.21
        x=xa-.1
        while x<xb: put(T_,x+.2,.02,-.055,.42,.30,.13); put(T_,x+.2,.02,.0-.13,.44,.42,.08); x+=.4
        put(B_,(xa+xb)/2,ye+.12,ze-.20,xb-xa+.1,.1,.12); put(B_,(xa+xb)/2,-.5,-.50,xb-xa,.9,.05)
        x=math.floor(xa/.5)*.5
        while x<xb: put(B_,x,ye*.6,ze*.75-.14,.09,.9,.09,.35); x+=.5
        if end: s=xa if end<0 else xb; put(B_,s-end*.06,ye*.5,ze*.55-.08,.1,1.25,.16,-math.atan2(-ze,-ye)*-1,0,0); sph(s-end*.1,.0,.02,.13,TI,(1,1,1.2))
    elif REG=='masts':
        planks(xa,xb,-.75,.8,0); put(B_,(xa+xb)/2,-.78,-.10,xb-xa+.1,.10,.20); put(B_,(xa+xb)/2,-.72,-.27,xb-xa+.05,.12,.12)
        if end: s=xa if end<0 else xb; put(B_,s-end*.06,-.05,-.1,.12,1.6,.22); torus(s-end*.22,-.86,-.12,.07,.018,ROPE,(math.pi/2,0,0))
    elif REG=='towers':
        course(xa,xb,-.05,-.28,.28,1.3,N_,(.7,1.1),True); course(xa-.04,xb+.04,-.1,-.42,.14,1.5,N_,(.8,1.3)); x=math.floor(xa/.9)*.9+.45
        while x<xb-.2:
            if x>xa+.15: put(N_,x,.52,.13,.46,.3,.34)
            x+=.9
    elif REG=='pines':
        put(B_,(xa+xb)/2,0,-.20,xb-xa+.15,.75,.34); 
        for k in range(int((xb-xa)*26)): put(E_,rnd.uniform(xa,xb),rnd.uniform(-.45,.4),-.07+rnd.gauss(0,.01),.3,.3,.12,0,0,rnd.random()*6).data=MOSSB
        grass(xa,xb,-.5,.45,int((xb-xa)*520),.10,LEAF); hang(xa+.02,xb-.02,-.45,-.05,int((xb-xa)*70),.75,MOSS)
    else:
        course(xa,xb,-.05,-.30,.30,1.3,N_,(.9,1.5),True); course(xa+.05,xb-.05,-.02,-.46,.18,1.1,N_,(.7,1.2))
        for k in range(int((xb-xa)*1.6)): crystal(rnd.uniform(xa+.1,xb-.1),rnd.choice([-.5,.5]),rnd.uniform(.08,.25),.035,(rnd.gauss(0,.3),0))
MOSSB=rough_box(pmat('mossb',AG,None,1.2,(.55,.95,.35),1.1,1.0),.15,5,.4,4)
@part('topL',-.55,1.0,-1.1,.5)
def _(): topd(-.4 if REG=='roofs' else -.1,1.3,-1)
@part('topM',0,3,-1.1,.5,1)
def _():
    rnd.seed(3); st=rnd.getstate()
    for s in(-3,0,3):
        rnd.setstate(st); n0=set(C.objects); topd(0,3)
        for o in set(C.objects)-n0: o.location.x+=s
@part('topR',-1.0,.55,-1.1,.5)
def _(): topd(-1.3,.4 if REG=='roofs' else .1,1)
def plankrow(s=0): planks(0,3,-.55,.55,0,.08); [put(B_,1.5,y,-.13,3.05,.1,.1) for y in(-.42,.42)]
@part('plank',0,3,-.45,.35,1)
def _():
    for s in(-3,0,3):
        rnd.seed(5); n0=set(C.objects); plankrow()
        for o in set(C.objects)-n0: o.location.x+=s
for i,w in enumerate((2.0,3.4,5.4)):
    def f(w=w,i=i):
        rnd.seed(40+i); a,b=-w/2,w/2
        if REG in('pines',): [put(E_,rnd.uniform(a+.1,b-.1),rnd.uniform(-.7,.7),-.12,.5,.5,.24,0,0,rnd.random()*6) for k in range(int(w*12))]; grass(a,b,-.8,.8,int(w*520),.16,LEAF); hang(a+.1,b-.1,-.8,-.1,int(w*50),.9,MOSS)
        else: course(a,b,-.1,-.26,.26,1.5,S_ if REG!='towers' else N_,(.5,1.),True)
        for k in range(int(30*w)):
            q=rnd.random(); x=rnd.uniform(a,b)*(1-.72*q**1.2)+w*.05*q; put(R_+S_[:4]+(E_*2 if REG=='pines' else []),x,rnd.uniform(-.6,.6)*(1-q*.6),-.3-q*(.45+.24*w),rnd.uniform(.35,.8),rnd.uniform(.4,.8),rnd.uniform(.3,.65),rnd.gauss(0,.4),rnd.gauss(0,.5),rnd.random()*6)
        if REG=='ruins': [crystal(rnd.uniform(a,b),rnd.choice([-.6,.6]),rnd.uniform(.1,.3),.04,(rnd.gauss(0,.3),0)) for k in range(int(w*2))]; light(0,-.6,-1.1-.2*w,60,(.6,.2,1)); [rope([(rnd.uniform(a,b)*.6,-.85,-.3),(rnd.uniform(a,b)*.4,-.9,-.7),(rnd.uniform(a,b)*.3,-.8,-1.1)],.02,VOID) for k in range(3)]
        elif REG in('roofs','towers'): grass(a,b,-.8,-.5,int(w*30),.16,DRY,0,.5,.006)
    PARTS[f'float{i}']=(f,-w/2-.25,w/2+.25,-(.95+.30*w)-.25,.4,0)
# ------------------------------------------------ what carries the platforms, standing on 0
def window(x,z,w,h,lit,y=-.02):
    put([rough_box(WARM if lit else IRON,0,1,0,1)],x,y+.05,z+h/2,w,.04,h)
    for k in range(5): put(B_,x-w/2+k*w/4,y-.02,z+h/2,.035,.05,h)
    for k in range(4): put(B_,x,y-.025,z+k*h/3,w,.05,.035)
    for a in(-1,1): put(B_,x+a*(w/2+.05),y-.04,z+h/2,.1,.1,h+.2); put(B_,x,y-.04,z+h/2+a*(h/2+.05),w+.3,.12,.1)
    if lit: light(x,y-.45,z+h*.5,7)
def housefront(w,h,seed):
    rnd.seed(seed); n=max(2,round(w/1.3)); bay=w/n; fl=max(1,round(h/2.7)); fh=h/fl; put(PN,w/2,.12,h/2,w,.1,h)
    course(0,w,-.02,-.02,.24,.5,S_,(.35,.7))
    for i in range(n+1): put(B_,min(max(i*bay,.08),w-.08),-.02,h/2,.16,.2,h)
    for f_ in range(fl+1): put(B_,w/2,-.04,min(max(f_*fh,.3),h-.08),w,.2,.15)
    for f_ in range(fl):
        z=f_*fh; dr=rnd.randrange(n)
        for i in range(n):
            x=(i+.5)*bay; k=rnd.random()
            if f_==0 and i==dr and fh>2.0:
                for q in range(4): put(W_,x-.36+q*.24,-.03,1.08,.235,.07,2.0)
                put(B_,x,-.08,2.1,1.2,.14,.14); put(B_,x-.55,-.06,1.05,.1,.12,2.1); put(B_,x+.55,-.06,1.05,.1,.12,2.1); sph(x+.3,-.1,1.05,.035,GOLD); put(B_,x,-.08,.55,.95,.04,.1); put(B_,x,-.08,1.6,.95,.04,.1)
            elif k<.62 and fh>1.3: window(x,z+fh*.42,bay*.56,min(.85,fh*.36),rnd.random()<.68)
            else: a=rnd.choice([-1,1]); o=put(B_,x,-.03,z+fh*.5,.11,.12,math.hypot(bay,fh)*.93); o.rotation_euler=(0,a*math.atan2(bay,fh),0)
def hull(w,h):
    nx,nz=60,14; V=[];F=[]
    for k in range(nz+1):
        t=k/nz
        for i in range(nx+1): u=i/nx; over=.55*(t**1.5); x=-over-.1+(w+2*over+.2)*u+.35*t*t*(1 if u>.5 else -1)*abs(2*u-1)**6; e=abs(2*u-1); y=-.55*(1-e**4)*(0.45+.55*t)+.2; V.append((x,y,h*t+.25*e**3*t))
    F=[[k*(nx+1)+i,k*(nx+1)+i+1,(k+1)*(nx+1)+i+1,(k+1)*(nx+1)+i] for k in range(nz) for i in range(nx)]; mesh(V,F,WD,True)
    for k in range(1,int(h/.24)):
        t=k*.24/h
        for i in range(int(w/1.2)+1): q=w/(int(w/1.2)+1); put(W_,(i+.5)*q,-.58*(.45+.55*t)+.20,k*.24,q*1.02,.05,.225,(-.18),0,0)
    put(B_,w/2,-.45,h-.16,w+.9,.16,.16); put(B_,w/2,-.40,h-.52,w+.7,.12,.1)
    for i in range(int(w/1.3)): x=.75+i*1.3; torus(x,-.44,h*.62,.18,.035,GOLD if i%2 else IRON,(math.pi/2+.1,0,0)); q=cyl(x,-.40,h*.62,.16,.04,WARM if (i*7+int(w))%3 else IRON,(math.pi/2+.1,0,0)); light(x,-.8,h*.62,4) if (i*7+int(w))%3 else None
    x=.1
    while x<w: put(B_,x,.35,h+.35,.08,.08,.7); x+=.8
    put(B_,w/2,.35,h+.68,w+.3,.1,.08); [rope([(x_,-.6,h-.1),(x_+.5,-.72,h-.45),(x_+1.0,-.6,h-.1)],.022) for x_ in np.arange(.2,w-1,1.3)]
def fortwall(w,h,seed):
    rnd.seed(seed); gate=h>1.9 and w>2.6; c=w/2; hs=[(c-.55,c+.55,-1,1.35)] if gate else []
    wall(0,w,.05,lambda x:h+.4,.5,hs,0,.42)
    if gate:
        put([rough_box(plain('dk',(.035,.016,.010),.95),0,2,0,1)],c,.45,1.0,2.2,.1,2.9)
        for i in range(9): t=math.pi*(i+.5)/9; put(N_,c-math.cos(t)*.72,-.2,1.3+math.sin(t)*.72,.32,.3,.3,0,-(t-math.pi/2),0)
        [put(N_,c+a*.70,-.2,.35+k*.42,.34,.3,.42) for a in(-1,1) for k in range(3)]; sph(c,-.36,2.02,.11,GOLD,(1,.5,1))
    if h>1.8: x=.35 if seed%2 else w-1.05; cloth(x,-.28,h-.25,.7,min(1.6,h*.55),CL,seed,.3); put(W_,x+.35,-.30,h-.22,.9,.06,.06); sph(x+.35,-.47,h-.85,.15,GOLD,(1,.25,1))
    for k in range(int(w*1.2)): x=rnd.uniform(.3,w-.3); z=rnd.uniform(.3,h-.3); put(N_,x,-.2,z,.5,.2,.3) if not gate or abs(x-c)>1. else None
def trunk(w,h,seed):
    rnd.seed(seed); V=[];F=[];m=26;nz=24
    for k in range(nz+1):
        z=h*k/nz; fl=1+1.5*math.exp(-z/.38)
        for i in range(m): a=i*2*math.pi/m; r=w*(.5+.10*noise.noise(Vector((math.cos(a)*1.5,math.sin(a)*1.5,z*.5+seed)))+.05*math.cos(a*5+seed)*fl)*(1+(fl-1)*(.45+.55*max(0,math.cos(a*2.5+seed)))); V.append((math.cos(a)*r,math.sin(a)*r,z))
    F=[[k*m+i,k*m+(i+1)%m,(k+1)*m+(i+1)%m,(k+1)*m+i] for k in range(nz) for i in range(m)]; mesh(V,F,BM,True)
    for k in range(9): a=rnd.uniform(-2.6,-.5); z=rnd.uniform(.2,h); o=put(E_,math.cos(a)*w*.5,math.sin(a)*w*.5,z,.28,.14,.34); o.data=MOSSB
    [grass(a-.15,a+.15,-.5,-.2,40,.3,LEAF) for a in(-w*.9,-w*.5,w*.7)]
    for k in range(5): a=rnd.uniform(-2.3,-.8); z=rnd.uniform(.5,h*.8); cyl(math.cos(a)*w*.56,math.sin(a)*w*.56,z,.13,.035,PLA,(0,0,0),.10)
def pillar(w,h):
    V=[];F=[];m=48;nz=10
    for k in range(nz+1):
        for i in range(m): a=i*2*math.pi/m; r=w*.5*(1-.07*(i%4==0))*(1+.03*noise.noise(Vector((a,k*.7,1)))); V.append((math.cos(a)*r,math.sin(a)*r,h*k/nz))
    F=[[k*m+i,k*m+(i+1)%m,(k+1)*m+(i+1)%m,(k+1)*m+i] for k in range(nz) for i in range(m)]; mesh(V,F,ST)
    for z,s,t in((.1,1.45,.2),(.27,1.2,.14),(h-.1,1.5,.2),(h-.27,1.25,.14)): put(N_,0,0,z,w*s,w*s,t)
    rope([(w*.1,-w*.53,h*.9),(w*.25,-w*.5,h*.7),(w*.05,-w*.54,h*.5),(w*.2,-w*.52,h*.25),(w*.1,-w*.54,.3)],.016,VOID); light(w*.3,-w*1.2,h*.5,14,(.55,.2,1))
def mast(h):
    cyl(0,0,h/2,.13,h,BM,(0,0,0),.10); put(B_,0,-.1,h*.80,2.4,.11,.11); cloth(-1.05,-.2,h*.79,2.1,h*.34,CL,4,.55); [rope([(0,0,h*.95),(a*1.0,-.1,h*.45),(a*1.9,-.1,0)],.016) for a in(-1,1)]; [put(W_,0,-.15,.5+k*.42,.42,.04,.06) for k in range(int(h/.42)-1)]
SZ=[(3.9,2.7),(3.9,5.2),(5.6,2.7),(5.6,5.2),(8.2,2.7),(8.2,5.2)]
if REG in('roofs','towers'):
    for i,(w,h) in enumerate(SZ): PARTS[f'body{i}']=((lambda w=w,h=h,i=i:(housefront if REG=='roofs' else fortwall)(w,h,11+i)),0,w,0,h*CP,0)
elif REG=='masts':
    for i,(w,h) in enumerate([(4.2,1.9),(4.2,3.6),(6.2,1.9),(6.2,3.6),(9.0,1.9),(9.0,3.6)]): PARTS[f'body{i}']=((lambda w=w,h=h:hull(w,h)),-.75,w+.95,-.1,h*CP+.75,0)
    for i,h in enumerate((2.6,4.6)): PARTS[f'mast{i}']=((lambda h=h:mast(h)),-2.0,2.0,-.1,h,0)
elif REG=='pines':
    for i,(w,h) in enumerate([(1.0,2.4),(1.1,4.8),(1.25,2.4),(1.2,4.8)]): PARTS[f'body{i}']=((lambda w=w,h=h,i=i:trunk(w,h,i*3+1)),-1.5,1.5,-.25,h*CP,0)
else:
    for i,h in enumerate((1.6,3.2,5.2)): PARTS[f'body{i}']=((lambda h=h:pillar(.95,h)),-.8,.8,-.1,h*CP+.08,0)
if REG in('roofs','masts','pines','towers'):
    @part('lantern',-.5,.5,-.9,.15)
    def _(): lantern(0,0,-.55,1,None,.32); light(0,-.4,-.5,5)
# ------------------------------------------------ props: p0.. small ones, s0.. big ones
def prop(name,xa,xb,hi,lo=-.25):
    def deco(f): PARTS[name]=(f,xa,xb,lo,hi,0); return f
    return deco
Y=1.0      # props stand behind the way
def post(x,h,y=Y,t=.14): return put(B_,x,y,h/2,t,t,h,rnd.gauss(0,.03),rnd.gauss(0,.03))
if REG=='roofs':
    @prop('p0',-.5,1.1,2.9)
    def _(): post(0,2.5); put(B_,.3,Y,2.38,1.0,.1,.1); lantern(.62,Y,1.9,1.15,None,.25); light(.62,Y-.5,1.9,22); rubble(0,Y-.1,14,.5,.2,.2)
    @prop('p1',-.4,2.6,1.4)
    def _(): [put(B_,i*.34,Y,.5+rnd.uniform(-.25,.15),.13,.08,1.1+rnd.uniform(-.3,.2),rnd.gauss(0,.06),rnd.gauss(0,.09)) for i in range(7)]; put(B_,1.0,Y-.08,.62,2.3,.06,.1,0,.06); grass(-.2,2.3,Y-.3,Y,60,.3,DRY,0,.5,.006)
    @prop('p2',-1.2,1.3,1.1)
    def _(): rubble(0,Y,90,1.0,.75,.35); beam((-.6,Y-.2,.1),(.7,Y-.1,.75),.14); light(0,Y-.3,.35,14,(1,.3,.06))
    @prop('p3',-.9,.9,1.5)
    def _():
        q=.35; torus(0,Y,.60,.58,.05,WD,(math.pi/2-q,0,.2)); M=Matrix.Rotation(.2,3,'Z')@Matrix.Rotation(math.pi/2-q,3,'X'); [beam(Vector((0,Y,.6)),Vector((0,Y,.6))+M@Vector((math.cos(i*math.pi/4)*.56,math.sin(i*math.pi/4)*.56,0)),.045,W_) for i in range(8)]; cyl(0,Y,.6,.09,.16,IRON,(math.pi/2-q,0,.2)); rubble(.3,Y,12,.5,.2,.2)
    @prop('p4',-1.2,1.2,2.7)
    def _():
        for k in range(3):
            for i in range(14): a=i*2*math.pi/14; put(S_,math.cos(a)*.62,Y+.2+math.sin(a)*.62,.12+k*.22,.32,.2,.23,0,0,a+math.pi/2)
        [put(B_,a*.66,Y+.2,1.1,.12,.12,2.0) for a in(-1,1)]; put(B_,0,Y+.2,1.75,1.5,.1,.1); cyl(0,Y+.2,1.5,.10,.9,WD,(0,math.pi/2,0)); rope([(0,Y+.1,1.5),(0,Y+.1,1.05)],.02); barrel(0,Y+.1,.38)
        for a in(-1,1): put(T_,a*.48,Y+.2,2.15,1.15,1.2,.07,0,a*.5)
    @prop('p5',-.3,3.1,2.5)
    def _(): post(0,2.2); post(2.7,2.2); rope([(0,Y,2.1),(.9,Y,1.98),(1.8,Y,1.98),(2.7,Y,2.1)],.014); [cloth(.25+i*.85,Y,2.0,.6,.85,[CL,ROPE,PLA][i],i+3,.15) for i in range(3)]
    @prop('p6',-.8,1.2,1.3)
    def _(): barrel(0,Y); barrel(.66,Y+.2,1.05); put(W_,.2,Y-.5,.06,1.0,.2,.06,0,.1)
    @prop('s0',-.6,4.6,5.0)
    def _(): housefront(3.6,2.9,51); [o for o in()]; rnd.seed(3); [beam((x,-.1,2.8),(1.8,.3,4.3),.15) for x in(-.3,3.9)]; [put(T_,x,0,2.95+(1.9-abs(x-1.8))*.72-.1,.3,.9,.09,0,(1 if x>1.8 else -1)*.62) for x in np.arange(-.2,3.9,.2) if rnd.random()<.8]; put(PN,1.8,.1,3.2,2.2,.1,1.2); rubble(3.6,-.4,40,.9,.6)
    @prop('s1',-.6,6.0,5.4)
    def _(): house(0,5.2,1.2,3.3,77,True)
    @prop('s2',-1.6,2.2,6.2)
    def _(): tree(0,Y,6.3,5)
elif REG=='masts':
    @prop('p0',-.6,1.5,2.1)
    def _(): crate(0,Y,0,.9); crate(.95,Y+.15,0,.75); crate(.35,Y+.1,.9,.68)
    @prop('p1',-.5,1.6,1.2)
    def _(): barrel(0,Y,1.05); barrel(.7,Y+.1,1.05); o=barrel(1.2,Y-.35,.8)
    @prop('p2',-.5,2.9,1.1)
    def _(): cyl(0,Y-.3,.35,.17,.7,IRON); cyl(0,Y-.3,.72,.24,.1,IRON); cyl(2.5,Y-.3,.35,.17,.7,IRON); cyl(2.5,Y-.3,.72,.24,.1,IRON); rope([(0,Y-.3,.55),(.7,Y-.45,.1),(1.6,Y-.5,.07),(2.5,Y-.3,.55)],.045); [torus(.55,Y-.5,.05+k*.07,.26-.02*k,.04,ROPE) for k in range(4)]
    @prop('p3',-.9,.9,2.0)
    def _(): o=cyl(0,Y,.95,.055,1.7,IRON,(.25,.2,0)); torus(.2,Y-.2,1.82,.13,.03,IRON,(math.pi/2,0,0)); rope([(-.62,Y-.1,.62),(-.55,Y-.0,.25),(-.15,Y+.2,.10),(.35,Y+.1,.22),(.55,Y-.05,.6)],.06,IRON); put(W_,.13,Y-.1,1.5,.9,.1,.1,0,.2); rope([(.2,Y-.2,1.7),(.6,Y-.3,1.0),(.9,Y-.5,.06),(.3,Y-.7,.05)],.03)
    @prop('p4',-.3,2.4,2.2)
    def _():
        post(0,1.9,Y,.1); post(2.0,1.9,Y,.1); put(W_,1.0,Y,1.85,2.2,.07,.07)
        for i in range(17): x=i*.125; rope([(x,Y-.05,1.82),(x+rnd.gauss(0,.05),Y-.15,1.1),(x*.9+.1,Y-.25,.25)],.008)
        for k in range(12): z=1.75-k*.13; rope([(0,Y-.06,z),(1.0,Y-.14,z-.10-.012*k),(2.0,Y-.06,z)],.008)
        [sph(.2+i*.4,Y-.1,1.78,.06,CL) for i in range(5)]
    @prop('p5',-.7,.9,3.7)
    def _(): cyl(0,Y,1.5,.05,3.0,IRON); put(W_,.2,Y,2.95,.6,.05,.05); cyl(.42,Y,2.55,.12,.3,LAMP,n=8); cyl(.42,Y,2.75,.17,.1,IRON,r2=.05,n=8); cyl(.42,Y,2.38,.14,.05,IRON,n=8); light(.42,Y-.4,2.5,36,(1,.72,.38)); cyl(0,Y,.15,.14,.3,IRON)
    @prop('p6',-1.5,1.7,1.3)
    def _(): grp(lambda:hull(4.2,1.15),-1.05,Y,0,.5); beam((-.9,Y-.5,.05),(1.1,Y-.25,1.0),.06)
    @prop('s0',-1.2,6.6,7.4)
    def _(): hull(5.0,1.7); cyl(2.6,.3,3.9,.12,4.8,BM,r2=.08); put(B_,2.6,.2,5.3,2.9,.1,.1); cloth(1.3,.1,5.25,2.6,2.3,CL,6,.5); [rope([(2.6,.3,6.1),(2.6+a*1.4,.2,3.6),(2.6+a*2.6,.1,1.8)],.018) for a in(-1,1)]
    @prop('s1',-.6,5.0,5.4)
    def _(): housefront(4.2,3.0,61); [put(T_,x,-.1,3.05+(2.3-abs(x-2.1))*.55-.1,.3,1.0,.08,0,(1 if x>2.1 else -1)*.5) for x in np.arange(-.3,4.6,.16)]; barrel(4.5,-.4,1); crate(-.1,-.5,0,.7)
    @prop('s2',-2.4,2.8,7.0)
    def _():
        for a in(-1,1): beam((a*1.1,Y,0),(a*.25,Y,5.4),.2)
        [put(B_,0,Y,z,2.0-z*.27,.12,.12) for z in(1.2,2.6,4.0)]; beam((-.9,Y,4.6),(2.3,Y,6.4),.2); rope([(2.2,Y,6.3),(2.2,Y,4.4)],.025); cyl(2.2,Y,4.2,.04,.35,IRON); crate(2.2,Y+.3,3.2,.8); torus(0,Y-.2,1.2,.42,.05,WD,(math.pi/2,0,0))
elif REG=='towers':
    @prop('p0',-.5,1.5,1.6)
    def _(): jug(0,Y,1.7); jug(.75,Y+.15,1.25,PLA); jug(1.15,Y-.35,.7)
    @prop('p1',-.3,1.3,3.7)
    def _(): cyl(0,Y,1.7,.05,3.4,WD); put(W_,.5,Y,3.25,1.1,.06,.06); cloth(.1,Y,3.2,.85,1.7,CL,2,.35); sph(.52,Y-.2,2.6,.17,GOLD,(1,.25,1)); sph(0,Y,3.45,.09,GOLD); put(N_,0,Y,.1,.5,.5,.25)
    @prop('p2',-.5,2.1,1.7)
    def _(): put(N_,.1,Y,.35,.9,.8,.7,0,0,.1); put(N_,1.05,Y+.1,.32,.8,.8,.64,0,0,-.1); put(N_,.6,Y,.98,.85,.7,.6,0,.05,.2); put(N_,1.7,Y-.4,.16,.5,.45,.35,.1,.3,.5)
    @prop('p3',-1.9,2.1,4.4)
    def _():
        q=[(0,Y,0),(.06,Y,1.0),(.22,Y,2.0),(.28,Y,2.9)]; rope(q,.13,BM); [torus(.03+.08*k*.3,Y,.2+k*.24,.135,.03,BM) for k in range(11)]
        for i in range(13):
            a=i*2.4; L=rnd.uniform(1.1,1.6); V=[];F=[]; d=Vector((math.cos(a),math.sin(a)*.7,0)); b0=Vector((.28,Y,2.95))
            for t in range(9): c=b0+d*L*t/8+Vector((0,0,.55*math.sin(t/8*2.2)-.95*(t/8)**2)); s=d.cross(Vector((0,0,1)))*.30*math.sin(min(1,t/8*1.1+.12)*3.0); V+=[c-s-Vector((0,0,.14*(t>0))),c,c+s-Vector((0,0,.14*(t>0)))]
            for t in range(8): k=t*3; F+=[[k,k+1,k+4,k+3],[k+1,k+2,k+5,k+4]]
            mesh(V,F,LEAF)
    @prop('p4',-.3,2.0,2.2)
    def _(): [put(W_,x,Y,.55,.1,.3,1.1) for x in(0,1.6)]; put(W_,.8,Y-.1,1.05,1.8,.1,.1); [(cyl(.25+i*.38,Y-.2,.95,.018,1.9,WD,(-.12,0,0)),cyl(.25+i*.38,Y-.05,1.95,.05,.3,IRON,(-.12,0,0),.0,4)) for i in range(4)]; sph(.8,Y-.25,.45,.38,GOLD,(1,.2,1))
    @prop('p5',-2.6,2.8,1.0)
    def _():
        V=[(x,y+Y,.62*math.exp(-(x*.62)**2-(y*.9)**2)+.02*math.sin(x*16+y*5)*math.exp(-(x*.5)**2)) for y in np.linspace(-1.2,1.4,30) for x in np.linspace(-2.6,2.8,90)]; mesh(V,[[j*90+i,j*90+i+1,(j+1)*90+i+1,(j+1)*90+i] for j in range(29) for i in range(89)],EA,True); grass(-.3,.4,Y-.3,Y,40,.5,DRY,.5,.5,.007)
    @prop('p6',-.8,.9,2.3)
    def _(): put(N_,0,Y,.2,1.1,1.0,.4); put(N_,0,Y,.75,.7,.65,.75); put(N_,0,Y,1.2,.95,.9,.16); sph(0,Y,1.45,.28,GOLD,(1,1,.55)); sph(0,Y,1.58,.17,LAMP,(1,1,1.2)); light(0,Y-.5,1.8,20)
    @prop('s0',-.5,5.4,5.0)
    def _(): fortwall(4.8,3.4,21); [put(N_,.35+i*.82,.1,3.95,.5,.5,.5) for i in range(6)]
    @prop('s1',-.8,4.6,5.6)
    def _():
        for x in(0,3.6): cyl(x,Y,2.0,.36,4.0,ST,r2=.31); put(N_,x,Y,.15,1.0,1.0,.3); put(N_,x,Y,4.05,.95,.95,.28)
        put(N_,1.8,Y,4.4,4.8,.9,.45); course(-.4,4.0,Y,4.62,.25,1.0,N_,(.8,1.2)); sph(1.8,Y-.5,4.4,.2,GOLD,(1,.3,1)); rubble(1.6,Y,30,.9,.4,.3)
    @prop('s2',-1.2,2.4,6.6)
    def _(): [course(-.9+.12*k,1.9-.12*k,Y+.3,k*.5,.5,1.4,N_,(.6,1.0)) for k in range(9)]; put(N_,.5,Y+.3,4.75,1.9,1.6,.3); [put(N_,-.1+i*.6,Y-.2,5.1,.35,.4,.4) for i in range(3)]; window(.5,2.6,.5,1.0,True,Y-.45)
elif REG=='pines':
    @prop('p0',-.6,.6,1.7)
    def _(): stonelamp(0,Y,1.05); grass(-.5,.5,Y-.5,Y-.2,150,.3,LEAF)
    @prop('p1',-.7,1.7,5.0)
    def _():
        bam=plain('bam',(.16,.26,.06),.45)
        for i in range(7):
            x=i*.18+rnd.gauss(0,.05); y=Y+rnd.uniform(-.2,.5); h=rnd.uniform(3.2,4.8); l=rnd.gauss(0,.05); [cyl(x+l*(k*.38+.19),y,k*.38+.19,.045,.37,bam,(0,l,0),.042,12) for k in range(int(h/.38))]; [leaves((x+l*h+rnd.uniform(-.3,.3),y,h-rnd.random()*1.5),.38,60,.13,LEAF,.7,.5) for _ in range(4)]
    @prop('p2',-1.0,1.1,1.3)
    def _():
        for i in range(15):
            a=i*2.4; L=rnd.uniform(.7,1.1); V=[];F=[]; d=Vector((math.cos(a),math.sin(a)*.6,0)); b0=Vector((0,Y,.0)); el=rnd.uniform(.7,1.2)
            pts=[b0+d*L*t/12+Vector((0,0,el*(t/12)*1.1-.75*(t/12)**2)) for t in range(13)]
            for t in range(1,13):
                s=d.cross(Vector((0,0,1))); w=.17*math.sin(t/12*2.9+.2)
                for sg in(-1,1): c=pts[t]; k=len(V); V+=[c,c+s*sg*w+d*.05,c+d*.055]; F.append([k,k+1,k+2])
            mesh(V,F,LEAF); rope(pts[::3],.008,LEAF)
    @prop('p3',-.7,3.5,4.3)
    def _():
        red=pmat('red',WO,None,1.2,(1.9,.22,.13),1,1.2)
        rb=[rough_box(red,.02,95,.05,4)]; [cyl(x,Y,1.6,.15,3.2,red,r2=.13) for x in(0,2.8)]; put(rb,1.4,Y,3.3,4.0,.3,.24); put(B_,1.4,Y,3.5,4.3,.42,.14); put(rb,1.4,Y,2.65,3.3,.16,.2); put(rb,1.4,Y,2.97,.3,.1,.45); [put(N_,x,Y,.1,.5,.5,.25) for x in(0,2.8)]; rope([(0,Y-.16,2.5),(.9,Y-.2,2.25),(1.9,Y-.2,2.25),(2.8,Y-.16,2.5)],.05); [cloth(.6+i*.55,Y-.2,2.3,.14,.4,PLA,i,.1) for i in range(4)]
    @prop('p4',-.6,1.3,1.0)
    def _(): [(cyl(i*.3,Y+rnd.uniform(-.2,.2),h/2,.04,h,PLA,r2=.03),sph(i*.3,Y,h,.14+i*.02,MUSH,(1,1,.55))) for i,h in enumerate((.22,.42,.3,.16))]; grass(-.4,1.1,Y-.3,Y+.2,200,.2,LEAF)
    @prop('p5',-.3,4.0,2.5)
    def _(): post(0,2.1,Y,.1); post(3.6,2.0,Y,.1); rope([(0,Y,2.0),(1.2,Y,1.8),(2.4,Y,1.78),(3.6,Y,1.9)],.012); [cloth(.3+i*.48,Y,1.93-.02*i,.3,.42,pmat(f'fl{i}',FA,None,2,c,1,1.3),i+9,.1) for i,c in enumerate(((.8,.1,.08),(.9,.62,.1),(.12,.5,.2),(.12,.25,.7),(.9,.88,.8),(.8,.1,.08),(.9,.62,.1)))]
    @prop('p6',-1.0,1.2,1.3)
    def _(): put(R_,0,Y,.4,1.3,.9,.95,.2,.3); put(R_,.75,Y-.1,.2,.7,.6,.5); [setattr(put(E_,rnd.uniform(-.5,.5),Y-.2,.75+rnd.gauss(0,.06),.4,.4,.14,0,0,rnd.random()*6),'data',MOSSB) for _ in range(9)]; grass(-.8,1.0,Y-.6,Y-.3,180,.3,LEAF)
    @prop('s0',-.9,4.7,4.6)
    def _():
        housefront(3.8,2.4,71)
        for k in range(8):
            for x in np.arange(-.7,4.6,.24): t=k/8; sh=(x-1.9)*(1-.35*t)+1.9; put(T_,sh,-.9+1.1*t,2.35+1.1*t**1.3+.12*(abs(x-1.9)/2.6)**3,.2,.2,.1,.75)
        put(T_,1.9,.25,3.55,3.9,.3,.2); stonelamp(-.5,-.8,.7)
    @prop('s1',-2.6,3.0,8.2)
    def _(): leaftree(0,Y,7.6,4,1.)
    @prop('s2',-2.4,2.6,7.0)
    def _(): leaftree(0,Y,6.2,9,.9)
else:
    @prop('p0',-.9,1.4,3.6)
    def _(): cyl(0,Y,1.0,.33,2.0,ST,r2=.30,n=14); put(N_,0,Y,.12,.95,.95,.25); put(S_,.05,Y,2.05,.55,.5,.3,.2,.3); put(S_,.75,Y-.1,2.9,.5,.45,.35,.3,.4,.3); put(S_,-.35,Y,2.7,.3,.3,.25,1,.4,.3); rubble(.5,Y-.2,20,.6,.25,.25)
    @prop('p1',-.7,1.3,1.8)
    def _(): [crystal(x,Y+y,h,r,(l,0)) for x,y,h,r,l in((0,0,1.5,.16,-.08),(.32,-.1,1.05,.13,.2),(-.3,.05,.8,.12,-.35),(.62,.1,.7,.11,.45),(.15,-.3,.5,.1,.1),(-.1,-.25,.35,.07,-.3))]; light(.2,Y-.7,.5,40,(.55,.2,1)); rubble(.1,Y-.1,24,.6,.2,.25)
    @prop('p2',-1.2,1.3,1.1)
    def _(): rubble(0,Y,70,1.0,.7,.4); [crystal(rnd.uniform(-.8,.8),Y-.2,rnd.uniform(.3,.6),.06,(rnd.gauss(0,.3),0)) for _ in range(5)]
    @prop('p3',-1.3,1.3,4.0,1.4)
    def _(): [put(R_+S_,rnd.uniform(-.9,.9)*(1-.6*q),Y+rnd.uniform(-.4,.4),2.9-q*1.1,rnd.uniform(.4,.8),.6,rnd.uniform(.3,.6),rnd.random(),rnd.random(),0) for q in [rnd.random() for _ in range(40)]]; course(-.9,.9,Y,2.95,.2,1.0,N_,(.5,.9)); [crystal(x,Y,.0,.06) for x in()]; light(0,Y-.5,1.7,40,(.55,.2,1))
    @prop('p4',-.8,.9,3.2)
    def _(): q=[(0,Y,0),(.25,Y-.05,.7),(.02,Y,1.3),(.3,Y,1.9),(.1,Y,2.7)]; rope(q,.05,VOID); rope([(.25,Y,.7),(.6,Y,1.0)],.025,VOID); rope([(.02,Y,1.3),(-.35,Y,1.6)],.025,VOID); light(.2,Y-.5,1.3,40,(.55,.2,1)); rubble(.1,Y,20,.5,.2,.25)
    @prop('p5',-1.3,1.4,4.2)
    def _():
        put(N_,0,Y,.42,.85,.8,.85); 
        for a in(-1,1): [torus(a*(.35+k*.055),Y-.1,.9+k*.16,.085,.022,IRON,(math.pi/2 if k%2 else 0,.3*a,0)) for k in range(19)]
        rope([(-.2,Y-.42,.7),(.0,Y-.43,.4),(.2,Y-.42,.65)],.018,VOID)
    @prop('p6',-.9,1.0,2.4)
    def _(): put(N_,0,Y,.15,1.2,1.,.3); put(N_,0,Y,1.1,.75,.35,1.7,0,.04); torus(.0,Y-.22,1.35,.2,.02,VOID,(math.pi/2,0,0)); rope([(0,Y-.22,1.75),(0,Y-.23,.95)],.016,VOID); light(0,Y-.7,1.3,16,(.55,.2,1))
    @prop('s0',-.9,5.4,6.6)
    def _():
        for x,h in((0,4.0),(4.2,2.9)): cyl(x,Y,h/2,.42,h,ST,r2=.38,n=16); put(N_,x,Y,.15,1.2,1.1,.3); put(N_,x,Y,h,1.1,1.0,.3)
        [put(N_,2.1-math.cos(t)*2.1,Y,4.2+math.sin(t)*1.7,.62,.7,.55,0,-(t-math.pi/2)*-1*-1,0) for t in np.linspace(.0,1.9,8)]; put(S_,4.1,Y,4.2,.7,.6,.5,.3,.4); put(S_,3.4,Y,5.3,.5,.5,.4,.3,.9); rubble(4.2,Y-.2,30,.9,.5)
    @prop('s1',-.8,4.8,5.6)
    def _(): wall(0,4.2,Y,jag(3.4,1.2,.5,3),.6,[(.9,1.8,1.0,2.4),(2.6,3.4,-1,1.9)],0,.42); [put(S_,rnd.uniform(0,4.2),Y,3.9+rnd.random()*1.2,.4,.4,.3,1,1,1) for _ in range(7)]; rubble(3.8,Y-.3,40,.9,.6); light(3.0,Y+.4,.9,40,(.55,.2,1))
    @prop('s2',-1.5,1.7,6.8)
    def _(): [crystal(x,Y+y,h,r,(l,0)) for x,y,h,r,l in((0,0,5.6,.42,.03),(.7,-.1,3.6,.34,.14),(-.7,.1,2.9,.3,-.14),(.2,-.5,1.7,.26,.1),(-.4,-.5,1.2,.2,-.3))]; light(0,Y-1.4,1.2,220,(.55,.2,1)); rubble(0,Y-.3,50,1.1,.4,.35)
# ------------------------------------------------ the distance: strips that repeat after their width (far, mid, near)
BACK={'far':(160.,12,34.),'mid':(96.,20,26.),'near':(60.,32,16.)}      # metres, pixels per metre, height
def back(name):
    W,ppm,H=BACK[name]
    def deco(f):
        def g():
            f(W)
            for o in [o for o in C.objects if o not in KEEP[0]]:      # what reaches over a seam stands on both sides
                if o.type in('MESH','CURVE','LIGHT'):
                    for s in(-W,W):
                        q=o.copy(); q.location.x+=s; C.objects.link(q)
        PARTS['b_'+name]=(g,0,W,-3.,H,1); return f
    return deco
KEEP=[set()]
def grp(f,x,y,z=0,s=1.,rz=0):
    """runs a builder at the origin, then moves everything there"""
    n0=set(C.objects); f(); bpy.context.view_layer.update(); M=Matrix.Translation((x,y,z))@Matrix.Rotation(rz,4,'Z')@Matrix.Scale(s,4)
    for o in set(C.objects)-n0:
        o.matrix_world=M@o.matrix_world
        if o.type=='LIGHT': o.data.energy*=s*s
def land_(W,zf,ya=-4,yb=60,st=.7,mat=None):
    nx,ny=int(W/st),int((yb-ya)/st); V=[(W*i/nx,ya+st*j,zf(W*i/nx,ya+st*j)) for j in range(ny+1) for i in range(nx+1)]; return mesh(V,[[j*(nx+1)+i,j*(nx+1)+i+1,(j+1)*(nx+1)+i+1,(j+1)*(nx+1)+i] for j in range(ny) for i in range(nx)],mat or EA,True)
def pn(x,W,f,a,s=0,oc=3):      # noise that repeats after W
    t=x*2*math.pi/W; R=W*f/(2*math.pi); return a*sum(.5**k*noise.noise(Vector((math.cos(t)*R*2**k,math.sin(t)*R*2**k,s+k*7.3))) for k in range(oc))
def spread(W,a,b,g0,g1,seed):      # places along the strip, the last gap closes it
    r=random.Random(seed); x=0;L=[]
    while x<W-a: w=r.uniform(a,b); w=min(w,W-x); L.append((x,w)); x+=w+r.uniform(g0,g1)
    return L
if REG=='masts':
    WAT=plain('wat',(.010,.030,.045),.12); SAIL=CL
    def water(W):
        o=land_(W,lambda x,y:.10*noise.noise(Vector((math.cos(x*6.2832/W)*W*.12,math.sin(x*6.2832/W)*W*.12,y*.5)))+.03*noise.noise(Vector((math.cos(x*6.2832/W)*W*.5,math.sin(x*6.2832/W)*W*.5,y*2))),-6,160 if W>100 else 90,.8,WAT)
    def ship(L,H,m=2,lit=True):
        hull(L,H)
        for i in range(m):
            x=L*(i+.8)/(m+.6); h=L*.95*(1-.12*i); cyl(x,.2,H+h/2,.16*L/8,h,BM,r2=.07*L/8)
            for k in range(2): z=H+h*(.50+.36*k); w=L*(.48-.13*k); put(B_,x,.1,z,w,.1,.12); cloth(x-w/2+.1,0,z,w-.2,h*(.33-.05*k),SAIL,i*3+k,.3+.25*((i+k)%2),.5)
            [rope([(x,.2,H+h*.97),(x+a*L*.16,.1,H+h*.4),(x+a*L*.27,0,H)],.02) for a in(-1,1)]
        rope([(L*.9,.2,H+.2),(L*1.22,.1,H+L*.18)],.09,BM); [rope([(L*1.2,.1,H+L*.17),(L*.8,.2,H+L*.7)],.02)]
        if lit: light(L*.1,-1,H+.6,60,(1,.6,.25))
    @back('far')
    def _(W):
        water(W); r=random.Random(4)
        hz=lambda x,y:max(-2,min(1,max(0,(y-70)/14))*(10+pn(x,W,.05,26,3)+abs(pn(x,W,.22,6,5)))-.8); land_(W,hz,66,120,1.0,ST)
        x=34; z=hz(x,84)-1; [cyl(x,82,z+k*3.2+1.6,2.5-k*.28,3.25,PLA if k%2 else CL,r2=2.5-k*.28-.28) for k in range(4)]; cyl(x,82,z+13.3,1.8,.5,IRON); cyl(x,82,z+14.6,1.1,2.2,LAMP); cyl(x,82,z+16.3,1.6,1.5,IRON,r2=.1); light(x,78,z+14.6,9000,(1,.75,.4),1)
        for i,(a,w) in enumerate(spread(W,16,26,14,34,6)): grp(lambda:ship(9,2.2,2),a,34+r.uniform(-6,16),0,r.uniform(.8,1.2))
    @back('mid')
    def _(W):
        water(W); r=random.Random(8)
        for i,(a,w) in enumerate(spread(W,15,22,4,9,5)): grp(lambda:ship(11,2.9,3 if i%2 else 2),a,10+r.uniform(-4,12),0,r.uniform(.95,1.35))
    @back('near')
    def _(W):
        water(W); planks(0,W,2.0,7.5,1.5,.14,(.25,.35)); put(B_,W/2,1.95,1.3,W,.15,.3); [put(B_,x,2.1,0,.28,.28,3.2) for x in np.arange(.5,W,2.5)]
        for i,(a,w) in enumerate(spread(W,7,11,3,8,13)):
            k=i%3
            if k==0: grp(PARTS['s1'][0],a+1,4.5,1.5,1.25)
            elif k==1: grp(PARTS['s2'][0],a+2,3.5,1.5,1.3); grp(PARTS['p0'][0],a+5,2.0,1.5,1.2)
            else: grp(lambda:ship(8,2.0,1),a,9.5,-.2,1.05); grp(PARTS['p5'][0],a+3.5,1.6,1.5,1.2)
elif REG=='towers':
    @back('far')
    def _(W):
        land_(W,lambda x,y:max(0,(y-4)/60)*9+pn(x+y*.3,W,.06,7,y*.03)*min(1,max(.25,y/20)),-4,90,.9,EA)
        def statue():      # a seated stone giant, worn by the sand
            put(N_,0,0,2,8,7,4); put(N_,0,1,7,6,4,7); [put(N_,a*1.7,-2.2,5.2,2,4.6,1.9) for a in(-1,1)]; [put(N_,a*1.7,-4.1,3.2,1.8,1.6,4.6) for a in(-1,1)]; put(N_,0,1,12.2,6.6,3.6,4.6); [put(N_,a*3.5,.2,11.2,1.5,2.2,5.6) for a in(-1,1)]; put(N_,0,.6,16.4,3.0,3.0,3.6); torus(0,1.9,17.,2.9,.34,GOLD,(math.pi/2,0,0)); put(N_,0,.5,18.4,3.5,3.3,.8)
        grp(statue,30,26,0,1.15,.35); grp(statue,104,30,0,1.3,-.3)
        for i,(x,y,s) in enumerate(((62,40,1.1),(78,46,.8),(138,42,1.))):      # step pyramids
            [put(N_,x,y,k*2.2*s+1,(18-k*3)*s,(18-k*3)*s,2.3*s,0,0,.5) for k in range(6)]; sph(x,y,14.2*s,1.1*s,GOLD)
    @back('mid')
    def _(W):
        land_(W,lambda x,y:pn(x+y*.2,W,.09,1.6,y*.05)+max(0,y-20)*.05,-4,50,.6,EA); r=random.Random(5)
        for i,(a,w) in enumerate(spread(W,13,20,1,6,21)):
            h=r.uniform(5,9); rnd.seed(50+i); wall(a,a+w,14,lambda x:h,1.0,[(a+w*.3,a+w*.3+1.8,-1,3.4),(a+w*.7,a+w*.7+.9,h*.5,h*.5+1.6)],0,.8); [put(N_,a+.5+k*1.5,13.6,h+.4,.8,.8,1.0) for k in range(int(w/1.5))]
            H=h*r.uniform(1.4,2.1); x=a+(w-2.5 if i%2 else 2.5); [put(N_,x,13,k*1.0+.5,4.4-k*.10,4.2,1.03) for k in range(int(H))]; [put(N_,x+q*1.5,12,H+.9,.8,.9,1.2) for q in(-1,0,1)]; put([rough_box(WARM,0,1,0,1)],x,10.98,H*.72,.7,.1,1.5); cloth(x-1,10.85,H*.58,2.0,min(4.5,H*.4),CL,i,.3); light(x,9,2,90)
            if i%3==1: sph(a+w*.5,18,h+1,3.4,GOLD,(1,1,.9))
    @back('near')
    def _(W):
        land_(W,lambda x,y:pn(x+y*.3,W,.12,.8,y*.1),-4,24,.4,EA)
        for i,(a,w) in enumerate(spread(W,5,8,2,6,31)):
            k=i%4
            if k==0: grp(PARTS['s1'][0],a+1,3,0,1.35)
            elif k==1: grp(PARTS['p3'][0],a+2,3,0,1.5); grp(PARTS['p0'][0],a+3.5,1.5,0,1.3)
            elif k==2: grp(PARTS['s2'][0],a+1.5,4,0,1.3)
            else: [grp(lambda h=h:(cyl(0,0,h/2,.42,h,ST,r2=.36),put(N_,0,0,.2,1.2,1.2,.4),put(N_,0,0,h,1.1,1.1,.35)),a+q*2.1,4,0) for q,h in enumerate((5.2,3.1,1.6))]; grp(lambda:rubble(0,0,40,1.4,.7,.5),a+4,3)
elif REG=='pines':
    def conif(h,seed):
        r=random.Random(seed); cyl(0,0,h/2,.022*h,h,BM,r2=.004*h)
        for k in range(int(h*1.5)):
            z=h*(.16+.84*k/(h*1.5)); R=(h-z)*.27+.15; [leaves((math.cos(a)*R*.5,math.sin(a)*R*.5,z-.16*R),R*.52,26,.30,LEAF,.28,.35) for a in [k*2.4+q*1.257 for q in range(5)]]
    def big(h,w,seed): grp(lambda:trunk(w,h,seed),0,0); [leaves((rnd.gauss(0,w*2.2),rnd.gauss(0,w),h*.88+rnd.gauss(0,1.2)),w*1.5,150,.24,LEAF,.6,.3) for _ in range(9)]
    @back('far')
    def _(W):
        land_(W,lambda x,y:pn(x,W,.05,5,y*.03)*max(0,min(1,(y-6)/20))+max(0,y-10)*.16,-4,70,1.,EA); r=random.Random(3)
        protos=[]
        for s in range(5): n0=set(C.objects); conif(12,s); protos.append(list(set(C.objects)-n0))
        for i in range(150):
            x,y,s=r.uniform(0,W),r.choice([r.uniform(4,18),r.uniform(18,60)]),r.uniform(.7,1.5)
            if 66<x<92 and y<42: continue
            for o in protos[i%5]: q=o.copy(); q.matrix_world=Matrix.Translation((x,y,max(0,y-10)*.16-1))@Matrix.Rotation(r.random()*6,4,'Z')@Matrix.Scale(s,4)@o.matrix_world; C.objects.link(q)
        for l in protos:
            for o in l: o.location.z-=500
        for k in range(4):      # the temple: four storeys
            w=11-k*2.1; z=3+k*4.3; put(PN,79,36,z+1.4,w,w*.7,2.9); [put(B_,79+q*w*.5,36-w*.36,z+1.4,.35,.35,2.9) for q in(-1,-.33,.33,1)]; [put([rough_box(WARM,0,1,0,1)],79+q*w*.33,36-w*.355,z+1.3,w*.15,.06,1.3) for q in(-1,0,1)]
            for t in range(6): u=t/5; put(T_,79,36,z+2.9+u*1.2,(w+4.6)*(1-u*.52),(w*.7+4.2)*(1-u*.5),.34)
            [put(T_,79+a*(w/2+2.2),36-w*.35-1.9,z+3.05,1.3,.6,.25,0,a*-.5,0) for a in(-1,1)]
        cyl(79,36,22.6,.12,4.5,GOLD)
    @back('mid')
    def _(W):
        land_(W,lambda x,y:pn(x,W,.08,2,y*.05)*max(.2,min(1,y/12)),-4,44,.7,EA); r=random.Random(12)
        for i,(a,w) in enumerate(spread(W,1.6,3.0,2,6.5,9)): grp(lambda:big(24,w*.62,i),a+w/2,r.uniform(2,24)); 
        for i in range(40): grp(lambda:leaves((0,0,.6),1.3,170,.18,LEAF,.6,.2),r.uniform(0,W),r.uniform(-1,14),0,r.uniform(.7,1.6))
    @back('near')
    def _(W):
        land_(W,lambda x,y:pn(x,W,.15,1.0,y*.1),-4,18,.4,EA); r=random.Random(22); grass(0,W,-3,6,9000,.5,LEAF,.1)
        for i,(a,w) in enumerate(spread(W,2.0,3.4,3.5,9,17)): grp(lambda:trunk(w*.62,17,i*5+2),a+w/2,r.uniform(1.5,6)); [grp(PARTS['p2'][0],a+w+q*1.5,r.uniform(0,3)-1,.1,r.uniform(1.3,2.1)) for q in range(2)]
        for i in range(12): grp(PARTS['p6'][0],r.uniform(0,W),r.uniform(0,4),0,r.uniform(1,2))
elif REG=='ruins':
    def isle(w,d=None):
        course(-w/2,w/2,0,-.5,.5,w*.5,S_,(1,2)); 
        for k in range(int(26*w**.5)+20): q=rnd.random(); put(R_,rnd.uniform(-w/2,w/2)*(1-.8*q),rnd.uniform(-w*.2,w*.2)*(1-q),-.4-q*(d or w*.55),rnd.uniform(.1,.28)*w**.8+.4,w*.2+.4,rnd.uniform(.14,.3)*w**.8+.4,rnd.gauss(0,.4),rnd.gauss(0,.5),0)
        light(0,-w*.5,-w*.5,w*w*16,(.55,.2,1),1); [crystal(rnd.uniform(-w*.4,w*.4),-w*.1,rnd.uniform(.5,1.8),.2,(rnd.gauss(0,.3),0)) for _ in range(5)]
    @back('far')
    def _(W):
        r=random.Random(5)
        for i,(a,w) in enumerate(spread(W,7,20,5,14,41)):
            def f(): isle(w); rnd.random()<.8 and [(cyl(q,0,2.6,.7,5.2,ST,r2=.6),put(N_,q,0,5.3,1.8,1.6,.5)) for q in np.arange(-w*.3,w*.3,3.2)]
            grp(f,a+w/2,20+r.uniform(-6,10),r.uniform(5,24))
        [put(R_,r.uniform(0,W),r.uniform(8,30),r.uniform(2,31),s_,s_,s_*.7,r.random()*6,r.random()*6,0) for s_ in [r.uniform(.3,1.5) for _ in range(90)]]
    @back('mid')
    def _(W):
        r=random.Random(9)
        L=[lambda:grp(lambda:housefront(5,5.2,81),-2.5,0),lambda:grp(lambda:(hull(7,2.0),cyl(3.5,.2,5,.13,6,BM)),-3.5,0,.8,1,.0),lambda:grp(PARTS['s1'][0],-2.2,0,0,1.3),lambda:[grp(lambda:trunk(1.3,7,3),0,0)],lambda:grp(PARTS['s0'][0],-2.4,0,0,1.2)]
        for i,(a,w) in enumerate(spread(W,9,13,4,10,51)): grp(lambda:(isle(w,w*.5),L[i%5]()),a+w/2,10+r.uniform(-3,6),r.uniform(2,13),1,0)
        [put(R_,r.uniform(0,W),r.uniform(2,20),r.uniform(0,24),s_,s_,s_*.7,r.random()*6,r.random()*6,0) for s_ in [r.uniform(.2,1.1) for _ in range(70)]]
    @back('near')
    def _(W):
        r=random.Random(19); land_(W,lambda x,y:-1.2+pn(x,W,.16,2.2,y*.12),-4,14,.4,EA)
        for i,(a,w) in enumerate(spread(W,5,9,2,7,61)):
            k=i%3
            if k==0: grp(PARTS['s0'][0],a+1,3,-.5,1.35)
            elif k==1: grp(PARTS['s2'][0],a+2,3,-.6,1.2); grp(PARTS['p0'][0],a+5,2,-.5,1.5)
            else: [grp(lambda h=h:pillar(1.0,h),a+q*2.4,4,-.6) for q,h in enumerate((7.5,4.2,2.2))]
        [put(R_,r.uniform(0,W),r.uniform(0,6),r.uniform(3,14),s_,s_,s_*.7,r.random()*6,r.random()*6,0) for s_ in [r.uniform(.2,.8) for _ in range(40)]]
# ------------------------------------------------ render
def shoot(name):
    f,xa,xb,lo,hi,loop=PARTS[name]; keep=set(C.objects); KEEP[0]=keep; PX=BACK[name[2:]][1]*1.3 if name[:2]=='b_' else PX0; rnd.seed(sum(map(ord,name))*7); f(); cv=(lo+hi)/2; w,h=xb-xa,hi-lo
    sc.render.resolution_x=round(w*PX); sc.render.resolution_y=round(h*PX); cam.data.ortho_scale=max(w,h); cam.location=((xa+xb)/2,-60*CP,cv/CP+60*SP); sc.cycles.samples=SPP; bl.render(f'{OUT}/{name}.png')
    for o in set(C.objects)-keep: D.objects.remove(o)
    for l in(D.meshes,D.curves,D.lights):
        for q in [q for q in l if q.users==0]: l.remove(q)
    json.dump([xa,xb,lo,hi,loop,PX],open(f'{OUT}/{name}.part','w')); print('KIT',REG,name,sc.render.resolution_x,sc.render.resolution_y,flush=True)
if __name__=='__main__':
    import time
    for q in D.meshes: q.use_fake_user=True
    for k in [q for q in (ONLY or PARTS) if q in PARTS]: t=time.time(); shoot(k); print('  %.1f s'%(time.time()-t),flush=True)
