"""Character builder: body + fitted clothes + own shells, sword, scarf, mask; poses (mocap + IK); PBD cloth."""
import os,sys; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, math, bpy, mh, bl, os
from mh import SEG,arc,axis
V=lambda *a: np.array(a,float)
nz=lambda v: np.asarray(v,float)/max(np.linalg.norm(v),1e-9)
def smooth(t): return t*t*(3-2*t)
# ---------- materials ----------
def nodes(m): m.use_nodes=True; return m.node_tree, m.node_tree.nodes['Principled BSDF']
def proc(name,col,col2,rough=.7,scale=60,bump=.3,metal=0,noise2=6,sheen=0):
    """procedural worn surface: two colours mixed by large noise, fine bump"""
    m=bpy.data.materials.new(name); n,b=nodes(m); N=n.nodes.new; L=n.links.new
    tc=N('ShaderNodeTexCoord'); a=N('ShaderNodeTexNoise'); a.inputs['Scale'].default_value=noise2; a.inputs['Detail'].default_value=8; L(tc.outputs['UV' if name.startswith('uv') else 'Object'],a.inputs[0])
    r=N('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.35; r.color_ramp.elements[1].position=.68; r.color_ramp.elements[0].color=(*col,1); r.color_ramp.elements[1].color=(*col2,1); L(a.outputs[0],r.inputs[0]); L(r.outputs[0],b.inputs['Base Color'])
    f=N('ShaderNodeTexNoise'); f.inputs['Scale'].default_value=scale; f.inputs['Detail'].default_value=6; L(tc.outputs['Object'],f.inputs[0]); bu=N('ShaderNodeBump'); bu.inputs['Strength'].default_value=bump; bu.inputs['Distance'].default_value=.004; L(f.outputs[0],bu.inputs['Height']); L(bu.outputs[0],b.inputs['Normal'])
    b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if sheen: b.inputs['Sheen Weight'].default_value=sheen
    return m
def steel(name='steel'):
    return proc(name,(.42,.44,.47),(.62,.63,.65),.28,25,.08,1,9)
def cloth_tex(name,tex,tint,dirt=(.05,.045,.04),nrm=None,rough=.85):
    """photo cloth texture, grey-scaled, dyed, dirt towards the hem"""
    m=bpy.data.materials.new(name); n,b=nodes(m); N=n.nodes.new; L=n.links.new
    t=N('ShaderNodeTexImage'); t.image=bpy.data.images.load(bl.TEX+tex); bw=N('ShaderNodeRGBToBW'); L(t.outputs[0],bw.inputs[0])
    r=N('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.05; r.color_ramp.elements[1].position=.8; r.color_ramp.elements[0].color=(*[c*.25 for c in tint],1); r.color_ramp.elements[1].color=(*tint,1); L(bw.outputs[0],r.inputs[0])
    g=N('ShaderNodeNewGeometry'); s=N('ShaderNodeSeparateXYZ'); L(g.outputs['Position'],s.inputs[0]); ns=N('ShaderNodeTexNoise'); ns.inputs['Scale'].default_value=7; ns.inputs['Detail'].default_value=9; tc=N('ShaderNodeTexCoord'); L(tc.outputs['UV'],ns.inputs[0])
    mr=N('ShaderNodeMapRange'); mr.inputs[1].default_value=.95; mr.inputs[2].default_value=.35; mr.inputs[3].default_value=.0; mr.inputs[4].default_value=.55; L(s.outputs[2],mr.inputs[0])
    ad=N('ShaderNodeMath'); ad.operation='ADD'; L(mr.outputs[0],ad.inputs[0]); L(ns.outputs[0],ad.inputs[1]); rr=N('ShaderNodeValToRGB'); rr.color_ramp.elements[0].position=.55; rr.color_ramp.elements[1].position=1.05 if False else 1.0; L(ad.outputs[0],rr.inputs[0])
    mx=N('ShaderNodeMix'); mx.data_type='RGBA'; L(rr.outputs[0],mx.inputs[0]); L(r.outputs[0],mx.inputs[6]); mx.inputs[7].default_value=(*dirt,1); L(mx.outputs[2],b.inputs['Base Color'])
    f=N('ShaderNodeTexNoise'); f.inputs['Scale'].default_value=180; L(tc.outputs['Object'],f.inputs[0]); bu=N('ShaderNodeBump'); bu.inputs['Strength'].default_value=.35; bu.inputs['Distance'].default_value=.003; L(f.outputs[0],bu.inputs['Height'])
    if nrm:
        ti=N('ShaderNodeTexImage'); ti.image=bpy.data.images.load(bl.TEX+nrm); ti.image.colorspace_settings.name='Non-Color'; nm=N('ShaderNodeNormalMap'); nm.inputs[0].default_value=1.3; L(ti.outputs[0],nm.inputs[1]); L(nm.outputs[0],bu.inputs['Normal'])
    L(bu.outputs[0],b.inputs['Normal']); b.inputs['Roughness'].default_value=rough; b.inputs['Sheen Weight'].default_value=.25
    return m
# ---------- character ----------
class Char:
    def __init__(s,body): s.b=body; s.parts=[]; s.cloths=[]
    def add(s,name,P,W,faces,uv,mat,solid=0,subdiv=0):
        o=bl.mesh(name,P,faces,uv,mat)
        if solid: md=o.modifiers.new('s','SOLIDIFY'); md.thickness=solid; md.offset=1
        if subdiv: md=o.modifiers.new('u','SUBSURF'); md.levels=md.render_levels=subdiv
        d=dict(o=o,P=P,W=W,name=name); s.parts.append(d); return d
    def proxy(s,name,mat,keep=None,**k):
        p=s.b.proxy(name); f,uv=bl.pfaces(p)
        if keep is not None:
            c=p['P'][p['F'].reshape(-1,4)].mean(1); m=[i for i in range(len(f)) if keep(c[i])]
            f=[f[i] for i in m]; uv=[u for i in m for u in uv[i*4:i*4+4]]
        return s.add(name,p['P'],p['W'],f,uv,mat,**k),p
    def bodymesh(s,mat,dele,keep=None):
        b=s.b; dele=np.array(sorted(dele),int); bad=np.zeros(len(b.P),bool); bad[dele]=True
        c=b.P[b.F].mean(1); fs=[i for i,f in enumerate(b.F) if f.max()<13380 and not bad[f].any() and (keep is None or keep(c[i]))]
        return s.add('body',b.P,b.Wfull,b.F[fs].tolist(),b.UV[b.FU[fs]].reshape(-1,2),mat)
    def along(s,P,j):
        a,c=[s.b.J[k] for k in SEG[j]]; d=c-a; return ((P-a)@d)/(d@d)
    def jw(s,W,j): return W[:,[i for i,n in enumerate(s.b.bn) if mh.group(n)==j]].sum(1)
    def shell(s,name,j,t0,t1,off,mat,solid=.004,src=None,cond=None,wmin=.5,subdiv=1):
        """leather/metal plate lifted off the body (or another part `src`)"""
        if src is None: P,W=s.b.P,s.b.Wfull; F=s.b.F[(s.b.F.max(1)<13380)]
        else: P,W=src['P'],src['W']; F=np.array([p.vertices[:] for p in src['o'].data.polygons])
        t=s.along(P,j); ok=(s.jw(W,j)>wmin)&(t>=t0)&(t<=t1)
        if cond is not None: ok&=cond(P)
        fs=F[ok[F].all(1)]; N=np.zeros_like(P); n=np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]])
        for i in range(4): np.add.at(N,F[:,i],n)
        N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
        u,inv=np.unique(fs,return_inverse=True); inv=inv.reshape(fs.shape); Pn=P[u]+N[u]*off
        # smooth so muscles do not show through
        for _ in range(4):
            A=np.zeros_like(Pn); C=np.zeros(len(Pn))
            for i in range(4):
                for k in(1,3): np.add.at(A,inv[:,i],Pn[inv[:,(i+k)%4]]); np.add.at(C,inv[:,i],1)
            Pn=.5*Pn+.5*A/C[:,None]
        Pn=Pn+N[u]*off*.3
        return s.add(name,Pn,W[u],inv.tolist(),None,mat,solid=solid,subdiv=subdiv)
    def rigid(s,name,j,P,faces,mat,smooth_=True,**k):
        """P in world rest space, glued to joint j"""
        W=np.zeros((len(P),len(s.b.bn))); i=[i for i,n in enumerate(s.b.bn) if mh.group(n)==j and not n.startswith('finger')][0]; W[:,i]=1
        d=s.add(name,P,W,faces,None,mat,**k)
        if not smooth_: d['o'].data.polygons.foreach_set('use_smooth',[False]*len(faces))
        return d
    def apply(s,T,curl,cloth=None):
        """cloth True: only the loose parts (target for the cloth), False: only the rest, None: all"""
        out={}; M=mh.bones(s.b,T,curl)
        for d in s.parts:
            if cloth is not None and bool(d.get('cloth'))!=cloth: continue
            if not len(d['P']): continue
            if 'rj' not in d: one=(d['W'].max(0)>.999)&(d['W'].min(0)>.999); d['rj']=int(np.where(one)[0][0]) if one.any() else -1
            P=d['P']@M[d['rj'],:,:3].T+M[d['rj'],:,3] if d['rj']>=0 else mh.blend(M,d['P'],d['W']); d['pos']=P; out[d['name']]=P
            if d.get('cloth'): continue
            bl.setP(d['o'],P)
        return out
