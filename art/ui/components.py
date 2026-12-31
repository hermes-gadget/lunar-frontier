"""Model and photograph the individual contents of the field pack.

Run from the project root using
blender -b --factory-startup --threads 2 --python-exit-code 1 -P art/ui/components.py
The eight raw samples have their own photometry in art/lithology.
"""

import math
import os
import random
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = Path(os.environ.get("LF_FRAMES", ROOT / "assets/identity"))
OUTPUT.mkdir(exist_ok=True, parents=True)
# Laboratory folio. Use the same workshop drawings as the pocket index,
# photographed individually at higher resolution from two calibrated views.
PLATE = os.environ.get("LF_PLATE", "")
if PLATE not in {"", "study", "elevation"}:
    raise ValueError("Expected study or elevation")
GRID = 7 if PLATE else 16
TILE = {"":256, "study":384, "elevation":192}[PLATE]
TAU = math.tau
X, Y, Z = Vector((1.0, 0.0, 0.0)), Vector((0.0, 1.0, 0.0)), Vector((0.0, 0.0, 1.0))
STUDIO = Vector((5.2, -8.2, 6.5)).to_track_quat("Z", "Y").inverted().to_matrix()
if PLATE:
    STUDIO = Vector((4.9, -10., 7.5) if PLATE=="study" else (0., -10., 0.)).to_track_quat("Z", "Y").inverted().to_matrix()
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = int(os.environ.get("LF_SAMPLES", 32))
scene.cycles.max_bounces = 2
scene.cycles.use_denoising = False
scene.render.resolution_percentage = 100
scene.render.resolution_x = scene.render.resolution_y = GRID * TILE
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.image_settings.color_depth = "8"
scene.render.filepath = str(OUTPUT / ((PLATE or "components") + ".png"))
scene.world = bpy.data.worlds.new("White bounce")
scene.world.use_nodes = True
scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.5, 0.58, 0.72, 1.0)
scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.55
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
scene.view_settings.exposure = 0.38
camera = bpy.data.cameras.new("Bench")
camera.type = "ORTHO"
camera.ortho_scale = GRID
scene.camera = bpy.data.objects.new("Bench", camera)
scene.collection.objects.link(scene.camera)
scene.camera.location = (0.0, 0.0, 20.0)

for name, direction, colour, power, direct in [
    ("Key", (-0.65, 1.35, 0.85), (1.0, 0.91, 0.81), 4.8, True),
    ("Cold fill", (0.74, -0.49, 0.85), (0.52, 0.71, 1.0), 1.9, False),
    ("Rim", (0.9, 0.35, -0.45), (1.0, 0.93, 0.82), 4.2, False),
    ("Front", (-0.15, -0.3, 0.98), (1.0, 0.98, 0.88), 1.0, False),
]:
    light = bpy.data.lights.new(name, "SUN")
    light.energy = power
    light.color = colour
    light.angle = 0.25
    light.use_shadow = direct
    obj = bpy.data.objects.new(name, light)
    scene.collection.objects.link(obj)
    obj.rotation_euler = Vector(direction).to_track_quat("Z", "Y").to_euler()

palette = []


def finish(name, colour, metal=0.18, roughness=0.37):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    rgb = tuple((int(colour[i : i + 2], 16) / 255.0) ** 2.2 for i in [0, 2, 4])
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = roughness
    palette.append(material)
    return len(palette) - 1


PEARL = finish("Ceramic", "e4e5d8")
WHITE = finish("Enamel", "fffcf2", 0.1, 0.24)
SILVER = finish("Light aluminium", "c9d4da", 0.67)
STEEL = finish("Steel", "748393", 0.64)
GRAPH = finish("Slate", "36434b", 0.27)
DARK = finish("Elastomer", "192329", 0.12)
ORANGE = finish("Signal orange", "f85e14")
GOLD = finish("Warm foil", "efb337", 0.48)
COPPER = finish("Copper", "c17742", 0.5)
BRASS = finish("Bronze", "aa7850", 0.51)
BLUE = finish("Azure", "2688be")
TEAL = finish("Circuit", "08726f")
CYAN = finish("Ice", "67e1ec", 0.35, 0.16)
GLASS = finish("Blue glass", "185787", 0.62, 0.18)
BROWN = finish("Basalt", "62504a")
TAN = finish("Regolith", "bd996b")
RED = finish("Hazard", "d03b31")
MINT = finish("Medical", "68c59b")
GREEN = finish("Emergency", "56913c")
MAUVE = finish("Hydrogen", "8e67c5")
INDIGO = finish("Optics", "424379", 0.42)
LILAC = finish("Hot ceramic", "bbb3cd")
RUBY = finish("Escapement", "991a45", 0.27)
YELLOW = finish("Band", "ffc638")
verts, faces, colors = [], [], []
rng = random.Random(1777)


def add(points, surface, mat):
    base = len(verts)
    verts.extend(points)
    for face in surface:
        faces.append([base + i for i in face])
        colors.append(mat)


def box(c, size, mat, tilt=0.0, axis="Z"):
    c = Vector(c)
    rot = Matrix.Rotation(tilt, 3, axis)
    add(
        [
            c + rot @ Vector((x * size[0], y * size[1], z * size[2])) * 0.5
            for z in [-1, 1]
            for x, y in [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        ],
        [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]],
        mat,
    )


def beam(a, b, thick, mat):
    a, b = Vector(a), Vector(b)
    v = b - a
    rot = v.to_track_quat("Z", "Y").to_matrix()
    add(
        [
            a + v * z + rot @ Vector((x * thick, y * thick, 0.0)) * 0.5
            for z in [0, 1]
            for x, y in [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        ],
        [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]],
        mat,
    )


def drum(c, r, height, mat, axis=Z, hole=0.0, top=None, sides=24):
    center = Vector(c)
    rot = axis.to_track_quat("Z", "Y").to_matrix()
    end = top if top is not None else r
    rings = [(r, -0.5), (end, 0.5)]
    if hole:
        rings += [(hole, 0.5), (hole, -0.5)]
    points = []
    for radius, z in rings:
        for i in range(sides):
            angle = TAU * i / sides
            points.append(
                center + rot @ Vector((math.cos(angle) * radius, math.sin(angle) * radius, height * z))
            )
    walls = []
    for band in range(4 if hole else 1):
        lower, upper = band * sides, ((band + 1) % len(rings)) * sides
        for i in range(sides):
            j = (i + 1) % sides
            walls.append((lower + i, lower + j, upper + j, upper + i))
    if not hole:
        walls.extend([tuple(reversed(range(sides))), tuple(range(sides, sides * 2))])
    add(points, walls, mat)


def ring(c, r, width, mat, axis=Z, steps=24, turns=1, pitch=0):
    rot = axis.to_track_quat("Z", "Y").to_matrix()
    center = Vector(c)
    pts, surf = [], []
    for i in range(steps * turns + 1):
        a = TAU * i / steps
        for j in range(8):
            b = TAU * j / 8.0
            radial = r + width * math.cos(b)
            pts.append(
                center
                + rot
                @ Vector((radial * math.cos(a), radial * math.sin(a), width * math.sin(b) + pitch * i / steps))
            )
            if i == steps * turns:
                continue
            k, m = i * 8 + j, i * 8 + (j + 1) % 8
            surf.append((k, k + 8, m + 8, m))
    add(pts, surf, mat)


