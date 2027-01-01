import os
import bpy,math,numpy as np,os
TEX=os.environ.get('FOTO_WORK','/tmp/foto')+'/ara/package/assets/textures/'
def reset(samples=32,x=1600,y=900):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
    sc.render.engine='CYCLES'; sc.cycles.samples=samples; sc.cycles.use_denoising=True; sc.render.resolution_x=x; sc.render.resolution_y=y
    sc.view_settings.view_transform='AgX'; w=bpy.data.worlds.new('w'); sc.world=w; return sc
def Q(P): return np.c_[P[:,0],-P[:,2],P[:,1]]
def mesh(name,P,faces,uv=None,mat=None,smooth=True):
    me=bpy.data.meshes.new(name); me.from_pydata(Q(P).tolist(),[],faces); o=bpy.data.objects.new(name,me); bpy.context.scene.collection.objects.link(o)
    if uv is not None:
        l=me.uv_layers.new(name='uv'); l.data.foreach_set('uv',np.asarray(uv,np.float32).ravel())
    if mat: me.materials.append(mat)
    me.polygons.foreach_set('use_smooth',[smooth]*len(me.polygons)); return o
def setP(o,P): o.data.vertices.foreach_set('co',Q(P).astype(np.float32).ravel()); o.data.update()
def texmat(name,f,alpha=False,rough=.6,tint=None,nrm=None,sss=0):
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree; b=n.nodes['Principled BSDF']; t=n.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(TEX+f)
    out=t.outputs[0]
    if tint:
        mx=n.nodes.new('ShaderNodeMix'); mx.data_type='RGBA'; mx.blend_type='MULTIPLY'; mx.inputs[0].default_value=1; n.links.new(out,mx.inputs[6]); mx.inputs[7].default_value=(*tint,1); out=mx.outputs[2]
    n.links.new(out,b.inputs['Base Color']); b.inputs['Roughness'].default_value=rough
    if alpha: n.links.new(t.outputs[1],b.inputs['Alpha'])
    if nrm:
        ti=n.nodes.new('ShaderNodeTexImage'); ti.image=bpy.data.images.load(TEX+nrm); ti.image.colorspace_settings.name='Non-Color'; nm=n.nodes.new('ShaderNodeNormalMap'); n.links.new(ti.outputs[0],nm.inputs[1]); n.links.new(nm.outputs[0],b.inputs['Normal'])
    if sss: b.inputs['Subsurface Weight'].default_value=sss; b.inputs['Subsurface Radius'].default_value=(1,.3,.15); b.inputs['Subsurface Scale'].default_value=.008
    return m
def pfaces(p):
    out=[];uv=[];k=0
    for n in p['sizes'].tolist(): out.append(p['F'][k:k+n].tolist()); uv+=p['UV'][p['FU'][k:k+n]].tolist(); k+=n
    return out,uv
def sun(e,rot,angle=.02,col=(1,1,1)):
    l=bpy.data.lights.new('s','SUN'); l.energy=e; l.angle=angle; l.color=col; o=bpy.data.objects.new('s',l); o.rotation_euler=rot; bpy.context.scene.collection.objects.link(o); return o
def ortho(scale,loc,rot):
    c=bpy.data.cameras.new('c'); o=bpy.data.objects.new('c',c); bpy.context.scene.collection.objects.link(o); bpy.context.scene.camera=o; c.type='ORTHO'; c.ortho_scale=scale; o.location=loc; o.rotation_euler=rot; return o
def render(p): bpy.context.scene.render.filepath=p; bpy.ops.render.render(write_still=True)
