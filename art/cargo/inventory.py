"""Light the shipping models as an orthographic transparent inventory sheet.
blender -b --factory-startup --threads 2 --python-exit-code 1 -P art/cargo/inventory.py
"""
from pathlib import Path
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
ITEMS = [
    "industry/ore", "industry/cassette", "industry/ice", "metals/silica", "metals/ilmenite",
    "volatiles/water", "volatiles/oxygen", "volatiles/hydrogen", "metals/titanium", "metals/glass",
    "metals/lenses", "metals/valves", "cargo/cast", "cargo/electronics", "cargo/cable",
    "cargo/refractory", "cargo/reservoir", "cargo/dewar",
]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 12
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 3
scene.render.resolution_x = 5 * 192
scene.render.resolution_y = 4 * 192
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.world = bpy.data.worlds.new("Softbox")
scene.world.color = (.35, .39, .45)
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
scene.view_settings.exposure = .55
bpy.ops.object.camera_add(location=(6., -10., 7.5))
camera = scene.camera = bpy.context.object
rotation = (-camera.location).to_track_quat("-Z", "Y")
camera.rotation_euler = rotation.to_euler()
camera.data.type = "ORTHO"
camera.data.ortho_scale = 5.
for pos, power, colour in [((-4, -7, 10), 4., (1., .94, .85)),
                            ((2, 4, 5), 5., (.67, .82, 1.)),
                            ((5,-2,1), 1.25, (.88,.92,1.))]:
    bpy.ops.object.light_add(type="SUN", location=pos)
    light = bpy.context.object
    light.rotation_euler = (-light.location).to_track_quat("-Z", "Y").to_euler()
    light.data.energy = power
    light.data.color = colour
    light.data.angle = .24

for i, asset in enumerate(ITEMS):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.import_scene.gltf(filepath=str(ROOT / "assets" / (asset + ".glb")))
    meshes = [ob for ob in bpy.context.selected_objects if ob.type == "MESH"]
    bpy.context.view_layer.update()
    # Use actual mesh vertices so shapes with thin lifting loops fill their cell.
    points = [rotation.inverted() @ (ob.matrix_world @ v.co) for ob in meshes for v in ob.data.vertices]
    low = Vector(tuple(min(p[axis] for p in points) for axis in range(3)))
    high = Vector(tuple(max(p[axis] for p in points) for axis in range(3)))
    origin = rotation @ ((low + high) * .5)
    scale = .89 / max((high - low)[:2])
    centre = rotation @ Vector((i % 5 - 2., 1.5 - i // 5, 0.))
    # Flatten imported parenting while retaining object-space orientation.
    poses = [ob.matrix_world.copy() for ob in meshes]
    for ob, pose in zip(meshes, poses):
        ob.parent = None
        ob.matrix_world = pose
        ob.scale *= scale
        ob.location = centre + (pose.translation - origin) * scale
        ob.visible_shadow = True

scene.render.filepath = str(ROOT / "assets" / "identity" / "cargo.png")
bpy.ops.render.render(write_still=True)
