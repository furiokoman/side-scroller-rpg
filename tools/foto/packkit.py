"""packkit.py kitdir region outdir [landdir] : the parts of a region's kit in one picture (<region>.webp, <region>.json) and the
strips of the distance with haze (<region>_far|mid|near.webp, all in <region>_back.json). roofs takes its distance from land.py."""
import sys,glob,os,json,numpy as np
from PIL import Image,ImageFilter
K,R,O=sys.argv[1:4]; U=49.; TO=80     # pixels per metre in the game
os.makedirs(O,exist_ok=True)
GAIN={'roofs':1.25,'masts':1.25,'towers':.98,'pines':1.2,'ruins':1.25,'things':1.08,'rooms':1.15}[R]; HAZE={'roofs':(150,104,88),'masts':(70,104,122),'towers':(226,160,98),'pines':(128,158,112),'ruins':(84,42,116),'things':(0,0,0),'rooms':(0,0,0)}[R]
fr=[]
for f in sorted(glob.glob(f'{K}/{R}/*.part')):
    n=os.path.basename(f)[:-5]
    if n[:2]=='b_': continue
    xa,xb,lo,hi,loop,px,*ov=json.load(open(f)); ov=ov[0] if ov else 0; im=Image.open(f[:-5]+'.png').convert('RGBA'); im=im.convert('RGBa').resize((round(im.width*TO/px),round(im.height*TO/px)),Image.LANCZOS).convert('RGBA') if px>TO else im; a=np.array(im).astype(float); a[...,:3]=255*(a[...,:3]/255*GAIN).clip(0,1)**(.92)
    if ov:
        q=round(ov*min(px,TO)); t=np.linspace(0,1,q)[None,:,None]; p0,p1=a[:,-q:],a[:,:q]; al=p0[...,3:]*(1-t)+p1[...,3:]*t; a[:,:q,:3]=(p0[...,:3]*p0[...,3:]*(1-t)+p1[...,:3]*p1[...,3:]*t)/np.maximum(al,1); a[:,:q,3:]=al; a=a[:,:-q]
    L,T,Ri,B=xa*U,-hi*U,xb*U,-lo*U; W,H=im.size; W-=round(ov*min(px,TO))
    if not loop:
        al=a[...,3]>5; ys=np.where(al.any(1))[0]; xs=np.where(al.any(0))[0]; x0,x1,y0,y1=max(xs[0]-1,0),min(xs[-1]+2,W),max(ys[0]-1,0),min(ys[-1]+2,H)
        L,Ri=L+(Ri-L)*x0/W,L+(Ri-L)*x1/W; T,B=T+(B-T)*y0/H,T+(B-T)*y1/H; a=a[y0:y1,x0:x1]
    a=np.pad(a,((2,2),(2,2),(0,0)),mode='wrap' if loop else 'constant')
    if n=='body0' or n[:4]=='body': a[:2]=a[2]; a[-2:]=a[-3]
    fr.append((n,a,[L,T,Ri,B]))
fr.sort(key=lambda f:-f[1].shape[0]); S=2048; sh=[]; top=0; pos={}
for n,a,b in fr:
    h,w=a.shape[:2]; c=[s for s in sh if s[2]+w<=S and s[1]>=h]
    if c: s=min(c,key=lambda s:s[1]-h)
    else: s=[top,h,0]; sh.append(s); top+=h
    pos[n]=(s[2],s[0]); s[2]+=w
