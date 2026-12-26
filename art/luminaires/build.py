"""Build the original Cove, Crown and Deck lamp family with optional CPU proofs."""
import argparse,json,sys,tempfile,shutil
from pathlib import Path
HERE=Path(__file__).resolve().parent
OUTPUT=HERE.parents[1]/'assets/luminaires'
STAGE=Path('/tmp/lf-art/luminaires')
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),str(HERE.parent/'lander')]
from fixtures import *
from publish import read_glb,write_glb,digest


def godot(v):
    return [round(c,6) for c in (v[0],v[2],-v[1])]


def profile(part):
    ob=part.finish()
    x=[v.co.x for v in ob.data.vertices]
    y=[v.co.y for v in ob.data.vertices]
    z=[v.co.z for v in ob.data.vertices]
    desc={'triangles':sum(len(t.vertices)-2 for t in ob.data.polygons),
          'minimum':godot((min(x),max(y),min(z))),'maximum':godot((max(x),min(y),max(z))),
          'socket':godot(socket(part.name)), 'axis':godot(axis(FAMILY[part.name][2])[2])}
    print(part.name,desc,flush=True)
    assert desc['triangles']<15000 and min(y)<0. and max(y)<.57
    return desc


def palette_material():
    m=bpy.data.materials.new('LunarFittings')
    m.use_nodes=True
    m.use_backface_culling=True
    g=m.node_tree
    base=g.nodes.get('Principled BSDF')
    base.inputs['Metallic'].default_value=.34
    base.inputs['Roughness'].default_value=.447
    pigment=g.nodes.new('ShaderNodeVertexColor')
    pigment.layer_name='Coat'
    g.links.new(pigment.outputs['Color'],base.inputs['Base Color'])
    return m


def painted(part,common):
    # The master retains individual materials. The runtime copy has a
    # single surface with per-corner finish and optical response.
    obj=part.obj.copy()
    obj.data=part.obj.data.copy()
    bpy.context.scene.collection.objects.link(obj)
    me=obj.data
    me.uv_layers.new(name='Response')
    me.color_attributes.new(name='Coat',type='BYTE_COLOR',domain='CORNER')
    paint=me.color_attributes['Coat']
    uv=me.uv_layers['Response']
    for f in me.polygons:
        m=me.materials[f.material_index]
        role={'Yard_tile':1,'Yard_edge':2,'Yard_amber':3}.get(m.name,0)
        for loop in f.loop_indices:
            paint.data[loop].color=m.diffuse_color[:]
            uv.data[loop].uv=(2.*role+m.roughness,1.-m.metallic)
        f.material_index=0
    me.materials.clear()
    me.materials.append(common)
    me.uv_layers.active_index=0
    me.update()
    return obj


def model(path,parts,desc):
    common=palette_material()
    bpy.ops.object.select_all(action='DESELECT')
    names={}
    objects=[]
    for part in parts:
        ob=painted(part,common)
        ob.select_set(True)
        names[ob.name]=part.name
        objects.append(ob)
    bpy.context.view_layer.update()
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_materials='EXPORT',
        use_selection=True,export_image_format='AUTO',export_texcoords=True,export_normals=True,
        export_tangents=True,export_yup=True,export_animations=False,export_cameras=False,
        export_lights=False,export_apply=True)
    assert 'FINISHED' in result
    h,payload=read_glb(path)
    assert set(n['name'] for n in h['nodes'])==set(names)
    assert len(h['materials'])==1 and not h.get('images')
    for node in h['nodes']:
        node['name']=names[node['name']]
        mesh=h['meshes'][node['mesh']]
        mesh['name']=node['name']
        assert len(mesh['primitives'])==1
        p=mesh['primitives'][0]
        assert {'POSITION','NORMAL','TEXCOORD_0','TEXCOORD_1','COLOR_0','TANGENT'}<=set(p['attributes'])
        assert desc[node['name']]['triangles']==h['accessors'][p['indices']]['count']//3
    write_glb(path,h,payload)
    for ob in objects:
        mesh=ob.data
        bpy.data.objects.remove(ob,do_unlink=True)
        bpy.data.meshes.remove(mesh)
    bpy.data.materials.remove(common)
    assert path.stat().st_size<4*1024**2


