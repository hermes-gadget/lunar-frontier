"""Hand-cut G01 dedication and three removable cloisonné seals, in gallery space."""
from argparse import ArgumentParser
from hashlib import sha256
from math import pi, sin, cos, tau
from pathlib import Path
import json, sys, tempfile
import bpy

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[1] / 'assets' / 'commissions'
STUDY = Path(tempfile.gettempdir()) / 'lf-art' / 'commissions'
sys.dont_write_bytecode = True
sys.path[:0] = [str(HERE), str(HERE.parent / 'freight')]
from works import fab, materials, inspect
from cold import stencil

# Standoffs seat at Y 3.881 in Blender, just above the left grab handle on G01.
CENTRE = (1.631, 2.589, -3.905)
TEXT = ('OUR ICE FUELLED', 'THE FLIGHT TO MARS.')
SOCKETS = {'inez': -.244, 'sam': 0., 'noor': .244}


def coatings():
    materials.PALETTE.update({
        'midnight': ('172D45', .463, .215, '', 1., .068),
        'gunmetal': ('304455', .386, .523),
        'gold': ('DEB77B', .332, .725, '', 1., .046),
        'inlay': ('FCEBCA', .492, .064, '', 1., .387),
        'inez': ('F56024', .372, .048, '', 1., .182),
        'sam': ('149F95', .367, .052, '', 1., .193),
        'noor': ('9A71DC', .354, .045, '', 1., .212),
    })
    materials.finish({})
    for key in SOCKETS:
        enamel = fab.MATERIALS[key].node_tree.nodes.get('Principled BSDF')
        enamel.inputs['Coat Weight'].default_value = .215
        enamel.inputs['Coat Roughness'].default_value = .228


def plaque(g):
    fab.part('Dedication')
    for side in (-1, 1):
        g.plate((.218 * side, -.042, -.013), (.058, .278, .032), 'gunmetal', .011, .0025)
    g.plate((0, 0, .006), (.856, .517, .022), 'gunmetal', .057, .005, 6)
    g.plate((0, 0, .018), (.845, .506, .017), 'gold', .052, .004, 6)
    g.plate((0, 0, .026), (.829, .490, .011), 'midnight', .046, .0024, 6)
    g.frame((0, 0, .0315), (.813, .474, .002), (.807, .468), 'gold', .041, .038, .0004, 5)
    g.studs(0, 0, .0316, .738, .410, .012, finish='gold', base='gunmetal', hero=True)
    for i, line in enumerate(TEXT):
        stencil(g, line, 0., .172 - i * .082, .0326, .0438, 'inlay', .226, .142)
    for sign in (-1, 1):
        g.line((.020 * sign, .028), (.355 * sign, .028), .0327, .0035, 'gold')
    g.disc((0, .028, .0326), .0115, .0037, 'gold', 4, 0.)
    for x in SOCKETS.values():
        s = g.at(x, -.098, .0315)
        s.rim((0, 0, .003), .105, .091, .010, 'gunmetal', 44, .002)
        s.rim((0, 0, .007), .101, .096, .0042, 'gold', 44, .001)
        # Three engagement keys remain legible when the medallion is absent.
        for i in range(3):
            k = s.at(angle=i * tau / 3)
            k.plate((0, .081, .002), (.018, .020, .005), 'gunmetal', .003, .001)
        s.disc((0, 0, .000), .021, .004, 'gunmetal', 6, .001)


def stroke(g, points, width=.006, z=.0121, tone='inlay'):
    for index, (a, b) in enumerate(zip(points, points[1:])):
        g.line(a, b, z + index * .00012, width, tone)


def return_wheel(g):
    # A hub, suspension spokes and two arrows chasing one another.
    g.disc((0, 0, .012), .0145, .004, 'inlay', 6, .001)
    g.disc((0, 0, .014), .006, .002, 'midnight', 6, 0.)
    for i in range(6):
        h = g.at(angle=i * pi / 3)
        stroke(h, [(.002, .012), (.008, .031)], .005)
    g.rim((0, 0, .012), .036, .029, .004, 'inlay', 24, .001)
    for a in (0., pi):
        h = g.at(angle=a)
        stroke(h, [(.051 * cos(i * .16), .051 * sin(i * .16)) for i in range(2, 18)], .006)
        h.ink([(-.059, .031), (-.054, .006), (-.035, .020)], .0142, 'inlay')


