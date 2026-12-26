"""Render the exported G01 and dedication, without editing either source."""
from argparse import ArgumentParser
from math import radians
from pathlib import Path
import sys, tempfile
import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ASSETS = HERE.parents[1] / 'assets'
STUDY = Path(tempfile.gettempdir()) / 'lf-art' / 'commissions'
VIEWS = {
    'first': ((1.61, 5.362, 2.121), (1.631, 3.932, 2.589), 49, False),
    'earned': ((1.824, 5.271, 2.458), (1.631, 3.932, 2.589), 48, True),
    'approach': ((.308, 7.122, 1.865), (.312, 3.828, 2.14), 24, True),
    'side': ((.353, 5.123, 2.091), (1.631, 3.932, 2.589), 46, True),
}


def point(obj, location, target):
    obj.location = location
    obj.rotation_euler = (Vector(target) - Vector(location)).to_track_quat('-Z', 'Y').to_euler()


def setup(args):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = args.samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 3
    scene.render.resolution_x = args.width
    scene.render.resolution_y = int(args.width * .625)
    scene.render.resolution_percentage = 100
    scene.world = bpy.data.worlds.new('Dust bounce')
    scene.world.color = (.166, .177, .218)
    bpy.ops.import_scene.gltf(filepath=str(ASSETS / 'launchpad' / 'gallery.glb'))
    folder = STUDY if args.study else ASSETS / 'commissions'
    bpy.ops.import_scene.gltf(filepath=str(folder / 'plate.glb'))
    bpy.ops.object.light_add(type='SUN')
    key = bpy.context.object
    key.data.energy = 3.65
    key.data.angle = radians(.53)
    key.data.color = (1., .934, .835)
    point(key, (-2.17, 8.58, 4.92), (1.61, 3.92, 2.59))
    bpy.ops.object.camera_add()
    scene.camera = bpy.context.object
    scene.camera.data.clip_start = .025
    return scene


if __name__ == '__main__':
    parser = ArgumentParser()
    parser.add_argument('--study', action='store_true')
    parser.add_argument('--samples', type=int, default=8)
    parser.add_argument('--width', type=int, default=1040)
    parser.add_argument('--prefix', default='plate-')
    parser.add_argument('--shot', nargs='+', choices=VIEWS, default=list(VIEWS))
    opts = parser.parse_args(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
    scene = setup(opts)
    STUDY.mkdir(exist_ok=True, parents=True)
    for name in opts.shot:
        eye, target, lens, earned = VIEWS[name]
        for role in ('Inez', 'Sam', 'Noor'):
            bpy.data.objects['Award' + role].hide_render = not earned
        point(scene.camera, eye, target)
        scene.camera.data.lens = lens
        scene.render.filepath = str(STUDY / (opts.prefix + name + '.png'))
        bpy.ops.render.render(write_still=True)
