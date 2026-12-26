"""Swept limits and real assembly contact checks in Blender world space."""
from mathutils.bvhtree import BVHTree
from concentrator import *
from foundations import BORE,PLATE,HUB


def limits(parts):
    # A projected point has height y sin(a) + z cos(a) over a in [0,pi/2].
    # Evaluate the endpoints and every internal stationary point analytically.
    # For the radial span the worst azimuth is any angle placing that vertex
    # on a cardinal. The entirety of each triangle lies inside those bounds.
    top,low,span,park=0.,1e9,0.,1e9
    for part in parts:
        mesh=part.obj.data
        matrix=part.obj.matrix_world
        for v in mesh.vertices:
            x,y,z=(matrix@v.co)-PIVOT
            hi,lo=max(y,z),min(y,z)
            if y*z>0.:
                if hi>0.: hi=hypot(y,z)
                else: lo=-hypot(y,z)
            radial=sqrt(x*x+y*y+z*z-(min(y*y,z*z) if y*z>0. else 0.))
            top=max(top,hi+PIVOT.z)
            low=min(low,lo+PIVOT.z)
            span=max(span,radial)
            park=min(park,PIVOT.z-TRAVEL+y)
    measures=dict(low_m=round(low,6),high_m=round(top,6),
                  radius_m=round(span,6),park_low_m=round(park,6),
                  lift_m=TRAVEL,steps_deg=[0,90])
    print('Collector bound',measures,flush=True)
    assert low>=2.2 and park>4.09 and top<11.8 and span<5.01
    return measures


def skirt(part):
    # The entire lift stroke lies in the bearing even after allowing for
    # the smaller apothem of the 48-sided stationary bushing.
    tube=[]
    outer=[]
    for v in part.obj.data.vertices:
        p=part.obj.matrix_world@v.co
        if p.z-TRAVEL<=PLATE:
            tube.append((p.xy.length,p.z-TRAVEL))
        if p.xy.length>=BORE*cos(pi/48):
            outer.append(p.z-TRAVEL)
    gap=BORE*cos(pi/48)-max(p[0] for p in tube)
    shoe=min(p[1] for p in tube)-HUB
    flange=min(outer)-PLATE
    print('Lift clearances',round(gap,5),round(shoe,5),round(flange,5),flush=True)
    assert gap>.014 and shoe>.11 and flange>.06
    return [round(d,6) for d in (gap,shoe,flange)]


def polygons(parts,check_bearing):
    # Restrict to the actual trunnion box. Every sweep pose has the same
    # x coordinate and (y,z) radius. Only the rotating axle itself is allowed
    # to overlap the central bore of the outer cheek.
    verts=[]
    faces=[]
    for part in parts:
        mesh=part.obj.data
        points=[(part.obj.matrix_world@v.co)-PIVOT for v in mesh.vertices]
        remap={}
        for poly in mesh.polygons:
            ids=poly.vertices[:]
            p=[points[i] for i in ids]
            if check_bearing:
                if all(abs(q.x)>.535 and hypot(q.y,q.z)<.146 for q in p): continue
                if min(q.x for q in p)>1.25 or max(q.x for q in p)<-1.25: continue
                if min(q.y for q in p)>2.15 or max(q.y for q in p)<-2.15: continue
                if min(q.z for q in p)>2.15 or max(q.z for q in p)<-2.15: continue
            elif max(q.z for q in p)<-2.01:
                continue
            for i in ids:
                if i not in remap:
                    remap[i]=len(verts)
                    verts.append(points[i])
            faces.append(tuple(remap[i] for i in ids))
    return verts,faces


def mating(head,slew):
    fixed,stops=polygons([slew],False)
    yoke=BVHTree.FromPolygons(fixed,stops)
    mobile,skin=polygons(head,True)
    failures=[]
    for deg in range(91):
        pose=Matrix.Rotation(radians(deg),3,'X')
        tree=BVHTree.FromPolygons([pose@v for v in mobile],skin)
        overlap=tree.overlap(yoke)
        if overlap:
            a,b=overlap[0]
            failures.append((deg,len(overlap),tuple(round(t,4) for t in pose@mobile[skin[a][0]]),
                tuple(round(t,4) for t in fixed[stops[b][0]])))
    if failures:
        print('INTERFERENCE',failures[:4],failures[-3:],flush=True)
        raise AssertionError('Collector intersects a trunnion outside its shaft')
    print('Trunnion check clear from horizon to zenith, 91 stops',flush=True)


def slab(points,level,above):
    """Vertices of a planar face clipped at a horizontal test plane."""
    result=[]
    for p,q in zip(points,points[1:]+points[:1]):
        if (p.z>=level)==above:
            result.append(p)
        if (p.z-level)*(q.z-level)<0.:
            result.append(p.lerp(q,(level-p.z)/(q.z-p.z)))
    return result


def stem_clearance(head,foot):
    # The bowl below the axle has positive forward depth. Pitching it
    # upward increases both depth and altitude while it stays below the
    # shaft. The rear of a horizon bowl therefore sets the minimum forward
    # distance at every lower slab. Compare against ALL azimuths using a
    # circumcircle around each clipped, stationary piece at that height.
    def candidates(part,moving):
        mesh=part.obj.data
        points=[part.obj.matrix_world@v.co for v in mesh.vertices]
        for poly in mesh.polygons:
            face=[points[j] for j in poly.vertices]
            if moving:
                if min(p.y for p in face)<0.:
                    assert max((p-PIVOT).length for p in face)<PIVOT.z-PLATE
                if min(p.z for p in face)<=PLATE:
                    yield face
            elif max(p.z for p in face)>2.2:
                yield face
    fixed=list(candidates(foot,False))
    moving=[f for part in head for f in candidates(part,True)]
    gap=999.
    for i in range(8):
        low=2.2+i*(PLATE-2.2)/8
        high=2.2+(i+1)*(PLATE-2.2)/8
        support=max(p.xy.length for f in fixed for p in slab(f,low,True))
        depth=min(p.y for f in moving for p in slab(f,high,False))
        gap=min(gap,depth-support)
    print('All-azimuth mast margin',round(gap,5),flush=True)
    assert gap>.035
    return round(gap,6)


def verify(full):
    head=[p for p in full if p.name in ('Elevation','Petals','Receiver','FocusLens')]
    slew=next(p for p in full if p.name=='Azimuth')
    record=limits(head)
    record['lift_gaps_m']=skirt(slew)
    record['mast_margin_m']=stem_clearance(head,next(p for p in full if p.name=='Footplate'))
    mating(head,slew)
    return record
