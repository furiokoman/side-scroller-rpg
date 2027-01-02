import sys; from PIL import Image
import glob,os
d,out=sys.argv[1:3]; names=sys.argv[3:]
rows=[]
for n in names:
    fs=sorted(glob.glob(f'{d}/{n}_*.png')); 
    if len(fs)>9: fs=fs[::max(1,round(len(fs)/9))][:9]
    rows.append([Image.open(f) for f in fs])
w=210;h=200; S=Image.new('RGB',(w*9,h*len(rows)),(120,110,100))
for j,r in enumerate(rows):
    for i,im in enumerate(r):
        k=im.width/336; im=im.resize((336,240)); im=im.crop((63,20,273,220)); S.paste(im,(i*w,j*h),im)
S.save(out)
