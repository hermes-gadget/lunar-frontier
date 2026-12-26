"""Build and inspect C16 Iris, with all publication checks in one place."""
from pathlib import Path
import argparse
import sys

HERE=Path(__file__).resolve().parent
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE),*(str(HERE.parent/d) for d in ('relics','volatiles','works','lander'))]
from concentrator import *
import gallery

VIEWS={
    'hero': ((12.39,24.43,5.318), (.06,.576,5.815), 52,.96),
    'front': ((.2,24.57,1.688), (0.,1.312,5.43), 49,.952),
    'rear': ((9.551,-22.81,4.553),(0.,.226,5.923), 49,.94),
    'foot': ((6.317,9.693,2.075), (.289,1.12,1.869), 49,.69),
    'receiver': ((4.625,7.083,8.756), (.093,4.016,7.441), 47,.722),
    'arms': ((-2.581,-4.347,6.852),(-.091,.032,6.283), 44,.711),
    'panel': ((-.336,7.337,1.638), (.0,4.631,1.177), 40,.696),
    'overhead': ((-10.786,13.149,21.243), (0.,.387,3.547), 48,.802),
}


def finish(label,parts):
    col=bpy.data.collections.new(label)
    bpy.context.scene.collection.children.link(col)
    tri=0
    for part in parts:
        ob=part.finish()
        col.objects.link(ob)
        bpy.context.scene.collection.objects.unlink(ob)
        count=sum(len(p.vertices)-2 for p in ob.data.polygons)
        print('Part',part.name,count,'triangles and',len(ob.data.materials),'slots')
        tri+=count
    bpy.context.view_layer.update()
    points=[p.obj.matrix_world@v.co for p in parts for v in p.obj.data.vertices]
    lo,hi=(tuple(round(f(p[i] for p in points),6) for i in range(3)) for f in (min,max))
    print('Built',label,len(parts),'meshes',tri,'triangles',lo,hi,flush=True)
    assert min(lo[:2]) > -6. and max(hi[:2]) < 6.
    assert lo[2] == 0. and hi[2] < 11.8
    return {'parts':parts,'lo':lo,'hi':hi,'tri':tri,'footprint':[12,12]}


def main():
    ap=argparse.ArgumentParser()
    out=ap.add_mutually_exclusive_group()
    out.add_argument('--proof',action='store_true',help='Scratch export with manifests')
    out.add_argument('--publish',action='store_true',help='Replace source and both production models')
    ap.add_argument('--view',nargs='+',choices=[*VIEWS,'low','far'],default=[])
    ap.add_argument('--samples',type=int,default=4)
    ap.add_argument('--width',type=int,default=940)
    ap.add_argument('--tag',default='studio')
    ap.add_argument('--az',type=float,default=0.)
    ap.add_argument('--el',type=float,default=8.)
    ap.add_argument('--park',action='store_true')
    ap.add_argument('--verify',action='store_true')
    args=ap.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    STAGE.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system='METRIC'
    pigments()
    build()
    parts=groups[:]
    assert len(parts)==len({p.name for p in parts})
    model=finish('Iris   •   Inspection',parts)
    if args.publish or args.proof or args.verify:
        from qualification import verify
        model['sweep']=verify(parts)
    if args.publish or args.proof or 'far' in args.view:
        from archive_iris import package
        package(model,finish,args)
    if args.view:
        gallery.SCRATCH=STAGE
        gallery.VIEWS['iris']=VIEWS
        for p in groups:
            if p.name in ('Azimuth','AzimuthRange'):
                p.obj.rotation_euler.z=radians(args.az)
                if args.park: p.obj.location.z-=TRAVEL
            elif p.name in ('Elevation','ElevationRange'):
                p.obj.rotation_euler.x=radians(90. if args.park else args.el)
            elif p.name in ('ParkLamp','ShadowLamp','HeatBar','PowerBar','TrackLamp','FocusLens'):
                fraction={'ParkLamp':float(args.park),'ShadowLamp':0.,
                              'HeatBar':.71,'PowerBar':.83,'TrackLamp':float(not args.park),
                              'FocusLens':float(not args.park)}[p.name]
                p.obj.scale=(fraction,1.,1.) if fraction else (0.,0.,0.)
        gallery.show('iris',parts,args)


if __name__=='__main__':
    main()
