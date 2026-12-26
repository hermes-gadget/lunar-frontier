"""Original Tern material tiles. The rover toolkit supplies the colour converter,
deterministic lattice, abrasion strokes and Blender PNG writer.
"""
from math import pi

import numpy as np
from geometry import MATERIALS
from finishes import MAPS, connect_image, noise, png, scratches, normal_map

SEED=181866


def tiles(path):
    path.mkdir(exist_ok=True,parents=True)
    rng=np.random.default_rng(SEED)
    n=2048
    broad=noise(n,11,rng)*.58+noise(n,48,rng)*.27+noise(n,152,rng)*.12
    grain=rng.random((n,n),dtype=np.float32)
    wear=scratches(n,rng)
    wear2=np.roll(wear,-1,axis=1)
    deposits=np.clip((broad-.027)*4.1,0,1)
    stone=(grain>.995).astype(np.float32)
    albedo=np.clip(.967+.068*broad-.174*deposits-.18*wear+.069*wear2
                   -.115*stone+.02*(grain-.5),.47,1.0)
    albedo=np.round(albedo*94)/94
    png(path/'h8_abrasion_2k.png',[albedo,albedo-.006*deposits,
                                   albedo-.015*deposits],False)

    n=1024
    trail=wear.reshape(n,2,n,2).max(axis=(1,3))
    dust=deposits[::2,::2]
    rub=(rng.random((n,n),dtype=np.float32)-.5)
    rough=noise(n,77,rng)
    brush=rng.random((n,1),dtype=np.float32)-.5
    fine=noise(n,202,rng)
    relief=.021*rub+.043*fine+.016*rough-.082*trail
    normal_map(path/'h8_rolled_normal.png',relief,1.08)
    enamel=np.round((.334+.029*rub+.053*rough+.166*dust+.138*trail)*56)/56
    polished=np.round((.368+.093*brush+.102*rough+.172*dust+.079*trail)*54)/54
    unsealed=np.round((.471+.052*rub+.086*rough+.195*dust+.056*trail)*54)/54
    png(path/'h8_ceramic_rm.png',[1,enamel,.197-.087*dust])
    png(path/'h8_machined_rm.png',[1,polished,.812-.147*dust])
    png(path/'h8_tread_rm.png',[1,unsealed,.565-.222*dust])

    # Copper thermal wrappers crease under the tie-downs.
    t=np.arange(n,dtype=np.float32)/n
    folds=noise(n,23,rng)*.77+noise(n,37,rng)*.29+noise(n,101,rng)*.15
    angled=np.cos(2*pi*(t[None,:]*13+t[:,None]*7+noise(n,8,rng)*1.14))
    height=np.abs(folds)+.116*abs(angled)+.27*abs(noise(n,11,rng))
    normal_map(path/'h8_wrapper_normal.png',height,4.77)
    crinkle=np.round((.271+.313*height+.35*rough*.15)*48)/48
    png(path/'h8_wrapper_rm.png',[1,crinkle,.829-.083*dust])


def bind(name,finish,strength):
    mat=MATERIALS[name]
    nt=mat.node_tree
    bs=nt.nodes.get('Principled BSDF')
    dye=nt.nodes.new("ShaderNodeMix")
    dye.data_type='RGBA'
    dye.blend_type='MULTIPLY'
    dye.inputs[0].default_value=1
    dye.inputs[7].default_value=mat.diffuse_color
    dye.location=(-380,411)
    nt.links.new(connect_image(mat,'h8_abrasion_2k',(-748,455)),dye.inputs[6])
    nt.links.new(dye.outputs[2],bs.inputs['Base Color'])
    rm=nt.nodes.new('ShaderNodeSeparateColor')
    rm.location=(-421,15)
    nt.links.new(connect_image(mat,'h8_'+finish+'_rm',(-748,45)),rm.inputs[0])
    nt.links.new(rm.outputs['Green'],bs.inputs['Roughness'])
    nt.links.new(rm.outputs['Blue'],bs.inputs['Metallic'])
    nm=nt.nodes.new('ShaderNodeNormalMap')
    nm.location=(-422,-337)
    nm.inputs['Strength'].default_value=strength
    key='h8_wrapper_normal' if finish=='wrapper' else 'h8_rolled_normal'
    nt.links.new(connect_image(mat,key,(-748,-341)),nm.inputs['Color'])
    nt.links.new(nm.outputs['Normal'],bs.inputs['Normal'])


def apply(path):
    tiles(path)
    for key in ('Ochre','Petrol','Amber','Ceramic','Bone'):
        bind(key,'ceramic',.77)
    for key in ('Iron','Gunmetal','Nickel','Titanium','Copper'):
        bind(key,'machined',1.18)
    for key in ('Dust','Graphite','Carbon'):
        bind(key,'tread',1.34)
    bind('MLI','wrapper',.88)
