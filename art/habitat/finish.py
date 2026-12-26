"""Repeatable surface studies. All maps are generated in memory and packed."""
import bpy
import numpy as np
from fabricate import MATERIALS, UV_REPEAT


def linear(hex_code):
    rgb=[int(hex_code[j:j+2],16)/255 for j in (0,2,4)]
    return tuple(c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4 for c in rgb)


def packed_image(label, *channels):
    size=channels[0].shape[0]
    pixels=np.ones((size,size,4), dtype='float32')
    for k,values in enumerate(channels):
        pixels[:,:,k]=np.clip(values,0,1)
    image=bpy.data.images.new(label,size,size,alpha=False,float_buffer=False)
    image.colorspace_settings.name='Non-Color'
    image.file_format='PNG'
    image.pixels.foreach_set(pixels.ravel())
    image.update()
    image.pack()
    return image


def wave(rng, size, width, height):
    """Periodically interpolated mottling from anisotropic noise."""
    sample=rng.normal(size=(height,width)).astype('float32')
    i=np.arange(size,dtype='float32')*width/size
    j=np.arange(size,dtype='float32')*height/size
    a,b=i.astype('int32'),j.astype('int32')
    i,j=i-a,j-b
    i=i*i*(3-2*i)
    j=j*j*(3-2*j)
    line=sample[:,a]*(1-i)+sample[:,(a+1)%width]*i
    return (line[b,:]*(1-j[:,None])+line[(b+1)%height,:]*j[:,None]).astype('float32')


def pair(name, field, roughness, metal):
    """OpenGL tangent normals and the G,B pair of a standard glTF ORM map."""
    dx=np.roll(field,1,1)-np.roll(field,-1,1)
    dy=np.roll(field,1,0)-np.roll(field,-1,0)
    norm=1/np.sqrt(1+dx*dx+dy*dy)
    normal=packed_image('Hearth_'+name+'_N',.5+.5*dx*norm,.5+.5*dy*norm,.5+.5*norm)
    one=np.ones_like(field)
    orm=packed_image('Hearth_'+name+'_ORM',one,roughness,one*metal)
    return normal,orm


def tiles():
    rng=np.random.default_rng(31257)
    n=1024
    # Ceramic with a faint sprayed microtexture and mottled cleaning traces.
    grain=rng.normal(size=(n,n)).astype('float32')
    abrasion=wave(rng,n,43,211)
    smear=wave(rng,n,9,13)
    sun=pair('Ceramic',.008*grain+.021*abrasion+.105*smear,
             .392+.016*grain+.024*abrasion+.043*smear,.045)
    # Mill marks across bare hardware.
    brush=wave(rng,n,10,1024)
    alloy=pair('Turned',.022*brush+.006*grain+.028*smear,
               .313+.023*grain+.034*brush+.04*smear,.91)
    # Shock blankets. Compression ridges run diagonally between stitches.
    a,b=np.meshgrid(np.arange(n,dtype='float32')/n,np.arange(n,dtype='float32')/n)
    stretch=np.sin((a-b)*8*np.pi+.06*smear)
    fold=np.sin((a+b)*8*np.pi+.04*smear)
    pinch=np.abs(stretch*fold)
    wrinkles=wave(rng,n,63,12)+wave(rng,n,24,57)
    foil=pair('MLI',1.8*np.sqrt(pinch+.001)+.20*wrinkles+.075*wave(rng,n,151,208)+.02*grain,
              .265+.055*wrinkles+.044*grain+.07*pinch,.75)
    thread=np.cos(a*256*np.pi)*np.sin(b*256*np.pi)
    weave=pair('Twill',.11*thread+.06*wave(rng,n,14,148)+.017*grain,
               .73+.05*thread+.022*grain+.039*smear,0.)
    return {'ceramic':sun,'foil':foil,'alloy':alloy,'cloth':weave}


