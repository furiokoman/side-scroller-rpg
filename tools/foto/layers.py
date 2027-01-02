"""layers.py landdir sky.npy outdir : grades the rendered strips, adds haze with distance, writes webp + layers.gd"""
import sys,glob,os,numpy as np
from PIL import Image,ImageFilter
L,sky,out=sys.argv[1:4]; U=49.
def hexc(r,g,b): return np.array([r,g,b],float)/255
HAZE=hexc(150,104,88)
def grade(p,name,haze,low,gain=1.,zt=0,pxm=1,sat=1.):
    im=np.array(Image.open(p).convert('RGBA')).astype(float)/255; c,a=im[...,:3],im[...,3:]
    l=c.mean(2,keepdims=True); c=(l+(c-l)*sat)*gain
    h=zt-np.arange(im.shape[0])[:,None,None]/pxm              # height above the ground in metres
    k=np.clip(haze+low*np.exp(-np.maximum(h,0)/3.5),0,1) if haze or low else 0
    c=c*(1-k)+HAZE*k
    Image.fromarray((np.dstack([c,a]).clip(0,1)*255).round().astype(np.uint8)).save(f'{out}/{name}.webp',quality=90,alpha_quality=92,method=6); return f'{name}.webp'
os.makedirs(out,exist_ok=True)
n=lambda k:sorted(glob.glob(f'{L}/{k}_*.png'))
main=[grade(f,f'main_{i}',0,0,.98) for i,f in enumerate(n('main'))]
mid=[grade(f,f'mid_{i}',.20,.35,.95,11,80,.85) for i,f in enumerate(n('mid'))]
far=[grade(f,f'far_{i}',.52,.34,.9,26,30,.8) for i,f in enumerate(n('far'))]
# sky: part of the photo without houses, darker, with smoke towards the ground
s=np.load(sky).astype(float)[196:516,1005:1760]; s=1-np.exp(-s*.62); s=s**(1/2.2)
l=s.mean(2,keepdims=True); s=(l+(s-l)*.82)*np.array([1.0,.90,.86]); y=np.linspace(0,1,s.shape[0])[:,None,None]
s=s*(.60+.40*y); k=np.clip((y-.62)/.38,0,1)**1.5*.72; s=s*(1-k)+HAZE*1.12*k
im=Image.fromarray((s.clip(0,1)*255).astype(np.uint8)).resize((1510,640),Image.LANCZOS); g=np.array(im).astype(float)+np.random.default_rng(1).normal(0,1.6,(640,1510,1)); Image.fromarray(g.clip(0,255).astype(np.uint8)).save(f'{out}/sky.webp',quality=92)
ms=.49; ds=.40; fs=.40
def lay(files,speed,scale,x,y,z): return f'\t{{"files": {files}, "speed": {speed}, "scale": {scale}, "x": {x:.1f}, "y": {y:.1f}, "z": {z}}},\n'.replace("'",'"')
t='extends RefCounted\n## Written by tools/foto/layers.py: the pictures of the landscape, far to near.\nconst LAYERS := [\n'
t+=lay(['sky.webp'],.04,.82,-590,-90-640*.82+120,-100)
t+=lay(far,.14,fs,-620,-62-26*30*fs,-90)
t+=lay(mid,.33,ds,-620,-52-11*80*ds,-80)
t+=lay(main,1.0,ms,-4*U,-8.6*100*ms,-50)
t+=']\n## Ledges one can stand on: x, y, width.\nconst LEDGES := [[900.0, -120.0, 230.0], [1480.0, -150.0, 320.0], [2350.0, -130.0, 270.0]]\n## Where it burns: x, y, width of the flames.\nconst FIRES := ['+', '.join(f'[{x*U:.0f}.0, -{d:.0f}.0, {w}.0]' for x,d,w in [(9.9,20,58),(20.5,26,50),(31.4,18,64),(40.2,22,46),(57.5,24,60),(67.0,20,54)])+']\n'
open(f'{out}/layers.gd','w').write(t)
