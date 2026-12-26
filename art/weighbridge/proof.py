"""A physical fit test and CPU Cycles studies of W06 on the real S6."""
from argparse import ArgumentParser
from math import pi, radians
from pathlib import Path
import bpy, sys, tempfile
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
ASSETS = HERE.parents[1] / 'assets'
STUDY = Path(tempfile.gettempdir()) / 'lf-art' / 'weighbridge'
VIEWS = {
    'empty': ((-5.94, -.72, 1.89), (0., -.09, 1.537), 30, 0),
    'laden': ((-5.94, -.72, 1.89), (0., -.09, 1.537), 30, 1092),
    'tail': ((.342, -6.42, 1.892), (0., -2.237, 1.554), 40, 1092),
    'alongside': ((-3.785, -3.658, 1.94), (-1.220, -1.881, 1.918), 43, 1092),
    'clamp': ((3.078, -2.411, 1.845), (1.16, -1.839, 1.944), 46, 550),
    'rear': ((-4.917, -6.512, 2.425), (0., -.387, 1.244), 34, 1092),
}


def point(obj, location, target):
    obj.location = location
    obj.rotation_euler = (Vector(target) - Vector(location)).to_track_quat('-Z', 'Y').to_euler()


def bounds(obj):
    points = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
    return [(min(p[d] for p in points), max(p[d] for p in points)) for d in range(3)]


def bvh(obj):
    return BVHTree.FromPolygons([obj.matrix_world @ v.co for v in obj.data.vertices],
                                [tuple(f.vertices) for f in obj.data.polygons], all_triangles=True)


