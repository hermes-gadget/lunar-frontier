"""Measure geometry, snap joints and interaction proxies in exported Godot axes.

Run in a Python installation with numpy. No editor or project import is involved.
"""
from argparse import ArgumentParser
from importlib.util import module_from_spec,spec_from_file_location
from pathlib import Path
import json,sys,tempfile
import numpy as np

HERE=Path(__file__).resolve().parent
RUNTIME=HERE.parents[1]/'assets'/'settlement'
TEMP=Path(tempfile.gettempdir())/'lf-art'/'settlement'
sys.dont_write_bytecode=True
spec=spec_from_file_location('habitat_verifier',HERE.parent/'habitat'/'verify.py')
hab=module_from_spec(spec)
spec.loader.exec_module(hab)

DOORS=('LockOuter','HabFront','HabRear','CrewRear','WorkshopRear')
CREW=('Inez','Sam','Noor')


def distances(datum,box):
    """Horizontal and vertical distance from a standing capsule to this box."""
    centre=np.array(box['centre'])
    span=np.array(box['size'])*.5
    x,y,z=datum
    delta=np.maximum(0,np.abs(centre[[0,2]]-[x,z])-span[[0,2]])
    vertical=max(y-(centre[1]+span[1]),(centre[1]-span[1])-(y+1.88))
    return np.linalg.norm(delta),vertical


def contacts(manifest,meshes,prefix,study):
    nodes=manifest['mesh']['nodes']
    boxes=manifest['godot_collision_boxes']
    ports=manifest['godot_markers']
    anchors=manifest.get('godot_anchors',{})
    assert anchors or study
    assert len(set(b['name'] for b in boxes))==len(boxes)
    assert set(nodes)==set(ports)|set(meshes)
    assert ports[prefix+'PortalFront']==[0,.9,-5] and ports[prefix+'PortalRear']==[0,.9,5]
    for label,sign in [('L',-1),('R',1)]:
        key=prefix+'Rear'+label
        assert nodes[key]==[sign*.472,2.035,4.748]
        assert prefix+'RearDial'+('Inside' if label=='L' else 'Outside') in meshes
        following=[b for b in boxes if b.get('follows')==key]
        assert len(following)==1 and following[0]['centre']==nodes[key]
    for b in boxes:
        x,y,z=b['centre']
        w,h,d=b['size']
        assert min(w,h,d)>0
        if b.get('follows'):
            x+=-1 if b['follows'].endswith('L') else 1
        if y+h*.5>.901 and y-h*.5<3.14:
            assert abs(x)-w*.5>=.899,(b,'open collision box intersects aisle')
        if b['name']==prefix+'Deck':
            assert np.allclose([y+h*.5,d,z],[.9,10,0])
    standing=0
    for name,a in anchors.items():
        assert name in ports and np.linalg.norm(a['facing'])==1
        if a['kind']!='stand':
            assert anchors[a['approach']]['kind']=='stand'
            continue
        standing+=1
        p=ports[name]
        assert p[1]==.9
        for box in boxes:
            horizontal,vertical=distances(p,box)
            assert vertical>=-.001 or horizontal>=.37,(name,box['name'],horizontal)
    if prefix=='Crew' and anchors:
        for name in CREW:
            key=prefix+name
            p=np.array(ports[key+'Seat'])
            assert np.allclose(np.array(ports[key+'Pad'])-p,[-.501,.454,0])
            assert np.allclose(np.array(ports[key+'Pillow'])-ports[key+'Bunk'],[0,.04,-.711])
            assert np.isclose(ports[key+'DiningSeat'][1],1.371)
            arrivals=manifest['arrival_meshes'][name]
            assert all(key+s in arrivals for s in ('Kit','Photos','Meal','Curtain'))
            assert all(n in meshes and len(meshes[n])>0 for n in arrivals)
    if prefix=='Workshop' and anchors:
        for name in CREW:
            assert prefix+name+'Work' in anchors
            assert prefix+name+'Pad' in ports
        assert ports['WorkshopDiagnostic']==ports['WorkshopInezDisplay']
        for n,a in anchors.items():
            assert n.endswith('Work')
            delta=np.array(ports[n[:-4]+'Pad'])-ports[n]
            assert np.linalg.norm(delta[[0,2]])<=.74,(n,delta)
            assert np.dot(delta,a['facing'])>.45,(n,a)
        assert nodes['WorkshopRotor']==[2.984,2.226,-3.739]
    print(prefix,len(boxes),'collision boxes,',standing,'standing approaches with 0.37 m of clearance')


class Assembly(hab.Model):
    def __init__(self,directory,study):
        super().__init__(hab.RUNTIME)
        self.windows=[]
        for model,prefix,delta in [('crew_wing','Crew',10),('workshop','Workshop',20)]:
            meshes=hab.glb(directory/(model+'.glb'))
            manifest=json.loads((directory/(model+'.json')).read_text())
            contacts(manifest,meshes,prefix,study)
            assert not set(self.meshes).intersection(meshes)
            self.meshes.update({n:t+np.array([0,0,delta],dtype=np.float32) for n,t in meshes.items()})
            for n,(x,y,z) in manifest['godot_markers'].items():
                if n.startswith(prefix+'Window'):
                    self.windows.append((n,np.sign(x),y,z+delta))

    def pose(self,opened):
        self.parts.clear()
        for name,t in self.meshes.items():
            if opened and name[:-1] in DOORS:
                t=t.copy()
                t[:,:,0]+=(-1 if name[-1]=='L' else 1)
            self.parts[name]=(t,t.min(axis=1),t.max(axis=1))

    def inspect(self):
        self.pose(False)
        for x,suffix in [(-.32,'L'),(.32,'R')]:
            hits=self.cast(x,1.66,0,2,-8.75,25.19)
            assert all(any(name==door+suffix for name,d in hits) for door in DOORS),hits
        self.pose(True)
        for x in (-.777,-.51,0,.51,.777):
            for y in (.958,1.181,1.96,2.475,3.017):
                hits=self.cast(x,y,0,2,-8.65,25.18)
                assert not hits,(x,y,'corridor obstructed',hits)
        print('Verified ten closed hatch leaves and 25 unobstructed corridor rays through five open hatches.')
        assert len(self.windows)==11
        for name,side,y,z in self.windows:
            hits=self.cast(0,y,z,0,*sorted((0,side*4.61)))
            assert not hits,(name,'window obstructed',hits)
        print('Verified all eleven C02 and W03 window sightlines at 2.441 m.')
        peak=0
        for joint in (5,15):
            for z in (-.879,-.497,-.29,-.113,-.046,-.011,.011,.06,.184,.333,.517,.946):
                hits=self.cast(.117,0,joint+z,1,.5,1.2)
                assert hits,(joint,z,'deck seam open')
                peak=max(peak,abs(max(y for n,y in hits)-.9))
        assert peak<.029,peak
        print('Checked 24 floor samples at both snap joints. Peak deck error %.4f m'%peak)


if __name__=='__main__':
    parser=ArgumentParser()
    parser.add_argument('--study',action='store_true')
    args=parser.parse_args()
    Assembly(TEMP if args.study else RUNTIME,args.study).inspect()