def studs(center, radius, count, r=0.05, mat=SILVER, axis=Z):
    rot = axis.to_track_quat("Z", "Y").to_matrix()
    for i in range(count):
        theta = TAU * i / count
        pos = Vector(center) + rot @ Vector((radius * math.cos(theta), radius * math.sin(theta), 0))
        drum(pos, r, 0.065, mat, axis, sides=6)


def label(c, w, mat, plane="front"):
    x, y, z = c
    if plane == "front":
        box(c, (w, 0.04, 0.2), mat)
        for dx in [-0.27, -0.15, 0.11]:
            box((x + w * dx, y - 0.022, z), (0.042, 0.026, 0.145), DARK)
    else:
        box(c, (w, 0.24, 0.03), mat)
        for dx in [-0.25, -0.1, 0.24]:
            box((x + w * dx, y, z + 0.018), (0.04, 0.18, 0.02), DARK)


def crate(accent, base=PEARL, width=1.7, depth=1.15, height=0.94, cross=False):
    box((0, 0, 0), (width, depth, height), GRAPH)
    box((0, 0, -0.04), (width + 0.02, depth + 0.035, height * 0.78), base)
    box((0, 0, height * 0.49), (width, depth, 0.14), base)
    for side in [-1, 1]:
        box((side * width * 0.38, 0, 0), (0.135, depth + 0.1, height + 0.21), accent)
        box((side * width * 0.38, -0.5 * depth - 0.04, 0), (0.22, 0.08, 0.19), DARK)
    if cross:
        box((0, 0, height * 0.5 + 0.075), (width * 0.49, 0.2, 0.06), RED)
        box((0, 0, height * 0.5 + 0.077), (0.2, depth * 0.69, 0.057), RED)
    else:
        label((0, 0, height * 0.5 + 0.085), width * 0.44, ORANGE if accent != ORANGE else SILVER, "top")
    label((0, -0.5 * depth - 0.025, 0), width * 0.43, WHITE)


def tube_pack(metal, count=3):
    centers = [(0, -0.26, -0.19), (0, 0.26, -0.19), (0, 0, 0.26)]
    if count == 1:
        centers = [(0, 0, 0)]
    for c in centers:
        drum(c, 0.25 if count > 1 else 0.43, 1.9, metal, X, hole=0.155 if count > 1 else 0.27)
    for dx in [-0.58, 0.58]:
        drum((dx, 0, 0), 0.56 if count > 1 else 0.48, 0.13, ORANGE, X, hole=0.47 if count > 1 else 0.41)


def bottle(col, tall=1.55, bottled=False):
    drum((0, 0, 0), 0.49, tall, PEARL if bottled else col)
    for sign in [-1, 1]:
        z = sign * tall * 0.5
        drum((0, 0, z), 0.51, 0.12, GRAPH)
        drum((0, 0, z - sign * 0.17), 0.504, 0.14, col if bottled else PEARL)
        if bottled:
            drum((0, 0, z - sign * 0.32), 0.506, 0.07, col)
    drum((0, 0, tall * 0.5 + 0.13), 0.42, 0.2, STEEL, top=0.21)
    drum((0, 0, tall * 0.5 + 0.3), 0.19, 0.18, col if bottled else ORANGE)
    drum((0.2, 0, tall * 0.5 + 0.3), 0.09, 0.26, BRASS, X)
    label((0.01, -0.5, 0.04), 0.44, WHITE if not bottled else col)
    if bottled:
        for dx in [-0.38, 0.38]:
            box((dx, 0, 0), (0.08, 1.04, tall + 0.16), GRAPH)
        box((0, 0, -tall * 0.5 - 0.09), (0.95, 0.95, 0.1), STEEL)


def plated(col, trim=GRAPH, count=3, cells=False):
    for i in range(count):
        y = i * 0.12
        box((0, y, 0.14 * i), (1.72, 1.21, 0.1), col)
        if cells:
            for dx in (-0.42, 0.42):
                for dy in (-0.29, 0.29):
                    box((dx, dy + y, 0.14 * i + 0.055), (0.79, 0.53, 0.06), trim)
    if not cells:
        for dx in [-0.57, 0.57]:
            box((dx, y, 0.14 * (count - 1) + 0.055), (0.1, 1.17, 0.022), trim)
        label((0.04, y - 0.24, 0.14 * (count - 1) + 0.06), 0.63, WHITE, "top")


def circuit(substrate, chip, processors=1, ribbon=False):
    box((0, 0, 0), (1.74, 1.35, 0.11), substrate)
    for side in [-1, 1]:
        for j in range(9):
            box((-0.68 + 0.17 * j, side * 0.6, 0.07), (0.095, 0.22, 0.044), GOLD)
        for j in [-1, 1]:
            drum((side * 0.78, 0.46 * j, 0.07), 0.047, 0.03, PEARL)
    for i in range(processors):
        x = (i + 0.5) * 1.21 / processors - 0.55
        box((x, 0, 0.18), (1.02 / processors, 0.74, 0.22), chip)
        box((x, 0, 0.295), (0.75 / processors, 0.51, 0.036), STEEL if chip == DARK else DARK)
        if processors == 1:
            label((x, -0.06, 0.324), 0.43, PEARL, "top")
    if ribbon:
        box((0, 0.74, 0.005), (0.6, 0.44, 0.068), COPPER)
        for dx in [-0.2, 0, 0.2]:
            box((dx, 0.78, 0.055), (0.07, 0.38, 0.045), GOLD)


def grit(col, accent):
    # A shallow sample tray with discrete granules.
    drum((0, 0, 0), 0.91, 0.42, GRAPH, hole=0.75, sides=8)
    drum((0, 0, 0.07), 0.77, 0.15, col, sides=8)
    drum((0, 0, 0.155), 0.93, 0.1, accent, hole=0.8, sides=8)
    for j in range(45):
        a, r = rng.random() * TAU, rng.random() ** 0.5 * 0.64
        pos = (math.cos(a) * r, math.sin(a) * r, 0.18 + 0.21 * (0.66 - r) + 0.16 * rng.random())
        drum(pos, rng.uniform(0.072, 0.15), 0.16, col if j % 4 else accent, top=0.07, sides=5)


def spool(color, side=PEARL, size=0.58):
    drum((0, 0, 0), size, 0.92, color, X)
    for d in [-0.39, -0.26, -0.13, 0, 0.13, 0.26, 0.39]:
        ring((d, 0, 0), size, 0.068, color, X)
    for s in [-1, 1]:
        drum((0.54 * s, 0, 0), size + 0.19, 0.13, side, X, hole=0.163)
        drum((0.67 * s, 0, 0), 0.29, 0.13, STEEL, X, hole=0.163)


def wheel(face, inner, tooth=0, steel=SILVER):
    drum((0, 0, 0), 0.81, 0.37, face, hole=0.41)
    drum((0, 0, 0.11), 0.46, 0.36, inner, hole=0.25)
    studs((0, 0, 0.195), 0.61, 8, 0.065, steel)
    if tooth:
        for i in range(tooth):
            a = i * TAU / tooth
            box((math.cos(a) * 0.87, math.sin(a) * 0.87, 0), (0.26, 0.23, 0.38), face, a)
    else:
        ring((0, 0, 0.19), 0.773, 0.044, steel)


def shaft(body, accent):
    drum((0, 0, 0), 0.23, 1.95, body, X)
    for sign in [-1, 1]:
        drum((0.51 * sign, 0, 0), 0.5, 0.29, accent, X)
        drum((0.71 * sign, 0, 0), 0.45, 0.1, STEEL, X)
    ring((0.68, 0, 0), 0.433, 0.05, body, X)