def clearance(gauge, vehicle):
    for panel in gauge:
        vol = bounds(panel)
        scene = bvh(panel)
        for part in vehicle:
            if any(a[1] < b[0] or b[1] < a[0] for a, b in zip(vol, bounds(part))):
                continue
            hits = scene.overlap(bvh(part))
            if not hits:
                continue
            if panel.name == 'RailMounts' and part.name in ('LoadRails', 'StowageDeck'):
                print('Sensor and saddle contact', part.name, len(hits))
            else:
                triangles = sorted({i for i, _ in hits})
                sample = [tuple(round(a, 4) for a in (panel.matrix_world @ panel.data.polygons[i].center))
                          for i in triangles[::1 + len(triangles) // 5]]
                raise AssertionError((panel.name, part.name, len(hits), sample))
    print('W06 and S6 clear, inclusive of sample boxes, harness and stencils')


def material(name, rgb):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    shader = m.node_tree.nodes['Principled BSDF']
    shader.inputs['Base Color'].default_value = (*rgb, 1.)
    shader.inputs['Emission Color'].default_value = (*rgb, 1.)
    shader.inputs['Emission Strength'].default_value = .87
    return m


def instruments():
    # Stand-ins for the live Godot labels. All sockets and the lens below
    # are read directly from the exported GLB, not reconstructed.
    font = bpy.data.fonts.load(str(ASSETS / 'identity' / 'transit.ttf'))
    text = []
    cells = []
    lens = bpy.data.objects['CellLens']
    lens.hide_render = True
    for key, roll in [('RearDial', 0.), ('PortDial', -pi / 2.), ('StarboardDial', pi / 2.)]:
        normal = Vector((0, -1, 0))
        normal.rotate(Matrix.Rotation(roll, 3, 'Z'))
        axis = Vector((0, 0, 1)).cross(normal)
        g = bpy.data.objects[key].matrix_world.translation
        for i in range(12):
            obj = lens.copy()
            obj.data = lens.data.copy()
            bpy.context.scene.collection.objects.link(obj)
            # The importer stores quaternions. Rotate the lens, not just
            # the display normal used to locate each graduation.
            obj.rotation_mode = 'XYZ'
            obj.rotation_euler = (0., 0., roll)
            obj.location = g + normal * .004 + axis * ((i - 5.5) * .078) + Vector((0, 0, -.071))
            cells.append((obj, i))
        for side in (-1, 1):
            curve = bpy.data.curves.new('Reading', 'FONT')
            curve.font = font
            curve.align_x = 'CENTER'
            curve.align_y = 'CENTER'
            curve.size = .116
            obj = bpy.data.objects.new('FieldReadout', curve)
            bpy.context.scene.collection.objects.link(obj)
            obj.rotation_euler = (pi / 2., 0., roll)
            obj.location = g + normal * .005 + axis * (side * .239) + Vector((0, 0, .032))
            text.append((obj, side))
    return cells, text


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
    scene.world.color = (.171, .193, .244)
    bpy.ops.import_scene.gltf(filepath=str(ASSETS / 'rover' / 'kestrel_s6.glb'))
    truck = [o for o in scene.objects if o.type == 'MESH']
    folder = STUDY if args.study else ASSETS / 'weighbridge'
    bpy.ops.import_scene.gltf(filepath=str(folder / 'gauge.glb'))
    gauge = [bpy.data.objects[name] for name in ('ReadoutCases', 'RailMounts', 'CellLens')]
    bpy.context.view_layer.update()
    clearance(gauge, truck)
    if args.check:
        return
    bpy.ops.import_scene.gltf(filepath=str(ASSETS / 'metals' / 'silica.glb'))
    cargo = list(bpy.context.selected_objects)
    for obj in cargo:
        if not obj.parent:
            obj.location += bpy.data.objects['CargoAnchor'].matrix_world.translation
    bpy.context.view_layer.update()
    clearance(gauge, [obj for obj in cargo if obj.type == 'MESH'])
    cells, text = instruments()
    amber = material('Amber', (1., .395, .06))
    silver = material('Silver', (.741, .864, .805))
    aqua = material('Mint', (.087, .911, .738))
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0., 0., -.01))
    deck = bpy.context.object
    deck.data.materials.append(bpy.data.materials.new('Test pad'))
    deck.data.materials[0].diffuse_color = (.055, .066, .085, 1.)
    bpy.ops.object.light_add(type='SUN')
    key = bpy.context.object
    key.data.energy = 3.77
    key.data.angle = radians(.53)
    key.data.color = (1., .943, .874)
    point(key, (-3.9, -5.322, 5.48), (0, 0, 1.28))
    bpy.ops.object.camera_add()
    scene.camera = bpy.context.object
    scene.camera.data.clip_start = .025
    for name in args.shot:
        eye, target, lens, kg = VIEWS[name]
        tint = amber if kg >= 935 else aqua if kg else silver
        bars = {1092: 11, 550: 6, 0: 0}[kg]
        for obj, i in cells:
            obj.hide_render = i >= bars
            obj.data.materials[0] = tint
        for obj, sign in text:
            obj.data.body = str(kg) + ' KG' if sign < 0 else {1092:'SILICA', 550:'SILICA+', 0:'EMPTY'}[kg]
            obj.data.materials.clear()
            obj.data.materials.append(tint if sign < 0 else silver)
        for obj in cargo:
            obj.hide_render = kg == 0
        for i in range(2):
            bpy.data.objects['SampleCase_' + str(i)].hide_render = kg != 0
        point(scene.camera, eye, target)
        scene.camera.data.lens = lens
        scene.render.filepath = str(STUDY / (args.prefix + name + '.png'))
        bpy.ops.render.render(write_still=True)


if __name__ == '__main__':
    parser = ArgumentParser()
    parser.add_argument('--study', action='store_true')
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--samples', type=int, default=6)
    parser.add_argument('--width', type=int, default=1024)
    parser.add_argument('--prefix', default='gauge-')
    parser.add_argument('--shot', nargs='+', choices=VIEWS, default=list(VIEWS))
    options = parser.parse_args(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
    STUDY.mkdir(exist_ok=True, parents=True)
    setup(options)
