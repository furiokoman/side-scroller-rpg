"""Small helper pictures: soft glow, smoke puff, shadow, noise, vignette. numpy + pillow."""
import numpy as np, sys
from PIL import Image
O=sys.argv[1]; rg=np.random.default_rng(4)
def fbm(n,o0=2,o1=7,beta=1.0):
    f=np.fft.fftfreq(n)[:,None]**2+np.fft.fftfreq(n)[None]**2; f=np.sqrt(f); f[0,0]=1; a=1/f**(1+beta/2); a[f<o0/n]=0
    x=np.fft.ifft2(np.fft.fft2(rg.standard_normal((n,n)))*a).real; r=np.argsort(np.argsort(x.ravel())).reshape(n,n)/(n*n-1); return r
g=np.linspace(-1,1,256); r=np.hypot(*np.meshgrid(g,g))
sv=lambda rgb,a,f: Image.fromarray(np.dstack([rgb,rgb,rgb,a]).clip(0,255).astype(np.uint8)).save(O+f)
W=np.full((256,256),255.)
sv(W,255*(np.clip(1-r,0,1)**2.4),'/glow.png')
n=fbm(256); sv(215+40*n,255*np.clip((np.clip(1-r,0,1)**1.1)*1.5*(.25+n)-.12,0,1)**1.2,'/puff.png')
sv(W*0,255*np.clip(1-r,0,1)**1.3*.8,'/shade.png')
n=fbm(512,beta=.9); n=(n-.5)*1+.5; Image.fromarray((n*255).astype(np.uint8)).save(O+'/noise.png')
x,y=np.meshgrid(np.linspace(-1,1,320),np.linspace(-1,1,180)); v=np.clip((x**2*.75+y**2*.6)-.35,0,1)**1.3; gr=rg.standard_normal(v.shape)*3
sv(np.zeros_like(v)+8,255*np.clip(v*.95,0,.8)+gr*(v>0),'/vignette.png')
