"""Original field specimens for the Rook scanner and survey cabinet.
Run from the game root using Blender 4.5 and --factory-startup.
"""
from pathlib import Path
import math
import random
import bpy
import bmesh
from mathutils import Euler, Vector

ROOT = Path(__file__).resolve().parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 64
scene.cycles.adaptive_threshold = .023
scene.cycles.use_denoising = True
scene.cycles.max_bounces = 4
scene.cycles.seed = 234
scene.render.film_transparent = True
scene.render.resolution_x = 1024
scene.render.resolution_y = 512
scene.render.resolution_percentage = 100
scene.render.image_settings.color_mode = 'RGBA'
scene.render.image_settings.file_format = 'PNG'
scene.world = bpy.data.worlds.new("Bench")
scene.world.color = (.34, .38, .42)
scene.view_settings.view_transform = 'AgX'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.view_settings.exposure = .28
cam = Vector((4., -10., 6.))
bpy.ops.object.camera_add(location=cam)
camera = scene.camera = bpy.context.object
view = (-cam).to_track_quat('-Z', 'Y')
camera.rotation_euler = view.to_euler()
camera.data.type = 'ORTHO'
camera.data.ortho_scale = 4.
for u, power, color, spread in [
        ((-4, -4, 9), 4.8, (1., .92, .78), .52),
        ((3, 6, 3.8), 7., (.59, .78, 1.), .32),
        ((4, -6, 2), 1., (.81, .92, 1.), .37)]:
    bpy.ops.object.light_add(type='SUN', location=u)
    light = bpy.context.object
    light.rotation_euler = (-light.location).to_track_quat('-Z', 'Y').to_euler()
    light.data.energy = power
    light.data.color = color
    light.data.angle = spread

rng = random.Random(2051)
u = rng.uniform
pi = math.pi


def mineral(label, low, high, rough=.55, metal=.05, grain=.05, scale=17., glass=0., cells=False):
    m = bpy.data.materials.new(label)
    m.use_nodes = True
    nodes, link = m.node_tree.nodes, m.node_tree.links.new
    shader = nodes['Principled BSDF']
    shader.inputs['Roughness'].default_value = rough
    shader.inputs['Metallic'].default_value = metal
    shader.inputs['Transmission Weight'].default_value = glass
    shader.inputs['IOR'].default_value = 1.45
    if glass:
        shader.inputs['Coat Weight'].default_value = .29
    tex = nodes.new('ShaderNodeTexCoord')
    tex.location = (-1080, 120)
    macro = nodes.new('ShaderNodeTexNoise')
    macro.location = (-825, 190)
    macro.inputs['Scale'].default_value = scale
    macro.inputs['Detail'].default_value = 4.
    macro.inputs['Roughness'].default_value = .76
    link(tex.outputs['Object'], macro.inputs['Vector'])
    spec = nodes.new('ShaderNodeValToRGB')
    spec.location = (-392, 371)
    spec.color_ramp.elements[0].position = .396
    spec.color_ramp.elements[0].color = (*low, 1.)
    spec.color_ramp.elements[1].position = .592
    spec.color_ramp.elements[1].color = (*high, 1.)
    link(macro.outputs['Fac'], spec.inputs[0])
    link(spec.outputs[0], shader.inputs['Base Color'])
    fine = nodes.new('ShaderNodeTexVoronoi' if cells else 'ShaderNodeTexNoise')
    fine.location = (-826, -190)
    fine.inputs['Scale'].default_value = (49 if cells else 109)
    link(tex.outputs['Object'], fine.inputs['Vector'])
    bump = nodes.new('ShaderNodeBump')
    bump.location = (-370, -190)
    bump.inputs['Strength'].default_value = grain
    bump.inputs['Distance'].default_value = .018
    link(fine.outputs[0], bump.inputs['Height'])
    link(bump.outputs['Normal'], shader.inputs['Normal'])
    m.diffuse_color = (*high, 1.)
    return m