def publish(parts,desc,real):
    assets=OUTPUT if real else STAGE/'proof'
    art=HERE if real else assets
    assets.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory(prefix='lf_lights_') as tmp:
        path=Path(tmp)/'yard.glb'
        model(path,parts,desc)
        manifest={'asset':'assets/luminaires/yard.glb','source':'art/luminaires/yard.blend',
            'generator':'art/luminaires/build.py','blender':bpy.app.version_string,
            'provenance':'Lunar Frontier original cut-off reflectors, pressed cowls and wall brackets.',
            'coordinates':'Godot metres, +Y up, -Z out from mounting plate centre.',
            'surfaces':'Linear vertex albedo. UV1 metric. UV2 (2 * optical role + roughness, metallic).',
            'roles':['housing','diffuser','lens rim','amber indicator'],'profiles':desc,
            'shader':'assets/luminaires/fixture.gdshader','sha256':digest(path),'bytes':path.stat().st_size}
        bpy.ops.object.select_all(action='DESELECT')
        bpy.context.preferences.filepaths.save_version=0
        for i,p in enumerate(parts):
            p.obj['aperture_axis']='Godot -Z'
            p.obj['beam_depression_deg']=FAMILY[p.name][2]
            p.obj.hide_set(i==3)
            p.obj.hide_render=i==3
            p.obj.location.x=[.842,-.173,-.969,0.][i]
        for area in bpy.context.screen.areas:
            if area.type!='VIEW_3D':continue
            s=area.spaces.active
            s.region_3d.view_location=(0.,.17,.0)
            s.region_3d.view_rotation=V((.43,-1.,.37)).to_track_quat('-Z','Y')
            s.region_3d.view_distance=4.35
            s.shading.color_type='MATERIAL'
            s.shading.show_cavity=True
        source=art/'_yard.blend'
        bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True)
        manifest['source_bytes']=source.stat().st_size
        assert source.stat().st_size<6*1024**2
        source.replace(art/'yard.blend')
        tmp_file=assets/'yard.stage'
        shutil.copyfile(path,tmp_file)
        tmp_file.replace(assets/'yard.glb')
        (assets/'yard.json').write_text(json.dumps(manifest,indent=2)+'\n')


def studio(parts,opts):
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.device='CPU'
    scene.cycles.samples=opts.samples
    scene.cycles.use_denoising=True
    scene.render.resolution_x=opts.width
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform='AgX'
    scene.world=bpy.data.worlds.new('Inspection')
    scene.world.color=(.051,.061,.089)
    scene.render.image_settings.file_format='PNG'
    def fill(name,pos,w,span,rgb):
        data=bpy.data.lights.new(name,'AREA')
        data.energy=w
        data.shape='DISK'
        data.size=span
        data.color=rgb
        ob=bpy.data.objects.new(name,data)
        scene.collection.objects.link(ob)
        ob.location=pos
        ob.rotation_euler=(V((0.,.2,0.))-V(pos)).to_track_quat('-Z','Y').to_euler()
    fill('Cool key',(-1.21,.75,2.18),110,1.61,(.76,.89,1.))
    fill('Earth bounce',(1.433,.82,-1.31),44,1.13,(.47,.65,1.))
    fill('Low Sun',(1.97,-.24,.41),79,.62,(1.,.787,.501))
    camera=bpy.data.objects.new('Study',bpy.data.cameras.new('Gauge'))
    scene.collection.objects.link(camera)
    scene.camera=camera
    camera.data.lens=52
    for shot in opts.view:
        group=shot=='all'
        for i,part in enumerate(parts):
            part.obj.hide_render= i==3 or (not group and part.name.lower()!=shot)
            part.obj.location.x=[.842,-.173,-.969,0.][i] if group else 0.
        eye,aim,ratio={
            'all': ((.055,3.63,-1.84),(.116,.216,.0),.36),
            'cove': ((-.625,1.573,-.683),(0.,.235,0.),.62),
            'crown': ((.51,1.29,-.55),(0.,.252,0.),.68),
            'deck': ((-.33,.83,-.31),(0.,.135,0.),.68),
            'back': ((-.76,-.918,.719),(.0,.20,.0),.59),
        }[shot]
        if shot=='back':
            parts[0].obj.hide_render=False
        scene.render.resolution_y=round(opts.width*ratio)
        camera.location=eye
        camera.rotation_euler=(V(aim)-V(eye)).to_track_quat('-Z','Y').to_euler()
        scene.render.filepath=str(STAGE/f'{opts.tag}_{shot}.png')
        bpy.ops.render.render(write_still=True)


def main():
    ap=argparse.ArgumentParser()
    how=ap.add_mutually_exclusive_group()
    how.add_argument('--publish',action='store_true')
    how.add_argument('--proof',action='store_true')
    ap.add_argument('--view',nargs='+',choices=['all','cove','crown','deck','back'],default=[])
    ap.add_argument('--width',type=int,default=880)
    ap.add_argument('--samples',type=int,default=6)
    ap.add_argument('--tag',default='proof')
    opts=ap.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    STAGE.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system='METRIC'
    finishes()
    parts=build()
    desc={p.name:profile(p) for p in parts}
    if opts.proof or opts.publish:
        publish(parts,desc,opts.publish)
    if opts.view:
        studio(parts,opts)


if __name__=='__main__':
    main()
