"""Anime parts for the figures: face with drawn eyes, hair made of strands."""
from hero import *
from scipy.interpolate import LinearNDInterpolator
FACE={'macrodetails/caucasian-male-young':1,'chin/chin-width-decr':.55,'head/head-invertedtriangular':.55,'head/head-fat-decr':.2,'nose/nose-scale-depth-decr':.6,'nose/nose-volume-decr':.7,'nose/nose-scale-horiz-decr':.5,'nose/nose-scale-vert-decr':.35,'mouth/mouth-scale-horiz-decr':.45,'mouth/mouth-upperlip-volume-decr':.6,'mouth/mouth-lowerlip-volume-decr':.6,'cheek/l-cheek-bones-decr':.5,'cheek/r-cheek-bones-decr':.5,'chin/chin-height-decr':.25}
def have(t):
    import pack; h=pack.load('targets.pack')[0]['targets']; o={}
    for k,v in t.items():
        if k in h: o[k]=v
        else: print('no target',k)
    return o
def flat(name,col):
    m=bpy.data.materials.new(name); n,b=nodes(m); b.inputs['Base Color'].default_value=(0,0,0,1); b.inputs['Emission Color'].default_value=(*col,1); b.inputs['Emission Strength'].default_value=1; return m
def plain(name,col,col2=None,scale=5):
    return proc(name,col,col2 or tuple(x*1.25 for x in col),.8,40,.1,0,scale)
def face_surface(b,e,k):
    """smooth surface over the eye socket, fitted to brow, cheek and temple"""
    H=b.P[:13380]; w=b.Wfull[:13380][:,[i for i,n in enumerate(b.bn) if mh.group(n)=='Head']].sum(1); F=b.F[b.F.max(1)<13380]; r=np.hypot(H[:,0]-e[0],(H[:,1]-e[1])*1.1); q=H[(w>.5)&(H[:,2]>e[2]-.03)&(r<.040*k)&(r>.0165*k)&(np.abs(H[:,0])>.010*k)]
    A=lambda x,y:np.c_[np.ones(len(x)),x,y,x*x,y*y,x*y]; C=np.linalg.lstsq(A(q[:,0]-e[0],q[:,1]-e[1]),q[:,2],rcond=None)[0]; return lambda X,Y: float((A(np.array([X-e[0]]),np.array([Y-e[1]]))@C)[0])+.0015
def eyes(c,iris=(.10,.055,.02),size=1.,angry=.25,glow=None,brow=(.05,.025,.012),white=(.86,.86,.88),lash=(.02,.012,.014),lids=0.):
    """drawn eyes lying on the face; lids 0..1 closes them"""
    b=c.b; J=b.J; k=size*b.P[:13380,1].max()/1.8
    def put(name,pts,z,mat,sx,cx,cy):
        P=[]
        for x,y in pts:
            X=cx+sx*x; Y=cy+y; P.append([X,Y,fz(X,Y)+z])
        ctr=np.mean(P,0); P=np.array(P+[ctr]); n=len(pts); F=[[i,(i+1)%n,n] if sx>0 else [(i+1)%n,i,n] for i in range(n)]; F=[f[::-1] if False else f for f in F]; c.rigid(name,'Head',P,F,mat)
    mats=dict(w=flat('ew',white),i=flat('ei',glow or iris),i2=flat('ei2',tuple(min(1,x*2.6+.03) for x in (glow or iris))),p=flat('ep',(.008,.006,.01)),h=flat('eh',(1,1,1)),l=flat('el',lash),b=flat('eb',brow))
    FZ={s_:face_surface(b,J[f'eye.{s_}____head'],k) for s_ in 'LR'}
    for s_ in 'LR':       # the modelled sockets and lids go flat under the drawing
        e=J[f'eye.{s_}____head']; r=np.hypot(b.P[:,0]-e[0],(b.P[:,1]-e[1])*1.05)
        for i in np.where((r<.030*k)&(b.P[:,2]>e[2]-.03)&(b.P[:,0]*np.sign(e[0])>.009*k))[0]: t=smooth(np.clip((.030*k-r[i])/(.008*k),0,1)); b.P[i,2]+=(FZ[s_](b.P[i,0],b.P[i,1])-.0035-b.P[i,2])*t
    for s_,sx in(('L',1),('R',-1)):
        e=J[f'eye.{s_}____head']; fz=FZ[s_]; cx,cy=e[0]*1.04,e[1]-.003*k; w,h=.0235*k,.0225*k*(1-lids*.8)
        up=lambda t: h*(1-abs(t*.92)**2.4)+angry*.011*k*t       # upper lid, t -1 (nose) .. 1
        lo=lambda t: -h*.78*(1-abs(t)**2.2)
        T=np.linspace(-1,1,13); put('eyeW'+s_,[(t*w,lo(t)) for t in T]+[(t*w,up(t)) for t in T[::-1][1:-1]],.0015,mats['w'],sx,cx,cy)
        def disc(r1,r2,ox,oy): 
            o=[]
            for a in np.linspace(0,2*math.pi,18,endpoint=False):
                x=ox+r1*math.cos(a); y=oy+r2*math.sin(a); t=np.clip(x/w,-1,1); o.append((x,np.clip(y,lo(t),up(t))))
            return o
        ix=-.0015*k; put('eyeI'+s_,disc(.0135*k,.0195*k,ix,0),.003,mats['i'],sx,cx,cy); put('eyeJ'+s_,disc(.0100*k,.0095*k,ix,-.0080*k),.0038,mats['i2'],sx,cx,cy)
        if not glow: put('eyeP'+s_,disc(.0058*k,.0092*k,ix,.0005*k),.0046,mats['p'],sx,cx,cy)
        put('eyeH'+s_,disc(.0044*k,.0052*k,ix+.005*k*sx,.0090*k),.0056,mats['h'],sx,cx,cy)
        T2=np.linspace(-1.08,1.22,14); th=lambda t:(.0042+.0022*t)*k; put('lash'+s_,[(t*w,up(t) if abs(t)<1 else up(np.sign(t))+(.003*k if t>1 else -.001*k)) for t in T2]+[(t*w,(up(t) if abs(t)<1 else up(np.sign(t)))+th(t)) for t in T2[::-1]],.006,mats['l'],sx,cx,cy)
        bb=lambda t:cy*0+.0335*k+angry*.016*k*t-.006*k*t*t; put('brow'+s_,[(t*w*1.15,bb(t)) for t in T2]+[(t*w*1.15,bb(t)+(.0052-.0022*t)*k) for t in T2[::-1]],.006,mats['b'],sx,cx,cy)