# ---------- IK pose ----------
def frame(d,n):
    d=nz(d); n=np.asarray(n,float); n=nz(n-d*(n@d)); return np.c_[d,n,np.cross(d,n)]
def bone(b,j,d,n,rest_n):
    a,c=[b.J[k] for k in SEG[j]]; return frame(d,n)@frame(c-a,rest_n).T
def twobone(a,t,l1,l2,hint):
    d=t-a; L=min(np.linalg.norm(d),(l1+l2)*.999); d=nz(d); x=(l1*l1-l2*l2+L*L)/(2*L); h=math.sqrt(max(l1*l1-x*x,0)); hp=nz(hint-d*(hint@d)); m=a+d*x+hp*h; return m,a+d*L
def ikpose(b,p):
    """p: hip(x,y,z) pitch lean(Spine) twist(hips) chest twist, head pitch/yaw; feet [x,y,z,pitch,yaw]; hands pos relative to neck/chest; sword dir"""
    R={}; g=p.get
    yaw=axis([0,1,0],g('hyaw',0)); R['Hips']=yaw@axis([1,0,0],g('hpitch',0))@axis([0,0,1],g('hroll',0))
    le,ct,sd=g('lean',0),g('twist',0),g('side',0)
    for i,(j,k) in enumerate((('Spine',.35),('Spine1',.65),('Spine2',1.))):
        R[j]=axis([0,1,0],g('hyaw',0)+(ct)*k)@axis([1,0,0],g('hpitch',0)+le*k)@axis([0,0,1],sd*k)
    hy,hp=g('headyaw',0),g('headpitch',0); R['Head']=axis([0,1,0],hy)@axis([1,0,0],hp); R['Neck']=axis([0,1,0],(hy+g('hyaw',0)+ct)/2)@axis([1,0,0],(hp+g('hpitch',0)+le)/2)
    for s_ in('Left','Right'): R[s_+'Shoulder']=R['Spine2']@axis([0,0,1],g('shrug',0)*(1 if s_=='Left' else -1))@axis([0,1,0],g('sh'+s_[0],0)*(1 if s_=='Left' else -1)*-1)
    h=V(*p['hip']); T=mh.fk(b,R,h)
    for s_,l in(('Left','L'),('Right','R')):
        sg=1 if s_=='Left' else -1; J=lambda j:b.J[SEG[j][0]]
        # leg
        a=T[s_+'UpLeg'][1]; f=g('foot'+l); t=V(*f[:3]); l1=np.linalg.norm(J(s_+'Leg')-J(s_+'UpLeg')); l2=np.linalg.norm(J(s_+'Foot')-J(s_+'Leg'))
        fy=f[4] if len(f)>4 else 0; fwd=axis([0,1,0],fy+g('hyaw',0)*.3)@V(0,0,1); k,e=twobone(a,t,l1,l2,fwd+V(sg*.12,0,0))
        hinge=nz(np.cross(k-a,e-k)) if np.linalg.norm(np.cross(nz(k-a),nz(e-k)))>.05 else nz(np.cross(fwd,V(0,1,0)))*-1
        if hinge[0]*1<0 and abs(hinge[0])>.3: hinge=-hinge
        R[s_+'UpLeg']=bone(b,s_+'UpLeg',k-a,hinge,V(1,0,0)); R[s_+'Leg']=bone(b,s_+'Leg',e-k,hinge,V(1,0,0))
        R[s_+'Foot']=axis([0,1,0],fy)@axis([1,0,0],f[3] if len(f)>3 else 0); R[s_+'Toe']=axis([0,1,0],fy)@axis([1,0,0],min(f[3] if len(f)>3 else 0,8) if (len(f)>3 and f[3]>0) else (f[3] if len(f)>3 else 0))
        # arm: hand target in world offset from chest origin rotated by chest
        a=T[s_+'Arm'][1]; c=T['Spine2']; t=g('hand'+l); t=c[1]+c[0]@(V(*t)) if not g('world'+l) else V(*t)
        l1=np.linalg.norm(J(s_+'ForeArm')-J(s_+'Arm')); l2=np.linalg.norm(J(s_+'Hand')-J(s_+'ForeArm'))
        k,e=twobone(a,t,l1,l2,c[0]@V(*g('elb'+l,(sg*.6,-1,-.5))))
        d1,d2=k-a,e-k; ax=np.cross(d1,d2); ax=nz(ax) if np.linalg.norm(ax)>1e-4 else V(sg,0,0)
        r1,r2=J(s_+'ForeArm')-J(s_+'Arm'),J(s_+'Hand')-J(s_+'ForeArm'); rax=nz(np.cross(r1,r2))
        R[s_+'Arm']=bone(b,s_+'Arm',d1,ax,rax); R[s_+'ForeArm']=bone(b,s_+'ForeArm',d2,ax,rax); R[s_+'Hand']=R[s_+'ForeArm']
        if g('blade') is not None and l=='R' and hasattr(b,'grip'):
            # the fist holds the grip: rest grip axis (across the palm) -> blade direction, palm normal kept close
            G=b.grip; d=nz(V(*p['blade'])); R[s_+'Hand']=arc(R[s_+'ForeArm']@G,d)@R[s_+'ForeArm']
            # limit wrist bend visually by rolling forearm half way
            R[s_+'ForeArm']=mix(R[s_+'ForeArm'],R[s_+'Hand'],.0)
    return R,h