def make():
    MATERIALS.clear()
    UV_REPEAT.clear()
    maps=tiles()

    def add(name,hex_color,rough=.42,metal=0,tile='',density=1,glow=0,opacity=1):
        mat=bpy.data.materials.new('Hearth_'+name)
        mat.use_nodes=True
        mat.use_backface_culling=name not in ('leaf','sage')
        rgb=linear(hex_color)
        mat.diffuse_color=(*rgb,opacity)
        nodes=mat.node_tree.nodes
        link=mat.node_tree.links.new
        bs=nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value=(*rgb,1)
        bs.inputs['Roughness'].default_value=rough
        bs.inputs['Metallic'].default_value=metal
        if opacity<1:
            mat.surface_render_method='BLENDED'
            mat.use_backface_culling=False
            bs.inputs['Alpha'].default_value=opacity
            bs.inputs['IOR'].default_value=1.47
            bs.inputs['Coat Weight'].default_value=.44
            bs.inputs['Coat Roughness'].default_value=.09
        if glow>0:
            bs.inputs['Emission Color'].default_value=(*rgb,1)
            bs.inputs['Emission Strength'].default_value=glow
        if tile:
            normal,packed = maps[tile]
            a=nodes.new('ShaderNodeTexImage')
            a.image=normal
            a.location=(-910,-430)
            b=nodes.new('ShaderNodeNormalMap')
            b.location=(-560,-400)
            link(a.outputs['Color'],b.inputs['Color'])
            link(b.outputs['Normal'],bs.inputs['Normal'])
            c=nodes.new('ShaderNodeTexImage')
            c.image=packed
            c.location=(-910,-10)
            d=nodes.new('ShaderNodeSeparateColor')
            d.location=(-560,0)
            link(c.outputs['Color'],d.inputs['Color'])
            link(d.outputs['Green'],bs.inputs['Roughness'])
            link(d.outputs['Blue'],bs.inputs['Metallic'])
            UV_REPEAT[name]=density
        MATERIALS[name]=mat

    add('shell','E6E5DA',tile='ceramic',density=.58)
    add('linen','CDCBC1',tile='ceramic',density=.62)
    add('shadow','A8ADB0',tile='ceramic',density=.68)
    add('frost','F3F1E7',tile='ceramic',density=.78)
    add('blue','3B545E',tile='ceramic',density=.66)
    add('graphite','323E45',tile='ceramic',density=.9)
    add('slate','627078',tile='ceramic',density=.7)
    add('bay','E66928',tile='ceramic',density=1.18)
    add('orange','F27224',.28,.22)
    add('saffron','FFC34D',.35,.15)
    add('rescue','B7351B',.38,.14)
    add('mint','42B8B3',.3,.3)
    add('rubber','141A1E',.59)
    add('chute','232C33',.52,.32)
    add('void','090C10',.88)
    add('iron','5E6972',tile='alloy',density=1.22)
    add('bright','C8CBCE',tile='alloy',density=.9)
    add('titanium','A7A093',tile='alloy',density=.91)
    add('brass','CD9050',tile='alloy',density=.99)
    add('thermal','CA7740',tile='foil',density=1.45)
    add('quilt','B19673',tile='cloth',density=2.05)
    add('indigo','304856',tile='cloth',density=2.45)
    add('sheet','ECE6D0',tile='cloth',density=2.2)
    add('pale','ADC7B8',tile='cloth',density=2.28)
    add('grip','475359',tile='cloth',density=2.6)
    add('seal','173942',.23,.37)
    add('pane','487A85',.12,.14,opacity=.18)
    add('smoke','121C25',.16,.14)
    add('ink','1B2B32',.55)
    add('white','F0F3ED',.52)
    add('soft','FADBB4',glow=2.8)
    add('task','FFF6E8',glow=4.6)
    add('aqua','56F5E3',glow=2.1)
    add('green','9CF5A2',glow=1.28)
    add('gold','FDC067',glow=1.5)
    add('signal','FA432D',glow=2.4)
    add('crest','4FBDBB',glow=.44)
    add('dim','456977',glow=.3)
    add('leaf','51763D',.48)
    add('sage','91AE5C',.38)
    add('twig','466635',.64)
    add('visor','6D442B',.159,.72)
    add('canvas','BB5932',tile='cloth',density=2.18)
