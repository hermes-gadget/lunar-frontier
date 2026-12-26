"""Distant line art. One vertex-coloured surface per independent instance group."""
import bpy
from math import pi,sin,cos,tau
from random import Random
from fabricate import TOP,wall,part
from common import marker,moving
from track import arrow


def coat(objects):
    """Collapse colour seams into the vertex stream. No image dependencies."""
    name='Pigment'
    mat=bpy.data.materials.new('LFI_Distant')
    mat.use_nodes=True
    mat.use_backface_culling=True
    nodes=mat.node_tree.nodes
    bs=nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value=.515
    bs.inputs['Metallic'].default_value=.213
    color=nodes.new('ShaderNodeVertexColor')
    color.layer_name=name
    color.location=(-420,312)
    mat.node_tree.links.new(color.outputs['Color'],bs.inputs['Base Color'])
    for obj in objects:
        mesh=obj.data
        colors=mesh.color_attributes.new(name=name,type='BYTE_COLOR',domain='CORNER')
        for poly in mesh.polygons:
            rgba=mesh.materials[poly.material_index].diffuse_color[:]
            for idx in poly.loop_indices:
                colors.data[idx].color=rgba
            poly.material_index=0
        mesh.materials.clear()
        mesh.materials.append(mat)
        mesh.update()


def block(pos,size,color,r=0):
    TOP.plate(pos,size,color,r,0,1)


def rail_far():
    part('RailSpan')
    for s in (-1,1):
        block((s*.41,0,.934),(.139,2,.19),'iron')
        block((s*.41,0,1.036),(.137,2,.028),'bright')
        block((s*.178,0,.931),(.042,2,.095),'copper')
        block((s*.476,0,.842),(.072,2,.083),'slate')
    block((0,0,.851),(.363,2,.204),'chute')
    for i in range(5):
        y=(i-2)*.4
        block((0,y,.813),(1.022,.141,.114),'iron')
        arrow(TOP,0,y,.956,.151,.216,'orange')
    moving('RailSupport',(0,0,.746),'Scale local Y independently, preserving the crown.')
    block((0,0,.682),(.779,.391,.136),'blue')
    block((0,0,.358),(.243,.207,.618),'iron')
    block((0,0,.488),(.255,.243,.164),'linen')
    block((0,0,.443),(.271,.257,.059),'bay')
    block((0,0,.066),(.896,.394,.132),'slate',.042)
    marker('RailStart',(0,-1,1.05))
    marker('RailEnd',(0,1,1.05))


def sled_far():
    part('ShuttleCradle')
    block((0,0,1.24),(.92,1.399,.193),'blue',.041)
    block((0,0,1.336),(.747,1.151,.028),'graphite')
    for s in [-1,1]:
        block((s*.461,0,1.399),(.174,1.192,.292),'shell',.018)
        block((s*.468,0,1.546),(.096,.719,.041),'mint')
        block((s*.55,0,1.382),(.069,.719,.196),'orange')
        block((s*.59,0,1.392),(.024,.501,.124),'linen')
        block((0,s*.648,1.341),(.927,.169,.26),'shadow')
        block((0,s*.649,1.496),(.766,.181,.068),'bay')
        block((0,s*.737,1.391),(.659,.042,.053),'white')
        arrow(TOP,0,.112*s,1.353,.209,.368,'saffron')
        f=wall('x',s,.421)
        for j in [-1,1]:
            f.disc((.482*j,1.145,0),.099,.221,'titanium',8,0)
            f.disc((.482*j,1.145,.109),.057,.042,'orange',8,0)
    marker('LoadPad',(0,0,1.35))
    marker('TrackContact',(0,0,1.05))


def base():
    marker('Base',(0,0,0))
    block((0,0,.057),(.709,1.036,.114),'graphite',.031)
    block((0,0,.12),(.703,1.033,.037),'orange')


def ore_far():
    part('OreCrate')
    base()
    block((0,0,.308),(.654,.987,.396),'blue',.025)
    block((0,0,.498),(.686,1.011,.089),'bay',.03)
    block((0,0,.558),(.572,.864,.133),'gravel',.053)
    rng=Random(32)
    for i in range(9):
        x=(i%3-1)*.16
        y=(i//3-1)*.247
        h=rng.uniform(.697,.824) if i!=4 else .833
        TOP.radial((x,y,0),[(.139,.576),(.116,h-.041),(.055,h)],
                   ['gravel','ore','basalt'][i%3],5,True,False)
    for s in [-1,1]:
        block((s*.332,0,.329),(.032,.343,.143),'white')
        for t in [-1,1]:
            block((s*.297,t*.468,.319),(.093,.099,.473),'iron')


def cassette_far():
    part('CassetteStack')
    base()
    for k in range(4):
        z=.18+k*.15
        block((0,0,z),(.687,1.012,.101),'slate',.021)
        block((0,0,z+.052),(.682,1.009,.091),'linen',.027)
        for s in [-1,1]:
            block((s*.346,0,z+.029),(.024,.352,.048),'mint')
    for s in [-1,1]:
        block((0,.289*s,.48),(.718,.092,.672),'bay')
    block((0,0,.782),(.398,.231,.051),'shell')


def ice_far():
    part('IceDrums')
    base()
    for s in [-1,1]:
        g=TOP.at(0,s*.243)
        g.radial((0,0,0),[(.204,.116),(.22,.228),(.22,.71),(.182,.79),(.116,.832)],'ice',10)
        g.disc((0,0,.882),.086,.095,'iron',8,0)
        for z in (.236,.716):
            g.disc((0,0,z),.23,.075,'graphite',10,0)
        g.disc((0,0,.47),.225,.177,'mint',10,0)
        for t in [-1,1]:
            block((t*.271,s*.243,.562),(.046,.047,.789),'iron')
        block((0,s*.243,.965),(.576,.079,.081),'mint')
