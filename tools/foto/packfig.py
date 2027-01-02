"""packfig.py framesdir outdir name... : crops the frames of each figure, packs them into one or more webp pages,
writes <name>.json (places, anchors). --to=80: shrinks them to that many pixels per metre first (the game shows 45 to 70). Pages are 2048 wide at most, as small as they fit."""
import sys,glob,os,re,json,numpy as np
from PIL import Image
from multiprocessing import Pool
def one(a):
    src,out,name,pxr,pxm=a; d=f'{src}/{name}'; AX,AY=int(4.2*pxm)//2,int(3.0*pxm)-round(.42*pxm); fr=[]
    for f in sorted(glob.glob(d+'/*.png')):
        im=Image.open(f).convert('RGBA'); im=im.convert('RGBa').resize((round(im.width*pxm/pxr),round(im.height*pxm/pxr)),Image.LANCZOS).convert('RGBA') if pxm!=pxr else im; al=np.array(im)[...,3]>6; ys=np.where(al.any(1))[0]; xs=np.where(al.any(0))[0]; k=re.match(r'(.+)_(\d+)\.png',os.path.basename(f))
        if not len(xs): b=(AX,AY,AX+2,AY+2)
        else: b=(max(int(xs[0])-1,0),max(int(ys[0])-1,0),min(int(xs[-1])+2,im.width),min(int(ys[-1])+2,im.height))
        fr.append((k[1],int(k[2]),b,im.crop(b)))
    order=sorted(range(len(fr)),key=lambda i:-fr[i][3].height); area=sum((f[3].width+4)*(f[3].height+4) for f in fr); S=1024 if area<1024*1000 else 2048; pages=[];pos={}; H=2048
    shelves=[]      # best fitting shelf, so flat pictures fill the gaps
    for i in order:
        im=fr[i][3]; w,h=im.width+4,im.height+4; c=[s for s in shelves if s[3]+w<=S and s[2]>=h]
        if c: s=min(c,key=lambda s:s[2]-h)
        else:
            y=sum(s[2] for s in shelves if s[0]==len(pages)-1) if pages else H
            if y+h>H: pages.append(0); y=0
            s=[len(pages)-1,y,h,0]; shelves.append(s)
        pos[i]=(s[0],s[3],s[1]); s[3]+=w
    img=[]
    for p in range(len(pages)):
        hh=max(pos[i][2]+fr[i][3].height for i in pos if pos[i][0]==p); P=Image.new('RGBA',(S,(hh+3)//4*4))
        for i in pos:
            if pos[i][0]==p: P.paste(fr[i][3],pos[i][1:])
        a=np.array(P).astype(float); rgb,al=a[...,:3],a[...,3:]
        for _ in range(3):
            w=(al>0).astype(float); s=np.zeros_like(rgb);c=np.zeros_like(al)
            for dy,dx in((0,1),(0,-1),(1,0),(-1,0)): s+=np.roll(rgb*w,(dy,dx),(0,1)); c+=np.roll(w,(dy,dx),(0,1))
            fill=(al==0)&(c>0); rgb=np.where(fill,s/np.maximum(c,1),rgb); al=np.where(fill,.01,al)
        Image.fromarray(np.dstack([rgb,np.where(al<1,0,al)]).clip(0,255).astype(np.uint8)).save(f'{out}/{name}_{p}.webp',quality=90,alpha_quality=92,method=5,exact=True); img.append(P.size)
    an={}
    for i,(n,k,b,im) in enumerate(fr): p=pos[i]; an.setdefault(n,[]).append((k,[p[0],p[1],p[2],im.width,im.height,b[0]-AX,b[1]-AY]))
    j=dict(px=pxm,pages=len(pages),anims={n:[v for _,v in sorted(l)] for n,l in an.items()})
    if os.path.exists(d+'/anchors.json'): j['at']=json.load(open(d+'/anchors.json'))
    json.dump(j,open(f'{out}/{name}.json','w'),separators=(',',':')); return name,len(fr),img,sum(os.path.getsize(f'{out}/{name}_{p}.webp') for p in range(len(pages)))//1024
if __name__=='__main__':
    src,out=sys.argv[1:3]; names=[n for n in sys.argv[3:] if n[0]!='-']; px=next((int(n[5:]) for n in sys.argv if n.startswith('--px=')),120); to=next((int(n[5:]) for n in sys.argv if n.startswith('--to=')),px); os.makedirs(out,exist_ok=True)
    with Pool(3) as p:
        for r in p.imap_unordered(one,[(src,out,n,px,to) for n in names]): print(*r,flush=True)
