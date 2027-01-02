"""Anime look: Cycles only delivers flat passes (colour, one hard light, normal, depth, part number), the picture itself is
put together here: two tones with a soft edge, warm light from behind, ink lines. Everything at double size, then halved."""
import bpy,numpy as np,os,math,tempfile
from PIL import Image
SS=2
KEY=(math.radians(50),0,math.radians(42)); BACK=np.array([-.55,.62,.56]); KEYC=np.array([1.0,.965,.90]); SHC=np.array([.50,.45,.60]); RIM=np.array([1.0,.62,.34])
def setup(sc,w,h):
    import bl
    r=sc.render; r.resolution_x=w*SS; r.resolution_y=h*SS; r.film_transparent=True; r.use_persistent_data=True; r.filter_size=.8
    sc.cycles.samples=5; sc.cycles.use_denoising=False; sc.cycles.max_bounces=3; sc.cycles.diffuse_bounces=0; sc.cycles.glossy_bounces=0; sc.cycles.transparent_max_bounces=6; sc.cycles.use_adaptive_sampling=False; sc.cycles.pixel_filter_type='BOX'
    sc.view_settings.view_transform='Raw'
    w_=sc.world; w_.use_nodes=True; w_.node_tree.nodes['Background'].inputs[1].default_value=0
    l=bl.sun(math.pi,KEY,0); v=sc.view_layers[0]
    for p in('use_pass_diffuse_color','use_pass_diffuse_direct','use_pass_normal','use_pass_z','use_pass_object_index','use_pass_emit'): setattr(v,p,True)
    i=r.image_settings; i.media_type='MULTI_LAYER_IMAGE' if hasattr(i,'media_type') else None; i.file_format='OPEN_EXR_MULTILAYER'; i.color_depth='16'; i.exr_codec='ZIPS'
def flatten():
    """materials: no metal, no glitter, only colour; every object gets a number"""
    for m in bpy.data.materials:
        if not m.use_nodes: continue
        for n in m.node_tree.nodes:
            if n.type=='BSDF_PRINCIPLED':
                for k,v in(('Metallic',0),('Sheen Weight',0),('Subsurface Weight',0),('Specular IOR Level',0),('Roughness',1)):
                    if k in n.inputs:
                        for l in list(n.inputs[k].links): m.node_tree.links.remove(l)
                        n.inputs[k].default_value=v
                for l in list(n.inputs['Normal'].links): m.node_tree.links.remove(l)
    for i,o in enumerate(o for o in bpy.context.scene.objects if o.type=='MESH'):
        if not o.pass_index: o.pass_index=(i+1)*3
