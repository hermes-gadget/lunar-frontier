"""W06 Kestrel rail gauges with a shared interchangeable lamp lens."""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
import bpy, json, sys, tempfile

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[1] / 'assets' / 'weighbridge'
STUDY = Path(tempfile.gettempdir()) / 'lf-art' / 'weighbridge'
sys.dont_write_bytecode = True
sys.path[:0] = [str(HERE), str(HERE.parent / 'freight')]
from works import fab, materials, inspect
from fabricate import part, wall, TOP

NAMES = ('Port', 'Starboard', 'Rear')
SIDE_Z = 1.839
DISPLAY = .033
SPACING = .078
ROW = -.071
SEGMENTS = 12


def finishes():
    materials.PALETTE.update({
        'bone': ('E1E2DA', .489, .141),
        'charcoal': ('283743', .482, .226),
        'stainless': ('99A8B7', .399, .756),
        'caution': ('EA7429', .455, .082),
        'screen': ('07131A', .588, .117),
        'lens': ('253944', .532, .097),
        'dormant': ('4B646B', .420, .09),
    })
    materials.finish({})


def face(key):
    if key == 'Rear':
        return wall('y', -1, 2.599, 0., 1.912)
    sign = 1 if key == 'Starboard' else -1
    return wall('x', sign, 1.204, -sign * SIDE_Z, 2.084)


def dial(key):
    g = face(key)
    part('ReadoutCases')
    # Four tabbed flanges, a heat shield and a bolted, recessed dark window.
    g.plate((0, 0, -.012), (1.146, .279, .064), 'charcoal', .041, .009, 4)
    g.plate((0, 0, -.039), (1.074, .232, .024), 'stainless', .027, .004)
    g.plate((0, 0, -.052), (.887, .178, .015), 'charcoal', .023, .004)
    for y in (-.051, -.017, .017, .051):
        g.plate((0, y, -.060), (.798, .014, .014), 'stainless', .006, .002)
    g.frame((0, 0, .021), (1.146, .285, .036), (.986, .237), 'bone', .036, .019, .0045, 4)
    g.frame((0, 0, .027), (1.009, .250, .035), (.959, .214), 'charcoal', .021, .012, .003, 3)
    g.plate((0, 0, .026), (.979, .232, .014), 'screen', .014, .002)
    for s in (-1, 1):
        h = g.at(.536 * s)
        h.plate((0, 0, .039), (.045, .244, .016), 'stainless', .019, .002)
        h.plate((0, 0, .046), (.044, .131, .009), 'charcoal', .011, .0015)
        for j in (-1, 0, 1):
            h.plate((0, j * .030, .0515), (.035, .013, .005), 'caution', .003, .001)
        for j in (-1, 1):
            h.stud(0, .094 * j, .047, .0125, finish='charcoal', base='stainless')
    # The continuous awning protects the text without obscuring the low scale.
    g.plate((0, .134, .047), (.994, .022, .061), 'charcoal', .010, .003)
    g.plate((0, .141, .040), (.984, .012, .059), 'bone', .006, .002)
    g.line((0, -.026), (0, .085), DISPLAY + .0004, .004, 'lens')
    for i in range(SEGMENTS):
        x = (i - 5.5) * SPACING
        g.plate((x, ROW, DISPLAY + .0007), (.068, .050, .003), 'lens', .005, .001)
        if i in (2, 5, 8):
            g.line((x + .039, -.098), (x + .039, -.047), DISPLAY + .001, .003, 'stainless')
    # Use a separate transform instead of encoding display orientation into a mesh.
    return g.p(0, 0, DISPLAY)


def clamps(side):
    part('RailMounts')
    x = side * 1.205
    for dz in (-.411, .411):
        z = SIDE_Z + dz
        # Split light alloy saddles wrap the two original 46 mm OD upper handrails.
        collar = wall('y', -1, z, x, 1.905)
        collar.rim((0, 0, 0), .043, .0233, .088, 'charcoal', 20, .003)
        collar.rim((0, 0, 0), .046, .042, .048, 'stainless', 20, .001)
        side_face = wall('x', side, 1.205, -side * z, 1.905)
        side_face.plate((0, .040, -.010), (.123, .047, .046), 'stainless', .009, .002)
        for k in (-1, 1):
            side_face.stud(k * .046, .039, .015, .008, finish='charcoal', base='stainless')
    # A sealed sensor lead clips under the rail, clear of the SAMPLE stencil.
    g = wall('x', side, 1.205, -side * SIDE_Z, 1.905)
    k = -side
    fab.flex([g.p(k * .302, .052, -.026), g.p(k * .305, -.015, -.045),
              g.p(k * .336, -.072, -.045), g.p(k * .415, -.091, -.038),
              g.p(k * .484, -.107, -.031), g.p(k * .510, -.159, -.020)],
             .009, 'charcoal', 8, 4)
    g.plate((k * .304, .048, -.025), (.051, .035, .032), 'charcoal', .008, .002)
    g.plate((k * .510, -.144, -.020), (.046, .038, .032), 'stainless', .008, .002)


