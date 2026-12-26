"""Neutral inspection stage. These lights and cameras are never exported."""
from pathlib import Path
from math import radians
from mathutils import Vector
import bpy
import geometry as g

SHOTS = {
    'hero': ((-7.40,10.40,4.30), (0,-.08,1.64), 55),
    'quarter': ((6.20,9.60,3.2), (0,-.05,1.5), 51),
    'side': ((-13.8,-.01,2.4), (0,0,1.7), 69),
    'rear': ((-7.80,-8.8,4.95),(0,-.22,1.60),51),
    'wheel': ((-3.08,2.38,1.03),(-1.55,1.76,.71),34),
    'driver': ((-.38,.72,2.29),(-.38,2.2,1.949),18.2),
    'boarding': ((-3.3,1.22,1.98),(-.3,.77,1.87),33),
    'front': ((-.26,10,2.09),(0,0,1.56),47),
    'roof': ((2.1,-5.5,8.7),(0,-.20,1.39),42),
}


def area(name, pos, target, watts, size, color, width=None):
    lamp = bpy.data.lights.new("Studio_"+name, 'AREA')
    lamp.energy, lamp.size, lamp.color = watts, size, color
    if width is not None:
        lamp.shape = 'RECTANGLE'
        lamp.size_y = width
    obj = bpy.data.objects.new(name,lamp)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = pos
    obj.rotation_euler = (Vector(target)-Vector(pos)).to_track_quat('-Z','Y').to_euler()


def start(samples, pixels):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = 'CPU'
    sc.cycles.samples = samples
    sc.cycles.use_adaptive_sampling=True
    sc.cycles.adaptive_threshold=.045
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces=5
    sc.cycles.transparent_max_bounces=8
    sc.render.resolution_x,sc.render.resolution_y = pixels, int(pixels*.625)
    sc.render.resolution_percentage=100
    sc.render.image_settings.file_format='PNG'
    sc.view_settings.view_transform = 'AgX'
    sc.view_settings.look='AgX - Medium High Contrast'
    sc.view_settings.exposure = 0
    world = sc.world or bpy.data.worlds.new("Studio")
    sc.world = world
    world.use_nodes=True
    world.node_tree.nodes["Background"].inputs["Color"].default_value=(.22,.26,.33,1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value=.55
    cam = bpy.data.cameras.new('Inspection')
    cam.clip_start=.01
    obj = bpy.data.objects.new('Rig',cam)
    sc.collection.objects.link(obj)
    sc.camera = obj
    with g.batch("Plinth",None):
        g.panel((0,0,-.04),g.Z,160,160,.08,'Regolith',.01,.001)
    area("Porcelain", (-4,3,7),(0,.2,1.1), 1220, 5, (1,.86,.69),3)
    area("Aft rim", (1,-4,5),(0,-.8,1.1), 1600, 3.2, (.73,.83,1),1.2)
    area("Fill", (4,4,4),(0,.4,1.2), 660, 4.5, (.70,.81,1),3)
    area("Underfill", (-4,1,.6),(-1,0,.9), 100, 4.2, (.77,.84,1),.85)
    area("Cab", (0,.98,2.54),(0,.9,1.36), 17, .85, (.84,.92,1),.62)
    return sc


def capture(out, shot, samples=6, size=956):
    sc = bpy.context.scene
    pos,look,lens=SHOTS[shot]
    c=sc.camera
    c.location=pos
    c.rotation_euler=(Vector(look)-Vector(pos)).to_track_quat('-Z','Y').to_euler()
    c.data.lens=lens
    sc.render.filepath=str(out)
    print("K6 capturing", out, flush=True)
    bpy.ops.render.render(write_still=True)