def solve(b,p):
    """ikpose, plus the second hand on a long weapon: p['two'] = distance along the shaft"""
    if p.get('two') is None or not hasattr(b,'grip'): return ikpose(b,p)
    R,h=ikpose(b,p); T=mh.fk(b,R,h); l=b.J['wrist.L____head']; f=b.J['finger3-1.L____head']; r=b.J['finger3-1.R____head']; fist=T['RightHand'][1]+T['RightHand'][0]@((r-b.J['wrist.R____head'])*.8); q=dict(p); q['handL']=list(fist+nz(V(*p['blade']))*p['two']-nz(V(.25,.1,.2))*.07); q['worldL']=1; return ikpose(b,q)
def mix(A,B,t): return A if t==0 else A@rotpow(A.T@B,t)
def rotpow(R,t):
    a=math.acos(np.clip((np.trace(R)-1)/2,-1,1))
    if a<1e-5: return np.eye(3)
    v=V(R[2,1]-R[1,2],R[0,2]-R[2,0],R[1,0]-R[0,1]); return axis(v,math.degrees(a)*t)
def lerp(p,q,t):
    o={}
    for k in set(p)|set(q):
        a,b=p.get(k,q.get(k)),q.get(k,p.get(k))
        if k=='blade':
            # slerp
            a,b=nz(a),nz(b); w=math.acos(np.clip(a@b,-1,1)); o[k]=a if w<1e-4 else (math.sin((1-t)*w)*a+math.sin(t*w)*b)/math.sin(w)
        elif isinstance(a,(int,float)) : o[k]=a+(b-a)*t
        else: n=max(len(a),len(b)); a=list(a)+[0]*(n-len(a)); b=list(b)+[0]*(n-len(b)); o[k]=[x+(y-x)*t for x,y in zip(a,b)]
    return o