P=np.zeros(((top+3)//4*4,S,4))
for n,a,b in fr: x,y=pos[n]; P[y:y+a.shape[0],x:x+a.shape[1]]=a
rgb,al=P[...,:3],P[...,3:]
for _ in range(3):
    w=(al>0).astype(float); s=np.zeros_like(rgb);c=np.zeros_like(al)
    for dy,dx in((0,1),(0,-1),(1,0),(-1,0)): s+=np.roll(rgb*w,(dy,dx),(0,1)); c+=np.roll(w,(dy,dx),(0,1))
    f=(al==0)&(c>0); rgb=np.where(f,s/np.maximum(c,1),rgb); al=np.where(f,.01,al)
Image.fromarray(np.dstack([rgb,np.where(al<1,0,al)]).clip(0,255).astype(np.uint8)).save(f'{O}/{R}.webp',quality=90,alpha_quality=92,method=5,exact=True)
json.dump({n:[pos[n][0]+2,pos[n][1]+2,a.shape[1]-4,a.shape[0]-4]+[round(v,2) for v in b] for n,a,b in fr},open(f'{O}/{R}.json','w'),separators=(',',':')); print(R,P.shape,os.path.getsize(f'{O}/{R}.webp')//1024,'KB')
if R in('things','rooms'): sys.exit()
# --- distance
hz=np.array(HAZE,float)/255; J=[]
def fog(im,base,low,ppm,hi,sat,gain,name,speed,scale,width):
    a=np.array(im.convert('RGBA')).astype(float)/255; c,al=a[...,:3],a[...,3:]; l=c.mean(2,keepdims=True); c=((l+(c-l)*sat)*gain)**.94; h=hi-np.arange(a.shape[0])[:,None,None]/ppm; k=np.clip(base+low*np.exp(-np.maximum(h,0)/(hi*.16)),0,1); c=c*(1-k)+hz*k
    a=np.pad(np.dstack([c,al]),((0,0),(2,2),(0,0)),mode='wrap'); im=Image.fromarray((a.clip(0,1)*255).round().astype(np.uint8)); im.save(f'{O}/{R}_{name}.webp',quality=86,alpha_quality=90,method=5); J.append(dict(file=f'{R}_{name}',speed=speed,left=0,top=-hi*scale,width=width*scale,height=a.shape[0]/ppm*scale)); print(name,im.size,os.path.getsize(f'{O}/{R}_{name}.webp')//1024)
if R=='roofs':
    L=sys.argv[4]
    for nm,ppm,hi,b,lo,sat,g,sp,sc,cut in(('far',30,26,.50,.34,.8,1.0,.10,21.,0),('mid',80,11,.18,.35,.85,1.05,.30,21.,0)):
        ims=[Image.open(f).convert('RGBA') for f in sorted(glob.glob(f'{L}/{nm}_*.png'))]; W=sum(i.width for i in ims); S_=Image.new('RGBA',(W,ims[0].height)); x=0
        for i in ims: S_.paste(i,(x,0)); x+=i.width
        k=.5 if nm=='mid' else 1; S_=S_.resize((int(W*k),int(S_.height*k)),Image.LANCZOS); ppm*=k
        a=np.array(S_).astype(float); q=int(a.shape[1]*.05); t=np.linspace(0,1,q)[None,:,None]; A=a[:,:-q].copy(); p0,p1=a[:,-q:],a[:,:q]; al=p0[...,3:]*(1-t)+p1[...,3:]*t; A[:,:q,:3]=(p0[...,:3]*p0[...,3:]*(1-t)+p1[...,:3]*p1[...,3:]*t)/np.maximum(al,1); A[:,:q,3:]=al
        fog(Image.fromarray(A.clip(0,255).astype(np.uint8)),b,lo,ppm,hi,sat,g,nm,sp,sc,A.shape[1]/ppm)
else:
    for nm,(W,sc,H),b,lo,sat,g,sp in(('far',(160.,12,34.),.52,.34,.8,1.15,.07),('mid',(96.,20,26.),.26,.34,.9,1.2,.16),('near',(60.,32,16.),.06,.26,.95,1.1,.34)):
        f=f'{K}/{R}/b_{nm}.png'
        if os.path.exists(f): im=Image.open(f); fog(im,b,lo,im.width/W,H,sat,g,nm,sp,sc,W)
json.dump(J,open(f'{O}/{R}_back.json','w'),separators=(',',':'))
