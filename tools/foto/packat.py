"""packat.py dir name outdir : crops all frames, packs them into 2048 wide webp atlases, writes name.gd"""
import sys,glob,os,re,numpy as np
from PIL import Image
d,name,out=sys.argv[1:4]; PXM=160; AX,AY=336,480-round(.42*160)
fr=[]
for f in sorted(glob.glob(d+'/*.png')):
    im=Image.open(f).convert('RGBA'); a=np.array(im); m=a[...,3]>6; ys=np.where(m.any(1))[0]; xs=np.where(m.any(0))[0]
    b=(max(xs[0]-1,0),max(ys[0]-1,0),min(xs[-1]+2,im.width),min(ys[-1]+2,im.height)); k=re.match(r'(.+)_(\d+)\.png',os.path.basename(f)); fr.append((k[1],int(k[2]),b,im.crop(b)))
order=sorted(range(len(fr)),key=lambda i:-fr[i][3].height); S=2048; pages=[]; pos={}
x=y=h=0; pages.append(Image.new('RGBA',(S,S)))
for i in order:
    im=fr[i][3]
    if x+im.width+4>S: x=0;y+=h+4;h=0
    if y+im.height+4>S: pages.append(Image.new('RGBA',(S,S))); x=y=h=0
    pages[-1].paste(im,(x,y)); pos[i]=(len(pages)-1,x,y); x+=im.width+4; h=max(h,im.height)
last=pages[-1]; bb=last.getbbox(); pages[-1]=last.crop((0,0,S,(bb[3]+7)//4*4))
os.makedirs(out,exist_ok=True)
for i,p in enumerate(pages):
    # bleed colour into the transparent border so filtered edges do not go dark
    a=np.array(p).astype(float); rgb,al=a[...,:3],a[...,3:]
    for _ in range(3):
        w=(al>0).astype(float); s=np.zeros_like(rgb);c=np.zeros_like(al)
        for dy,dx in((0,1),(0,-1),(1,0),(-1,0)): s+=np.roll(rgb*w,(dy,dx),(0,1)); c+=np.roll(w,(dy,dx),(0,1))
        fill=(al==0)&(c>0); rgb=np.where(fill,s/np.maximum(c,1),rgb); al=np.where(fill,.01,al)
    Image.fromarray(np.dstack([rgb,np.where(al<1,0,al)]).clip(0,255).astype(np.uint8)).save(f'{out}/{name}_{i}.webp',quality=92,alpha_quality=95,method=6,exact=True)
an={}
for i,(n,k,b,im) in enumerate(fr): p=pos[i]; an.setdefault(n,[]).append((k,[p[0],p[1],p[2],im.width,im.height,int(b[0]-AX),int(b[1]-AY)]))
with open(f'{out}/{name}_frames.gd','w') as f:
    f.write(f'extends RefCounted\n## Written by tools/foto/packat.py. Per picture: page, x, y, width, height, offset from the feet.\nconst PX_PER_M := {PXM}.0\nconst PAGES := {len(pages)}\nconst ANIMS := {{\n')
    for n,l in an.items(): f.write(f'\t"{n}": {[v for _,v in sorted(l)]},\n')
    f.write('}\n')
print(name,len(fr),[p.size for p in pages])
