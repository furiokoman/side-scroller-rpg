"""skies.py sky.npy moonphoto outdir : the sky of every region. The clouds are the ones of the photo (the_sky_is_on_fire), the colours
those of the region; plus a moon of stone (rock photo on a ball)."""
import sys,numpy as np
from PIL import Image,ImageFilter
from scipy.ndimage import gaussian_filter
src,rock,O=sys.argv[1:4]; s=np.load(src).astype(float)[196:516,1005:1760]; l=s.mean(2); l=l/gaussian_filter(l,60); W,H=1400,640
L=np.array(Image.fromarray(l.astype(np.float32)).resize((W,H),Image.LANCZOS)); g=np.random.default_rng(3)
def cloud(seed,sx,sy):      # soft fog banks
    r=np.random.default_rng(seed); o=0
    for k in range(5): a=r.normal(size=(max(2,int(sy*2**k)),max(2,int(sx*2**k)))).astype(np.float32); o=o+np.array(Image.fromarray(a).resize((W,H),Image.BICUBIC))*.55**k
    return (o-o.min())/(o.max()-o.min())
SKY=dict(roofs=[(.07,.055,.14),(.24,.12,.22),(.62,.27,.22),(.95,.52,.28)],masts=[(.03,.06,.11),(.08,.16,.24),(.20,.35,.43),(.42,.58,.63)],towers=[(.30,.33,.46),(.66,.50,.44),(.95,.70,.44),(1.,.86,.60)],pines=[(.16,.27,.22),(.30,.46,.34),(.52,.66,.44),(.76,.82,.58)],ruins=[(.03,.015,.07),(.11,.04,.20),(.27,.10,.38),(.46,.20,.54)],day=[(.24,.46,.74),(.48,.70,.86),(.82,.87,.84),(.98,.92,.78)])
for n,c in SKY.items():
    y=np.linspace(0,1,H); G=np.stack([np.interp(y,[0,.42,.75,1],[q[i] for q in c]) for i in range(3)],1)[:,None,:]; k={'pines':.35,'day':.5,'ruins':.55}.get(n,.8); D=(1+(np.clip(L,.35,2.1)-1)*k)[...,None]; im=G*D
    f=cloud(len(n)*7,5,3)[...,None]; im=im*(.82+.36*f)
    if n=='ruins': a=np.clip(cloud(5,4,3)-.45,0,1)[...,None]*1.5; im=im+a*np.array([.34,.10,.52])+np.clip(cloud(8,5,4)-.55,0,1)[...,None]*np.array([.1,.25,.6])
    if n in('ruins','masts','roofs'):
        for _ in range(260 if n=='ruins' else 120): x,yy,b=g.integers(2,W-2),int(g.random()**1.6*H*.6),g.random()**3; im[yy,x]+=b*.8; im[yy,x+1]+=b*.3; im[yy+1,x]+=b*.3
    im=im+g.normal(0,.006,(H,W,1)); Image.fromarray((im.clip(0,1)*255).astype(np.uint8)).save(f'{O}/{n}_sky.webp',quality=86,method=6)
R=128; t=np.array(Image.open(rock).convert('L').resize((1024,1024)).filter(ImageFilter.GaussianBlur(2))).astype(float); Y,X=np.mgrid[-1:1:2*R*1j,-1:1:2*R*1j]; q=X*X+Y*Y; z=np.sqrt(np.clip(1-q,0,1)); u=(np.arctan2(X,z+.001)/3.14*500+500).astype(int)%1024; v=(np.arcsin(np.clip(Y,-1,1))/3.14*500+500).astype(int)%1024; m=t[v,u]; m=(m-m.mean())/m.std()
crater=cloud(4,3,3)[:2*R,:2*R]; c=np.clip(.80+.07*m-.34*(crater>.52)*np.clip((crater-.52)*6,0,1),.2,1)*(.55+.45*np.clip(z*.8+.3-X*.25,0,1)); al=np.clip((1-np.sqrt(q))*R/1.5,0,1)
Image.fromarray((np.dstack([c,c*.985,c*.95,al]).clip(0,1)*255).astype(np.uint8)).save(f'{O}/moon.webp',quality=90,method=6)
