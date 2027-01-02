"""MakeHuman (CC0) body + clothes/hair fitting + skinning with numpy. Units metres, Y up, faces +Z."""
import os
import json,base64,functools,numpy as np
import pack
S=0.1
class Body:
    def __init__(s,targets,height=1.8,head=1.,slim=1.):
        m,a=pack.load('base.pack'); s.m=m
        P=a['positions'].reshape(-1,3).astype(float).copy()
        tm,t=pack.load('targets.pack')
        def ax(c,o,n,q):
            raw=(t[c+'lo'][o:o+n].astype(np.int64)|(t[c+'hi'][o:o+n].astype(np.int64)<<8))
            return (np.cumsum(raw)&65535).astype(np.uint16).view(np.int16).astype(float)*q
        for k,w in targets.items():
            o,n,q=tm['targets'][k]; i=np.cumsum(t['idx'][o:o+n].astype(int))
            s.dbg=(k,i[:5])
            P[i]+=w*np.c_[ax('x',o,n,q),ax('y',o,n,q),ax('z',o,n,q)]
        nb=len(m['bones']); W=np.zeros((len(P),nb)); off=a['wOff']
        for v in range(len(P)): W[v,a['wBone'][off[v]:off[v+1]]]=a['wVal'][off[v]:off[v+1]]
        W/=np.maximum(W.sum(1,keepdims=True),1e-9); s.Wfull=W; s.bn=[b['name'] for b in m['bones']]
        if head!=1:   # bigger head, helpers (hair, eyes) come along
            hw=W[:,[i for i,n in enumerate(s.bn) if group(n)=='Head']].sum(1); ce=P[m['joints']['head____head']].mean(0); P=P+(head-1)*(P-ce)*hw[:,None]
        s.P0=P
        s.F=a['faceVerts'].reshape(-1,4).astype(int); s.FU=a['faceUVs'].reshape(-1,4).astype(int); s.UV=a['uvs'].reshape(-1,2)
        s.reg=a['regions']
        s.bn=[b['name'] for b in m['bones']]; s.par={b['name']:b.get('parent') for b in m['bones']}
        body=P[:13380]; s.y0=body[:,1].min(); s.k=height/(body[:,1].max()-s.y0)
        s.P=s.tr(P)
        J={k:s.P[v].mean(0) for k,v in m['joints'].items()}; s.J=J
    def tr(s,p): q=(p-[0,s.y0,0])*s.k; return q
    def proxy(s,name):
        m,a=pack.load('proxies/'+name+'.pack'); r=a['refs'].reshape(-1,3).astype(int); w=a['weights'].reshape(-1,3); o=a['offsets'].reshape(-1,3).astype(float)
        sc=[]
        for i,(x,y,d) in enumerate(m['scale']): sc.append(abs(s.P0[x,i]-s.P0[y,i])/d)
        P=(s.P0[r]*w[...,None]).sum(1)+o*sc
        W=(s.Wfull[r]*np.clip(w,0,1)[...,None]).sum(1); W/=np.maximum(W.sum(1,keepdims=True),1e-9)
        return dict(P=s.tr(P),W=W,sizes=a['faceSizes'],F=a['faceVerts'].astype(int),FU=a['faceUVs'].astype(int),UV=a['uvs'].reshape(-1,2),mat=m.get('material'),dele=a['deleteVerts'])
# main driving joints -> MH head/tail
SEG={'Hips':('spine05____head','spine04____head'),'Spine':('spine04____head','spine03____head'),'Spine1':('spine03____head','spine02____head'),'Spine2':('spine01____head','neck01____head'),
 'Neck':('neck01____head','head____head'),'Head':('head____head','head____tail')}
for s_,l in (('Left','L'),('Right','R')):
    SEG.update({s_+'Shoulder':(f'clavicle.{l}____head',f'upperarm01.{l}____head'),s_+'Arm':(f'upperarm01.{l}____head',f'lowerarm01.{l}____head'),s_+'ForeArm':(f'lowerarm01.{l}____head',f'wrist.{l}____head'),
    s_+'Hand':(f'wrist.{l}____head',f'finger3-1.{l}____head'),s_+'UpLeg':(f'upperleg01.{l}____head',f'lowerleg01.{l}____head'),s_+'Leg':(f'lowerleg01.{l}____head',f'foot.{l}____head'),s_+'Foot':(f'foot.{l}____head',f'toe2-1.{l}____head'),s_+'Toe':(f'toe2-1.{l}____head',f'toe2-3.{l}____tail')})