iron = mineral("Breccia / banded clasts", (.085, .04, .033), (.58, .224, .069), .52, .39, .41)
pale = mineral("Feldspar clast", (.27, .194, .139), (.75, .56, .413), .44, .09, .35)
alloy = mineral("Native flake", (.24, .121, .059), (.86, .56, .25), .24, .76, .22)
mafic = mineral("Mare / pyroxene", (.025, .03, .042), (.16, .187, .254), .54, .18, .53, 43., cells=True)
blue = mineral("Mare / cut face", (.071, .088, .111), (.195, .248, .317), .46, .21, .33, 38.)
black = mineral("Shock rind", (.016, .013, .02), (.06, .068, .09), .59, .24, .37)
clear = mineral("Silica / conchoidal", (.29, .243, .154), (.87, .863, .763), .19, .03, .055, 9., .48)
milk = mineral("Silica / rind", (.48, .43, .293), (.88, .86, .73), .26, .07, .13, 23., .11)
frost = mineral("Frost", (.295, .534, .716), (.805, .943, 1.), .46, .12, .29, 24.)
water = mineral("Buried ice", (.017, .16, .294), (.15, .688, .95), .203, .02, .12, 13., .21)
titan = mineral("Ilmenite / tabular crystal", (.055, .031, .051), (.28, .166, .224), .268, .75, .21)
facet = mineral("Ilmenite / cleavage", (.152, .065, .109), (.504, .295, .346), .201, .83, .14)
yellow = mineral("Sulphur crust", (.32, .117, .009), (.936, .675, .036), .585, .09, .46, 29.)
sulphur = mineral("Sulphur fines", (.53, .263, .012), (.99, .882, .128), .49, .13, .22)
metal = mineral("FeNi / bleb", (.105, .149, .132), (.667, .76, .63), .238, .86, .29, 18.)
green = mineral("Ni-bearing basalt", (.042, .073, .038), (.219, .33, .194), .413, .39, .52, 11.)
sand = mineral("Zircon concentrate", (.051, .091, .225), (.26, .53, .867), .36, .31, .41, 44.)
zircon = mineral("Zircon grain", (.075, .189, .43), (.31, .584, .975), .228, .23, .063, 7., .21)
stones = []


def stone(at, dims, mat, turn=(0, 0, 0), style='clast', bevel=.009):
    """Each packed piece is a real convex grain with truncated faces."""
    mesh = bmesh.new()
    if style == 'clast':
        for _ in range(29):
            p = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized()
            mesh.verts.new(tuple(dims[i] * min(.91, max(-.86, p[i] * u(.74, 1.22))) for i in range(3)))
    else:
        n = 4 if style == 'zircon' else 6
        radii = [u(.74, 1.17) for _ in range(n)]
        face = .54 if style == 'zircon' else .87
        tip = .24 if style == 'zircon' else .82
        for i in range(n):
            angle = 2 * pi * (i + .5) / n
            if style in ['glass', 'plate']:
                angle += u(-.296, .296)
            for h, r in [(-1., .79), (-.69, 1.), (face, 1.), (1., tip)]:
                rate = r * radii[i]
                z = h + (.414 * math.sin(angle) if style == 'glass' and h > 0 else 0)
                mesh.verts.new((dims[0] * rate * math.cos(angle),
                                dims[1] * rate * math.sin(angle), dims[2] * z))
    junk = bmesh.ops.convex_hull(mesh, input=list(mesh.verts))
    if junk['geom_interior']:
        bmesh.ops.delete(mesh, geom=junk['geom_interior'], context='VERTS')
    data = bpy.data.meshes.new(mat.name)
    mesh.to_mesh(data)
    mesh.free()
    obj = bpy.data.objects.new(mat.name, data)
    group.objects.link(obj)
    obj.location = at
    obj.rotation_euler = Euler(turn)
    obj.data.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new("Broken edge", 'BEVEL')
        mod.width = min(bevel, min(dims) * .16)
        mod.segments = 2
        mod.harden_normals = True
        normal = obj.modifiers.new("Face normals", 'WEIGHTED_NORMAL')
        normal.keep_sharp = True
    stones.append(obj)
    return obj


