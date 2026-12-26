"""Sample the continuous motion envelope before exporting a station."""
from mathutils import Matrix
from plantkit import *

def collider(vertices,faces):
    return BVHTree.FromPolygons(vertices,faces,all_triangles=True)

def check_sweep(key,parts):
    count=24
    moving={}
    static=[]
    for p in parts:
        ob=p.obj
        ob.data.calc_loop_triangles()
        v=[ob.matrix_world@pt.co for pt in ob.data.vertices]
        f=[tuple(t.vertices) for t in ob.data.loop_triangles]
        if p.name=='PumpCarriage' or p.name=='Drum' or 'Vane' in p.name or p.name in ('Bypass','Diverter','RearValve'):
            v=[pt.co.copy() for pt in ob.data.vertices]
            if 'Vane' in p.name:
                # Smaller drive pins penetrate the bearing sockets at both ends.
                f=[tri for tri in f if all(abs(v[j].x)<1.108 for j in tri)]
            moving[p.name]=(p.origin,v,f)
        else:
            if p.name=='PlateStack':
                # Ignore the two machined rails on which the indicator slides.
                # Restrict the exception to the long axis of each guide shaft.
                def guide(tri):
                    return any(all(abs(v[i].z-z)<.044 and abs(v[i].y-1.07)<.044 and abs(v[i].x)<=.711 for i in tri)
                               and max(v[i].x for i in tri)-min(v[i].x for i in tri)>1 for z in (3.228,3.396))
                f=[tri for tri in f if not guide(tri)]
            static.append((p.name,collider(v,f)))
    for j in range(count+1):
        tests=static.copy()
        t=j/count
        for name,(q,v,f) in moving.items():
            pos=q
            if name=='Drum':
                angle,axis=t*2*pi,'X'
            elif name=='PumpCarriage':
                pos=q+X*(t-.5)*.862
                angle,axis=0,'X'
            elif 'Vane' in name:
                angle,axis=radians(t*(-59 if name.startswith('Front') else 59)),'X'
            else:
                angle,axis=t*pi*.5,'Y'
            m=Matrix.Translation(pos)@Matrix.Rotation(angle,4,axis)
            coords=[m@a for a in v]
            obj=collider(coords,f)
            assert all(abs(p.x)<=2.5 and abs(p.y)<=2 and (p.z>2.50 or abs(p.y)>.65) for p in coords)
            for dest,target in tests:
                hit=obj.overlap(target)
                if hit:
                    sample=[tuple(round(n,4) for n in coords[i]) for i in f[hit[0][0]]]
                    raise ValueError(f'{key} pose {j} {name} against {dest}, {len(hit)} triangle pairs near {sample}')
            tests.append((name,obj))
    print('PASS',key,len(moving),'joints at',count+1,'positions',flush=True)
