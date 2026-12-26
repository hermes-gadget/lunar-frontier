"""Handbuilt range model with identical five optical bands and two joints."""
from concentrator import *
from crown import coating,STRUTS,TIPS
from publish_site import single
from publish import read_glb,digest


def rocker(b):
    b.shaft((0.,0.,2.627),Z*3.738,.415,'alloy',12)
    b.box(-Y*.148+Z*4.461,(.608,.437,1.625),'alloy',.101)
    b.turn(-Y*.565,Z,[(5.25,.487,'orange'),(5.34,.61,'ivory'),
        (5.53,.6,'armor')],'armor',12,False)
    b.box(-Y*.331+Z*5.601,(1.772,.801,.254),'armor',.091)
    for s in SIDES:
        p=PIVOT+s*X*.795
        b.prism(p,[(-.523,-1.229),(.05,-1.229),(.122,.02),(-.085,.107),(-.518,-.521)],
                .364,'ivory',frame(Y,Z))
        b.shaft(p+X*s*.126,p+X*s*.19,.222,'orange',10)
        b.shaft(p+X*s*.189,p+X*s*.239,.155,'ink',10)
        b.beam(p-Y*.097,p-Y*.742-Z*.588,.08,.092,'orange',0.,up=X)
        b.beam(p-Y*.742-Z*.589,p-X*.317*s-Y*.424-Z*1.247,.081,.09,'orange',0.,up=X)


