"""land.py main|mid|far x0 x1 pxm out.png [samples] : renders a strip of the burnt village (metres)."""
import os
import os,sys; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import bpy,math,random,numpy as np,bl
from mathutils import Vector,Matrix,Euler,noise
E=os.environ.get('FOTO_WORK','/tmp/foto')+'/env/package/asset/'
what,x0,x1,pxm,out=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]),float(sys.argv[4]),sys.argv[5]; spp=int(sys.argv[6]) if len(sys.argv)>6 else 48
ZT,ZB=(8.6,-3.2) if what=='main' else ((11,-1.5) if what=='mid' else (26,-3))
sc=bl.reset(spp,round((x1-x0)*pxm),round((ZT-ZB)*pxm)); sc.render.film_transparent=True; sc.render.image_settings.color_mode='RGBA'
sc.cycles.max_bounces=5; sc.cycles.diffuse_bounces=3
C=sc.collection; D=bpy.data
# --- light: sky photo + low sun behind the scene ---
w=sc.world; w.use_nodes=True; n=w.node_tree; et=n.nodes.new('ShaderNodeTexEnvironment'); et.image=D.images.load(E+'hdris/the_sky_is_on_fire_2k.hdr'); mp=n.nodes.new('ShaderNodeMapping'); tc=n.nodes.new('ShaderNodeTexCoord'); mp.inputs['Rotation'].default_value[2]=math.radians(-150)
n.links.new(tc.outputs['Generated'],mp.inputs[0]); n.links.new(mp.outputs[0],et.inputs[0]); n.links.new(et.outputs[0],n.nodes['Background'].inputs[0]); n.nodes['Background'].inputs[1].default_value=.42
bl.sun(11,(math.radians(-64),0,math.radians(-28)),.03,(1,.58,.3)); bl.sun(1.3,(math.radians(50),0,math.radians(30)),.3,(1,.88,.78))
p=math.radians(8); cz=(ZT+ZB)/2
cam=bl.ortho(x1-x0 if (x1-x0)>=(ZT-ZB) else ZT-ZB,((x0+x1)/2,-60*math.cos(p),cz/math.cos(p)+60*math.sin(p)),(math.pi/2-p,0,0)); cam.data.clip_end=300
# --- materials from photos ---
def pmat(name,diff,nor,scale,tint=(1,1,1),sat=.5,val=1.,rough=.9,soot=.0,box=True,bump=1.,ember=0,wet=0):
    m=D.materials.new(name); m.use_nodes=True; n=m.node_tree; N=n.nodes.new; L=n.links.new; b=n.nodes['Principled BSDF']
    tc=N('ShaderNodeTexCoord'); mp=N('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(scale,)*3; oi=N('ShaderNodeObjectInfo'); L(tc.outputs['Object'],mp.inputs[0]); cr=N('ShaderNodeVectorMath'); cr.operation='SCALE'; cr.inputs[0].default_value=(7,13,5); L(oi.outputs['Random'],cr.inputs['Scale']); L(cr.outputs[0],mp.inputs['Location'])
    def tex(f,nc=False):
        t=N('ShaderNodeTexImage'); t.image=D.images.load(E+f,check_existing=True); t.projection='BOX'; t.projection_blend=.25; L(mp.outputs[0],t.inputs[0])
        if nc: t.image.colorspace_settings.name='Non-Color'
        return t
    t=tex(diff); h=N('ShaderNodeHueSaturation'); h.inputs['Saturation'].default_value=sat; L(t.outputs[0],h.inputs['Color'])
    rv=N('ShaderNodeMapRange'); rv.inputs[3].default_value=val*.62; rv.inputs[4].default_value=val*1.3; L(oi.outputs['Random'],rv.inputs[0]); L(rv.outputs[0],h.inputs['Value'])
    mx=N('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1; L(h.outputs[0],mx.inputs[6]); mx.inputs[7].default_value=(*tint,1); col=mx.outputs[2]
    if soot:
        g=N('ShaderNodeNewGeometry'); ns=N('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value=.45; ns.inputs['Detail'].default_value=9; L(g.outputs['Position'],ns.inputs[0]); r=N('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.60-soot*.35; r.color_ramp.elements[1].position=.72-soot*.2; L(ns.outputs[0],r.inputs[0])
        s=N('ShaderNodeMix'); s.data_type='RGBA'; L(r.outputs[0],s.inputs[0]); L(col,s.inputs[6]); s.inputs[7].default_value=(.012,.010,.009,1); col=s.outputs[2]
    L(col,b.inputs['Base Color']); b.inputs['Roughness'].default_value=rough
    f=N('ShaderNodeTexNoise'); f.inputs['Scale'].default_value=9*scale; f.inputs['Detail'].default_value=10; L(tc.outputs['Object'],f.inputs[0]); bt=N('ShaderNodeRGBToBW'); L(t.outputs[0],bt.inputs[0]); ad=N('ShaderNodeMath'); L(bt.outputs[0],ad.inputs[0]); L(f.outputs[0],ad.inputs[1]); bu=N('ShaderNodeBump'); bu.inputs['Strength'].default_value=.75*bump; bu.inputs['Distance'].default_value=.05; L(ad.outputs[0],bu.inputs['Height']); L(bu.outputs[0],b.inputs['Normal'])
    if ember:
        v=N('ShaderNodeTexVoronoi'); v.feature='DISTANCE_TO_EDGE'; v.inputs['Scale'].default_value=9; L(tc.outputs['Object'],v.inputs[0]); r=N('ShaderNodeValToRGB'); r.color_ramp.elements[0].color=(1,1,1,1); r.color_ramp.elements[1].color=(0,0,0,1); r.color_ramp.elements[1].position=.07; L(v.outputs[0],r.inputs[0])
        g=N('ShaderNodeNewGeometry'); ns=N('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value=1.1; L(g.outputs['Position'],ns.inputs[0]); q=N('ShaderNodeMapRange'); q.inputs[1].default_value=.56; q.inputs[2].default_value=.72; q.inputs[4].default_value=ember; L(ns.outputs[0],q.inputs[0]); mu=N('ShaderNodeMath'); mu.operation='MULTIPLY'; L(r.outputs[0],mu.inputs[0]); L(q.outputs[0],mu.inputs[1]); b.inputs['Emission Color'].default_value=(1,.2,.03,1); L(mu.outputs[0],b.inputs['Emission Strength'])
    return m
R5='rock_05_2k_jpg/rock_05_diff_2k.jpg'; GR='forrest_ground_03_2k_jpg/forrest_ground_03_diff_2k.jpg'; SA='sandstone_cracks_2k_jpg/sandstone_cracks_diff_2k.jpg'; WO='Wood027_2K-JPG/Wood027_2K_Color.jpg'; AG='aerial_grass_rock_2k_jpg/aerial_grass_rock_diff_2k.jpg'
STONE=pmat('stone',R5,None,.7,(.95,.9,.86),.45,1.15,.9,.45); GROUND=pmat('ground',GR,None,.42,(.72,.66,.62),.35,.8,.95,.35); PLAST=pmat('plaster',SA,None,.5,(.78,.72,.68),.3,.75,.95,.7)
CHAR=pmat('char',WO,None,1.3,(.5,.45,.42),.3,.8,.8,.5,ember=5); BURNT=pmat('burnt',WO,None,1.3,(.5,.45,.42),.3,.8,.85,.5); WOOD=pmat('wood',WO,None,1.1,(2.2,1.9,1.7),.35,1.7,.85,.35); TILE=pmat('tile',R5,None,1.4,(.8,.5,.4),.9,.8,.85,.35)
CLOTH=bpy.data.materials.new('cl'); CLOTH.use_nodes=True; CLOTH.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.13,.022,.018,1); CLOTH.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.95
rnd=random.Random(11)
def obj(me,loc=(0,0,0),rot=(0,0,0),s=(1,1,1),mat=None):
    o=D.objects.new('o',me); o.location=loc; o.rotation_euler=rot; o.scale=s if hasattr(s,'__len__') else (s,)*3; C.objects.link(o); return o
def rough_box(mat,amp=.1,seed=0,rnds=.16,cuts=5):
    """a worn block of unit size"""
    import bmesh
    b=bmesh.new(); bmesh.ops.create_cube(b,size=1); bmesh.ops.subdivide_edges(b,edges=b.edges[:],cuts=cuts,use_grid_fill=True)
    for v in b.verts:
        c=v.co.copy(); m=max(abs(x) for x in c); d=c.normalized()*.5*1.25; k=rnds*(sum(abs(x)>.38 for x in c)>=2)+.04; v.co=c.lerp(Vector([max(-.5,min(.5,x)) for x in d]),k); q=noise.noise_vector(c*2.2+Vector((seed*7.1,seed*3.3,1)))*amp+noise.noise_vector(c*6+Vector((seed,3,seed)))*amp*.35; v.co+=q
    me=D.meshes.new('rb'); b.to_mesh(me); b.free(); me.materials.append(mat); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); return me
BL=[rough_box(STONE,.09,i) for i in range(10)]; RUB=[rough_box(STONE,.28,20+i,.5,4) for i in range(8)]; BEAM=[rough_box(CHAR,.05,40+i,.1,6) for i in range(5)]; PLK=[rough_box(WOOD,.03,50+i,.05,6) for i in range(5)]; TL=[rough_box(TILE,.06,60+i,.1,2) for i in range(4)]
def block(x,y,z,w,d,h,rot=0,ms=BL): return obj(rnd.choice(ms),(x,y,z),(rnd.gauss(0,.02),rot+rnd.gauss(0,.015),rnd.gauss(0,.03)),(w,d,h))
def wall(xa,xb,y,top,th=.45,holes=(),z0=-.1,row=.3):
    """courses of rough blocks; top(x) = height there; holes = (xa,xb,za,zb)"""
    z=z0;r=0
    while z<max(top(xa+(xb-xa)*i/20) for i in range(21)):
        h=row*rnd.uniform(.85,1.2); x=xa-rnd.random()*.4
        while x<xb:
            w=rnd.uniform(.35,.8); a,b=max(x,xa),min(x+w,xb); cx=(a+b)/2
            if b-a>.1 and z+h*.6<top(cx)+rnd.uniform(-.14,.14):
                hit=False
                for (ha,hb,za,zb) in holes:
                    if z+h*.5>za and z+h*.5<zb and cx>ha and cx<hb: hit=True
                if not hit: block(cx,y+rnd.gauss(0,.025),z+h/2,(b-a)*1.04,th*rnd.uniform(.9,1.12),h*1.05)
            x+=w
        z+=h;r+=1
    for (ha,hb,za,zb) in holes:   # lintel
        if zb<top((ha+hb)/2): obj(rnd.choice(PLK+BEAM),((ha+hb)/2,y-.04,zb+.1),(0,rnd.gauss(0,.02),0),(hb-ha+.6,th*1.15,.22))
def plaster(xa,xb,y,top,holes=()):
    """thin rest of plaster in front of a wall, torn edges"""
    import bmesh
    b=bmesh.new(); st=.09; nx=int((xb-xa)/st); nz=int(5/st); vs={}
    def ok(x,z):
        if z>top(x)-.25 or z<0: return False
        for (ha,hb,za,zb) in holes:
            if ha-.15<x<hb+.15 and za-.1<z<zb+.3: return False
        return noise.noise(Vector((x*.45,z*.55,y*3)))+.35*noise.noise(Vector((x*2.2,z*2.2,y)))>.02
    for i in range(nx):
        for k in range(nz):
            x=xa+i*st;z=k*st
            if ok(x+st/2,z+st/2):
                q=[]
                for (a,c) in((i,k),(i+1,k),(i+1,k+1),(i,k+1)):
                    if (a,c) not in vs: vs[(a,c)]=b.verts.new((xa+a*st+noise.noise(Vector((a,c,1.5)))*.04,y+noise.noise(Vector((a*.13,c*.13,3)))*.03,c*st+noise.noise(Vector((a,c,7.5)))*.04))
                    q.append(vs[(a,c)])
                b.faces.new(q)
    me=D.meshes.new('pl'); b.to_mesh(me); b.free(); me.materials.append(PLAST); o=obj(me); s=o.modifiers.new('s','SOLIDIFY'); s.thickness=.05; s.offset=0
def beam(a,b,t=.2,ms=BEAM):
    a,b=Vector(a),Vector(b); d=b-a; o=obj(rnd.choice(ms),(a+b)/2,(0,0,0),(d.length,t*rnd.uniform(.9,1.1),t)); o.rotation_euler=d.to_track_quat('X','Z').to_euler(); return o
def rubble(x,y,n,r,h=.5,s=.35):
    for i in range(n):
        a=rnd.random()*6.28; q=abs(rnd.gauss(0,.55))*r; k=rnd.uniform(.25,1)**1.6*s*1.6+.05; z=max(0,h*(1-q/r))*rnd.random(); obj(rnd.choice(RUB+BL[:3]+(TL if rnd.random()<.3 else [])),(x+math.cos(a)*q,y+math.sin(a)*q*.6,z+k*.2),(rnd.random()*6,rnd.random()*6,rnd.random()*6),(k,k*rnd.uniform(.6,1),k*rnd.uniform(.5,.9)))
def jag(base,amp,f,seed): return lambda x: base+amp*noise.noise(Vector((x*f,seed,0)))+amp*.5*noise.noise(Vector((x*f*3.1,seed,4)))
def house(xa,xb,y,h,seed,gable=False,roof=True,detail=True):
    rnd.seed(seed); mid=(xa+xb)/2; W=xb-xa
    def top(x):
        g=(1-abs(x-mid)/(W/2))*W*.36 if gable else 0
        return h+g+1.3*noise.noise(Vector((x*.5,seed*1.7,0)))-2.2*max(0,noise.noise(Vector((x*.22,seed*2.9,5))))*2
    hs=[]; x=xa+.9
    while x<xb-1.4:
        if rnd.random()<.3: hs.append((x,x+1.05,-1,2.15)); x+=2.6
        else: hs.append((x,x+.85,1.15,2.35)); 
        if h>4.2 and rnd.random()<.8: hs.append((x+.05,x+.85,3.5,4.6))
        x+=rnd.uniform(1.9,2.8)
    wall(xa,xb,y,top,.45,hs); 
    if detail: plaster(xa,xb,y-.25,top,hs)
    wall(xa,xb,y+4.2,lambda x:top(x)*.8+.3,.45,[(a+.4,b+.4,c,d) for a,b,c,d in hs[::2]])
    for s in(xa+.2,xb-.2):
        for k in range(3): hk=h*rnd.uniform(.6,1); wall(s-.25,s+.25,y+.7+k*1.25,lambda x,hk=hk:hk,1.2)
    if roof:
        for i in range(int(W/1.1)):
            x=xa+.4+i*1.1+rnd.uniform(-.1,.1)
            if rnd.random()<.62: l=rnd.uniform(.45,1.0); hb=min(h-.1,top(x)-.3); beam((x,y-.1,hb),(x+rnd.gauss(0,.15),y-.1+2.5*l,hb+2.0*l),.16)
        for i in range(3):
            x=rnd.uniform(xa+.5,xb-.5); beam((x,y-.5,.0),(x+rnd.uniform(-1.8,1.8),y+.4,rnd.uniform(2.4,3.8)),.18)
    rubble(rnd.uniform(xa,xb),y-.5,40 if detail else 14,1.5,.6); rubble(rnd.choice([xa,xb]),y-.3,50 if detail else 14,1.6,.9)
def tree(x,y,h,seed):
    r=random.Random(seed); cu=D.curves.new('t','CURVE'); cu.dimensions='3D'; cu.bevel_depth=1; cu.bevel_resolution=2
    def br(p,d,l,w,lev):
        n=6; s=cu.splines.new('POLY'); s.points.add(n); q=p.copy()
        for i in range(n+1):
            s.points[i].co=(*q,1); s.points[i].radius=w*(1-.62*i/n)
            if i and lev<4 and r.random()<(.75 if lev else .6) and i>1:
                dd=(d+Vector((r.uniform(-1,1),r.uniform(-.6,.6),r.uniform(-.1,.7)))*.95).normalized(); br(q.copy(),dd,l*r.uniform(.45,.7),w*(1-.62*i/n)*.62,lev+1)
            d=(d+Vector((r.gauss(0,.16),r.gauss(0,.12),.05+r.gauss(0,.08)))).normalized(); q=q+d*l/n
    br(Vector((0,0,-.1)),Vector((r.uniform(-.15,.15),0,1)),h*.8,.17*h/5,0); cu.materials.append(BURNT if seed%2 else WOOD); o=D.objects.new('tree',cu); o.location=(x,y,0); C.objects.link(o)
def ground(xa,xb,ya,yb,step,zf):
    nx=int((xb-xa)/step)+1; ny=int((yb-ya)/step)+1; X,Y=np.meshgrid(np.linspace(xa,xb,nx),np.linspace(ya,yb,ny)); V=[(x,y,zf(x,y)) for x,y in zip(X.ravel(),Y.ravel())]; F=[(j*nx+i,j*nx+i+1,(j+1)*nx+i+1,(j+1)*nx+i) for j in range(ny-1) for i in range(nx-1)]
    me=D.meshes.new('g'); me.from_pydata(V,[],F); me.materials.append(GROUND); me.polygons.foreach_set('use_smooth',[True]*len(F)); return obj(me)
def gz(x,y):
    a=min(1,max(0,(abs(y)-.35)/1.2)); return a*(.10*noise.noise(Vector((x*.5,y*.5,1)))+.05*noise.noise(Vector((x*1.9,y*1.9,2))))+.018*noise.noise(Vector((x*5,y*5,3)))-.0
# ------------------------------------------------------------------ the three pictures
LED=[(900,230,'arch'),(1480,320,'floor'),(2350,270,'wall')]; U=49.
if what=='main':
    m0,m1=x0-3,x1+3; vis=lambda a,b:b>m0 and a<m1
    # road with a broken edge towards the viewer
    def edge(x): return -1.35+.22*noise.noise(Vector((x*.6,0,9)))
    ground(m0,m1,-1.5,14,.085,lambda x,y: gz(x,y)+ (0 if y>-1.1 else -(-1.1-y)*.5))
    # front: old quay wall of big stones going down, earth and roots below
    for i in range(int(m0*2),int(m1*2)):
        rnd.seed(i*3+1); x=i*.5+rnd.uniform(-.08,.08)
        for k in range(7):
            s=rnd.uniform(.42,.62); q=rnd.random()
            if k==0 and q<.2: continue
            block(x+(k%2)*.25,-1.5-k*.05+rnd.gauss(0,.05),-.24-k*.46,s*1.12,.6,.47,0,BL if q<.75 else RUB)
    xa_=(m0+m1)/2; obj(rough_box(GROUND,.0,3,.0,2),(xa_,-1.12,-2.1),(0,0,0),(m1-m0+4,.5,4.0))
    rnd.seed(5)
    for (a,b,y,h,s,g) in [(-2,5.5,3.2,3.6,1,False),(7.5,14.5,4.4,4.9,2,True),(16.2,23.5,5.2,3.3,3,False),(25.5,33.5,4.2,5.2,4,True),(36.5,42,4.6,3.4,5,False),(44.3,52.6,3.9,5.0,6,True),(54.5,60,5,3.6,7,False),(62,69.5,4.2,4.8,8,True),(71,76,3.6,3.7,9,False)]:
        if vis(a-2,b+2): house(a,b,y,h,s*13,g)
    for (x,y,h,s) in [(6.3,2.2,5.6,3),(24.6,6.5,7,4),(35,3.0,6.2,7),(53.6,2.6,6.4,9),(61,7,7,12),(70.2,2.4,5.5,15)]:
        if vis(x-4,x+4): tree(x,y,h,s)
    for i in range(int(m0*3),int(m1*3)):   # loose stones and splinters all over the road, not where one walks
        rnd.seed(i*7+2)
        for _ in range(3):
            y=rnd.choice([rnd.uniform(.7,3.5),rnd.uniform(.5,1.6),rnd.uniform(-1.3,-.6)]); k=rnd.uniform(.03,.15)*(1.5 if y>1.4 else .8); obj(rnd.choice(RUB),(i/3+rnd.random()*.33,y,k*.2),(rnd.random()*6,rnd.random()*6,rnd.random()*6),(k*1.3,k,k*.8))
        if rnd.random()<.16: y=rnd.uniform(1.0,2.6); beam((i/3,y,.08),(i/3+rnd.uniform(.6,2),y+rnd.uniform(-.4,.6),.1+rnd.random()*.12),.09,BEAM+PLK)
    for (px,pw,kind) in LED:
        a,b=px/U,(px+pw)/U
        if not vis(a-2,b+2): continue
        rnd.seed(px); yy=.95; H={900:-120,1480:-150,2350:-130}[px]/-U; H=(H-yy*math.sin(p))/math.cos(p)   # seen height of the top edge
        if kind=='arch':
            r=(b-a)/2-.55; c=(a+b)/2
            for s in(a+.3,b-.3): wall(s-.32,s+.32,yy,lambda x:H-.95,.8)
            for i in range(11):
                t=math.pi*(i+.5)/11; rr=(b-a)/2-.32; block(c-math.cos(t)*rr,yy,H-1.0+math.sin(t)*.62,.48,.85,.42,0).rotation_euler=(0,-(math.pi/2-t)*-.55,0)
            x=a-.05
            while x<b: w_=rnd.uniform(.4,.7); block(x+w_/2,yy,H-.14,w_*1.03,.95,.28); x+=w_
            rubble(a-.5,yy+.3,35,1.0,.5)
        elif kind=='floor':
            for x in(a+.25,(a+b)/2+.3,b-.25): beam((x,yy-.25,-.1),(x+rnd.gauss(0,.05),yy-.25,H-.1),.24); beam((x,yy+1.0,-.1),(x,yy+1.0,H-.1),.24)
            beam((a-.25,yy-.3,H-.24),(b+.3,yy-.3,H-.24),.22); beam((a-.1,yy+.95,H-.24),(b+.1,yy+.95,H-.24),.2); beam((a+.3,yy-.25,H-1.1),(a+1.3,yy-.25,H-.25),.13); beam((b-.3,yy-.25,H-1.1),(b-1.3,yy-.25,H-.25),.13)
            x=a-.12
            while x<b+.1:
                w_=rnd.uniform(.2,.3); L_=rnd.uniform(1.3,1.9); obj(rnd.choice(PLK+PLK+BEAM),(x+w_/2,yy+.3+rnd.gauss(0,.08),H-.055),(rnd.gauss(0,.012),rnd.gauss(0,.02),rnd.gauss(0,.03)),(w_*.96,L_,.09)); x+=w_
        else:
            wall(a,b,yy,lambda x:H-.2,.85,[(a+1.9,a+3.1,-1,1.75)]); x=a-.06
            while x<b: w_=rnd.uniform(.45,.8); block(x+w_/2,yy,H-.13,w_*1.03,1.0,.26); x+=w_
            rubble(b+.5,yy+.2,45,1.1,.7)
    # torn banners, a cart wheel, barrels
    import bmesh
    for (x,y,z,s) in [(12.2,4.05,4.4,1),(29.6,3.85,4.3,2),(49.2,3.55,4.4,3),(65.8,3.85,4.2,4)]:
        if not vis(x-2,x+2): continue
        q=.03; g=[]; b=bmesh.new()
        for k in range(78):
            g.append([b.verts.new((i*q+.05*noise.noise(Vector((i*.09,k*.09,s)))+.01*noise.noise(Vector((i*.5,k*.5,s))),-.2*abs(noise.noise(Vector((i*.14,k*.025,s*3))))-.02,-k*q)) for i in range(35)])
        for k in range(77):
            for i in range(34):
                n_=noise.noise(Vector((i*.17,k*.11,s*9)))+.4*noise.noise(Vector((i*.5,k*.4,s*5)))
                if k<48+34*noise.noise(Vector((i*.16,s*5,0)))+9*noise.noise(Vector((i*.6,s*2,0))) and n_>-.43: b.faces.new((g[k][i],g[k][i+1],g[k+1][i+1],g[k+1][i]))
        me=D.meshes.new('ba'); b.to_mesh(me); b.free(); me.materials.append(CLOTH); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); obj(me,(x-.5,y,z)); beam((x-.8,y,z+.03),(x+.8,y,z+.05),.07,PLK)
    for (x,y,rx) in [(15.6,1.9,.35),(43.2,2.1,.5)]:
        if not vis(x-2,x+2): continue
        bpy.ops.mesh.primitive_torus_add(location=(x,y,.62),rotation=(math.pi/2-rx,0,.3),major_radius=.62,minor_radius=.055,major_segments=40); o=bpy.context.object; o.data.materials.append(WOOD)
        for i in range(8): t=i*math.pi/4; q=Matrix.Rotation(.3,3,'Z')@Matrix.Rotation(math.pi/2-rx,3,'X'); beam(Vector((x,y,.62)),Vector((x,y,.62))+q@Vector((math.cos(t)*.6,math.sin(t)*.6,0)),.045,PLK)
    for (x,y) in [(5.0,1.9),(5.75,2.15),(34.1,1.8),(55.0,2.0),(55.9,2.3)]:
        if vis(x-1,x+1):
            bpy.ops.mesh.primitive_cylinder_add(radius=.3,depth=.85,location=(x,y,.42),vertices=28); o=bpy.context.object; o.data.materials.append(WOOD); 
            for z in(.1,.3,.55,.76): bpy.ops.mesh.primitive_torus_add(location=(x,y,z),major_radius=.31,minor_radius=.014,major_segments=32,minor_segments=6); bpy.context.object.data.materials.append(STONE)
    # firelight on the stones
    for (x,y,z) in [(9.9,3.0,.5),(20.5,3.7,.5),(31.4,2.8,.5),(40.2,3.2,.5),(57.5,3.4,.5),(67.0,3.0,.5)]:
        if vis(x-5,x+5): l=D.lights.new('f','POINT'); l.energy=330; l.color=(1,.36,.1); l.shadow_soft_size=.35; obj(l,(x,y-.5,z+.3))
elif what=='mid':
    ground(x0-3,x1+3,-3,20,.3,lambda x,y:gz(x,y)*3)
    x=-7.;i=0      # always counted from the start, so that the tiles fit together
    while x<x1+2:
        rnd.seed(900+i); W=rnd.uniform(5,8.5); h=rnd.uniform(3.4,6.2); gap=rnd.uniform(1,3.5); y=3+rnd.uniform(0,3); g=rnd.random()<.6; t=rnd.random()<.5; th=rnd.uniform(5,8)
        if x+W+6>x0 and x-4<x1:
            house(x,x+W,y,h,100+i*7,g,True,False)
            if t: tree(x+W+.8,2,th,i+30)
        x+=W+gap; i+=1
else:
    ground(x0-5,x1+5,-5,60,.5,lambda x,y:gz(x,y)*4)
    i=0
    for y in (4,15,28,44):
        x=-5+y*.13; i=int(y)*100   # own numbers per row, so that the tiles fit together
        while x<x1+2:
            rnd.seed(3000+i); W=rnd.uniform(5,9); h=rnd.uniform(3.2,7.5); gap=rnd.uniform(1,5); k=rnd.random(); yy=y+rnd.uniform(-2,2); g=rnd.random()<.65; t=rnd.random(); th=rnd.uniform(6,9)
            if x+W+6>x0 and x-4<x1:
                if k<.85: house(x,x+W,yy,h,400+i*7,g,True,False)
                if t<.3: tree(x+W+.8,y-1,th,i+70)
            x+=W+gap; i+=1
    for (fx,h) in ([(.18,15),(.47,21),(.8,13)] if x0<50 else [(.3,12),(.62,18)]):   # towers
        x=x0+(x1-x0)*fx; rnd.seed(int(fx*100)); top=jag(h,3.5,.6,fx*9); wall(x-2.3,x+2.3,18,top,3.5,[(x-.5,x+.5,h*.7,h*.7+2),(x-.4,x+.4,h*.35,h*.35+1.4)],0,.8)
bl.render(out)
print('OK',out)