PAR={'Spine':'Hips','Spine1':'Spine','Spine2':'Spine1','Neck':'Spine2','Head':'Neck'}
for s_ in('Left','Right'): PAR.update({s_+'Shoulder':'Spine2',s_+'Arm':s_+'Shoulder',s_+'ForeArm':s_+'Arm',s_+'Hand':s_+'ForeArm',s_+'UpLeg':'Hips',s_+'Leg':s_+'UpLeg',s_+'Foot':s_+'Leg',s_+'Toe':s_+'Foot'})
ORDER=['Hips','Spine','Spine1','Spine2','Neck','Head']+[a+b for a in('Left','Right') for b in('Shoulder','Arm','ForeArm','Hand','UpLeg','Leg','Foot','Toe')]
@functools.lru_cache(None)
def group(b):
    """MH bone -> driving joint (fingers keep their own)"""
    side='Left' if b.endswith('.L') else 'Right' if b.endswith('.R') else ''
    n=b.split('.')[0]
    for pre,j in (('root','Hips'),('spine05','Hips'),('pelvis','Hips'),('spine04','Spine'),('spine03','Spine1'),('spine02','Spine2'),('spine01','Spine2'),('breast','Spine2'),('neck','Neck'),('clavicle','*Shoulder'),('shoulder01','*Shoulder'),('upperarm','*Arm'),('lowerarm','*ForeArm'),('wrist','*Hand'),('metacarpal','*Hand'),('finger','*Hand'),('upperleg','*UpLeg'),('lowerleg','*Leg'),('foot','*Foot'),('toe','*Toe')):
        if n.startswith(pre): return j.replace('*',side)
    return 'Head'
def qR(q):
    x,y,z,w=np.asarray(q,float)/np.linalg.norm(q)
    return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def axis(a,deg):
    a=np.asarray(a,float); a/=np.linalg.norm(a); t=np.radians(deg)/2; return qR([*(a*np.sin(t)),np.cos(t)])
def arc(a,b):
    a=a/np.linalg.norm(a); b=np.asarray(b,float); b=b/np.linalg.norm(b); c=np.cross(a,b); d=a@b
    if np.linalg.norm(c)<1e-8: return np.eye(3)
    return axis(c,np.degrees(np.arctan2(np.linalg.norm(c),d)))
class Mocap:
    def __init__(s,body,take,path=os.path.join(os.path.dirname(os.path.abspath(__file__)),'mocap.json')):
        e=json.load(open(path))[take]; s.e=e; s.b=body
        r=np.frombuffer(base64.b64decode(e['rot']),np.int16).reshape(e['frames'],-1,4).astype(float); s.r=r/np.linalg.norm(r,axis=2,keepdims=True)
        s.h=np.frombuffer(base64.b64decode(e['hips']),np.int16).reshape(-1,3)/1e4
        s.rest={}
        for j in e['bones']:
            a,b=SEG[j]; d=body.J[b]-body.J[a]; R=np.eye(3)
            if j in e['dir']: R=arc(d,e['dir'][j])
            if j in e['bias']: R=qR(e['bias'][j])@R
            s.rest[j]=R
    def pose(s,u):
        """u 0..1 -> world rotation (relative to rest) per joint, hips pos rel"""
        x=u*(s.e['frames']-1); i=int(min(np.floor(x),s.e['frames']-1)); k=min(i+1,s.e['frames']-1); f=x-i
        R={}
        for n,j in enumerate(s.e['bones']):
            q0,q1=s.r[i,n],s.r[k,n]
            if q0@q1<0:q1=-q1
            R[j]=qR(q0*(1-f)+q1*f)@s.rest[j]
        h=s.h[i]*(1-f)+s.h[k]*f
        y=s.b.J[SEG['Hips'][0]][1]
        return R,np.array([h[0]*y,h[1]*y,h[2]*y])
def fk(body,R,hips):
    """-> {joint:(R,origin)}"""
    T={}
    for j in ORDER:
        if j not in PAR: T[j]=(R[j],np.asarray(hips,float)); continue
        p=PAR[j]; Rp,op=T[p]; o=op+Rp@(body.J[SEG[j][0]]-body.J[SEG[p][0]])
        T[j]=(R.get(j,Rp),o)
    return T
def skin(body,P,W,T,curl=None): return blend(bones(body,T,curl),P,W)
def blend(M,P,W): B=(W@M.reshape(len(M),12)).reshape(-1,3,4); return np.einsum('vij,vj->vi',B[:,:,:3],P)+B[:,:,3]
def bones(body,T,curl=None):
    """linear blend skinning; curl={'Left':deg,'Right':deg} bends the fingers"""
    M=np.zeros((len(body.bn),3,4))
    F={}
    for i,b in enumerate(body.bn):
        j=group(b); R,o=T[j]; M[i,:,:3]=R; M[i,:,3]=o-R@body.J[SEG[j][0]]
    if curl:
        for s_,l in(('Left','L'),('Right','R')):
            c=curl.get(s_,15); sg=1 if l=='L' else -1
            Jh=body.J; across=Jh[f'finger5-1.{l}____head']-Jh[f'finger2-1.{l}____head']; along=Jh[f'finger3-1.{l}____head']-Jh[f'wrist.{l}____head']
            ax=across/np.linalg.norm(across)*sg
            for f in range(1,6):
                acc=(M[body.bn.index(f'wrist.{l}')][:,:3].copy(),M[body.bn.index(f'wrist.{l}')][:,3].copy())
                for g in(1,2,3):
                    b=f'finger{f}-{g}.{l}'; d=c*(1.0 if f>1 else .45)
                    a2=ax
                    if f==1:
                        a2=np.cross(along/np.linalg.norm(along),ax)*sg*.6+ax*.5; a2=a2/np.linalg.norm(a2)
                    R=axis(a2,d); p=Jh[b+'____head']
                    acc=(acc[0]@R,acc[0]@(p-R@p)+acc[1]); i=body.bn.index(b); M[i,:,:3]=acc[0]; M[i,:,3]=acc[1]
    return M
