"""Industrial coats and cut alloy. Seeded workshop surfaces, no disk images."""
import bpy
import numpy as np
from finish import linear, pair, wave
from fabricate import MATERIALS, UV_REPEAT


def maps():
    """Coating abrasion, long milling marks and a separate basalt chip surface."""
    n=1024
    rng=np.random.default_rng(49131)
    a,b=np.meshgrid(np.arange(n,dtype='float32')/n,np.arange(n,dtype='float32')/n)
    grit=wave(rng,n,288,352)
    scale=wave(rng,n,13,11)
    dark=wave(rng,n,61,63)
    brush=wave(rng,n,5,663)
    pits=np.maximum(wave(rng,n,206,229)-1.74,0)
    # A few discontinuous wear lines, with the same height and roughness imprint.
    scuff=np.zeros_like(scale)
    for i in range(29):
        u,v=rng.uniform(0,1,2)
        length=rng.uniform(.013,.172)
        width=rng.uniform(.00038,.0018)
        dx,dy=(a-u+.5)%1-.5,(b-v+.5)%1-.5
        theta=rng.normal(.05,.27)
        x=dx*np.cos(theta)+dy*np.sin(theta)
        y=dy*np.cos(theta)-dx*np.sin(theta)
        scuff+=np.clip(1-(x/length)**2-(y/width)**2,0,1)
    coat=pair('Machine',.041*scale+.018*grit+.022*brush-.176*scuff-.069*pits,
              .431+.045*scale+.021*dark+.011*grit+.106*scuff+.058*pits,.096)
    alloy=pair('CutMetal',.018*grit+.037*brush+.041*scale-.15*scuff,
               .291+.048*scale+.022*brush+.041*dark+.148*scuff,.863)
    rock=pair('Basalt',.219*grit+.769*dark+.284*np.maximum(0,scale)-.356*pits,
              .871+.023*grit+.044*dark+.059*scale,.025)
    return {'paint':coat,'metal':alloy,'mineral':rock}


PALETTE={
    # Hex colour, roughness, metallic factor, optional surface class and repeat.
    'shell':('E5E3D7',.41,.1,'paint',.653),
    'linen':('C8C7BD',.44,.1,'paint',.92),
    'shadow':('999FA4',.44,.1,'paint',.84),
    'graphite':('38444C',.46,.1,'paint',.67),
    'slate':('626D75',.48,.1,'paint',.78),
    'blue':('335662',.46,.1,'paint',.956),
    'bay':('E46825',.39,.1,'paint',1.29),
    'brick':('AB4922',.53,.1,'paint',.71),
    'mint':('3D9D9E',.4,.21,'paint',1.074),
    'iron':('626D7A',.31,.84,'metal',1.48),
    'bright':('CED0CE',.27,.8,'metal',.96),
    'titanium':('ADAAA2',.33,.88,'metal',.77),
    'brass':('CE914B',.31,.86,'metal',1.4),
    'copper':('BE6F34',.34,.83,'metal',1.56),
    'rubber':('192128',.665,.02),
    'chute':('242A31',.52,.36),
    'void':('0C1115',.88,0),
    'smoke':('1B2631',.126,.21),
    'seal':('20454A',.21,.31),
    'orange':('F07625',.311,.25),
    'saffron':('FAC250',.42,.13),
    'white':('EEF3EA',.389,.028),
    'ink':('202C32',.55,.06),
    'basalt':('555557',.87,.025,'mineral',2.81),
    'gravel':('8A817B',.87,.025,'mineral',3.19),
    'dust':('A29C96',.87,.025,'mineral',3.43),
    'ore':('916343',.88,.03,'mineral',3.61),
    'ice':('91C3CB',.483,.15,'paint',1.415),
    'aqua':('68EDDE',.258,.005,'',1,1.92),
    'crest':('4FBDBB',.31,.03,'',1,.41),
    'green':('96F498',.28,.014,'',1,1.47),
    'dim':('4B7482',.323,.16,'',1,.32),
    'soft':('F6DFC6',.39,.01,'',1,2.93),
    'task':('FFF8EF',.29,.015,'',1,4.5),
    'gold':('FFB04E',.33,.05,'',1,1.37),
    'hot':('FF742D',.295,.038,'',1,3.71),
    'ember':('FC411A',.341,.039,'',1,1.97),
    'warning':('F94724',.31,.009,'',1,1.3),
}


def finish(tiles):
    MATERIALS.clear()
    UV_REPEAT.clear()
    for name,entry in PALETTE.items():
        attr=entry+(None,)*(6-len(entry))
        pigment,rough,metal,tile,density,glow=attr
        rgb=linear(pigment)
        mat=bpy.data.materials.new('LFI_'+name)
        mat.use_nodes=True
        mat.use_backface_culling=True
        mat.diffuse_color=(*rgb,1)
        nodes=mat.node_tree.nodes
        link=mat.node_tree.links.new
        bs=nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value=(*rgb,1.)
        bs.inputs['Roughness'].default_value=rough
        bs.inputs['Metallic'].default_value=metal
        if glow:
            bs.inputs['Emission Color'].default_value=(*rgb,1)
            bs.inputs['Emission Strength'].default_value=glow
        if tile and tiles:
            normal,orm=tiles[tile]
            ntex=nodes.new('ShaderNodeTexImage')
            ntex.image=normal
            ntex.location=(-911,-481)
            nmap=nodes.new('ShaderNodeNormalMap')
            nmap.location=(-524,-431)
            link(ntex.outputs['Color'],nmap.inputs['Color'])
            link(nmap.outputs['Normal'],bs.inputs['Normal'])
            pack=nodes.new('ShaderNodeTexImage')
            pack.image=orm
            pack.location=(-911,-22)
            split=nodes.new('ShaderNodeSeparateColor')
            split.location=(-527,-23)
            link(pack.outputs['Color'],split.inputs['Color'])
            link(split.outputs['Green'],bs.inputs['Roughness'])
            link(split.outputs['Blue'],bs.inputs['Metallic'])
            UV_REPEAT[name]=density
        MATERIALS[name]=mat
