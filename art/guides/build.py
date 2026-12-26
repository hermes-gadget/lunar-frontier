"""Rebuild all three road profiles and the editable Blender source."""
from pathlib import Path
from copy import copy
import argparse
import json
import shutil
import sys
import tempfile

HERE=Path(__file__).resolve().parent
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),*(str(HERE.parent/d) for d in ('relics','volatiles','works','lander'))]
from paddle import *
from publish import digest,read_glb,write_glb
from publish_site import single
import gallery

VIEWS={
    'near': ((-1.2,-3.581,1.627), (0.,0.,.753), 51,1.014),
    'notch': ((.536,-1.783,1.498), (0.,0.,1.092), 56,.849),
    'rear': ((1.122,3.182,1.581), (0.,0.,.796), 51,1.019),
    'shoe': ((-.731,-.882,.512),(-.036,0.,.323),51,1.061),
    'field': ((-1.2,-3.581,1.627), (0.,0.,.753), 51,1.014),
    'horizon': ((-1.2,-3.581,1.627), (0.,0.,.753), 51,1.014),
}


def finish(parts):
    desc={}
    for part in parts:
        ob=part.finish()
        col=bpy.data.collections.new('Road  •  '+part.name)
        bpy.context.scene.collection.children.link(col)
        col.objects.link(ob)
        bpy.context.scene.collection.objects.unlink(ob)
        tri=sum(len(f.vertices)-2 for f in ob.data.polygons)
        coords=[v.co for v in ob.data.vertices]
        lo,hi=(tuple(round(f(p[k] for p in coords),6) for k in range(3)) for f in (min,max))
        print('Built',part.name,tri,lo,hi,flush=True)
        assert max(abs(lo[0]),abs(hi[0]))<=.22001
        assert max(abs(lo[1]),abs(hi[1]))<=.16001
        assert hi[2]<=1.4601 and -.1901<=lo[2]<=-.05
        desc[part.name]={'triangles':tri,'minimum_m':[lo[0],lo[2],-hi[1]],'maximum_m':[hi[0],hi[2],-lo[1]]}
    bpy.context.view_layer.update()
    return desc


def palette(part,common):
    # Keep the editable master in separate PBR finishes. Runtime uses
    # a single corner-colour body and a separate retroreflector insert.
    ob=part.obj.copy()
    ob.data=part.obj.data.copy()
    bpy.context.scene.collection.objects.link(ob)
    mesh=ob.data
    glass=materials[OPTIC][0]
    ids=[p.index for p in mesh.polygons if mesh.materials[p.material_index]==glass]
    assert ids
    single(mesh)
    if common:
        surplus=mesh.materials[0]
        mesh.materials[0]=common
        bpy.data.materials.remove(surplus)
    else:
        mesh.materials[0].name='GuideBody'
    mesh.materials.append(glass)
    for k in ids:
        mesh.polygons[k].material_index=1
    mesh.update()
    p=copy(part)
    p.obj=ob
    return p


def runtime(path,parts,desc):
    bpy.ops.object.select_all(action='DESELECT')
    exports=[]
    names={}
    common=None
    for part in parts:
        item=palette(part,common)
        exports.append(item)
        item.obj.select_set(True)
        names[item.obj.name]=item.name
        common=item.obj.data.materials[0]
    bpy.context.view_layer.update()
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_materials='EXPORT',
        use_selection=True,export_image_format='AUTO',export_texcoords=True,export_normals=True,
        export_tangents=True,export_yup=True,export_animations=False,export_cameras=False,
        export_lights=False,export_apply=True)
    assert 'FINISHED' in result
    h,payload=read_glb(path)
    assert set(n['name'] for n in h['nodes'])==set(names)
    assert not h.get('images') and not h['buffers'][0].get('uri')
    assert {m['name'] for m in h['materials']}=={'GuideBody','GuideReturn'}
    for node in h['nodes']:
        node['name']=names[node['name']]
        mesh=h['meshes'][node['mesh']]
        mesh['name']=node['name']
        assert len(mesh['primitives'])==2
        count=0
        for primitive in mesh['primitives']:
            m=h['materials'][primitive['material']]['name']
            if m=='GuideBody': assert 'COLOR_0' in primitive['attributes']
            assert {'NORMAL','TEXCOORD_0','TANGENT'}<=set(primitive['attributes'])
            count+=h['accessors'][primitive['indices']]['count']//3
        assert desc[node['name']]['triangles']==count
    write_glb(path,h,payload)
    for item in exports:
        mesh=item.obj.data
        bpy.data.objects.remove(item.obj,do_unlink=True)
        bpy.data.meshes.remove(mesh)
    bpy.data.materials.remove(common)
    assert path.stat().st_size<2*1024**2