def engine_shell(base, belt):
    drum((0, 0, 0), 0.82, 1.09, base, top=0.34, hole=0.24)
    for z, r in [(-0.55, 0.84), (-0.21, 0.686), (0.49, 0.417)]:
        ring((0, 0, z), r, 0.05, belt)
    drum((0, 0, 0.72), 0.43, 0.32, STEEL)
    drum((0, 0, 0.91), 0.49, 0.11, belt)
    drum((0, 0, 1.06), 0.32, 0.28, GRAPH)
    for sign in [-1, 1]:
        drum((0.47 * sign, 0, 0.71), 0.087, 0.61, COPPER)
        ring((0.38 * sign, 0, 1.0), 0.2, 0.059, SILVER, X)


def part_model(part):
    # Oxygen and other fluids use coloured sample vessels. Bottled versions
    # have a white outer sleeve and a square protective transport frame.
    fluids = {
        "water": BLUE,
        "warm_water": ORANGE,
        "brine": TEAL,
        "oxygen": CYAN,
        "hydrogen": MAUVE,
        "air": MINT,
        "coolant": GREEN,
        "spent_coolant": ORANGE,
        "oxygen_liquid": BLUE,
        "hydrogen_liquid": INDIGO,
        "argon": COPPER,
        "distillate": SILVER,
        "nitrogen": YELLOW,
        "helium": GOLD,
    }
    gas = part.removeprefix("bottled_")
    if gas in fluids:
        bottle(fluids[gas], 1.9 if gas.endswith("_liquid") else 1.45, gas != part)
    elif part == "mineral_fines":
        # Gold flecks among the ochre smelter residue, in a tray with a folded lip.
        grit(TAN, GOLD)
        for x in [-0.95, 0.95]:
            box((x, -0.027, -0.07), (0.19, 0.512, 0.227), SILVER)
            box((x, -0.027, 0.044), (0.075, 0.368, 0.022), GRAPH)
    elif part == "frost":
        # Flat, ice-cemented regolith with a cut through the bright seam.
        for i in range(5):
            p = (0.15 * math.cos(1.6 * i), 0.11 * math.sin(1.6 * i), i * 0.115)
            drum(p, 0.96 - i * 0.064, 0.15, [GRAPH, SILVER, CYAN, WHITE, STEEL][i], sides=7)
        for i in range(5):
            box((i * 0.206 - 0.423, -0.07, 0.62), (0.175, 0.64, 0.18), [WHITE, MINT, WHITE, CYAN, PEARL][i], 0.38, "X")
    elif part == "oxy_housing":
        box((0, 0, 0), (1.34, 0.93, 1.25), STEEL)
        box((0, -0.045, 0), (1.29, 0.98, 1.21), WHITE)
        box((0, -0.54, 0), (1.18, 0.09, 1.09), GRAPH)
        drum((-0.18, -0.58, 0.13), 0.321, 0.106, SILVER, Y, hole=0.213)
        drum((0.334, -0.588, -0.281), 0.16, 0.145, ORANGE, Y, hole=0.094)
        for x in [-0.56, 0.56]:
            for z in [-0.52, 0.52]:
                drum((x, -0.596, z), 0.06, 0.08, COPPER, Y, sides=6)
        for i in range(6):
            box((i * 0.154 - 0.385, 0, 0.653), (0.068, 0.55, 0.08), GRAPH)
        for z in [-0.2, 0.23]:
            drum((0.722, 0, z), 0.139, 0.264, COPPER, X, hole=0.073)
    elif part in {"tank_mk2", "tank_mk3"}:
        triple = part == "tank_mk3"
        col = CYAN if triple else ORANGE
        for x in ([-0.513, 0, 0.513] if triple else [-0.268, 0.268]):
            drum((x, 0, 0), 0.247, 1.37, WHITE)
            drum((x, 0, 0.752), 0.245, 0.15, STEEL, top=0.103)
            drum((x, 0, 0.87), 0.105, 0.18, col)
            for z in [-0.602, 0.605]:
                drum((x, 0, z), 0.263, 0.128, GRAPH)
            drum((x, 0, 0.41), 0.256, 0.118, col)
        width = 1.56 if triple else 1.09
        for z in [-0.41, 0.23]:
            box((0, -0.239, z), (width, 0.11, 0.118), DARK)
            box((0, -0.30, z), (0.248, 0.048, 0.166), col)
        drum((0, 0, 0.895), 0.07, width, COPPER, X)
    elif part == "ration":
        box((0, 0, 0), (1.22, 0.39, 1.74), GOLD)
        box((0, -0.04, 0), (1.29, 0.38, 1.36), TEAL)
        box((0, -0.04, 0.615), (1.31, 0.39, 0.112), ORANGE)
        for z in [-0.914, 0.914]:
            box((0, 0, z), (1.29, 0.096, 0.162), SILVER)
            for i in range(15):
                box((i * 0.08 - 0.56, -0.051, z), (0.035, 0.02, 0.114), GRAPH)
        # Raised mess-kit emblem remains distinct from both the orange
        # emergency cell and the medical cross on the treatment case.
        for x in (-0.208, 0.212):
            box((x, -0.255, -0.134), (0.106, 0.045, 0.586), WHITE)
        box((-0.208, -0.255, 0.155), (0.312, 0.045, 0.128), WHITE)
        for x in (-0.327, -0.208, -0.089):
            box((x, -0.253, 0.319), (0.074, 0.047, 0.292), WHITE)
        drum((0.212, -0.26, 0.286), 0.183, 0.055, WHITE, Y)
        box((0, -0.236, -0.548), (0.875, 0.023, 0.049), GOLD)
    elif part in {"produce", "meal"}:
        if part == "meal":
            drum((0, 0, -0.252), 0.607, 0.49, PEARL, top=0.918)
            ring((0, 0, 0), 0.916, 0.047, GRAPH)
            drum((0, 0, 0.014), 0.843, 0.064, ORANGE)
            for i in range(10):
                a = 2.39996 * i
                r = 0.21 * math.sqrt(i)
                drum((math.cos(a) * r, math.sin(a) * r, 0.089), 0.137, 0.09, [GREEN, WHITE, TAN][i % 3], sides=7)
            drum((1.074, 0, -0.16), 0.04, 1.61, SILVER, Y)
            drum((1.074, -0.759, -0.159), 0.168, 0.047, SILVER)
        else:
            for i, c in enumerate([(-0.35, -0.27, 0), (0.336, -0.253, 0.12), (-0.09, 0.16, 0.36)]):
                pos = Vector(c)
                drum(pos, 0.301, 0.23, RUBY, top=0.329, sides=12)
                drum(pos - Z * 0.22, 0.118, 0.214, WHITE, top=0.302, sides=12)
                drum(pos + Z * 0.194, 0.323, 0.169, RED, top=0.14, sides=12)
                for j in range(4):
                    d = X * math.cos(i + 1.6 * j) + Y * math.sin(i + 1.6 * j)
                    beam(pos + Z * 0.215, pos + 0.18 * d + 0.512 * Z, 0.051, GREEN)
                    box(pos + 0.307 * d + 0.59 * Z, (0.201, 0.088, 0.547), GREEN if j % 2 else MINT, 0.55, Vector((-d.y, d.x, 0.0)))
    elif part in {"life_kit", "spent_kit"}:
        fresh = part == "life_kit"
        col = MINT if fresh else ORANGE
        crate(col, WHITE if fresh else GRAPH, 1.752, 1.017, 1.073)
        for x in [-0.404, 0, 0.404]:
            drum((x, -0.617, 0.271), 0.163, 0.225, STEEL, Y)
            drum((x, -0.738, 0.271), 0.124, 0.033, col if fresh else DARK, Y)
        for z in [-0.33, -0.216]:
            box((0, -0.543, z), (0.85, 0.04, 0.056), DARK if fresh else STEEL)
    elif part in {"morrow_probe", "sable_probe"}:
        radar = part == "morrow_probe"
        col = ORANGE if radar else TEAL
        box((0, 0, -0.24), (0.919, 0.885, 1.12), GRAPH)
        for sign in [-1, 1]:
            box((sign * 0.485, 0, -0.23), (0.113, 0.97, 1.19), PEARL)
            drum((0.436 * sign, 0, -0.24), 0.048, 1.12, COPPER, Y)
        box((0, -0.45, -0.37), (0.81, 0.119, 0.223), col)
        label((0, -0.46, -0.63), 0.52, WHITE)
        drum((0, 0, 0.47), 0.26, 0.27, STEEL)
        if radar:
            drum((0, 0, 0.735), 0.223, 0.347, PEARL, top=0.821)
            ring((0, 0, 0.917), 0.808, 0.058, col)
            drum((0, 0, 0.977), 0.089, 0.407, GRAPH)
        else:
            drum((0, 0, 0.711), 0.474, 1.1, col, Y)
            ring((0, -0.566, 0.711), 0.393, 0.074, WHITE, Y)
            drum((0, -0.568, 0.711), 0.323, 0.099, GLASS, Y)
    elif part == "frame":
        for dz in [0, 0.37]:
            for dy in [-0.55, 0.55]:
                box((0, dy, dz), (2.0, 0.125, 0.17), PEARL)
            for dx in [-0.94, 0.94]:
                box((dx, 0, dz), (0.12, 1.19, 0.17), SILVER)
            beam((-0.87, -0.5, dz), (0.87, 0.5, dz), 0.125, STEEL)
        for side in [-1, 1]:
            for dy in [-0.55, 0.55]:
                box((side * 0.89, dy, 0.17), (0.22, 0.2, 0.59), ORANGE)
                box((side * 0.89, dy, 0.454), (0.11, 0.1, 0.035), DARK)
    elif part == "plate":
        for i in range(3):
            y = i * 0.19
            box((0, y, 0.16 * i), (1.84, 1.28, 0.115), SILVER)
            box((0, y, 0.16 * i + 0.057), (1.48, 0.88, 0.055), STEEL)
        for x in [-0.64, 0.64]:
            for j in [-1, 1]:
                drum((x, y + 0.32 * j, 0.422), 0.065, 0.032, DARK)
        for x in [-0.31, 0, 0.31]:
            box((x, y, 0.417), (0.095, 0.73, 0.07), SILVER)
        box((-0.77, y, 0.4), (0.11, 1.22, 0.05), YELLOW)
    elif part == "tiles":
        for side in [-1, 1]:
            for j in [-1, 1]:
                for z in range(3):
                    box((side * 0.45, j * 0.45, 0.16 * z), (0.826, 0.826, 0.12), [BROWN, BRASS, TAN][z])
    elif part == "seal":
        for index in range(3):
            radius = 0.84 if index < 2 else 0.74
            ring((0.1 * index, 0, 0.205 * index), radius, 0.1, DARK)
            ring((0.1 * index, 0, 0.205 * index + 0.07), radius + 0.062, 0.033, ORANGE if index == 2 else STEEL)
    elif part in ["cell", "battery_cell", "cassette"]:
        col = {"cell": ORANGE, "battery_cell": BLUE, "cassette": MINT}[part]
        count = 1 if part == "cell" else 2
        for i in range(count):
            x = i * 1.38
            box((x, 0, 0), (1.29, 0.86, 1.44), GRAPH)
            box((x, 0, 0.02), (1.32, 0.89, 0.91), col)
            box((x, 0, -0.67), (1.34, 0.91, 0.1), STEEL)
            for dx in [-0.36, 0.36]:
                drum((x + dx, 0, 0.81), 0.186, 0.235, GOLD if dx < 0 else SILVER)
            box((x, -0.46, 0.14), (0.61, 0.044, 0.12), WHITE)
            box((x, -0.46, 0.14), (0.12, 0.045, 0.58), WHITE)
            box((x, -0.46, -0.29), (0.78, 0.044, 0.086), GRAPH)
    elif part == "cartridge":
        bottle(PEARL, 1.63)
        drum((0, 0, -0.11), 0.51, 0.25, ORANGE)
        ring((0, 0, 0.6), 0.49, 0.042, ORANGE)
    elif part == "liner":
        for i in range(3):
            box((0, 0, i * 0.235), (1.72, 1.32, 0.214), PEARL)
        for side in [-1, 1]:
            box((side * 0.55, 0, 0.24), (0.17, 1.39, 0.74), GRAPH)
            box((side * 0.55, -0.32, 0.608), (0.23, 0.27, 0.08), ORANGE)
        label((0, 0.22, 0.608), 0.67, ORANGE, "top")
    elif part == "regulator":
        drum((0, 0, 0), 0.56, 0.67, PEARL)
        for dx in [-0.66, 0.66]:
            drum((dx, 0, 0.04), 0.275, 0.54, BRASS, X)
            drum((dx * 1.33, 0, 0.04), 0.33, 0.16, STEEL, X, hole=0.17, sides=8)
        drum((0, 0, 0.407), 0.51, 0.16, ORANGE)
        drum((0, 0, 0.514), 0.385, 0.081, DARK)
        for i in range(7):
            a = i * 0.69 - 0.58
            box((0.32 * math.cos(a), 0.32 * math.sin(a), 0.56), (0.093, 0.044, 0.046), PEARL, a)
        box((0.067, 0.061, 0.57), (0.41, 0.065, 0.051), RED, 0.89)
        ring((0, 0, 0.56), 0.42, 0.035, SILVER)
    elif part == "crystal":
        for i, (x, y) in enumerate([(-0.4, -0.25), (0.34, -0.18), (0, 0.34)]):
            z = 0.96 + 0.28 * i
            drum((x, y, z * 0.5), 0.41, z, MAUVE, sides=5)
            drum((x, y, z + 0.27), 0.41, 0.55, LILAC, top=0.012, sides=5)
    elif part == "inclusion":
        drum((0, 0, 0), 0.78, 0.51, BROWN, top=0.81, sides=7)
        drum((0, 0, 0.32), 0.78, 0.24, GRAPH, hole=0.45, sides=7)
        for i in range(7):
            a = i * TAU / 7
            drum((0.28 * math.cos(a), 0.28 * math.sin(a), 0.42), 0.18, 0.41, GOLD, top=0.1, sides=5)
    elif part == "log":
        box((0, 0, 0), (1.42, 1.74, 0.17), GRAPH)
        box((0, 0, 0.12), (1.16, 1.49, 0.07), GLASS)
        for i in range(4):
            box((-0.09, 0.355 - 0.18 * i, 0.16), (0.71, 0.074, 0.033), CYAN)
        box((0.61, 0.42, 0.14), (0.19, 0.64, 0.11), ORANGE)
    elif part in METALS:
        body, band = METALS[part]
        if part == "nickel_bar":
            drum((0, 0, 0), 0.54, 1.88, body, X)
            drum((0.45, 0, 0), 0.56, 0.2, band, X)
        elif part in ["silicon", "graphite"]:
            drum((0, 0, 0), 0.42, 1.78, body, X, sides=8)
            for dx in [-0.67, 0.67]:
                drum((dx, 0, 0), 0.45, 0.12, band, X, sides=8)
        else:
            for y, z in [(-0.32, 0), (0.32, 0), (0, 0.44)]:
                box((0, y, z), (1.87, 0.55, 0.41), body)
                for dx in [-0.57, 0.57]:
                    box((dx, y, z), (0.133, 0.576, 0.44), band)
    elif part in ["anchor", "fasteners", "pin", "spindle"]:
        n = {"anchor": 2, "fasteners": 3, "pin": 1, "spindle": 1}[part]
        for j in range(n):
            y = j * 0.65
            drum((0, y, 0), 0.15, 1.71, STEEL, X)
            for dx in [-0.68, -0.51, -0.34, -0.17, 0.0]:
                ring((dx, y, 0), 0.156, 0.036, SILVER, X)
            drum((0.78, y, 0), 0.35, 0.21, ORANGE if part == "anchor" else SILVER, X, sides=6)
            if part == "pin":
                ring((0.94, 0, 0), 0.39, 0.09, GOLD, Y)
            if part == "spindle":
                drum((0.09, 0, 0), 0.46, 0.25, PEARL, X)
            if part == "anchor":
                drum((-0.82, y, 0), 0.082, 0.34, STEEL, X, top=0.17)
    elif part in ["tube", "capillary", "heat_pipe", "sleeve", "ferrule", "coupling", "jacketed_line"]:
        mat = {"heat_pipe": COPPER, "capillary": BRASS, "coupling": GOLD, "jacketed_line": BLUE}.get(
            part, SILVER
        )
        tube_pack(mat, 3 if part in ["tube", "heat_pipe", "capillary"] else 1)
        if part in ["jacketed_line", "ferrule", "coupling"]:
            drum((0, 0, 0), 0.58, 0.92, GRAPH if part == "jacketed_line" else mat, X, hole=0.37, sides=8)
    elif part in ["railstock", "strut", "beam", "truss", "extrusion", "bus"]:
        count = 2 if part in ["truss", "railstock", "bus"] else 1
        for i in range(count):
            y = i * 0.76
            for dz in [-0.33, 0.33]:
                box((0, y, dz), (2.12, 0.58, 0.115), COPPER if part == "bus" else SILVER)
            if part == "truss":
                for k in range(4):
                    h = 0.28 if k % 2 else -0.28
                    beam((k * 0.5 - 1, y, h), ((k + 1) * 0.5 - 1, y, -h), 0.126, ORANGE)
            else:
                box((0, y, 0), (2.0, 0.146, 0.69), STEEL)
        if part == "strut":
            for dy in [-0.254, 0.254]:
                box((0, dy, 0), (2.0, 0.09, 0.618), PEARL)
        if part == "railstock":
            for dx in [-0.7, 0.7]:
                box((dx, 0.38, -0.44), (0.24, 1.6, 0.15), DARK)
    elif part in ["chassis", "suspension", "hauler", "traction", "crawler"]:
        for dy in [-0.6, 0.6]:
            box((0, dy, 0.05), (2.17, 0.23, 0.32), STEEL)
            for dx in [-0.84, 0.84]:
                drum((dx, dy * 1.3, 0.02), 0.28, 0.28, ORANGE, Y)
                if part != "chassis":
                    drum((dx, dy * 1.6, 0.02), 0.43, 0.26, DARK if part != "traction" else SILVER, Y, hole=0.19)
            if part in ["hauler", "crawler"]:
                drum((0, dy * 1.6, 0.02), 0.43, 0.26, DARK, Y, hole=0.19)
        for dx in [-0.8, 0, 0.8]:
            box((dx, 0, 0.01), (0.157, 1.12, 0.19), PEARL)
        if part in ["hauler", "crawler"]:
            box((0, 0, 0.364), (1.54, 1.38, 0.476), PEARL if part == "crawler" else ORANGE)
            box((0.32, 0, 0.63), (0.58, 1.33, 0.21), GRAPH)
            if part == "crawler":
                drum((0, 0, 0.71), 0.12, 0.52, SILVER)
                box((0, 0, 1.04), (0.31, 0.63, 0.24), BLUE)
    elif part in [
        "gasket",
        "seal_kit",
        "bearing",
        "gear",
        "flange",
        "jewel",
        "rim",
        "bit",
        "blank",
        "adapter",
        "coupler",
        "gimbal",
        "encoder_disc",
        "rotor",
        "armature",
        "stator",
        "impeller",
        "turbine",
        "injector",
    ]:
        if part in ["bearing", "jewel"]:
            wheel(SILVER, RUBY if part == "jewel" else GRAPH, 0, GOLD if part == "jewel" else STEEL)
        elif part in ["flange", "gasket", "adapter", "coupler", "blank", "encoder_disc", "injector"]:
            face = {
                "gasket": BRASS,
                "adapter": PEARL,
                "coupler": GOLD,
                "encoder_disc": INDIGO,
                "injector": COPPER,
            }.get(part, SILVER)
            drum((0, 0, 0), 0.83, 0.27, face, hole=0.55 if part not in ["blank", "injector"] else 0)
            if part != "blank":
                studs((0, 0, 0.139), 0.68, 14 if part == "encoder_disc" else 8, 0.075, DARK)
            if part == "adapter":
                drum((0, 0, 0.28), 0.71, 0.28, GRAPH, hole=0.5)
                drum((0, 0, 0.46), 0.743, 0.11, ORANGE, hole=0.59)
            if part == "injector":
                studs((0, 0, 0.14), 0.37, 8, 0.069, STEEL)
        elif part == "gear":
            wheel(STEEL, SILVER, 13, DARK)
        elif part == "bit":
            wheel(BRASS, PEARL, 8)
            for j in range(8):
                a = j * TAU / 8
                drum((0.86 * math.cos(a), 0.86 * math.sin(a), 0.277), 0.105, 0.245, SILVER, top=0.038, sides=6)
        elif part in ["impeller", "rotor", "turbine"]:
            m = {"impeller": SILVER, "rotor": STEEL, "turbine": BRASS}[part]
            drum((0, 0, 0), 0.886, 0.18, GRAPH, hole=0.23)
            n = {"impeller": 7, "rotor": 10, "turbine": 13}[part]
            for i in range(n):
                a = i * TAU / n
                box((0.54 * math.cos(a), 0.54 * math.sin(a), 0.218), (0.676, 0.091, 0.302), m, a + 0.48)
            drum((0, 0, 0.32), 0.26, 0.49, ORANGE if part == "impeller" else SILVER, top=0.12)
        elif part == "gimbal":
            ring((0, 0, 0), 0.92, 0.083, STEEL, X)
            ring((0, 0, 0), 0.734, 0.094, ORANGE, Y)
            ring((0, 0, 0), 0.496, 0.121, PEARL)
            drum((0, 0, 0), 0.275, 0.27, DARK)
        elif part in ["armature", "stator"]:
            drum((0, 0, 0), 0.89, 0.37, STEEL, hole=0.65)
            for i in range(10):
                a = i * TAU / 10
                box((0.657 * math.cos(a), 0.657 * math.sin(a), 0), (0.409, 0.223, 0.553), COPPER, a)
            if part == "armature":
                drum((0, 0, 0), 0.403, 0.901, DARK)
        elif part == "seal_kit":
            crate(ORANGE, GRAPH)
        else:
            wheel(DARK if part == "rim" else SILVER, ORANGE)
            if part == "rim":
                ring((0, 0, 0), 0.819, 0.122, STEEL)
                studs((0, 0, 0.179), 0.738, 20, 0.084, GRAPH)
    elif part in ["axle", "blade"]:
        shaft(STEEL, SILVER)
        if part == "blade":
            box((0, 0, 0.43), (1.2, 0.41, 0.72), PEARL, 0.18, "X")
    elif part == "spring":
        ring((-0.91, 0, 0), 0.455, 0.075, SILVER, X, 24, 7, 0.258)
    elif part in ["bracket", "magnet"]:
        box((0, 0.42, 0.34), (1.8, 0.221, 0.788), SILVER if part == "bracket" else GRAPH)
        box((0, 0, 0), (1.8, 1.09, 0.2), STEEL if part == "bracket" else GRAPH)
        for side in [-1, 1]:
            if part == "magnet":
                box((side * 0.707, 0, 0.23), (0.424, 1.22, 0.631), BLUE if side > 0 else RED)
            else:
                drum((side * 0.53, -0.17, 0.102), 0.112, 0.025, DARK)
    elif part in [
        "fin",
        "radiator",
        "heat_sink",
        "regenerator",
        "grating",
        "condenser",
        "mesh",
        "thermocouple",
    ]:
        col = {"radiator": BLUE, "heat_sink": SILVER, "condenser": COPPER, "regenerator": BRASS}.get(
            part, STEEL
        )
        for side in [-1, 1]:
            box((0, side * 0.65, 0), (1.94, 0.164, 0.333), PEARL if part != "grating" else ORANGE)
        height = 0.17 if part in ["mesh", "grating", "thermocouple"] else 0.543
        for i in range(9):
            box((i * 0.212 - 0.853, 0, 0), (0.086, 1.24, height), col)
        if part in ["mesh", "grating"]:
            for i in range(5):
                box((0, i * 0.24 - 0.477, 0), (1.9, 0.087, 0.155), SILVER)
        if part in ["radiator", "condenser", "thermocouple"]:
            for y in [-0.32, 0.32]:
                drum((0, y, 0.251), 0.094, 2.11, COPPER, X)
    elif part in ["nozzle", "throat", "chamber", "engine", "launch_core", "tanker", "service"]:
        if part in ["tanker", "launch_core", "service"]:
            drum((0, 0, 0.03), 0.589, 1.85, PEARL)
            for z in [-0.8, -0.51, 0.49, 0.82]:
                drum((0, 0, z), 0.61, 0.134, GRAPH)
            drum((0, 0, 0.95), 0.536, 0.26, ORANGE, top=0.34)
            drum((0, 0, -1.12), 0.462, 0.34, STEEL, top=0.223)
            if part == "service":
                for dy in [-1, 1]:
                    box((0, dy * 0.98, 0), (0.156, 0.893, 0.108), SILVER)
                    box((0, dy * 1.31, 0), (0.62, 0.78, 0.121), GLASS)
            if part == "tanker":
                for s in [-1, 1]:
                    drum((0.557 * s, 0, -0.03), 0.22, 1.225, TAN)
                    ring((0.557 * s, 0, 0.28), 0.222, 0.04, GRAPH)
        else:
            engine_shell(
                {"chamber": COPPER, "throat": PEARL, "engine": STEEL}.get(part, GRAPH),
                GOLD if part == "engine" else SILVER,
            )
    elif part in ["wire", "rope", "fibre", "wick", "winding"]:
        spool(
            {"wire": SILVER, "rope": STEEL, "fibre": BRASS, "wick": PEARL, "winding": COPPER}.get(part, GRAPH),
            {"wire": ORANGE, "rope": YELLOW, "fibre": PEARL, "wick": BLUE, "winding": GRAPH}.get(part, STEEL),
        )
    elif part in ["hose", "harness", "coil", "cable", "umbilical", "contact"]:
        col = {
            "hose": DARK,
            "harness": GOLD,
            "coil": COPPER,
            "cable": ORANGE,
            "umbilical": BLUE,
            "contact": SILVER,
        }[part]
        ring((0, 0, 0), 0.73, 0.102, col, Z, 32, 3, 0.19)
        for dx in [-0.72, 0.72]:
            box((dx, 0, 0.29), (0.24, 0.19, 0.779), GRAPH if col != DARK else PEARL)
        if part != "coil":
            drum((0.72, -0.24, 0.0), 0.167, 0.43, SILVER, Y, hole=0.087)
    elif part in ["lenses", "optic", "mirror", "mirror_blank", "wafer", "substrate", "mask"]:
        top = {
            "lenses": GLASS,
            "mirror": SILVER,
            "wafer": MAUVE,
            "mask": INDIGO,
            "mirror_blank": STEEL,
            "substrate": TEAL,
        }.get(part, CYAN)
        drum((0, 0, 0), 0.828, 0.283, SILVER)
        drum((0, 0, 0.165), 0.789, 0.129, top, top=0.695)
        ring((0, 0, 0.177), 0.788, 0.043, PEARL)
        if part in ["wafer", "substrate", "mask"]:
            for i in range(-2, 3):
                width = math.sqrt(0.695**2 - (i * 0.211) ** 2) * 2
                box((0, i * 0.211, 0.228), (width, 0.024, 0.023), SILVER)
                box((i * 0.211, 0, 0.228), (0.024, width, 0.023), SILVER)
        else:
            box((-0.375, 0.229, 0.244), (0.43, 0.071, 0.02), WHITE, 0.55)
    elif part in ["camera", "tracker", "sensor", "beacon", "instrument", "imu", "encoder", "diode"]:
        accent = {
            "camera": BLUE,
            "tracker": ORANGE,
            "sensor": MINT,
            "beacon": RED,
            "instrument": GOLD,
            "imu": CYAN,
            "encoder": MINT,
            "diode": SILVER,
        }[part]
        box((0, 0.169, 0), (1.45, 1.16, 1.08), PEARL if part not in ["sensor", "imu"] else GRAPH)
        box((0, 0.179, 0.58), (1.33, 0.82, 0.137), accent)
        label((0.173, 0.158, 0.663), 0.733, WHITE, "top")
        drum((0, -0.497, 0), 0.472, 0.382, DARK, Y)
        drum((0, -0.68, 0), 0.43, 0.16, STEEL, Y)
        drum((0, -0.789, 0), 0.356, 0.09, GLASS, Y)
        ring((0, -0.843, 0), 0.312, 0.039, CYAN if part != "beacon" else RED, Y)
        if part in ["instrument", "tracker", "beacon"]:
            drum((0.492, 0.451, 0.952), 0.055, 0.78, STEEL)
            drum((0.492, 0.451, 1.333), 0.114, 0.16, accent)
        if part == "beacon":
            drum((0, 0.18, 0.93), 0.361, 0.65, RED, top=0.257)
    elif part in CIRCUITS:
        circuit(*CIRCUITS[part])
    elif part in ["anode", "cathode", "capacitor", "cylinder", "fuse", "pellet"]:
        accent = {
            "anode": GRAPH,
            "cathode": COPPER,
            "capacitor": BLUE,
            "cylinder": PEARL,
            "fuse": RED,
            "pellet": STEEL,
        }.get(part, SILVER)
        for dx in [-0.397, 0.397]:
            drum((dx, 0, 0), 0.348, 1.24, accent)
            drum((dx, 0, 0.606), 0.353, 0.139, SILVER)
            drum((dx, 0, 0.722), 0.107, 0.214, GOLD)
            drum((dx, 0, -0.533), 0.354, 0.19, GRAPH)
            label((dx, -0.35, 0.122), 0.395, PEARL)
    elif part in [
        "flight_rack",
        "avionics",
        "controller",
        "guidance",
        "transceiver",
        "breaker_box",
        "inverter",
        "heat_core",
        "fuel_cell",
        "pack",
        "suit_pack",
        "oxygenator",
        "cryoloop",
        "air_loop",
        "transfer",
    ]:
        col = {
            "flight_rack": BLUE,
            "avionics": TEAL,
            "inverter": SILVER,
            "breaker_box": YELLOW,
            "pack": ORANGE,
            "controller": MINT,
            "transceiver": BLUE,
            "guidance": MAUVE,
            "heat_core": RED,
            "fuel_cell": CYAN,
            "suit_pack": YELLOW,
            "oxygenator": CYAN,
            "air_loop": PEARL,
            "transfer": STEEL,
            "cryoloop": BLUE,
        }.get(part, GOLD)
        box((0, 0, 0), (1.366, 1.21, 1.49), GRAPH)
        for dx in [-0.687, 0.687]:
            box((dx, 0, 0), (0.127, 1.33, 1.637), PEARL)
        for dz in [-0.495, 0, 0.495]:
            box((0, -0.56, dz), (1.213, 0.24, 0.384), col)
            box((0.243, -0.695, dz), (0.482, 0.093, 0.139), GRAPH)
            for x in [-0.446, -0.291]:
                drum((x, -0.71, dz), 0.054, 0.032, WHITE, Y)
        if part in ["suit_pack", "oxygenator", "transfer", "air_loop", "cryoloop"]:
            for dx in [-0.887, 0.887]:
                drum((dx, 0, 0), 0.252, 1.307, PEARL)
                drum((dx, 0, 0.121), 0.268, 0.218, col)
        if part in ["transceiver", "guidance", "flight_rack"]:
            for dx in [-0.592, 0.592]:
                drum((dx, 0, 1.0), 0.067, 0.75, SILVER)
        label((0, 0, 0.755), 0.733, PEARL, "top")
    elif part in [
        "motor",
        "stirling",
        "alternator",
        "servo",
        "pump",
        "turbopump",
        "drive",
        "manifold",
        "valves",
        "relief",
        "scrubber",
        "vacuum_jacket",
        "bellows",
        "dust_boot",
        "breaker",
    ]:
        accent = {
            "motor": ORANGE,
            "pump": CYAN,
            "turbopump": GOLD,
            "stirling": BRASS,
            "alternator": BLUE,
            "servo": TEAL,
            "drive": PEARL,
            "scrubber": MINT,
            "vacuum_jacket": YELLOW,
            "dust_boot": STEEL,
            "breaker": RED,
            "valves": CYAN,
        }.get(part, COPPER)
        body = PEARL if part not in ["motor", "bellows", "dust_boot", "vacuum_jacket"] else GRAPH
        drum((0, 0, 0), 0.642, 1.355, body, X)
        for x in [-0.587, 0.587]:
            drum((x, 0, 0), 0.691, 0.157, accent, X)
        count = 5 if part in ["motor", "bellows", "alternator", "dust_boot"] else 3
        for i in range(count):
            ring(((i - (count - 1) * 0.5) * 0.833 / count, 0, 0), 0.632, 0.054, STEEL, X)
        drum((0.713, 0, 0), 0.482, 0.168, STEEL, X)
        studs((0.812, 0, 0), 0.368, 6, 0.054, SILVER, X)
        drum(
            (0.91, 0, 0), 0.19, 0.37, BRASS if part == "pump" else SILVER, X, hole=0.1 if part == "pump" else 0
        )
        if part in ["pump", "turbopump", "manifold", "relief", "valves"]:
            drum((0, 0, 0.69), 0.239, 0.415, SILVER)
            drum((0, 0, 0.916), 0.305, 0.133, accent, hole=0.155)
            if part in ["valves", "relief"]:
                ring((0, 0, 1.136), 0.409, 0.054, RED)
        if part == "motor":
            box((0, -0.36, 0.497), (0.748, 0.438, 0.323), ORANGE)
    elif part in ["tank", "dewar", "drum", "oxygen_pack", "inert_pack"]:
        bottle(
            {"tank": SILVER, "dewar": GOLD, "drum": STEEL, "oxygen_pack": BLUE, "inert_pack": YELLOW}[part],
            1.35,
            part in ["tank", "inert_pack"],
        )
    elif part in GRANULES:
        grit(*GRANULES[part])
    elif part in SHEETS:
        plated(*SHEETS[part])
    elif part in LIQUIDS:
        bottle(LIQUIDS[part], 1.247)
    elif part in CRATES:
        crate(*CRATES[part])
    else:
        raise ValueError(f"No model for {part}")