def lock(p0,d0,L,w,bend=(0,-1,0),amount=.5,n=9,thick=.45,side=None,curl=0.):
    """one strand: leaf shape that leaves in d0 and is pulled towards bend"""
    d=nz(d0); be=V(*bend); p=np.array(p0,float); secs=[]; up=nz(side if side is not None else np.cross(d,V(0,1,.01)))
    for i in range(n+1):
        t=i/n; W=w*(math.sin(min(1,(t*1.25+.28))*math.pi*.5)*(1-t**1.9)+.001); a=up; q=nz(np.cross(d,a)); a=nz(np.cross(q,d))
        secs.append(np.array([p+a*math.cos(x)*W+q*math.sin(x)*W*thick for x in np.linspace(0,2*math.pi,7)[:-1]])); d=nz(d+be*amount/n*(1+curl*t)); p=p+d*L/n; up=a
    return secs
def merge(list_):
    P=[];F=[];o=0
    for secs in list_:
        p,f=loft(secs); P.append(p); F+=[[i+o for i in q] for q in f]; o+=len(p)
    return np.concatenate(P),F
def skull(b):
    """function: direction -> point on the scalp"""
    H=b.P[:13380]; w=b.Wfull[:13380][:,[i for i,n in enumerate(b.bn) if mh.group(n)=='Head']].sum(1); ey=b.J['eye.L____head'][1]; Q=H[(w>.6)]; top=Q[:,1].max(); ctr=V(0,ey+.030,(Q[Q[:,1]>ey+.03][:,2].max()+Q[Q[:,1]>ey+.03][:,2].min())/2); D=Q-ctr; U=D/np.linalg.norm(D,axis=1,keepdims=True); R=np.linalg.norm(D,axis=1)
    def f(d): d=nz(d); k=np.argsort(-(U@d))[:5]; return ctr+d*R[k].mean()
    return f,ctr,top
def sph(az,el): a,e=math.radians(az),math.radians(el); return V(math.sin(a)*math.cos(e),math.sin(e),math.cos(a)*math.cos(e))   # az 0 = face, 180 = back of the head
def cap(c,mat,lim=lambda az,el:True,off=.006,name='cap'):
    """scalp under the strands"""
    f,ctr,top=skull(c.b); P=[];F=[];n=72;m=36
    for i in range(m+1):
        for k in range(n): P.append(f(sph(k*360/n,90-i*125/m))+sph(k*360/n,90-i*125/m)*off)
    for i in range(m):
        for k in range(n):
            az=((k+.5)*360/n+180)%360-180; el=90-(i+.5)*125/m
            if lim(az,el): F.append([i*n+k,(i+1)*n+k,(i+1)*n+(k+1)%n,i*n+(k+1)%n])
    c.rigid(name,'Head',np.array(P),F,mat)
def hairline(az,el):
    a=abs(az); return el>(34 if a<35 else 34-(a-35)*1.1 if a<70 else -4-(a-70)*.35 if a<110 else -18-(a-110)*.35)
