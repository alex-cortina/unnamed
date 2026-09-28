"""Local Blender material touch-up of the dark olive mark on the east wall.

The original cell-wall material is kept. Only the east wall gets the corrected
4K colour image; mesh coordinates, UVs and normal/roughness maps are unchanged.
"""
from pathlib import Path
import json
import struct
import bpy
import numpy as np

ART = Path(__file__).resolve().parent
ROOT = ART.parents[2]
OUT = Path(r'C:\Users\User1\.codex\visualizations\2026\09\28\01a0e6eb-5c17-7343-ae36-a76c6d97691b')
PAINT = ART / 'front-wall-east-stone-touchup.png'


def smoothstep(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def touch_up_material(wall):
    material = wall.data.materials[0].copy()
    material.name = 'East wall - local stone touch-up'
    wall.data.materials[0] = material
    principled = next(n for n in material.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    node = principled.inputs['Base Color'].links[0].from_node
    original = node.image
    if original.name.startswith('EastWallStoneTouchup'):
        raise RuntimeError('Touch-up must start from the unchanged source material')
    width, height = original.size
    data = np.empty(width*height*4, dtype=np.float32)
    original.pixels.foreach_get(data)
    data = data.reshape(height, width, 4)
    mask = np.zeros((height, width), dtype=np.float32)
    mesh = wall.data
    mesh.calc_loop_triangles()
    uv = mesh.uv_layers.active.data
    # A soft brush confined to the short riser; no whole-wall colour adjustment.
    for tri in mesh.loop_triangles:
        pos = np.array([mesh.vertices[i].co[:] for i in tri.vertices])
        if (pos[:,0].max() < -3.80 or pos[:,0].min() > -3.41 or
                pos[:,2].max() < 1.72 or pos[:,2].min() > 2.24):
            continue
        tex = np.array([uv[i].uv[:] for i in tri.loops])*[width,height]-.5
        x0,y0 = np.maximum(0,np.floor(tex.min(axis=0)).astype(int))
        x1,y1 = np.minimum([width-1,height-1],np.ceil(tex.max(axis=0)).astype(int))
        if x1<x0 or y1<y0: continue
        xx,yy = np.meshgrid(np.arange(x0,x1+1), np.arange(y0,y1+1))
        a,b,c = tex
        den = (b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(den)<1e-8: continue
        u = ((b[1]-c[1])*(xx-c[0])+(c[0]-b[0])*(yy-c[1]))/den
        v = ((c[1]-a[1])*(xx-c[0])+(a[0]-c[0])*(yy-c[1]))/den
        w = 1-u-v
        inside = (u>=-.015)&(v>=-.015)&(w>=-.015)
        xyz = u[...,None]*pos[0]+v[...,None]*pos[1]+w[...,None]*pos[2]
        weight = (smoothstep(-3.80,-3.72,xyz[...,0])*(1-smoothstep(-3.51,-3.41,xyz[...,0]))*
                  smoothstep(1.72,1.81,xyz[...,2])*(1-smoothstep(2.14,2.24,xyz[...,2]))*
                  smoothstep(-.45,-.32,xyz[...,1])*(1-smoothstep(.41,.49,xyz[...,1])))
        region=mask[y0:y1+1,x0:x1+1]
        np.maximum(region,weight*inside,out=region)
    # Match the grey-tan colour of the adjoining large stone, retaining its
    # brightness variations and the deeper crevices within the painted patch.
    donor=[]
    for tri in mesh.loop_triangles:
        co=tri.center
        if -4.08<co.x<-3.87 and .29<co.y<.48 and 1.91<co.z<2.23:
            for i in tri.loops:
                tx,ty=uv[i].uv
                donor.append(data[min(height-1,int(ty*height)),min(width-1,int(tx*width)),:3])
    donor=np.array(donor)
    if len(donor)<10: raise RuntimeError('Not enough neighbouring stone samples')
    lum=donor @ np.array([.2126,.7152,.0722])
    target=np.median(donor[(lum>=np.quantile(lum,.40))&(lum<=np.quantile(lum,.80))],axis=0)
    rgb=data[...,:3]
    luminance=rgb @ np.array([.2126,.7152,.0722])
    target_lum=float(target @ np.array([.2126,.7152,.0722]))
    # Dark green-brown pigment gets the correction; pale stone edges stay put.
    olive=(rgb[...,1]-rgb[...,2])/np.maximum(luminance,.01)
    color_weight=(1-smoothstep(target_lum*.85,target_lum*.99,luminance))*smoothstep(.20,.32,olive)
    weight=mask*color_weight*.85
    core=luminance[(mask>.7)&(color_weight>.65)]
    if len(core)<30: raise RuntimeError('Could not isolate the dark mark')
    median=float(np.median(core))
    detail=np.clip(1+(luminance/max(median,.01)-1)*.5,.35,1.0)
    painted=target[None,None,:]*detail[...,None]
    corrected=data.copy()
    corrected[...,:3]=rgb*(1-weight[...,None])+painted*weight[...,None]
    image=original.copy();image.name='EastWallStoneTouchup'
    image.pixels.foreach_set(corrected.ravel());image.update()
    image.filepath_raw=str(PAINT);image.file_format='PNG';image.save()
    # Loading the saved paint before packing avoids reusing the copied source's
    # old packed JPEG in the .blend file.
    painted_image=bpy.data.images.load(str(PAINT),check_existing=False)
    painted_image.name='EastWallStoneTouchupPainted';painted_image.pack()
    node.image=painted_image
    report={'image':str(PAINT),'size':[width,height],
            'changed_pixels':int(np.sum(np.max(abs(corrected-data),axis=2)>1/255)),
            'brush_pixels':int(np.sum(mask>0)),'target_rgb':target.tolist(),
            'dark_mark_median':median,'target_luminance':target_lum,
            'outside_brush_max_change':float(np.max(abs(corrected[mask==0]-data[mask==0])))}
    (OUT/'east-wall-stone-touchup.json').write_text(json.dumps(report,indent=2))
    print('STONE_TOUCHUP',json.dumps(report))
    return painted_image


def replace_glb_colour(path, png):
    """Replace just the embedded colour image; keep all geometry bytes intact."""
    data=path.read_bytes()
    json_length=struct.unpack_from('<I',data,12)[0]
    gltf=json.loads(data[20:20+json_length])
    bin_start=20+json_length
    bin_length=struct.unpack_from('<I',data,bin_start)[0]
    binary=data[bin_start+8:bin_start+8+bin_length]
    texture=gltf['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']
    image=gltf['images'][gltf['textures'][texture]['source']]
    view=gltf['bufferViews'][image['bufferView']]
    start=view.get('byteOffset',0);old_end=start+view['byteLength']
    end=(old_end+3)//4*4
    replacement=png+b'\0'*((-len(png))%4)
    delta=len(replacement)-(end-start)
    binary=binary[:start]+replacement+binary[end:]
    for item in gltf['bufferViews']:
        if item is not view and item.get('byteOffset',0)>=end:
            item['byteOffset']+=delta
    view['byteLength']=len(png)
    image['mimeType']='image/png';image['name']='EastWallStoneTouchup'
    gltf['buffers'][0]['byteLength']=len(binary)
    encoded=json.dumps(gltf,separators=(',',':')).encode()
    encoded+=b' '*((-len(encoded))%4)
    result=(struct.pack('<III',0x46546c67,2,28+len(encoded)+len(binary))+
            struct.pack('<II',len(encoded),0x4e4f534a)+encoded+
            struct.pack('<II',len(binary),0x004e4942)+binary)
    path.write_bytes(result)


if __name__=='__main__':
    import shutil
    blend=ART/'reused-front-walls.blend'
    backup=OUT/'wall-patch-originals';backup.mkdir(exist_ok=True)
    paths=[blend,ART/'front_wall_east_reused-master.glb',ROOT/'game/assets/props/prison/front_wall_east_reused.glb']
    for path in paths:
        if not (backup/path.name).exists(): shutil.copy2(path,backup/path.name)
    bpy.ops.wm.open_mainfile(filepath=str(backup/blend.name))
    wall=bpy.data.objects['front_wall_east_reused']
    touch_up_material(wall)
    bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    png=PAINT.read_bytes()
    for path in paths[1:]:
        shutil.copy2(backup/path.name,path)
        replace_glb_colour(path,png)
