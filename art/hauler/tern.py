"""Tern H8 autonomous mine hauler. One metre units, Z up and +Y forward."""
from pathlib import Path
import argparse
from math import radians
import sys

import bpy

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
OUT=ROOT/'assets'/'hauler'
sys.dont_write_bytecode=True
sys.path[0:0]=[str(HERE),str(HERE.parent/'rover')]

import geometry as g
import materials
import studio
import hullpaint
import running
import freight
import prow
from geometry import V,X,Y,Z,O,empty

cli=argparse.ArgumentParser()
cli.add_argument('--revision',type=int,default=3)
cli.add_argument('--export',action='store_true')
cli.add_argument('--shots',nargs='*',default=[])
cli.add_argument('--width',type=int,default=1024)
cli.add_argument('--samples',type=int,default=6)
cli.add_argument('--out',type=Path,default=Path('/tmp/lf-art/hauler'))
args=cli.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
g.REV=args.revision
args.out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
g.TARGET=bpy.data.collections.new('H8 | shuttle carrier')
bpy.context.scene.collection.children.link(g.TARGET)
materials.PALETTE.update({
    'Ochre': ('EC6817',.25,.37,0,1),
    'Iron': ('59616A',.82,.43,0,1),
    'Dust': ('8D887F',.58,.55,0,1),
    'Carbon': ('20262D',.68,.39,0,1),
    'Petrol': ('25616F',.38,.34,0,1),
    'Exchange': ('ECF5FF',.11,.19,5.2,1),
    'Beacon': ('FD9222',.20,.28,3.1,1),
})
materials.create()
for name,material in g.MATERIALS.items():
    material.name='H8_'+name

if g.REV>=3:
    hullpaint.apply((OUT if args.export else args.out)/'textures')
root=empty('TernH8',size=.38)
running.build(root)
freight.build(root)
prow.build(root)

print('Tern H8 assemblies',len(bpy.data.objects),flush=True)
if args.export:
    import publish
    publish.save(HERE,OUT,g.REV,root)

studio.SHOTS={
    'hero': ((-9.5,12.7,6.38),(0,-.08,1.53),52),
    'rear': ((8.91,-11.9,5.98),(0,-.16,1.52),51),
    'broadside': ((-15.08,-1.07,3.26),(0,0,1.64),56),
    'empty': ((7.0,11.03,7.55),(0,-.02,1.50),46),
    'transfer': ((-11.1,-9.6,8.65),(-1.66,-.13,1.71),44),
    'terminal': ((-5.72,7.51,3.77),(-.1,2.53,1.80),41),
    'bogie': ((-4.48,2.87,1.29),(-1.52,1.74,.87),31),
    'drum': ((3.76,-7.01,3.51),(0,-3.09,1.53),34),
    'manifest': ((-3.95,-4.13,6.59),(0,-.71,2.25),38),
}
if args.shots:
    studio.start(args.samples,args.width)
    studio.area('Fascia',(0.3,6.4,2.0),(0,2.6,1.16),406,3,(.82,.89,1))
    studio.area('Load rim',(-3.6,-6.4,3.6),(-1.3,-2.6,1.8),732,3,(1,.81,.64))
    for name in args.shots:
        freight.stage(name)
        studio.capture(args.out/f"h{g.REV}_{name}.png",name)