def sm(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def blur(a,n=1):
    for _ in range(n):
        for ax in(0,1): a=(np.roll(a,1,ax)+2*a+np.roll(a,-1,ax))/4
    return a
def dil(a,n):
    for _ in range(n): a=np.maximum.reduce([a,np.roll(a,1,0),np.roll(a,-1,0),np.roll(a,1,1),np.roll(a,-1,1)])
    return a
def clean(m,least=40):
    from scipy import ndimage as nd
    l,n=nd.label(m,np.ones((3,3))); 
    if n<2: return m
    s=np.bincount(l.ravel()); return m&(s[l]>least)
def compose(f,line=1.0,shine=(),glow=()):
    import OpenEXR
    with OpenEXR.File(f) as x: ch={k:v.pixels for p in x.parts for k,v in p.channels.items()}
    def g(n):
        for k,v in ch.items():
            if k.endswith('.'+n) or k==n: return np.asarray(v,np.float32)
        q=[k for k in ch if n.split('.')[0] in k]
        if q: 
            a=np.asarray(ch[q[0]],np.float32); return a
        raise KeyError(n+' '+str(list(ch)))
    def rgb(n):
        try: a=g(n); 
        except KeyError: a=None
        if a is not None and a.ndim==3: return a[...,:3]
        return np.dstack([g(n+'.'+c) for c in('XYZ' if n=='Normal' else 'RGB')])
    col=rgb('Diffuse Color'); li=rgb('Diffuse Direct').mean(2); N=rgb('Normal'); Z=g('Depth'); em=rgb('Emission')
    Z=Z if Z.ndim==2 else Z[...,0]; ID=g('Object Index'); ID=ID if ID.ndim==2 else ID[...,0]
    try: A=g('Combined.A')
    except KeyError: A=g('Combined')[...,3]
    A=A if A.ndim==2 else A[...,3]; m=A>.35; m=clean(m); a=np.maximum(A,1e-3)[...,None]
    col=np.clip(col/a,0,1); li=li/a[...,0]; N=N/np.maximum(np.linalg.norm(N,axis=2,keepdims=True),1e-6); emi=em.max(2)>.01
    # calmer textures: half of the detail stays
    wt=blur(m.astype(np.float32),3)[...,None]; soft=np.dstack([blur(col[...,i]*m,3) for i in range(3)])/np.maximum(wt,1e-3); col=soft*.55+col*.45
    l=blur(li,1); k=sm(.30,.42,l); k2=sm(.78,.98,l)
    sh=col**1.12*SHC*1.06; lit=col*KEYC*1.28; c=sh*(1-k[...,None])+lit*k[...,None]; c*=(1+.16*k2)[...,None]; c*=(.86+.20*np.clip(l,0,1))[...,None]
    # light of the burning world from behind
    back=BACK/np.linalg.norm(BACK); nb=N@back; fr=np.clip(1-np.abs(-N[...,1]*math.cos(math.radians(8))+N[...,2]*math.sin(math.radians(8))),0,1)
    r=sm(.35,.5,nb)*sm(.45,.62,fr); c=c+(np.maximum(col,.06)**.6)*RIM*(r*.85)[...,None]
    if len(shine):
        H=np.array([.15,-.62,.77]); H/=np.linalg.norm(H); s=sm(.86,.91,N@H)*np.isin(np.round(ID),list(shine)); c=c+s[...,None]*(.10+col*1.3)
    c=np.where(emi[...,None],em/a,c)
    # ink: silhouettes inside the figure, seams between parts, sharp folds
    z=np.where(m,Z,1e3); e=np.zeros_like(z); cre=np.zeros_like(z); idn=np.round(ID); 
    for ax in(0,1):
        z2=np.roll(z,-1,ax); z0=np.roll(z,1,ax); dd=np.abs(z2-2*z+z0); e=np.maximum(e,sm(.022,.045,dd)*m*(z2<50)*(z0<50))
        s=(np.roll(idn,-1,ax)!=idn)&m&np.roll(m,-1,ax); e=np.maximum(e,s*.75); d=(N*np.roll(N,-2,ax)).sum(2); cre=np.maximum(cre,sm(.72,.45,d) if False else np.clip((.62-d)/.4,0,1)*m)
    e=np.maximum(blur(dil(e,1),1),cre*.55)*np.where(dil(emi.astype(np.float32),2)>0,.25,1)
    ink=np.clip(col*.16+np.array([.006,.004,.010]),0,1); e=np.clip(e*1.25*line,0,1)[...,None]; c=c*(1-e)+ink*e
    out=dil(m.astype(np.float32),int(round(2.2*line)))      # outer contour
    am=m[...,None].astype(np.float32); edge=np.dstack([blur(np.where(m,ink[...,i],0),2) for i in range(3)])/np.maximum(blur(m.astype(np.float32),2)[...,None],.05); c=np.where(m[...,None],c,np.clip(edge,0,.05))
    al=np.where(m,1.,out*.95)
    for q in(0,1,2,-1,-2,-3): al[q]*=m[q]; al[:,q]*=m[:,q]
    c=np.clip(c,0,1); h,w=al.shape; pr=(c*al[...,None]).reshape(h//SS,SS,w//SS,SS,3).mean((1,3)); al=al.reshape(h//SS,SS,w//SS,SS).mean((1,3)); c=pr/np.maximum(al,1e-4)[...,None]
    c=np.where(c<=.0031308,12.92*c,1.055*np.maximum(c,1e-9)**(1/2.4)-.055)
    return Image.fromarray((np.dstack([c,al]).clip(0,1)*255).round().astype(np.uint8))
def render(out,**k):
    t=os.path.join(tempfile.gettempdir(),f'toon_{os.getpid()}.exr'); bpy.context.scene.render.filepath=t; bpy.ops.render.render(write_still=True); compose(t,**k).save(out)
