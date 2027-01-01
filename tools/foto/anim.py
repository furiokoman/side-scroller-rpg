"""python3 anim.py hero|foe outdir [anim ...]  [--quick] : renders frames + json"""
from hero import *; import poses,json,time
import bpy
who,outd=sys.argv[1:3]; quick='--quick' in sys.argv; only=[a[7:] for a in sys.argv if a.startswith('--only=')]; names=[a for a in sys.argv[3:] if a[0]!='-']
PXM=160 if not quick else 80; W,H=4.2,3.0; BASE=.42   # metres; feet line BASE above the lower edge
sc=bl.reset(40 if not quick else 12,int(W*PXM),int(H*PXM)); lights(sc); c=(build_hero if who=='hero' else build_foe)(); b=c.b
sc.render.film_transparent=True; sc.render.use_persistent_data=True; sc.render.image_settings.color_mode='RGBA'
p=math.radians(8); view(sc,0,W,0,(H/2-BASE)/math.cos(p)*1.0); yaw=math.radians(62)
# dark ground below so the legs get bounce and no light from under the floor
import numpy as np
gm=proc('gr',(.1,.08,.07),(.16,.13,.11),.95); gr=bl.mesh('gr',np.array([[-6,0,-6],[6,0,-6],[6,0,6],[-6,0,6]],float)+V(0,-.01,0),[[0,3,2,1]],None,gm); gr.visible_camera=False
for d in c.parts: d['o'].rotation_euler[2]=yaw
A=poses.HERO if who=='hero' else poses.FOE
if '--blade' not in sys.argv: os.makedirs(outd,exist_ok=True)
def keyed(ks,u):
    for (a,pa),(d,pd) in zip(ks,ks[1:]):
        if u<=d+1e-9:
            t=(u-a)/(d-a); return lerp(pa,pd,smooth(t))
    return ks[-1][1]
def joints(n,u):
    ks=A[n][3]
    if isinstance(ks,str):
        mc=joints.mc.setdefault(ks,mh.Mocap(b,ks)); R,h=mc.pose(u%1 if A[n][2] else u); R=dict(R)
        h=h-V(h[0],0,0); 
        if who=='hero':
            # sword arm: carried low and back
            T=mh.fk(b,R,h); 
        d=nz(V(-.35,-.15,1)) if who=='hero' else nz(V(-.3,-.75,.6))
        if who=='hero': d=nz(V(-.35,.12+.1*math.sin(u*2*math.pi),-1)); 
        F_=R['RightForeArm']; w=arc(F_@b.grip,d)@F_; R['RightHand']=w
        if who=='foe': R['Head']=axis([1,0,0],8); R['Neck']=mix(R['Spine2'],R['Head'],.5)
        return R,h
    return ikpose(b,keyed(ks,u))
joints.mc={}
VEL=dict(run=6.5,walk=1.4,dash=14,jump=2.5,atk3=3,atk1=1.5,atk2=1.5)
if '--blade' in sys.argv:   # where guard and tip of the sword are on the picture, in pixels from the feet
    res={}
    for n in names:
        L=[]
        for i in range(33):
            R,h=joints(n,i/32); q=c.apply(mh.fk(b,R,h),c.curl)['sw_blade']; r=[]
            for v in(q[:6].mean(0),q[-6:].mean(0)):
                x,y,z=v[0],-v[2],v[1]; X=x*math.cos(yaw)-y*math.sin(yaw); Y=x*math.sin(yaw)+y*math.cos(yaw); r+=[round(float(X)*49,1),round(-float(z*math.cos(p)+Y*math.sin(p))*49,1)]
            L.append(r)
        res[n]=L
    open(outd,'w').write('extends RefCounted\n## Written by tools/foto/anim.py --blade: guard x, y and tip x, y of the sword\n## during a swing, 33 steps, game pixels from the feet.\nconst PATH := {\n'+''.join(f'\t"{k}": {v},\n' for k,v in res.items())+'}\n'); sys.exit()
t0=time.time()
for n in names or A:
    dur,N,loop,ks=A[n]; fps=60; meta=[]
    for d in c.parts:
        if d.get('cloth'): d['cloth'].x=None
    vel=VEL.get(n,.4); cl=[d for d in c.parts if d.get('cloth')]
    def sim(u,dt):
        R,h=joints(n,u); T=mh.fk(b,R,h); cur=c.curl; out=c.apply(T,cur)
        for d in cl: k=d['cloth']; k.t=getattr(k,'t',0)+dt; d['cp']=k.step(out[d['name']],T,dt,sub=3,it=8,vel=vel)
    for i in range(50): sim(0,1/60)
    steps=max(1,round(dur/N*60)); 
    if loop:
        for i in range(N*(2 if not quick else 1)):
            for k in range(steps): sim((i+(k+1)/steps)/N%1,dur/N/steps)
    for i in range(N):
        u=i/N if loop else i/max(N-1,1)
        for k in range(steps if i or loop else 1): sim(u if not loop else (i-1+(k+1)/steps)/N%1,dur/N/steps)
        for d in cl: bl.setP(d['o'],d['cp'])
        if not only or str(i) in only: bl.render(f'{outd}/{n}_{i:02d}.png')
    print('DONE',n,N,round(time.time()-t0),flush=True)
