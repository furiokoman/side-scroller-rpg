"""details.py envdir out.webp : four grey photo textures in one picture (r stone, g wood, b plaster/sandstone, a leaves and grass),
each around 0.5, for foto/world.gdshader"""
import sys,numpy as np
from PIL import Image,ImageFilter
E,out=sys.argv[1]+'/package/asset/',sys.argv[2]; N=1024; L=[]
for f,c in(('rock_05_2k_jpg/rock_05_diff_2k.jpg',1.25),('brown_planks_04_2k_jpg/brown_planks_04_diff_2k.jpg',1.1),('sandstone_cracks_2k_jpg/sandstone_cracks_diff_2k.jpg',1.25),('aerial_grass_rock_2k_jpg/aerial_grass_rock_diff_2k.jpg',1.2)):
    im=Image.open(E+f).convert('L').resize((N,N),Image.LANCZOS); a=np.array(im).astype(float); t=np.tile(a,(3,3)); lo=np.array(Image.fromarray(t.clip(0,255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(120))).astype(float)[N:2*N,N:2*N]
    d=a/np.maximum(lo,1); d=(d-1)/max(d.std(),.01)*.13*c+.5; L.append(d.clip(0.04,1))
Image.fromarray((np.dstack(L)*255).astype(np.uint8)).save(out,quality=88,alpha_quality=88,method=6,exact=True)