def pillars():
    part('RailMounts')
    for sign in (-1, 1):
        # The empty sample cases carry folding handles at Z +2.512. Leave
        # their entire vertical sweep and the two COLD markings unobstructed.
        g = wall('y', -1, 2.577, .618 * sign, 1.19)
        g.plate((0, .317, -.008), (.077, .643, .055), 'charcoal', .010, .004)
        g.plate((0, .320, .017), (.061, .599, .026), 'stainless', .010, .003)
        g.plate((0, .310, .030), (.025, .359, .007), 'charcoal', .011, .001)
        for y in (.073, .543):
            g.stud(0, y, .030, .0115, finish='charcoal', base='stainless')
        g.plate((-sign * .043, .627, -.002), (.165, .071, .072), 'charcoal', .014, .003)
        g.plate((-sign * .047, .625, .033), (.126, .048, .018), 'stainless', .010, .003)
        g.stud(0, .626, .043, .0115, finish='charcoal', base='stainless')
        TOP.plate((sign * .618, -2.543, 1.201), (.151, .144, .031), 'stainless', .023, .003)
        TOP.plate((sign * .618, -2.551, 1.220), (.120, .117, .019), 'charcoal', .012, .003)
        fab.bar(g.p(0, .026, -.086), g.p(0, .198, -.019),
                .034, .044, 'charcoal', .005, .002)


def build(study):
    src, dst = (STUDY, STUDY) if study else (HERE, OUT)
    src.mkdir(parents=True, exist_ok=True)
    dst.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    scene.name = 'W06 / Kestrel payload scales'
    scene.unit_settings.system = 'METRIC'
    collection = bpy.data.collections.new('Rail instruments')
    scene.collection.children.link(collection)
    finishes()
    markers = {key + 'Dial': dial(key) for key in NAMES}
    for s in (-1, 1):
        clamps(s)
    pillars()
    # Reuse one authored lens in the runtime MultiMesh. Park its example on
    # the rear gauge so the source master always shows the intended location.
    origin = face('Rear').p(-5.5 * SPACING, ROW, DISPLAY + .004)
    part('CellLens', origin)
    wall('y', -1, -origin.y, origin.x, origin.z).plate((0, 0, 0), (.064, .045, .004),
                                                        'dormant', .005, .001)
    meshes = fab.finish(collection)
    for key, location in markers.items():
        obj = bpy.data.objects.new(key, None)
        obj.location = location
        obj.empty_display_size = .067
        collection.objects.link(obj)
    for mat in list(bpy.data.materials):
        if not mat.users:
            bpy.data.materials.remove(mat)
    scene['coordinates'] = 'Kestrel S6 ground origin, Blender Z up +Y forward.'
    scene['scale'] = '12 reusable lenses per face, one face per rail plus the rear bridge.'
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(src / 'gauge.blend'), compress=True, check_existing=False)
    for obj in meshes:
        tri = obj.modifiers.new('Export caps', 'TRIANGULATE')
        tri.min_vertices = 5
        tri.ngon_method = 'CLIP'
    path = dst / 'gauge.glb'
    result = bpy.ops.export_scene.gltf(filepath=str(path), export_yup=True, export_format='GLB',
        export_apply=True, export_normals=True, export_tangents=True, export_texcoords=True,
        export_materials='EXPORT', export_extras=True, export_animations=False,
        export_lights=False, export_cameras=False, use_selection=False, check_existing=False)
    if 'FINISHED' not in result:
        raise RuntimeError('Gauge export failed')
    stats = inspect(path)
    assert set(stats['nodes']) == {'ReadoutCases', 'RailMounts', 'CellLens', *markers.keys()}
    assert stats['triangles'] < 24000
    data = dict(model='gauge', glb='assets/weighbridge/gauge.glb', source='art/weighbridge/gauge.blend',
        generator='art/weighbridge/build.py', blender=bpy.app.version_string, metres_per_unit=1,
        mount='Identity under KestrelArt. Port faces -X, starboard +X and rear +Z.',
        dial_yaw={'PortDial': -90, 'StarboardDial': 90, 'RearDial': 0},
        local_lamp_row=[0., ROW, .004], pitch=SPACING, cells=SEGMENTS,
        display_half_size=[.4795, .107], sha256=sha256(path.read_bytes()).hexdigest(), mesh=stats)
    path.with_suffix('.json').write_text(json.dumps(data, indent=2) + '\n')
    print('Complete', stats['triangles'], 'triangles', stats['surfaces'], 'surfaces',
          stats['bytes'], 'bytes', flush=True)


if __name__ == '__main__':
    parser = ArgumentParser()
    parser.add_argument('--study', action='store_true')
    parser.add_argument('--skip-fit', action='store_true')
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else [])
    build(args.study)
    if args.study and not args.skip_fit:
        # Test the actual exported candidate before making any publication.
        # Keep the quick inspection with the trial build in one Blender session.
        from types import SimpleNamespace
        from importlib.util import module_from_spec, spec_from_file_location
        spec = spec_from_file_location('weighbridge_proof', HERE / 'proof.py')
        proof = module_from_spec(spec)
        spec.loader.exec_module(proof)
        proof.setup(SimpleNamespace(study=True, check=False, samples=4, width=912,
                                    shot=['alongside'], prefix='fit-'))