def garden(g):
    # Two opposite leaves and a suspended bead of reclaimed water.
    stroke(g, [(0, -.024), (0, .010), (.010, .024)], .006)
    g.patch([(.004, .011), (.030, .015), (.044, .026), (.052, .050),
             (.026, .048), (.011, .038), (.002, .013)], .0123, .0024, 'inlay')
    g.patch([(-.009, .018), (-.024, .027), (-.053, .031), (-.042, .006), (-.026, -.005),
             (-.002, -.006)], .0123, .0024, 'inlay')
    stroke(g, [(.008, .016), (.036, .038)], .0034, .014, 'sam')
    stroke(g, [(-.004, -.001), (-.037, .019)], .0034, .014, 'sam')
    g.patch([(0, -.017), (-.017, -.040), (-.015, -.051), (-.009, -.058),
             (.009, -.058), (.015, -.051), (.017, -.040)], .012, .002, 'inlay')
    g.disc((.007, -.046, .0133), .004, .0014, 'sam', 10, 0.)


def orbit(g):
    # Twin dishes share an orbital sightline at opposite ends of a valley.
    for side in (-1, 1):
        h = g.at(.041 * side, -.016)
        stroke(h, [(-.015, -.022), (.015, -.022)], .006)
        stroke(h, [(0, -.021), (0, 0)], .007)
        k = h.at(angle=side * pi / 5)
        k.patch([(-.025, .010), (-.018, -.002), (-.008, -.008), (.008, -.008),
                 (.018, -.002), (.025, .010)], .0125, .002, 'inlay')
        stroke(k, [(0, .010), (0, .022)], .0045)
        k.disc((0, .024, .0123), .005, .0025, 'inlay', 10, 0.)
        for i in range(2):
            stroke(k, [(0, .033 + .014 * i), (0, .040 + .014 * i)], .0037)
    star = [(r * cos(i * pi / 4), .039 + r * sin(i * pi / 4))
            for i in range(8) for r in [.022 if i % 2 == 0 else .007]]
    g.patch(star, .0123, .003, 'inlay')


def seal(g, name, design):
    s = g.at(SOCKETS[name], -.098, .0315)
    fab.part('Award' + name.title(), s.o)
    s.disc((0, 0, .006), .089, .009, 'gold', 40, .0023)
    s.disc((0, 0, .010), .082, .003, name, 40, .001)
    design(s)


def build(study):
    src, dst = (STUDY, STUDY) if study else (HERE, OUT)
    src.mkdir(parents=True, exist_ok=True)
    dst.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    scene.name = 'G01 / first departure'
    scene.unit_settings.system = 'METRIC'
    collection = bpy.data.collections.new('Departure')
    scene.collection.children.link(collection)
    coatings()
    x, y, z = CENTRE
    g = fab.wall('y', 1, -z, -x, y)
    plaque(g)
    for key, fn in zip(SOCKETS, (return_wheel, garden, orbit)):
        seal(g, key, fn)
    meshes = fab.finish(collection)
    for item in list(bpy.data.materials):
        if not item.users:
            bpy.data.materials.remove(item)
    scene['coordinates'] = 'In G01 space. Blender Z up and +Y front, Godot Y up and -Z front.'
    scene['appearance'] = 'Dedication after departure, then expose each seal permanently once earned.'
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(src / 'plate.blend'), compress=True, check_existing=False)
    for obj in meshes:
        tri = obj.modifiers.new('Export end caps', 'TRIANGULATE')
        tri.min_vertices = 5
        tri.ngon_method = 'CLIP'
    path = dst / 'plate.glb'
    result = bpy.ops.export_scene.gltf(filepath=str(path), export_yup=True, export_format='GLB',
        export_apply=True, export_normals=True, export_tangents=True, export_texcoords=True,
        export_materials='EXPORT', export_extras=True, export_animations=False,
        export_lights=False, export_cameras=False, use_selection=False, check_existing=False)
    if 'FINISHED' not in result:
        raise RuntimeError('Cannot export plate')
    stats = inspect(path)
    names = {key: 'Award' + key.title() for key in SOCKETS}
    assert set(stats['nodes']) == {'Dedication', *names.values()}
    assert stats['triangles'] < 20000
    info = dict(model='plate', glb='assets/commissions/plate.glb', source='art/commissions/plate.blend',
        generator='art/commissions/build.py', blender=bpy.app.version_string, dedication=' '.join(TEXT),
        metres_per_unit=1, mount='Parent at identity under G01 after departure.',
        godot_centre=CENTRE, godot_face=[x, y, z - .0326], godot_normal=[0, 0, -1],
        award_nodes=names, sha256=sha256(path.read_bytes()).hexdigest(), mesh=stats)
    path.with_suffix('.json').write_text(json.dumps(info, indent=2) + '\n')
    print('Complete', stats['triangles'], 'triangles', stats['surfaces'], 'surfaces',
          stats['bytes'], 'bytes', flush=True)


if __name__ == '__main__':
    parser = ArgumentParser()
    parser.add_argument('--study', action='store_true')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
    build(args.study)