METALS = {
    "alloy": (SILVER, BLUE),
    "invar": (STEEL, MAUVE),
    "iron": (BRASS, GRAPH),
    "steel": (STEEL, YELLOW),
    "nickel_bar": (SILVER, PEARL),
    "silicon": (INDIGO, ORANGE),
    "graphite": (GRAPH, STEEL),
    "superalloy": (TAN, COPPER),
    "titanium": (LILAC, TEAL),
}
CIRCUITS = {
    "board": (TEAL, DARK, 3, False),
    "chip": (BLUE, DARK, 1, False),
    "circuit": (TEAL, DARK, 2, False),
    "memory": (GREEN, GRAPH, 4, True),
    "oscillator": (GRAPH, SILVER, 1, True),
    "processor": (GRAPH, GOLD, 1, False),
    "radiation_chip": (RED, SILVER, 2, True),
}
GRANULES = {
    "aggregate": (TAN, BROWN),
    "carbon": (DARK, STEEL),
    "dopant": (INDIGO, MAUVE),
    "magnetite": (STEEL, BRASS),
    "polymer": (PEARL, BLUE),
    "salts": (WHITE, TAN),
    "shard": (GLASS, CYAN),
    "slag": (BROWN, STEEL),
    "sorbent": (MINT, PEARL),
    "sulphate": (YELLOW, PEARL),
    "zirconia": (WHITE, LILAC),
    "zirconium": (SILVER, COPPER),
}
SHEETS = {
    "aerogel": (CYAN, PEARL, 2),
    "biomat": (BROWN, GREEN, 1, True),
    "blanket": (BROWN, YELLOW, 4),
    "block": (BRASS, TAN, 5, True),
    "bulkhead": (SILVER, GRAPH, 1, True),
    "ceramic": (PEARL, BRASS, 3, True),
    "cermet": (LILAC, STEEL, 2, True),
    "clad": (LILAC, PEARL, 3),
    "cloth": (PEARL, ORANGE, 4),
    "collector": (SILVER, GLASS, 1, True),
    "felt": (BROWN, TAN, 4),
    "filter": (BLUE, PEARL, 2, True),
    "foil": (GOLD, STEEL, 2),
    "gauze": (WHITE, RED, 2),
    "glass": (GLASS, CYAN, 2),
    "grow_bed": (GREEN, BROWN, 3, True),
    "insulation": (COPPER, TAN, 3, True),
    "liner_hot": (BRASS, RED, 2),
    "membrane": (MINT, TEAL, 2),
    "pad": (PEARL, GRAPH, 3, True),
    "panel": (STEEL, PEARL, 2, True),
    "photoresist": (MAUVE, WHITE, 1),
    "porcelain": (PEARL, BLUE, 3),
    "rubber": (DARK, ORANGE, 3),
    "separator_film": (TEAL, PEARL, 1),
    "shield": (GRAPH, YELLOW, 4, True),
    "tps": (TAN, GRAPH, 2, True),
    "vacuum_foil": (SILVER, GOLD, 2),
}
LIQUIDS = {
    "ammonia": TEAL,
    "clean_water": CYAN,
    "electrolyte": MAUVE,
    "gel": MINT,
    "mortar": BRASS,
    "nutrient": GREEN,
    "resin": ORANGE,
    "silane": GOLD,
    "solvent": YELLOW,
}
CRATES = {
    "housing": (GRAPH, SILVER),
    "jacket": (GOLD, PEARL),
    "medical": (MINT, PEARL, 1.71, 1.22, 1.0, True),
    "toolkit": (GRAPH, ORANGE),
    "tracking_kit": (BLUE, SILVER),
}


