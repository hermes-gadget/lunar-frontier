"""Editable and runtime assets for the Port 01 macro cameras."""
from pathlib import Path
import argparse
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE), *(str(HERE.parent/name) for name in ('tanker','volatiles','works','lander'))]
from link import *
from archive import write_one


def assemble():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system='METRIC'
    pigments()
    build()
    collections={}
    tri=0
    for part in groups:
        ob=part.finish()
        tri+=sum(len(f.vertices)-2 for f in ob.data.polygons)
        if part.stage not in collections:
            col=collections[part.stage]=bpy.data.collections.new(part.stage)
            bpy.context.scene.collection.children.link(col)
        collections[part.stage].objects.link(ob)
        bpy.context.scene.collection.objects.unlink(ob)
        ob['socket']=part.stage
        if part.motion:
            ob['function']=part.motion
    bpy.context.view_layer.update()
    lo,hi=primitive_bounds(groups)
    assert len(groups)==len({p.name for p in groups})
    assert tri<100000
    print('Built',len(groups),'assemblies',tri,'triangles',lo,hi,flush=True)
    return {'parts':groups,'footprint':[1.34,1.57],'lo':lo,'hi':hi,'tri':tri}


def archive(model,real):
    delivery=OUTPUT if real else STAGE/'proof'
    delivery.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='lf_junction_') as tmp:
        glb=Path(tmp)/'coupler.glb'
        desc=write_one('coupler',model,glb)
        desc.pop('footprint_xz_m')
        desc.update({
            'asset':'assets/coupler/coupler.glb', 'source':'art/coupler/port.blend',
            'generator':'art/coupler/build.py', 'blender':bpy.app.version_string,
            'provenance':'Original Lunar Frontier Port 01 service connection and optical registers. DejaVu lettering.',
            'coordinates':'Godot metres. Crew vessel above on +Y. Apply named mounts to the two exposed contact faces.',
            'mounts':{stage:[p.name for p in groups if p.stage==stage] for stage in [HOST,VISITOR]},
            'ports':{key:{'datum_m':[s*AXIS,0.,0.], 'capacity_units':24, 'resource':ink+'_liquid'}
                  for s,key,ink in LINES},
            'gap_m':GAP, 'at_rest_m':GAP/2., 'stroke_end':.78,
            'cameras':VIEWS, 'lights_m': TASK, 'inspection_light_m':VIEWS['ports']['position_m'],
            'vehicle_files':['assets/tanker/tanker.glb','assets/tanker/halcyon.glb']
        })
        for node,p in zip(desc['nodes'],groups):
            assert node['name']==p.name
            if p.drive:
                node['drive']=p.drive
        bpy.ops.object.select_all(action='DESELECT')
        bpy.context.preferences.filepaths.save_version=0
        # The packed source only needs the maps used in this assembly.
        for key,(m,_) in list(materials.items()):
            if m.users==0:
                bpy.data.materials.remove(m)
        for image in list(bpy.data.images):
            if image.users==0:
                bpy.data.images.remove(image)
        bpy.ops.file.pack_all()
        # The proof and release must carry the same portable map references.
        # Blender keeps a second filepath on each packed image entry.
        for image in bpy.data.images:
            assert image.packed_file
            path=bpy.path.relpath(image.filepath,start=str(ART))
            image.filepath_raw=path
            for entry in image.packed_files:
                entry.filepath=path
        for area in bpy.context.screen.areas:
            if area.type=='VIEW_3D':
                space=area.spaces.active
                space.region_3d.view_location=(0.,-.108,0.)
                space.region_3d.view_rotation=V((-.164,1.,-.272)).to_track_quat('-Z','Y')
                space.region_3d.view_distance=2.06
                space.clip_start=.001
                space.shading.color_type='MATERIAL'
                space.shading.show_cavity=True
        master=ART if real else delivery
        stage=master/'_port.blend'
        bpy.ops.wm.save_as_mainfile(filepath=str(stage),compress=True,relative_remap=False)
        desc['source_bytes']=stage.stat().st_size
        assert desc['source_bytes']<15*1024**2 and glb.stat().st_size<15*1024**2
        stage.replace(master/'port.blend')
        temp=delivery/'coupler.stage'
        shutil.copyfile(glb,temp)
        temp.replace(delivery/glb.name)
        (delivery/'coupler.json').write_text(json.dumps(desc,indent=2)+'\n')


def main():
    ap=argparse.ArgumentParser()
    mode=ap.add_mutually_exclusive_group()
    mode.add_argument('--publish',action='store_true')
    mode.add_argument('--proof',action='store_true')
    ap.add_argument('--view',nargs='+',default=[])
    ap.add_argument('--verify', action='store_true')
    ap.add_argument('--samples',type=int,default=5)
    ap.add_argument('--width',type=int,default=1060)
    ap.add_argument('--tag',default='study')
    args=ap.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    STAGE.mkdir(exist_ok=True,parents=True)
    model=assemble()
    if args.verify:
        from travel import validate
        validate(groups)
    if args.publish or args.proof:
        archive(model,args.publish)
    if args.view:
        from review import show
        show(groups,args)


if __name__=='__main__':
    main()
