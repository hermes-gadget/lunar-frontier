"""Model original fractured anorthosite, basalt and breccia clasts in Blender.
blender -b --factory-startup -t 6 --python-exit-code 1 -P art/terrain/outcrops.py -- [--review /tmp/clasts.png]
"""
from pathlib import Path
import argparse
import sys
import math
import json
import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
HERE = ROOT/'art/terrain'
OUT = ROOT/'assets/terrain'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 6
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = 'AgX - Medium High Contrast'
master = bpy.data.collections.new('01 · Editable originals')
runtime = bpy.data.collections.new('02 · Flight meshes')
scene.collection.children.link(master)
scene.collection.children.link(runtime)
labels = ['Vesicle','Keel','Fault','Shard','Scree','Flake','Spire','Melt','Rift','Chip','Cap','Split']


def normalize(a):
    return a / np.sqrt((a*a).sum(-1,keepdims=True))


def fault_noise(p,gen):
    """A continuous non-directional fracture field in local rock space."""
    lut = gen.standard_normal((48,48,48),dtype=np.float32)
    base = np.floor(p).astype(np.int32)
    f = p-base
    f *= f*(3-2*f)
    out = np.zeros(len(p))
    for k in range(8):
        j = np.array([k&1,(k>>1)&1,(k>>2)&1])
        ix = (base+j)%48
        weights = np.prod(np.where(j,f,1-f),axis=-1)
        out += lut[ix[:,0],ix[:,1],ix[:,2]]*weights
    return out


def geometry(variant, pts):
    # Intersect a boulder with seven to sixteen offset crustal fracture planes.
    # Equal seed per variant keeps the true shape and salient breaks across LODs.
    gen = np.random.default_rng(97310+variant)
    count = [17,14,9,11,14,12,8,19,12,16,9,11][variant]
    axes = np.concatenate((np.eye(3),-np.eye(3),gen.standard_normal((count,3))))
    axes[:6] += gen.standard_normal((6,3))*.18
    axes = normalize(axes)
    rates = gen.uniform(.73,1.18,6+count)
    rates[0:6] = gen.uniform(.77,.96,6)
    raw = (pts@axes.T)/rates[None,:]
    raw.sort(axis=1)
    r = 1 / (raw[:,-1] + np.maximum(.13-(raw[:,-1]-raw[:,-2]),0)**2/.52)
    points = r[:,None]*pts
    # The broad sections are planar and eroded along mineral faults.
    surface = np.zeros(len(pts))
    for freq,amp in [(1.43,.109),(3.4,.059),(7.5,.033),(13.,.016),(25.,.010),(43.,.005)]:
        field = fault_noise(points*freq+gen.uniform(-5,5,3),gen)
        surface += amp * (np.abs(field)-.34 if freq > 4 else field)
    surface *= np.clip(.85 - .50 * pts[:,1] - .19*pts[:,2],.18,1.10)
    # One to four offset fracture seams.
    strata_axis = normalize(np.array([gen.uniform(-.8,.8),gen.uniform(-.63,.63),1.0]))
    distance = points@strata_axis + .028*fault_noise(points*5,gen)
    for k in range(1+variant%4):
        fault = distance-gen.uniform(-.69,.69)
        surface -= gen.uniform(.018,.068) * np.exp(-np.abs(fault)*gen.uniform(20.,45.))
        surface += gen.uniform(-.033,.033)*np.tanh(fault*32.)
    points *= (1+surface)[:,None]
    # Randomised planes of crushed inclusions, a nicked side wall and abrupt caps.
    fallen = normalize(gen.normal(size=3))
    fall = points@fallen
    m = np.maximum(0,fall-gen.uniform(.43,.74))**1.16
    points -= m[:,None]*fallen[None,:]*.79
    points *= np.array([1,gen.uniform(.57,.97),[.69,.87,.52,.72,.59,.28,1.30,.81,1.05,.47,.65,.95][variant]])
    points[:,0] += points[:,2]*gen.uniform(-.28,.4)
    points -= (points.max(axis=0)+points.min(axis=0))/2.
    return (points/(points[:,0].max()-points[:,0].min())).astype(np.float32)


def material(n,color):
    mat=bpy.data.materials.new(n)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader=nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = color
    shader.inputs['Roughness'].default_value=.88
    mat.diffuse_color=color
    return mat


def relocate(obj,col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def clast(i,sub,coll,surface):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1, calc_uvs=True)
    obj=bpy.context.object
    mesh=obj.data
    obj.name=labels[i]+'_'+str(sub)
    mesh.name = obj.name
    relocate(obj,coll)
    src=np.empty(len(mesh.vertices)*3,np.float32)
    mesh.vertices.foreach_get('co',src)
    mesh.vertices.foreach_set('co',geometry(i,src.reshape(-1,3)).ravel())
    mesh.update()
    for poly in mesh.polygons:
        poly.use_smooth=True
    mesh.set_sharp_from_angle(angle=math.radians(31 if sub>=4 else 42))
    mesh.materials.append(surface)
    return obj


def build(review):
    bpy.context.preferences.filepaths.save_version=0
    surfaces=[material('Anorthosite',(.30,.288,.274,1)),material('Ilmenite',(.099,.093,.089,1)),material('Breccia',(.176,.163,.151,1))]
    objects=[]
    stats={}
    for i,label in enumerate(labels):
        m = surfaces[[0,1,2,0,0,1,2,1,2,2,0,2][i]]
        for level in [6,5,4,3,2]:
            obj = clast(i,level,master if level == 6 else runtime,m)
            stats[obj.name]={'triangles':len(obj.data.polygons),'vertices':len(obj.data.vertices),
                             'dimensions':[round(float(k),3) for k in obj.dimensions],
                             'mineral':m.name,'uv':len(obj.data.uv_layers)}
            if level == 6:
                obj.location=((i%4-1.5)*1.45, (i//4-1.0)*1.53, obj.dimensions.z*.355)
            else:
                objects.append(obj)
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/'clasts.glb'),export_format='GLB',use_selection=True,
                              export_normals=True,export_texcoords=True,export_tangents=False,
                              export_materials='EXPORT',export_animations=False)
    (HERE/'outcrops.json').write_text(json.dumps(stats,indent=2)+'\n')
    runtime.hide_render=True
    runtime.hide_viewport=True
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'outcrops.blend'),compress=True)
    if review is not None:
        scene.world=bpy.data.worlds.new('Rim')
        scene.world.color=(.05,.062,.09)
        bpy.ops.mesh.primitive_plane_add(size=18,location=(0,0,.01))
        bpy.context.object.data.materials.append(surfaces[2])
        bpy.ops.object.light_add(type='SUN',location=(5,-3,2.4))
        lamp=bpy.context.object
        lamp.data.energy=7.5
        lamp.data.angle=math.radians(.53)
        lamp.rotation_euler=(-lamp.location).to_track_quat('-Z','Y').to_euler()
        bpy.ops.object.camera_add(location=(1.12,-8.1,5.41))
        cam = bpy.context.object
        cam.rotation_euler=(Vector((0,0,.22))-cam.location).to_track_quat('-Z','Y').to_euler()
        cam.data.lens=46
        scene.camera=cam
        scene.render.resolution_x=1190
        scene.render.resolution_y=800
        scene.render.resolution_percentage=100
        scene.render.image_settings.file_format='PNG'
        scene.render.filepath=review
        bpy.ops.render.render(write_still=True)


if __name__ == '__main__':
    ap=argparse.ArgumentParser()
    ap.add_argument('--review')
    args = ap.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    build(args.review)