def dust(mat, count, radius, z, extent, size, style='clast'):
    for _ in range(count):
        a = u(-pi, pi)
        r = math.sqrt(rng.random())
        x, y = radius[0] * r * math.cos(a), radius[1] * r * math.sin(a)
        width = u(*size)
        height = z + extent * (1 - r * r) + u(-.022, .022)
        stone((x, y, height), (width, width * u(.61, .95), width * u(.55, 1.)), rng.choice(mat),
              (u(-1., 1.), u(-1., 1.), a), style, .004 if width > .11 else 0.)


def breccia():
    stone((0, .024, .06), (.82, .68, .63), iron, (.11, -.21, -.29))
    stone((-.5, -.14, -.19), (.48, .44, .388), iron, (.32, .21, .46))
    stone((.56, -.29, -.11), (.389, .38, .385), black, (.12, .35, .36))
    # Freshly broken chips exposed at the outer surface.
    for _ in range(118):
        a, v = u(-pi, pi), u(-.46, 1.5)
        p = (.726 * math.cos(v) * math.cos(a), .599 * math.cos(v) * math.sin(a), .557 * math.sin(v) + .047)
        w = u(.024, .146)
        stone(p, (w, w * .56, w * .86), rng.choice([iron, iron, iron, pale, alloy, black]),
              (u(0., 1.), v, a), bevel=.004 if w > .1 else 0.)
    stone((.01, -.6, -.405), (.153, .209, .156), iron)


def basalt():
    # Wide, stepped fragments. The face bands follow the cooling plane.
    stone((-.15, .173, .18), (.788, .434, .491), mafic, (.03, -.225, .39), 'plate', .018)
    stone((-.11, .082, .598), (.757, .422, .094), blue, (.03, -.225, .39), 'plate')
    stone((-.04, -.332, -.064), (.712, .493, .294), blue, (-.07, -.24, -.16), 'plate')
    stone((-.04, -.332, -.192), (.785, .476, .281), mafic, (-.05, -.207, -.16), 'plate')
    stone((.704, -.152, -.221), (.414, .378, .314), mafic, (.366, -.386, .39), 'plate')
    stone((-.542, -.822, -.309), (.145, .193, .133), blue)
    stone((-.182, -.782, -.382), (.129, .103, .076), black)


def silica():
    stone((-.1, .065, -.235), (.75, .588, .244), milk, (.1, -.205, .138))
    # Pale, uneven sheared edges distinguish it from the zircon grains.
    for pos, wh, angle, finish in [
            ((-.37, .131, .177), (.31, .31, .642), -.607, clear),
            ((.13, .031, .352), (.399, .266, .827), .22, clear),
            ((.439, -.088, .178), (.304, .201, .556), .861, milk),
            ((.038, -.355, .104), (.297, .219, .535), -.194, milk),
            ((.31, -.419, -.117), (.343, .264, .188), .726, clear)]:
        stone(pos, wh, finish, (.057, angle, .088), 'glass')
    dust([clear, milk], 27, (.83, .614), -.31, .189, (.058, .156))


def ice():
    # Strata split into distinct frost-capped blocks, each with an ice lens.
    for at, d, rot in [((-.15, .16, .13), (.78, .438, .48), (-.13, .186, -.186)),
                       ((.141, -.29, -.09), (.625, .41, .313), (.13, -.21, .487)),
                       ((-.511, -.351, -.211), (.257, .219, .22), (-.13, .463, -.1))]:
        stone(at, d, water, rot, 'plate', .025)
        for k, width in [(.93, .116), (-.519, .042)]:
            p = Vector(at) + Euler(rot).to_matrix() @ Vector((0, 0, k * d[2]))
            stone(p, (d[0] * .968, d[1] * 1.025, width * d[2]), frost, rot, 'plate')
    stone((.68, -.643, -.306), (.13, .17, .133), water, (-.15, -.19, .33), 'plate')