def tile(n, key):
    verts.clear()
    faces.clear()
    colors.clear()
    part_model(key)
    points = [STUDIO @ v for v in verts]
    low = Vector(min(v[i] for v in points) for i in range(3))
    high = Vector(max(v[i] for v in points) for i in range(3))
    center = (low + high) * 0.5
    span = high - low
    scale = 0.885 / max(span.x, span.y)
    mesh = bpy.data.meshes.new(key)
    mesh.from_pydata([p - center for p in points], [], faces)
    for mat in palette:
        mesh.materials.append(mat)
    for p, color in zip(mesh.polygons, colors):
        p.material_index = color
    mesh.update()
    obj = bpy.data.objects.new(key, mesh)
    scene.collection.objects.link(obj)
    obj.scale = Vector((scale, scale, scale))
    obj.location = Vector(((n % GRID) - (GRID - 1) * 0.5, (GRID - 1) * 0.5 - (n // GRID), 0))
    if len(points) < 12000:
        bevel = obj.modifiers.new("Edge highlights", "BEVEL")
        bevel.width = 0.016 if PLATE else 0.024
        bevel.segments = 2 if PLATE else 1
        bevel.limit_method = "ANGLE"
        bevel.angle_limit = 0.53
        bevel.harden_normals = True
        bevel.use_clamp_overlap = True
    print(f"FIELD-PART {n} {key} {len(points)}", flush=True)


# The same names appear in the in-game swatch table, which is generated
# here alongside the sheet so it cannot drift when a new component arrives.
ITEMS = """
adapter aerogel aggregate air air_loop alloy alternator ammonia anchor
anode argon armature avionics axle battery_cell beacon bearing bellows
biomat bit blade blank blanket block board bottled_air bottled_argon
bottled_brine bottled_coolant bottled_distillate bottled_helium bottled_hydrogen bottled_hydrogen_liquid bottled_nitrogen bottled_oxygen bottled_oxygen_liquid
bottled_spent_coolant bottled_water bracket breaker breaker_box brine bulkhead bus cable
camera capacitor capillary carbon cartridge cassette cathode cell ceramic
cermet chamber chassis chip circuit clad clean_water cloth coil
collector condenser contact controller coolant coupler coupling crawler cryoloop
crystal cylinder dewar diode distillate dopant drive drum dust_boot
electrolyte encoder encoder_disc engine extrusion fasteners felt ferrule fibre
filter fin flange flight_rack foil frame fuel_cell fuse gasket
gauze gear gel gimbal glass graphite grating grow_bed guidance
harness hauler heat_core heat_pipe heat_sink helium hose housing hydrogen
hydrogen_liquid impeller imu inclusion inert_pack injector instrument insulation invar
inverter iron jacket jacketed_line jewel launch_core lenses liner liner_hot
log magnet magnetite manifold mask medical membrane memory mesh
mirror mirror_blank mortar motor nickel_bar nitrogen nozzle nutrient optic
oscillator oxygen oxygen_liquid oxygen_pack oxygenator pack pad panel pellet
photoresist pin plate polymer porcelain processor pump radiation_chip radiator
railstock regenerator regulator relief resin rim rope rotor rubber
salts scrubber seal seal_kit sensor separator_film service servo shard
shield silane silicon slag sleeve solvent sorbent spent_coolant spindle
spring stator steel stirling strut substrate suit_pack sulphate superalloy
suspension tank tanker thermocouple throat tiles titanium toolkit tps
tracker tracking_kit traction transceiver transfer truss tube turbine turbopump
umbilical vacuum_foil vacuum_jacket valves wafer water wick winding wire
zirconia zirconium
frost oxy_housing warm_water tank_mk2 tank_mk3 ration produce meal life_kit spent_kit morrow_probe sable_probe mineral_fines
""".split()

if PLATE:
    studies = """
        frame plate titanium iron ceramic water oxygen
        cable clad seal anchor steel fibre alloy
        foil bearing drive winding toolkit hydrogen nitrogen
        resin mesh coolant cathode battery_cell fuel_cell scrubber
        medical substrate chip controller lenses shield vacuum_jacket
        rotor alternator oxygen_liquid camera gear pack flight_rack
        instrument crystal inclusion log transceiver motor processor
    """.split()
    assert set(studies).issubset(ITEMS), set(studies).difference(ITEMS)
    ITEMS = studies
assert len(set(ITEMS)) == len(ITEMS) <= GRID**2
for i, key in enumerate(ITEMS):
    tile(i, key)
bpy.ops.render.render(write_still=True)

if PLATE:
    # Never overwrite the pack's complete swatch index with a subset.
    print("Folio",PLATE," ".join(ITEMS))
else:
    target = OUTPUT / "swatches.gd" if "LF_FRAMES" in os.environ else ROOT / "scripts/frontier/ui/swatches.gd"
    with target.open("w") as f:
        f.write("""extends RefCounted
## Addresses for the fabrication drawings. Generated with art/ui/components.py.
const Minerals:=preload("res://scripts/frontier/ui/mineral_icons.gd")
const SHEET:=preload("res://assets/identity/components.png")
const COLUMNS:=16
const TILE:=256
const INDEX:={
""")
        for i in range(0, len(ITEMS), 5):
            f.write("\t" + ",".join(f'"{name}":{i + j}' for j, name in enumerate(ITEMS[i : i + 5])) + ",\n")
        f.write("""}

static func draw(canvas:Control,key:String,box:Rect2)->void:
	if key in preload("res://scripts/frontier/orbit/freight_prints.gd").KEYS:
		preload("res://scripts/frontier/orbit/freight_prints.gd").draw(canvas,key,box)
		return
	if key in preload("res://scripts/frontier/range/reliefs.gd").KIT:
		preload("res://scripts/frontier/ui/prints.gd").draw(canvas,key,box)
		return
	if key in Minerals.INDEX:
		Minerals.draw(canvas,key,box)
		return
	var i:int=INDEX.get(key,-1)
	if i<0:return
	var uv:=Rect2(Vector2(i%COLUMNS,i/COLUMNS)*TILE,Vector2.ONE*TILE)
	var side:=Vector2.ONE*minf(box.size.x,box.size.y)
	canvas.draw_texture_rect_region(SHEET,Rect2(box.get_center()-side*.5,side),uv)
""")
