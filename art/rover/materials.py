"""Kestrel S6 vacuum-rated finishes. Colours are sRGB. No external texture inputs."""
import bpy
from geometry import MATERIALS

# Base dye, metalness, microfacet roughness, self-luminous intensity, alpha
PALETTE = {
    'Ceramic':       ('EBE8D9', .25, .33, 0, 1),
    'Porcelain':     ('FBFAEF', .15, .28, 0, 1),
    'Bone':          ('C7C5B9', .31, .38, 0, 1),
    'Graphite':      ('252934', .44, .36, 0, 1),
    'Gunmetal':      ('454C58', .72, .37, 0, 1),
    'Titanium':      ('9EA6AE', .80, .32, 0, 1),
    'Nickel':        ('D7D9D7', .86, .26, 0, 1),
    'SpringMesh':    ('686D73', .79, .49, 0, 1),
    'Ceramet':       ('87837A', .69, .53, 0, 1),
    'Seal':          ('11141A', .04, .67, 0, 1),
    'Void':          ('090A10', .06, .91, 0, 1),
    'Amber':         ('FF7D27', .30, .30, 0, 1),
    'Red':           ('DB4116', .16, .34, 0, 1),
    'Copper':        ('BC682A', .72, .34, 0, 1),
    'MLI':           ('D78B44', .83, .38, 0, 1),
    'Aramid':        ('76634D', .06, .81, 0, 1),
    'Fabric':        ('313941', .05, .83, 0, 1),
    'Dash':          ('0A1821', .06, .64, .055, 1),
    'Solar':         ('102340', .52, .27, 0, 1),
    'Glass':         ('41667C', .12, .176, 0, .28),
    # Matte, untextured transfer media keep the stroke contrast on a glint.
    'CharcoalInk':   ('14191F', .015, .91, 0, 1),
    'WarmPrint':     ('F0EAD5', .012, .81, 0, 1),
    'SafetyPrint':   ('FF8B2B', .016, .74, 0, 1),
    'Optic':         ('17364D', .82, .12, 0, 1),
    'Lamp':          ('FFFBED', .03, .24, 3.5, 1),
    'Aqua':          ('48F7DD', .07, .27, 2.65, 1),
    'Readout':       ('C2F6FB', .05, .22, 1.60, 1),
    'Alert':         ('FF4E0E', .14, .30, 2.80, 1),
    'Regolith':      ('464852', .01, .91, 0, 1),
}


def linear(hexcode):
    def channel(c):
        v = int(c,16) / 255
        return v / 12.92 if v < .04045 else ((v+.055)/1.055)**2.4
    return tuple(channel(hexcode[i:i+2]) for i in (0,2,4))


def create():
    for name, (hexcode, metal, rough, power, alpha) in PALETTE.items():
        mat = bpy.data.materials.new("K6_"+name)
        mat.use_nodes = True
        bs = mat.node_tree.nodes.get("Principled BSDF")
        color = linear(hexcode)
        mat.diffuse_color = (*color,alpha)
        mat.roughness = rough
        mat.metallic = metal
        bs.inputs['Base Color'].default_value = (*color,1)
        bs.inputs['Roughness'].default_value = rough
        bs.inputs['Metallic'].default_value = metal
        bs.inputs['Alpha'].default_value = alpha
        if power:
            bs.inputs['Emission Color'].default_value = (*color,1)
            bs.inputs['Emission Strength'].default_value = power
        if alpha<1:
            mat.surface_render_method = 'BLENDED'
        mat.use_backface_culling = alpha == 1
        MATERIALS[name] = mat