# ---------- cloth ----------
class Cloth:
    """position based cloth on a part; `free` 0..1 per vertex (0 = glued to the skinned position)"""
    def __init__(s,part,free,colliders,stiff=.0,damp=.985,cut=None,bend=True,wind=0):
        s.part=part; part['cloth']=s; s.free=free; s.col=colliders; s.stiff=stiff; s.damp=damp; s.wind=wind
        P=part['P']; E=set()
        for p in part['o'].data.polygons:
            v=list(p.vertices); n=len(v)
            for i in range(n): E.add(tuple(sorted((v[i],v[(i+1)%n]))))
            if n==4: E.add(tuple(sorted((v[0],v[2])))); E.add(tuple(sorted((v[1],v[3]))))
        E=np.array([e for e in E if free[e[0]]>0 or free[e[1]]>0]); s.E=E; s.L=np.linalg.norm(P[E[:,0]]-P[E[:,1]],axis=1)
        s.cnt=np.maximum(np.bincount(E.ravel(),minlength=len(P)),1)[:,None]
        from scipy.sparse import csr_matrix
        w0=(free[E[:,0]]>.02)*1.; w1=(free[E[:,1]]>.02)*1.; s.ws=np.maximum(w0+w1,1e-6); n=len(E); r=np.arange(n); s.M=csr_matrix((np.r_[w0,-w1],(np.r_[E[:,0],E[:,1]],np.r_[r,r])),shape=(len(P),n))
        s.act=free>.02; s.x=None
    def step(s,target,T,dt,sub=6,it=10,vel=0.):
        """vel: forward speed of the character (air drag), T: joints"""
        if s.x is None: s.x=target.copy(); s.v=np.zeros_like(target); s.tp=target.copy()
        h=dt/sub; fr=s.free[:,None]
        for k in range(sub):
            tg=s.tp+(target-s.tp)*(k+1)/sub
            a=V(0,-9.81,0)+np.zeros_like(s.x)
            air=V(0,0,-vel)+V(0,.0,0); rel=air-s.v; a+=rel*(2.2)*1.0
            if s.wind: a+=V(np.sin(s.t*3.1)*.6 if hasattr(s,'t') else 0,0,-s.wind)
            s.v+=a*h; old=s.x.copy(); x=s.x+s.v*h*fr
            x=tg*(1-fr)+x*fr+ (tg-x)*fr*s.stiff*h*60*.05
            e0,e1=s.E[:,0],s.E[:,1]
            for n_ in range(it):
                d=x[e1]-x[e0]; l=np.sqrt(np.einsum('ij,ij->i',d,d)); d*=((l-s.L)/np.maximum(l,1e-6)/s.ws)[:,None]; x=x+(s.M@d)/s.cnt*2.2
                if n_%3<2 and n_<it-1: continue
                x=s.collide(x,T,fr)
            s.v=(x-old)/h*s.damp; s.v*=fr; s.x=x
        s.tp=target.copy(); return x
    def collide(s,x,T,fr):
        i=np.where(s.act)[0]; y=x[i]
        for (ja,jb,ra,rb) in s.col:
            a=ja(T); b=jb(T); d=b-a; t=np.clip(((y-a)@d)/(d@d),0,1)[:,None]; r=ra+(rb-ra)*t; e=y-a-t*d; l=np.sqrt(np.einsum('ij,ij->i',e,e))[:,None]; y=y+e/np.maximum(l,1e-6)*np.maximum(r-l,0)
        y[:,1]=np.maximum(y[:,1],.015); x=x.copy(); x[i]=y; return x
