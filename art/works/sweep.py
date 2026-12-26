"""Conservative fixed-envelope, articulating joint and carrier passage checks."""
from fieldkit import *
from mathutils.bvhtree import BVHTree
from mathutils.geometry import intersect_ray_tri
from showcase import pose

def verify(catalog):
    for key,model in catalog.items():
        parts=model['parts']
        geo={}
        for part in parts:
            mesh=part.obj.data
            mesh.calc_loop_triangles()
            geo[part.name]=([v.co.copy() for v in mesh.vertices],[tuple(t.vertices) for t in mesh.loop_triangles])
        x,z=model['footprint']
        problems={}
        for i in range(13):
            t=i/12
            pose(parts,t)
            verts={}
            for part in parts:
                mat=part.obj.matrix_world
                vertices=[mat@p for p in geo[part.name][0]]
                verts[part.name]=vertices
                if any(abs(p.x)>x/2+.0005 or abs(p.y)>z/2+.0005 or p.z<-.0005 for p in vertices):
                    problems.setdefault((part.name,'footprint'),(t,0))
            cache={}
            def tree(name):
                if name not in cache:
                    cache[name]=BVHTree.FromPolygons(verts[name],geo[name][1],all_triangles=True)
                return cache[name]
            def contact(a,b,h):
                aa=[verts[a][j] for j in geo[a][1][h[0]]]
                bb=[verts[b][j] for j in geo[b][1][h[1]]]
                for source,target in ((aa,bb),(bb,aa)):
                    for p,q in zip(source,source[1:]+source[:1]):
                        x=intersect_ray_tri(*target,q-p,p,True)
                        if x is not None and (x-p).length<=(q-p).length+.00001: return x
                return sum(aa[1:],aa[0])/3
            def clash(a,b,filter_fn=None):
                if (a,b) in problems: return
                hits=tree(a).overlap(tree(b))
                if filter_fn:
                    hits=[h for h in hits if filter_fn(contact(a,b,h))]
                if hits:
                    problems[a,b]=(round(t,4),len(hits),tuple(round(x,4) for x in contact(a,b,hits[0])))
            if key=='solar':
                for s in ('Left','Right'):
                    for panel in ('Inner','Outer'):
                        clash(panel+s,'SolarAnchor',lambda p:p.z<2.)
                    clash('Outer'+s,'SolarPitch')
                    clash('Outer'+s,'Inner'+s,lambda p:abs(p.z-3.118)<.53 and p.y>.14)
                clash('OuterLeft','OuterRight')
                clash('InnerLeft','InnerRight')
            if key=='battery':
                clash('Radiator','ReserveBus',lambda p:p.y>-.28)
            if key=='mast':
                clash('Elevation','Rangefinder')
                clash('Elevation','SurveyTripod')
                clash('Elevation','Azimuth',lambda p:abs(p.x)>.423)
            if key=='depot':
                for s in ('In','Out'):
                    clash(s+'FrontGate',s+'RearGate')
                if i==0:
                    # Full-width swept box, including the wheel surface margin.
                    v=[V((sx*2.511,sy*.65,h)) for sx in (-1,1) for sy in (-1,1) for h in (1.051,2.50)]
                    f=[(0,1,3,2),(4,6,7,5),(0,2,6,4),(1,5,7,3),(0,4,5,1),(2,3,7,6)]
                    through=BVHTree.FromPolygons(v,f)
                    for name in verts:
                        if tree(name).overlap(through) or any(abs(q.y)<=.65 and 1.051<=q.z<=2.5 for q in verts[name]):
                            problems[name,'carrier lane']=(0,0)
        pose(parts,0.)
        print('SWEEP',key,'13 poses',problems,flush=True)
        model['clean']=not problems
    if not all(m['clean'] for m in catalog.values()):
        raise ValueError('Review sweep contacts before publishing')