def ilmenite():
    stone((-.08, .101, -.221), (.767, .57, .259), black)
    for index, a in enumerate([-.97, -.687, -.635, -.369, -.238, .195, .488, .875]):
        d = 1. - abs(a * .57)
        x = .455 * math.sin(a)
        rot = (.08, a, .28 + u(-.16, .16))
        at = (x, u(-.076, .22), d * .351)
        stone(at, (.18, .603 * d, .806 * d), titan if index % 2 else facet, rot, 'plate')
    for i in range(5):
        stone((-.343 + .164 * i, -.376, .012), (.12, .242, .4), titan if i % 2 else facet,
              (.44, u(-.782, .434), .261), 'plate')


def fines():
    stone((0, .043, -.023), (.707, .6, .306), yellow)
    dust([sulphur, yellow, sulphur, yellow], 141, (.803, .702), -.209, .531, (.06, .179))
    dust([yellow, sulphur], 115, (.855, .774), -.222, .611, (.019, .092))
    for x, y, h in [(-.776, -.61, -.231), (.584, -.64, -.265), (.882, -.215, -.253)]:
        stone((x, y, h), (.103, .096, .061), sulphur)


def nickel():
    stone((0, .071, .06), (.658, .561, .551), green, (-.34, .194, .2))
    for pos, r in [((.432, -.12, .216), .431), ((.521, .17, -.217), .372),
                   ((-.409, -.009, .421), .294), ((-.227, -.36, -.04), .429),
                   ((-.522, -.187, -.214), .352), ((.023, .079, .534), .283)]:
        stone(pos, (r, r * .862, r), metal, (.298, .702, -.3))
    for _ in range(50):
        a, v = u(-pi, pi), u(-.66, 1.54)
        point = (.716 * math.cos(v) * math.cos(a), .615 * math.cos(v) * math.sin(a), .604 * math.sin(v) + .091)
        r = u(.055, .182)
        stone(point, (r, .676 * r, r), rng.choice([green, metal, green, metal]), bevel=.003)


def concentrate():
    stone((0., .042, -.087), (.767, .59, .317), sand)
    dust([sand, zircon], 137, (.808, .67), -.168, .374, (.026, .133), 'zircon')
    for x, y, h, r, a in [(-.31, .18, .236, .26, -.514), (.061, .101, .281, .317, .124),
                           (.384, .034, .177, .21, .581), (.25, -.258, .124, .201, 1.22),
                           (-.115, -.362, .046, .159, -.827)]:
        stone((x, y, h), (r, r, r * 1.73), zircon, (.394, a, .686), 'zircon', .006)


for index, sample in enumerate([breccia, basalt, silica, ice, ilmenite, fines, nickel, concentrate]):
    stones.clear()
    group = bpy.data.collections.new(sample.__name__.title())
    scene.collection.children.link(group)
    sample()
    bpy.context.view_layer.update()
    pts = [view.inverted() @ (obj.matrix_world @ v.co) for obj in stones for v in obj.data.vertices]
    low = Vector(tuple(min(p[axis] for p in pts) for axis in range(3)))
    high = Vector(tuple(max(p[axis] for p in pts) for axis in range(3)))
    origin = view @ ((low + high) * .5)
    scale = .913 / max((high - low)[:2])
    center = view @ Vector((index % 4 - 1.5, .5 - index // 4, 0.))
    for obj in stones:
        obj.location = center + (obj.location - origin) * scale
        obj.scale *= scale
    print(group.name, len(stones), "fragments")
scene.render.filepath = '//../../assets/identity/hand_samples.png'
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / 'art/lithology/hand_samples.blend'), compress=True)
scene.render.filepath = str(ROOT / 'assets/identity/hand_samples.png')
bpy.ops.render.render(write_still=True)
