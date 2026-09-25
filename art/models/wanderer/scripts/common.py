import bpy, math, os
import numpy as np
from mathutils import Vector
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "meshy-rigged")
SCR = HERE  # base.blend (from convert.py) and debug output go here

def import_glb(name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, name))
    return [o for o in bpy.data.objects if o not in before]

def load_base(name="wanderer-walking.glb"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = import_glb(name)
    for o in list(objs):
        if o.name.startswith("Icosphere"):
            me = o.data; bpy.data.objects.remove(o); bpy.data.meshes.remove(me)
    arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
    mesh = [o for o in bpy.data.objects if o.type == 'MESH'][0]
    ad = arm.animation_data
    main = None
    for t in list(ad.nla_tracks):
        ad.nla_tracks.remove(t)
    for a in list(bpy.data.actions):
        if a.frame_range[1] - a.frame_range[0] <= 2.0:
            bpy.data.actions.remove(a)
        else:
            main = a
    ad.action = main
    return arm, mesh

def setup_render(res=1024, engine='BLENDER_WORKBENCH'):
    sc = bpy.context.scene
    sc.render.engine = engine
    sc.render.resolution_x = res; sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = False
    sh = sc.display.shading
    sh.light = 'STUDIO'
    sh.color_type = 'TEXTURE'
    sh.show_specular_highlight = False
    sc.display_settings.display_device = 'sRGB'
    sc.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new("W") if not sc.world else sc.world
    sc.world = w
    w.color = (0.45, 0.5, 0.58)
    sh.background_type = 'WORLD' if hasattr(sh, 'background_type') else None
    cam = bpy.data.cameras.new("cam"); cam.type = 'ORTHO'; cam.ortho_scale = 2.05
    co = bpy.data.objects.new("cam", cam); sc.collection.objects.link(co); sc.camera = co
    return co

VIEWS = {
    'front': ((0, -6, 0.97), (math.radians(90), 0, 0)),
    'side':  ((6, 0, 0.97), (math.radians(90), 0, math.radians(90))),
    'back':  ((0, 6, 0.97), (math.radians(90), 0, math.radians(180))),
    'back3q': ((4.2, 4.2, 0.97), (math.radians(90), 0, math.radians(135))),
    'front3q': ((4.2, -4.2, 0.97), (math.radians(90), 0, math.radians(45))),
}

def render(cam, view, frame, path, ortho=2.05, center=None):
    sc = bpy.context.scene
    sc.frame_set(frame)
    loc, rot = VIEWS[view]
    cam.data.ortho_scale = ortho
    l = Vector(loc)
    if center is not None:
        l.z = center[2]
        if view in ('front', 'back'): l.x = center[0]
        elif view == 'side': l.y = center[1]
    cam.location = l; cam.rotation_euler = rot
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)

def load_img(path):
    im = bpy.data.images.load(path)
    w, h = im.size
    a = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
    bpy.data.images.remove(im)
    return a  # bottom-up rows

def save_img(a, path):
    h, w = a.shape[:2]
    im = bpy.data.images.new("sheet", w, h, alpha=True)
    im.pixels.foreach_set(a.astype(np.float32).ravel())
    im.filepath_raw = path; im.file_format = 'PNG'; im.save()
    bpy.data.images.remove(im)

def downscale(a, f):
    h, w = a.shape[:2]
    return a[:h//f*f, :w//f*f].reshape(h//f, f, w//f, f, 4).mean(axis=(1, 3))

def sheet(rows, path, scale=2):
    # rows: list of lists of image paths (top row first)
    imgs = [[downscale(load_img(p), scale) for p in r] for r in rows]
    h, w = imgs[0][0].shape[:2]
    out = np.ones((h*len(rows), w*max(len(r) for r in rows), 4), np.float32)
    for ri, r in enumerate(imgs):
        y0 = (len(rows)-1-ri)*h
        for ci, im in enumerate(r):
            out[y0:y0+h, ci*w:(ci+1)*w] = im
            out[y0:y0+h, ci*w:ci*w+2, :3] = 0
        out[y0:y0+2, :, :3] = 0
    save_img(out, path)
