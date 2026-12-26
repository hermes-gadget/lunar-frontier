"""Recover the bearing face of each fixed GLB shoe in local Godot XZ metres."""
from argparse import ArgumentParser
from pathlib import Path
import sys,json,tempfile
import numpy as np

HERE=Path(__file__).resolve().parent
ASSETS=HERE.parents[1]/'assets'
SCRATCH=Path(tempfile.gettempdir())/'lf-art'/'footings'
sys.dont_write_bytecode=True
sys.path.insert(0,str(HERE.parent/'meridian'))
from gauge import read

# Intentionally omit augers, bucket wheels, approach ramps and moving joints.
# The two H01 files share one ground datum with the airlock 6.8 m forward.
CONTACTS={
    'hearth':[('habitat/habitat','HabShell',0.),('habitat/airlock','LockShell',-6.8)],
    'crew_wing':[('settlement/crew_wing','CrewShell',0.)],
    'workshop':[('settlement/workshop','WorkshopShell',0.)],
    'depot':[('works/depot','DepotPallet',0.)],
    'solar':[('works/solar','SolarAnchor',0.)],
    'battery':[('works/battery','BatteryPallet',0.)],
    'mast':[('works/mast','SurveyTripod',0.)],
    'digger':[('industry/digger','DiggerSaddle',0.)],
    'press':[('industry/press','PressSaddle',0.)],
    'smelter':[('metals/smelter','SmelterSaddle',0.)],
    'assembler':[('metals/assembler','AssemblerSaddle',0.)],
    'junction':[('metals/junction','JunctionSaddle',0.)],
    'purifier':[('volatiles/purifier','Saddle',0.)],
    'electrolyser':[('volatiles/electrolyser','Saddle',0.)],
    'thermal':[('volatiles/thermal','Saddle',0.)],
    'cell':[('power/cell','Saddle',0.)],
    'helios':[('field_generator/helios','OperatorPanel',0.)],
    'iris':[('iris/iris','Footplate',0.)],
    'pylon':[('power/pylon','SocketPlinth',0.)],
    'fission':[('power/fission','LandingFrame',0.)],
    'receiver':[('meridian/receiver','Pedestal',0.)],
    'dispatch':[('freight/dispatch','Apron',0.)],
    'cold':[('freight/cold','ColdSaddle',0.)],
    'overpass':[('overpass/overpass','StaticCrossing',0.)],
    'launch':[('launchpad/launch','LaunchApron',0.)],
    'gallery':[('launchpad/gallery','GalleryDeck',0.)],
}


def area2(a,b,c):
    return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])


def hull(points):
    """The underside of each foot or plate is convex at the bearing plane."""
    def chain(items):
        result=[]
        for p in items:
            while len(result)>1 and area2(result[-2],result[-1],p)<=0.:
                result.pop()
            result.append(p)
        return result[:-1]
    items=sorted(points)
    return chain(items)+chain(items[::-1])


def sections(t):
    floor=t[np.abs(t[:,:,1]).max(axis=1)<.00005][:,:,[0,2]]
    assert len(floor)
    # Weld only the ground faces. A connected body can have six disjoint
    # underside polygons even if the modeller exported it as one mesh.
    edges={}
    for tri in np.rint(floor*10000).astype(int):
        a,b,c=(tuple(p) for p in tri)
        if area2(a,b,c)==0:
            continue
        edges.setdefault(a,set()).update((b,c))
        edges.setdefault(b,set()).update((c,a))
        edges.setdefault(c,set()).update((a,b))
    shapes=[]
    while edges:
        island=set()
        todo={next(iter(edges))}
        while todo:
            p=todo.pop()
            island.add(p)
            todo.update(edges.pop(p)-island)
        contour=hull(island)
        xy=np.array(contour,dtype=float)/10000.
        a,b=xy.min(axis=0),xy.max(axis=0)
        if min(b-a)>.045:
            shapes.append(xy)
    return sorted(shapes,key=lambda t:tuple(t.min(axis=0)))


def take(path,mesh,shift):
    geo,nodes,doc=read(ASSETS/(path+'.glb'))
    node=nodes[mesh]
    assert not set(node).intersection(('matrix','rotation','scale'))
    assert doc['nodes'].index(node) in doc['scenes'][0]['nodes']
    t=geo[mesh]+np.asarray(node.get('translation',[0.,0.,0.]))+[0.,0.,shift]
    assert abs(t[:,:,1].min())<.00005
    return sections(t)


def sample():
    profiles={}
    shapes=[]
    for kind,items in CONTACTS.items():
        feet=[]
        for path,mesh,shift in items:
            for poly in take(path,mesh,shift):
                mid=np.round((poly.min(axis=0)+poly.max(axis=0))*.5,4)
                relative=np.round(poly-mid,4).tolist()
                if relative not in shapes:
                    shapes.append(relative)
                feet.append([*mid.tolist(),shapes.index(relative)])
        assert feet,kind
        profiles[kind]=feet
    return dict(profiles=profiles,shapes=shapes)


def run(args):
    data=sample()
    target=(SCRATCH if args.study else ASSETS/'footings')/'contacts.json'
    text=json.dumps(data,separators=(',',':'))+'\n'
    if args.check:
        assert target.read_text()==text,'Contact file is out of date'
    else:
        target.parent.mkdir(parents=True,exist_ok=True)
        target.write_text(text)
    feet=sum(len(entries) for entries in data['profiles'].values())
    print(len(data['profiles']),'profiles',len(data['shapes']),'shapes',feet,'feet',len(text),'bytes')
    if args.report:
        for kind,profiles in data['profiles'].items():
            print(kind,len(profiles),sorted({p[2] for p in profiles}))
        for i,points in enumerate(data['shapes']):
            print(i,len(points),np.round(np.ptp(points,axis=0),4))


if __name__=='__main__':
    parser=ArgumentParser()
    parser.add_argument('--check',action='store_true')
    parser.add_argument('--study',action='store_true')
    parser.add_argument('--report',action='store_true')
    run(parser.parse_args())
