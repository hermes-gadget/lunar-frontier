"""Generate original PBR tiles in memory. The .blend keeps project-relative links.

Texture space is one metre per repeat. These are authored data textures: save
linear byte values directly and assign sRGB decoding only to the colour maps.
"""
import bpy
import numpy as np
from math import pi
from geometry import MATERIALS

MAPS = {}
SEED = 160655


def noise(n, k, rng):
    """Seamless bicubic-eased lattice, k features across a one-metre tile."""
    t = np.arange(n,dtype=np.float32)*(k/n)
    i = t.astype(np.int32)
    t -= i
    t = t*t*(3.-2.*t)
    f = rng.random((k,k),dtype=np.float32)-.5
    x = f[:,i]*(1-t)+f[:,(i+1)%k]*t
    return x[i,:]*(1-t[:,None])+x[(i+1)%k,:]*t[:,None]


def scratches(n, rng):
    """Shallow abrasive trails, paired lighter and darker gouges and tiny flecks."""
    sm = np.zeros((n,n),dtype=np.float32)
    for i in range(n//4):
        l = int(rng.uniform(.003,.059)*n)
        phase = rng.uniform(0,2*pi)
        x,y = rng.integers(0,n,size=2)
        fade = rng.uniform(.24,1.0)
        j = np.linspace(0,l,num=l*2+1,dtype=np.float32)
        weights = fade*np.abs(np.sin(pi*j/l))**.4 if l>1 else fade
        a = np.cos(phase)
        b = np.sin(phase)
        xi = (x+j*a).astype(np.int32)%n
        yi = (y+j*b).astype(np.int32)%n
        sm[yi,xi] = np.nan_to_num(weights)
    return sm


def png(path, channels, data=True):
    n = next(ch.shape[0] for ch in channels if isinstance(ch,np.ndarray))
    rgba=np.ones((n,n,4),dtype=np.float32)
    for i,ch in enumerate(channels):
        rgba[:,:,i]=np.clip(ch,0.,1.)
    im=bpy.data.images.new(path.stem,width=n,height=n,alpha=False,
                           float_buffer=False,is_data=True)
    im.colorspace_settings.name='Non-Color'
    im.pixels.foreach_set(rgba.ravel())
    im.filepath_raw=str(path)
    im.file_format="PNG"
    im.save()
    bpy.data.images.remove(im)
    im=bpy.data.images.load(str(path),check_existing=False)
    im.colorspace_settings.name='Non-Color' if data else 'sRGB'
    MAPS[path.stem] = im


def normal_map(out, height, strength):
    dx=(np.roll(height,1,1)-np.roll(height,-1,1))*strength
    dy=(np.roll(height,1,0)-np.roll(height,-1,0))*strength
    scale=.5 / np.sqrt(1+dx**2+dy**2)
    png(out,[.5+dx*scale,.5+dy*scale,.5+scale])


def wear(path,rng):
    n=2048
    fleck=rng.random((n,n),dtype=np.float32)
    cloud=noise(n,11,rng)*.49+noise(n,41,rng)*.22+noise(n,107,rng)*.16
    dust=np.clip((cloud-.045)*4.8,0,1)
    raw=scratches(n,rng)
    pits=(fleck>.996).astype(np.float32)
    # Quantized kiln texture keeps subtle grit on the highlights.
    value=np.clip(.982+.041*cloud-.10*dust-.117*raw-.073*pits+
                  (fleck-.5)*.016,0,1)
    value=np.round(value*110)/110
    png(path/'s6_frit_2k.png',[value,value-.005*dust,value-.009*dust],False)

    # Tiled tangent-space normal detail for painted metal and exposed steel.
    n=1024
    mottle=noise(n,184,rng)+noise(n,17,rng)*.23
    grain=(rng.random((n,n),dtype=np.float32)-.5)
    gouges=raw.reshape(n,2,n,2).max(axis=(1,3))
    d=dust[::2,::2]
    height=mottle*.028+grain*.018-.058*gouges
    normal_map(path/'s6_enamel_normal.png',height,.95)
    # Roughness / metal encoded in glTF channel order. No baked lighting.
    rough=np.round((.319+d*.175+.047*mottle+.022*grain+.15*gouges)*44)/44
    png(path/'s6_enamel_rm.png',[1,rough,.24-.06*d])
    scuff=noise(n,19,rng)+.4*noise(n,101,rng)
    lines=rng.random((n,1),dtype=np.float32)-.5
    rough=np.round((.357+.08*lines+.126*scuff+.15*d+.066*gouges)*64)/64
    png(path/'s6_brushed_rm.png',[1,rough,.78-.129*d])
    rough=np.round((.436+.089*scuff+.175*d+.04*grain)*40)/40
    png(path/'s6_carbon_rm.png',[1,rough,.41-.064*d])


def insulation(path,rng):
    """Radially buckled foil and folded blanket ridges, no photographed materials."""
    n=1024
    x=np.arange(n,dtype=np.float32)/n
    folds=noise(n,19,rng)*.66+noise(n,34,rng)*.25+noise(n,79,rng)*.12
    fold2=noise(n,9,rng)*.52+noise(n,41,rng)*.15
    diagonal=np.sin(2*pi*(x[None,:]*9+x[:,None]*11+fold2*.68))
    height=np.abs(folds)*.95+np.abs(fold2)*.88+.09*abs(diagonal)
    height+=.035*noise(n,126,rng)
    normal_map(path/'s6_blanket_normal.png',height,4.9)
    rough=np.round((.27+.39*height)*48)/48
    png(path/'s6_blanket_rm.png',[1,rough,.845])


def connect_image(mat, key, pos):
    n=mat.node_tree.nodes.new('ShaderNodeTexImage')
    n.image=MAPS[key]
    n.label=key
    n.location=pos
    n.extension='REPEAT'
    return n.outputs['Color']


def assign(name,rm,normal,strength):
    mat=MATERIALS[name]
    nt=mat.node_tree
    bs=nt.nodes.get('Principled BSDF')
    # glTF's recognized colour multiply idiom. Keep a single shared weathering map.
    mix=nt.nodes.new('ShaderNodeMix')
    mix.data_type='RGBA'
    mix.blend_type='MULTIPLY'
    mix.inputs[0].default_value=1
    mix.inputs[7].default_value=bs.inputs['Base Color'].default_value
    mix.location=(-440,435)
    nt.links.new(connect_image(mat,"s6_frit_2k",(-795,435)),mix.inputs[6])
    nt.links.new(mix.outputs[2],bs.inputs['Base Color'])
    sep=nt.nodes.new('ShaderNodeSeparateColor')
    sep.location=(-440,25)
    nt.links.new(connect_image(mat,rm,(-795,25)),sep.inputs[0])
    nt.links.new(sep.outputs['Green'],bs.inputs['Roughness'])
    nt.links.new(sep.outputs['Blue'],bs.inputs['Metallic'])
    m=nt.nodes.new('ShaderNodeNormalMap')
    m.location=(-440,-331)
    m.inputs['Strength'].default_value=strength
    nt.links.new(connect_image(mat,normal,(-795,-331)),m.inputs["Color"])
    nt.links.new(m.outputs[0],bs.inputs['Normal'])


def apply(path):
    path.mkdir(exist_ok=True,parents=True)
    rng=np.random.default_rng(SEED)
    wear(path,rng)
    insulation(path,rng)
    for name in ('Bone','Porcelain','Ceramic','Amber','Red'):
        assign(name,'s6_enamel_rm','s6_enamel_normal',.52)
    for name in ('Titanium','Nickel','SpringMesh','Ceramet','Gunmetal','Copper'):
        assign(name,'s6_brushed_rm','s6_enamel_normal',1.05)
    for name in ('Graphite',):
        assign(name,'s6_carbon_rm','s6_enamel_normal',.80)
    assign('MLI','s6_blanket_rm','s6_blanket_normal',.92)