def publish(parts,desc,real):
    target=OUTPUT if real else STAGE/'proof'
    master=ROOT if real else target
    target.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory(prefix='lf_guides_') as tmp:
        model=Path(tmp)/'road.glb'
        runtime(model,parts,desc)
        manifest={'asset':'assets/guides/road.glb','source':'art/guides/road.blend',
            'generator':'art/guides/build.py','blender':bpy.app.version_string,
            'name':'Road guide','provenance':'Lunar Frontier original survey paddle and passive glass-bead insert.',
            'coordinates':'Godot metres, +Y up, buried shoe below origin. Both faces indicate local +X toward the road.',
            'size_m':[.44,1.46,.32],'toe_m':.19,'profiles':desc,
            'materials':['GuideBody','GuideReturn'],'optic_shader':'assets/guides/return.gdshader',
            'collision':False,'sha256':digest(model),'bytes':model.stat().st_size}
        bpy.ops.object.select_all(action='DESELECT')
        bpy.context.preferences.filepaths.save_version=0
        for i,p in enumerate(parts):
            p.obj['inward_axis']='+X'
            p.obj.hide_set(i!=0)
            p.obj.hide_render=i!=0
        for area in bpy.context.screen.areas:
            if area.type!='VIEW_3D': continue
            space=area.spaces.active
            space.region_3d.view_location=(-.03,.0,.73)
            space.region_3d.view_rotation=V((.36,1.,-.15)).to_track_quat('-Z','Y')
            space.region_3d.view_distance=3.49
            space.shading.color_type='MATERIAL'
            space.shading.show_cavity=True
        temporary=master/'_road.blend'
        bpy.ops.wm.save_as_mainfile(filepath=str(temporary),compress=True)
        manifest['source_bytes']=temporary.stat().st_size
        assert manifest['source_bytes']<3*1024**2
        temporary.replace(master/'road.blend')
        stage=target/'road.stage'
        shutil.copyfile(model,stage)
        stage.replace(target/'road.glb')
        (target/'road.json').write_text(json.dumps(manifest,indent=2)+'\n')


def main():
    ap=argparse.ArgumentParser()
    action=ap.add_mutually_exclusive_group()
    action.add_argument('--proof',action='store_true')
    action.add_argument('--publish',action='store_true')
    ap.add_argument('--view',nargs='+',choices=VIEWS,default=[])
    ap.add_argument('--width',type=int,default=650)
    ap.add_argument('--samples',type=int,default=5)
    ap.add_argument('--tag',default='review')
    args=ap.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    STAGE.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system='METRIC'
    pigments()
    parts=build()
    desc=finish(parts)
    if args.proof or args.publish:
        publish(parts,desc,args.publish)
    if args.view:
        gallery.SCRATCH=STAGE
        gallery.VIEWS['paddle']=VIEWS
        views=args.view
        for index in range(3):
            args.view=[view for view in views if {'field':1,'horizon':2}.get(view,0)==index]
            if args.view:
                gallery.show('paddle',[parts[index]],args)
                # Remove only the studio objects before setting up another
                # profile. Keep all authored meshes intact in the scene.
                for ob in list(bpy.context.scene.objects):
                    if ob.name not in LABELS:
                        bpy.data.objects.remove(ob,do_unlink=True)


if __name__=='__main__':
    main()
