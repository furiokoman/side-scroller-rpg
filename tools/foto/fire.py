"""fire.py out.webp : a small fluid simulation of a fire, 48 pictures as an 8x6 sheet (colour on black, drawn additively)"""
import sys,numpy as np
from scipy.ndimage import map_coordinates,gaussian_filter
from PIL import Image
W,H=112,160; rng=np.random.default_rng(4); Y,X=np.mgrid[0:H,0:W].astype(float)      # row 0 = ground
u=np.zeros((H,W)); v=np.zeros((H,W)); T=np.zeros((H,W)); kx=np.fft.fftfreq(W)*2*np.pi; ky=np.fft.fftfreq(H*2)*2*np.pi; K=kx[None]**2+ky[:,None]**2; K[0,0]=1
def adv(f,dt,c=0): return map_coordinates(f,[Y-dt*v,X-dt*u],order=1,mode='constant',cval=c)
def project():
    global u,v
    U=np.vstack([u,u[::-1]]); V=np.vstack([v,-v[::-1]]); a,b=np.fft.fft2(U),np.fft.fft2(V); d=(kx[None]*a+ky[:,None]*b)/K; u=np.fft.ifft2(a-kx[None]*d).real[:H]; v=np.fft.ifft2(b-ky[:,None]*d).real[:H]
fr=[]; N=48; F=12; src=[(W*.5+dx,r,rng.random()*9) for dx,r in((-24,4),(-13,8),(1,12),(14,7),(23,4))]
for t in range(110+(N+F)*2):
    m=np.zeros((H,W))
    for (x,r,p) in src: k=.75+.35*np.sin(t*.13+p)+.25*np.sin(t*.37+p*2); m+=np.exp(-((X-x-2*np.sin(t*.09+p))**2/(r*r)+(Y-4)**2/(r*1.6)))*max(k,.1)
    T=np.maximum(T,np.minimum(m*1.25,1.25)); T*=1+.10*gaussian_filter(rng.normal(size=(H,W)),2)
    v+=T*.42; w=np.gradient(v,axis=1)-np.gradient(u,axis=0); gy,gx=np.gradient(np.abs(w)); l=np.hypot(gx,gy)+1e-5; u+=.32*gy/l*w; v-=.32*gx/l*w
    project(); u=adv(u,1)*.985; v=adv(v,1)*.985; T=adv(T,1); T=np.maximum(0,T*.985-.0062-.004*T)
    if t>=110 and t%2==0: fr.append(T.copy())
L=[fr[i] if i>=F else fr[i]*(i/F)+fr[N+i]*(1-i/F) for i in range(N)]     # the end flows into the beginning
sheet=np.zeros((6*H,8*W,3))
for i,q in enumerate(L):
    q=map_coordinates(q,[Y,X],order=1); e=np.clip(q,0,1.2)*np.clip((H-Y)/35,0,1)*np.clip((Y+1+2*np.sin(X*.5)+2*np.sin(X*.23))/7,0,1)*np.clip(np.minimum(X,W-1-X)/8,0,1)
    c=np.dstack([np.clip(e*2.3,0,1)**1.25,np.clip(e*1.35-.10,0,1)**1.7,np.clip(e*1.0-.42,0,1)**2.0*.9]); r,k=divmod(i,8); sheet[r*H:(r+1)*H,k*W:(k+1)*W]=c[::-1]
Image.fromarray((sheet*255).astype(np.uint8)).save(sys.argv[1],quality=92); print(sheet.shape,sheet.max())
