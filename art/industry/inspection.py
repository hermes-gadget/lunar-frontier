"""Render the miner's operating and breaker elevations using its shipped Blender source.
From the project root, run Blender in background mode on art/industry/digger.blend
with this file as the Python script. The camera faces the tool bank or its rear.
"""
from pathlib import Path
from mathutils import Vector
import bpy

root = Path(__file__).resolve().parents[2]
assert Path(bpy.data.filepath).resolve() == root/"art/industry/digger.blend"
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 18
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 5
scene.render.resolution_x = 1120
scene.render.resolution_y = 1060
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.film_transparent = True
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
scene.world = bpy.data.worlds.new("Instrument studio")
scene.world.color = (0.46, 0.52, 0.58)
for obj in scene.objects:
    if obj.type == "LIGHT":
        obj.hide_render = True

def place(name, data, point):
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = point
    obj.rotation_euler = (Vector((0, 0, 2.23))-obj.location).to_track_quat("-Z", "Y").to_euler()
    return obj

def softbox(name, point, watts, width, tint):
    lamp = bpy.data.lights.new(name, "AREA")
    lamp.shape = "DISK"
    lamp.size = width
    lamp.energy = watts
    lamp.color = tint
    place(name, lamp, point)

softbox("Bay key", (4, 5, 8), 950, 5.4, (1, .91, .77))
softbox("White ceramic return", (-5, 4, 4), 620, 5, (.72, .85, 1))
softbox("Service edge", (-4, -4, 7), 1260, 4, (1, .96, .89))
softbox("Terminal fill", (4, -6, 3), 580, 4.6, (.8, .91, 1))
softbox("Bounce", (0, 2, -2), 120, 5, (.95, .9, .85))
for side, point, width in (("front", (4.9, 12, 5.35), 6.44), ("service", (0, -12, 3.95), 5.75)):
    camera = bpy.data.cameras.new(side)
    camera.type = "ORTHO"
    camera.ortho_scale = width
    scene.camera = place("Inspection "+side, camera, point)
    scene.render.filepath = str(root/"assets/plates"/("digger_"+side+".png"))
    bpy.ops.render.render(write_still=True)
