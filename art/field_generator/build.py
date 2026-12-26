"""Build and inspect the Helios R04 reserve. No studio lights in the GLB."""
from pathlib import Path
import argparse
import sys

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path[:0] = [str(HERE), *(str(HERE.parent/d) for d in ('relics', 'volatiles', 'works', 'lander'))]
import helios as unit
from helios import bpy, groups, STAGE
import gallery

VIEWS = {
    'three': ((3.17,4.41,2.92), (.02,0.,.812), 56,.77),
    'front': ((.47,4.77,1.627), (.0,.05,.882), 52,.814),
    'panel': ((-.256,2.689,1.216), (.0,.733,.907), 52,.753),
    'back': ((-2.25,-4.65,2.337), (.0,-.053,.799), 51,.75),
    'top': ((-1.783,2.122,5.277), (0.,-.01,.814), 56,.946),
    'heat': ((2.184,.723,1.992), (.481,-.178,1.193), 55,.79),
}


def finish(label, parts):
    col = bpy.data.collections.new(label)
    bpy.context.scene.collection.children.link(col)
    tri = 0
    for part in parts:
        ob = part.finish()
        col.objects.link(ob)
        bpy.context.scene.collection.objects.unlink(ob)
        tri += sum(len(p.vertices)-2 for p in ob.data.polygons)
    bpy.context.view_layer.update()
    points = [p.obj.matrix_world @ v.co for p in parts for v in p.obj.data.vertices]
    lo, hi = (tuple(round(f(p[i] for p in points), 6) for i in range(3)) for f in (min,max))
    print('Built',label,len(parts),'meshes',tri,'triangles',lo,hi,flush=True)
    assert min(lo[:2]) > -1.0 and max(hi[:2]) < 1.0
    assert lo[2] == 0.0 and hi[2] < 1.86
    return {'parts':parts,'lo':lo,'hi':hi,'tri':tri,'footprint':[2,2]}


def main():
    ap = argparse.ArgumentParser()
    out = ap.add_mutually_exclusive_group()
    out.add_argument('--proof',action='store_true',help='Scratch export with manifests')
    out.add_argument('--publish',action='store_true',help='Replace production model and source')
    ap.add_argument('--view',nargs='+',choices=[*VIEWS,'low','far'],default=[])
    ap.add_argument('--samples',type=int,default=4)
    ap.add_argument('--width',type=int,default=940)
    ap.add_argument('--tag',default='studio')
    args = ap.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    STAGE.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    unit.pigments()
    unit.build()
    parts = groups[:]
    assert len(parts) == len({p.name for p in parts})
    model = finish('Helios   •   Inspection',parts)
    if args.publish or args.proof or 'far' in args.view:
        from release_helios import package
        package(model,finish,args)
    if args.view:
        gallery.SCRATCH = STAGE
        gallery.VIEWS['helios'] = VIEWS
        gallery.show('helios',parts,args)


if __name__ == '__main__':
    main()
