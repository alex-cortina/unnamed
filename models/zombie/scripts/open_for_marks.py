# Opens the zombie in Blender for the user to mark what to remove.
# blender --python open_for_marks.py
# Imports zombie-noflowers.glb, saves it as zombie-marks.blend (so Ctrl+S keeps the
# marks), shows the painted texture, and sets the Annotate tool (D + drag) to draw
# on the model's surface, so each mark sits on the spot it points at.
import bpy, os

HERE = os.path.dirname(os.path.abspath(__file__))
GLB = os.path.join(HERE, "..", "zombie-noflowers.glb")
BLEND = os.path.join(HERE, "..", "zombie-marks.blend")

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=GLB)
bpy.context.scene.tool_settings.annotation_stroke_placement_view3d = 'SURFACE'
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(BLEND))


def setup_view():
    for win in bpy.context.window_manager.windows:
        for area in win.screen.areas:
            if area.type != 'VIEW_3D':
                continue
            space = area.spaces.active
            space.shading.type = 'MATERIAL'
            space.overlay.show_floor = True
            region = next(r for r in area.regions if r.type == 'WINDOW')
            with bpy.context.temp_override(window=win, area=area, region=region):
                bpy.ops.object.select_all(action='SELECT')
                bpy.ops.view3d.view_axis(type='FRONT')
                bpy.ops.view3d.view_selected()
                bpy.ops.object.select_all(action='DESELECT')
                bpy.ops.wm.tool_set_by_id(name="builtin.annotate")
    return None


bpy.app.timers.register(setup_view, first_interval=0.5)