def panels(b):
    buf=b.target()
    for i in range(SECTORS*2):
        u,t=radial(i*.5),radial((i+1)*.5)
        for j,(r0,r1) in enumerate(zip(BANDS,BANDS[1:])):
            a=parabola(u,r0)
            c=parabola(t,r0)
            d=parabola(t,r1)
            e=parabola(u,r1)
            p=buf.add([a,c,d,e])
            buf.face((p,p+1,p+2,p+3),coating(i,j))
            k=buf.add([pt-Y*.046 for pt in (a,c,d,e)])
            buf.face((k+3,k+2,k+1,k),'anthracite' if (i//2+j)%3 else 'armor')
        col='orange' if i//2 in TIPS and i%2 else 'ivory'
        b.beam(parabola(u,4.531,-.074),parabola(t,4.531,-.074),.128,.195,col,0.,up=Y)
        if i%2==0:
            for ra,rb,da,db in [(.42,2.8,-.097,-.357),(2.8,4.55,-.357,-.161)]:
                b.beam(parabola(u,ra,da),parabola(u,rb,db),.083,.079,'mist',0.,up=Y)
        b.beam(parabola(u,2.892,-.253),parabola(t,2.892,-.253),.093,.076,'brass',0.,up=Y)


def primary(b):
    panels(b)
    p=PIVOT+Y*(VERTEX+FOCAL)
    b.turn(PIVOT,Y,[(-.19,.183,'ink'),(.296,.507,'orange'),(.39,.562,'alloy'),
        (.481,.527,'ink'),(.517,.396,'brass'),(.545,.276,'cold')],'cold',16)
    b.shaft(PIVOT-X*.642,PIVOT+X*.642,.191,'ink',10)
    b.turn(p,Y,[(-.307,.209,'ink'),(-.11,.298,'orange'),(-.019,.421,'titanium'),
               (.083,.414,'brass'),(.242,.387,'ivory'),(.412,.279,'ink'),
               (.439,.158,'cold')],'ink',12)
    for i in STRUTS:
        u,t=sector(i)
        pt=parabola(u,4.281,.074)
        b.beam(pt,p+u*.41,.212,.127,'ink',0.,up=u)
        b.beam(pt+Y*.114,p+u*.39+Y*.128,.128,.068,'brass',0.,up=u)
        b.box(pt,(.333,.326,.103),'orange',.044,0.,frame(t,u))


def yard(b):
    b.turn((0.,0.,0.),Z,[(.086,.976,'ink'),(.341,1.144,'armor'),(.61,1.,'ivory'),
        (.742,.956,'orange'),(.97,.785,'titanium'),(1.15,.718,'ivory'),(3.164,.681,'ink'),
        (3.199,.686,'orange'),(3.277,.68,'titanium'),(3.521,.524,'ink')],'ink',12)
    for i in range(4):
        u=Y*cos(i*pi/2)+X*sin(i*pi/2)
        f=frame(Z.cross(u),Z)
        q=u*.711+Z*2.11
        b.box(q,(.169,1.82,.094),'orange',.034,0.,f)
        b.box(q+u*.023,(.606,.638,.101),'ink',.054,0.,f)
        b.box(q+u*.084,(.512,.512,.022),'ivory',.052,0.,f)
    for s in SIDES:
        a=V((s*3.32,-.404,.988))
        f=frame(Y*s,V((-s*.43,0.,.902)))
        u,v,n=f
        b.box(a,(3.971,1.688,.246),'mist',.09,0.,f)
        for j in range(8):
            p=a+u*(.461*(j-3.5))+n*.123
            b.box(p,(.441,1.441,.034),'cold',.031,0.,f)
        b.box(a-n*.128,(3.659,1.483,.081),'ink',.053,0.,f)
        for t in SIDES:
            p=V((s*1.746,t*1.722,0.))
            b.turn(p,Z,[(0.,.365,'ink'),(.062,.424,'titanium'),
                (.126,.243,'alloy'),(.382,.194,'orange'),(.524,.272,'armor')],'ink',8)
            b.box(p+Z*.602,(.784,.69,.274),'mist',.065)
            b.beam(p+Z*.519,Z*.451,.469,.247,'armor',0.)
            b.shaft(p+Z*.779,Z*1.396,.137,'ivory',6)
            p=V((s*3.64,-.404+t*1.43,0.))
            b.turn(p,Z,[(0.,.237,'armor'),(.082,.283,'titanium'),(.213,.131,'alloy'),
                (.363,.124,'mist')],'ink',8)
            b.beam(p+Z*.374,V((s*1.547,t*1.488,.48)),.256,.182,'ink',0.)
            b.beam(a+Y*t*1.914+v*.56,a+Y*t*1.914-v*.564,.173,.271,'ivory',0.,up=n)
            corner=V((s*2.4,t*1.082-.404,1.448))
            b.beam(a+Y*t*1.873+v*.593,corner,.133,.098,'brass',0.)
            b.beam(corner,V((s*.62,t*.392,1.104)),.133,.098,'brass',0.)
    b.box((0.,2.176,.062),(.787,3.07,.124),'armor',.09)
    b.box((0.,4.188,1.021),(2.098,1.079,1.477),'ivory',.123)
    b.box((0.,4.171,1.788),(1.717,.682,.093),'armor',.092)
    b.box((-.312,4.723,1.087),(1.277,.964,.087),'ink',.061,0.,FRONT)
    b.box((.634,4.724,1.362),(.421,.263,.068),'anthracite',.043,0.,FRONT)
    b.box((-.588,4.733,1.677),(.664,.189,.065),'anthracite',.031,0.,FRONT)
    b.box((.027,4.711,.543),(1.791,.091,.067),'orange',.024,0.,FRONT)
    b.shaft(SOCKET-Y*.114,SOCKET-Y*.003,.126,'orange',10)
    b.shaft(SOCKET-Y*.003,SOCKET,.089,'ink',10)
    b.box((.0,3.647,1.043),(1.839,.814,.088),'ink',.043,0.,INSIDE)
    for s in SIDES:
        b.box((s*1.074,4.096,1.232),(.449,.466,.045),'ink',.034,0.,side(s))
        b.box((s*1.161,4.508,1.101),(.076,.102,.968),'orange',.021)
        for t in SIDES:
            b.shaft((s*.794,4.189+t*.403,0.),(s*.794,4.189+t*.403,.38),.169,'armor',8)


def build_profile():
    base=Module('FootprintRange')
    slew=Module('AzimuthRange',THRUST)
    head=Module('ElevationRange',PIVOT,slew)
    yard(base)
    rocker(slew)
    primary(head)
    return [base,slew,head]


def paint(part):
    mesh=part.obj.data
    optics=[f.index for f in mesh.polygons if mesh.materials[f.material_index].name.startswith('LF_Iris_mirror')]
    single(mesh)
    mesh.materials[0].name='LF_Iris_Profile'
    if optics:
        assert len(optics)==240
        lens=mesh.materials[0].copy()
        lens.name='LF_Iris_mirrorRange'
        bs=lens.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Metallic'].default_value=.754
        bs.inputs['Roughness'].default_value=.149
        mesh.materials.append(lens)
        for i in optics:
            mesh.polygons[i].material_index=1
        mesh.update()


def export(path,model):
    bpy.ops.object.select_all(action='DESELECT')
    for part in model['parts']:
        part.obj.select_set(True)
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_materials='EXPORT',
        use_selection=True,export_image_format='AUTO',export_texcoords=False,export_normals=True,export_tangents=False,
        export_yup=True,export_animations=False,export_cameras=False,export_lights=False,export_apply=True)
    assert 'FINISHED' in result
    h,_=read_glb(path)
    prim=[p for mesh in h['meshes'] for p in mesh['primitives']]
    assert len(h['nodes'])==len(h['meshes'])==3 and len(prim)==4
    assert all('COLOR_0' in p['attributes'] for p in prim)
    assert not h.get('images') and not h['buffers'][0].get('uri')
    assert sum(h['accessors'][p['indices']]['count']//3 for p in prim)==model['tri']
    return {'asset':'assets/iris/'+path.name,'sha256':digest(path),'bytes':path.stat().st_size,
            'triangles':model['tri'],'surfaces':len(prim),'nodes':[p.name for p in model['parts']]}
