"""python3 figs.py outdir name[:set] ... [--anims=a,b] [--sheet] : anime-look frames of the humanoid figures"""
import sys; from anime import *; import poses,toon,figures,bosses,time,json
from poses import *
W_,H_=4.2,3.0; BASE=.42; YAW=math.radians(62); PI8=math.radians(8)
a=[x for x in sys.argv[1:] if x[0]!='-']; opt=dict(x[2:].split('=') if '=' in x else (x[2:],'1') for x in sys.argv[1:] if x[0]=='-'); outd=a[0]
PXM=int(opt.get('px',120)); only=opt.get('anims'); thin=int(opt.get('thin',1))
def keyed(ks,u):
    for (p,pa),(d,pd) in zip(ks,ks[1:]):
        if u<=d+1e-9: return lerp(pa,pd,smooth((u-p)/(d-p)))
    return ks[-1][1]
VEL=dict(run=5.,walk=1.2)
def make(name,setn=None):
    sc=bl.reset(6,10,10); c=figures.BUILD[name](); b=c.b; setn=setn or c.set; A=dict(poses.SETS[setn]); A.update(getattr(c,'moves',{})); view(sc,0,W_,0,(H_/2-BASE)/math.cos(PI8))
    for d in c.parts: d['o'].rotation_euler[2]=YAW
    toon.setup(sc,int(W_*PXM),int(H_*PXM)); toon.flatten(); g0=A['idle'][3][0][1]; mc={}
    hero=setn in('hero','herof'); d0=getattr(c,'carry',None)
    def joints(n,u):
        ks=A[n][3]
        if not isinstance(ks,str): return solve(b,keyed(ks,u))
        m=mc.setdefault(ks,mh.Mocap(b,ks)); R,h=m.pose(u%1); R=dict(R); h=h-V(h[0],0,0)
        # upper body: the guard of this figure, hips and legs: the recorded walk
        if hasattr(b,'grip'):
            q=dict(g0); T0=mh.fk(b,R,h); sway=math.sin(u*2*math.pi)
            if setn=='hero': d=nz(V(-.35,.12+.1*sway,-1)); F_=R['RightForeArm']; R['RightHand']=arc(F_@b.grip,d)@F_
            else:
                q['hip']=list(h); q['hyaw']=g0.get('hyaw',0)*.55+5*sway; q['lean']=g0.get('lean',0)+(10 if n=='run' else 3)+2*math.cos(u*4*math.pi); q['hpitch']=6; q['handL']=[g0['handL'][0],g0['handL'][1]+.02*math.cos(u*4*math.pi),g0['handL'][2]+.05*sway]; q['handR']=[g0['handR'][0],g0['handR'][1]+.02*math.cos(u*4*math.pi),g0['handR'][2]-.05*sway]
                R2,_=solve(b,q); R.update({k:v for k,v in R2.items() if not any(x in k for x in('UpLeg','Leg','Foot','Toe'))})
                T1=mh.fk(b,R,h)
        if not hero: R['Head']=axis([0,1,0],LOOK)@axis([1,0,0],6); R['Neck']=mix(R['Spine2'],R['Head'],.5)
        else: R['Head']=axis([0,1,0],-16)@axis([1,0,0],4); R['Neck']=mix(R['Spine2'],R['Head'],.5)
        return R,h
    cl=[d for d in c.parts if d.get('cloth')]; out=f'{outd}/{name}'; os.makedirs(out,exist_ok=True); t0=time.time(); k_=0; secs={}; anc={}
    bl_=next((d for d in c.parts if d['name']=='sw_blade'),None); J=b.J
    def proj(v): x,y,z=v[0],-v[2],v[1]; X=x*math.cos(YAW)-y*math.sin(YAW); Y=x*math.sin(YAW)+y*math.cos(YAW); return [round(float(X)*49,1),round(-float(z*math.cos(PI8)+Y*math.sin(PI8))*49,1)]
    for n in (only.split(',') if only else A):
        dur,N,loop,ks=A[n]; vel=VEL.get(n,.4); secs[n]=dur
        for d in cl: d['cloth'].x=None
        def sim(u,dt):
            R,h=joints(n,u); T=mh.fk(b,R,h); o=c.apply(T,c.curl,True); sim.T=T
            for d in cl: k=d['cloth']; k.t=getattr(k,'t',0)+dt; d['cp']=k.step(o[d['name']],T,dt,sub=3,it=8,vel=vel)
        for i in range(30): sim(0,1/60)
        steps=max(1,min(4,round(dur/N*60)))
        if loop:
            for i in range(N):
                for k in range(steps): sim((i+(k+1)/steps)/N%1,dur/N/steps)
        for i in range(0,N,thin):
            for r_ in range(thin):
                j=i-thin+1+r_; u=i/N if loop else i/max(N-1,1)
                for k in range(steps if i or loop else 1): sim(u if not loop else (j-1+(k+1)/steps)/N%1,dur/N/steps)
            c.apply(sim.T,c.curl,False)
            for d in cl: bl.setP(d['o'],d['cp'])
            T=sim.T; hd=T['Head'][1]+T['Head'][0]@V(0,.12,.02); q=[proj(hd)]+[proj(T[s+'Hand'][1]+T[s+'Hand'][0]@((J[f'finger3-1.{l}____head']-J[f'wrist.{l}____head'])*.8)) for s,l in(('Right','R'),('Left','L'))]
            if bl_ is not None: q+=[proj(bl_['pos'][:6].mean(0)),proj(bl_['pos'][-6:].mean(0))]
            anc.setdefault(n,[]).append(q)
            toon.render(f'{out}/{n}_{i:02d}.png',**getattr(c,'toon',{})); k_+=1
    json.dump(anc,open(f'{out}/anchors.json','w')); print('DONE',name,k_,round(time.time()-t0),flush=True)
for w in a[1:]:
    try: make(*w.split(':'))
    except Exception: import traceback; print('FAIL',w); traceback.print_exc(limit=-3)
