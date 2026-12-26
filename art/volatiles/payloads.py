"""Resource carriers. The sled owns its chassis and the underside of the tray."""
from plantkit import *

def tray(key,far=False):
    b=Module(key.title()+('Far' if far else 'Load'))
    b.box((0,0,.037),(.714,1.059,.074),'tray',.064,.011 if not far else 0)
    b.box((0,0,.092),(.697,1.009,.151 if far else .087),key,.044,.009 if not far else 0)
    if far: return b
    b.box((0,0,.139),(.663,.996,.049),'ceramic',.043,.009)
    for s in (-1,1):
        b.box((s*.31,0,.139),(.067,.939,.068),'titanium',.025,.006)
        for t in (-1,1):
            b.box((s*.299,t*.434,.16),(.096,.093,.069),'rubber',.021,.007)
            b.bolt((s*.299,t*.434,.194),Z,.019,'chrome')
    return b

def water(far):
    # Low, rectangular blue bladder tank inside a protective impact frame.
    b=tray('water',far)
    b.box((0,0,.418),(.654,.941,.531),'water',.107,.033 if not far else 0)
    b.box((0,0,.672),(.69,.967,.107),'shell',.067,.016 if not far else 0)
    b.box((0,0,.738),(.661,.926,.089),'water',.091,.012 if not far else 0)
    b.shaft((-.102,.182,.764),(-.102,.182,.851),.134,'rubber',10)
    b.shaft((-.102,.182,.845),(-.102,.182,.885),.122,'chrome',10)
    if far: return b
    b.tag('waterwid',(.046,-.201,.784),.381,.192,frame(-X,-Y))
    b.turn((-.102,.182,.877),Z,[(0,.111),(.02,.103,'tray'),(.041,.094,'water'),(.051,.076)],'tray',12,False)
    for i in range(6):
        p=V((-.102,.182,.902))+V((cos(i*pi/3),sin(i*pi/3),0))*.094
        b.bolt(p,Z,.014,'chrome')
    for s in (-1,1):
        q=V((s*.337,0,.407))
        f=side(s)
        b.box(q,(.59,.354,.042),'water',.028,.006,f)
        b.tag('waterwid',q+f[2]*.023,.382,.183,f)
        b.tag('waterw',local(q,f,0,-.121,.024),.341,.059,f)
        b.pipe([(s*.267,-.308,.758),(s*.267,-.308,.84),(s*.267,.369,.84),(s*.267,.369,.768)],.021,'rubber',.052)
        for t in (-1,1):
            b.box((s*.333,t*.346,.413),(.041,.064,.537),'titanium',.016,.004)
            b.box((s*.333,t*.344,.586),(.054,.08,.06),'rubber',.009,.004)
        f=INSIDE if s<0 else FRONT
        b.box((0,s*.474,.391),(.456,.313,.053),'rubber',.081,.008,f)
        b.tag('waterw',(0,s*.504,.401),.363,.079,f)
    return b

def oxygen(far):
    # Single horizontal green pressure capsule in a pair of stainless hoops.
    b=tray('oxygen',far)
    p=V((0,-.431,.527))
    b.turn(p,Y,[(0,.145),(.06,.239),(.126,.293),(.217,.328),(.642,.328),(.736,.293),(.798,.239),(.86,.146)],
        'oxygen',12 if far else 24)
    for s in (-1,1):
        q=V((0,s*.294,.526))
        if far:
            b.box((0,s*.29,.192),(.421,.132,.121),'tray',.032)
            b.shaft(q-Y*.032,q+Y*.032,.339,'shell',12)
            continue
        annulus(b,q,Y,.342,.075,.073,'ceramic',24)
        b.turn((0,s*.417,.526),Y*s,[(0,.167),(.017,.163,'tray'),(.045,.149,'brass'),(.059,.114,'rubber'),
                  (.068,.094,'chrome'),(.103,.051,'tray')],'alloy',14)
        for t in (-1,1):
            b.beam((s*.248,t*.272,.163),(s*.279,t*.291,.378),.074,.107,'tray',.009)
            b.bolt((s*.314,t*.292,.255),X*s,.027,'alloy',True)
        f=side(s)
        q=V((s*.326,0,.536))
        b.box(q,(.436,.252,.052),'oxygen',.038,.007,f)
        b.tag('oxygenwid',q+f[2]*.028,.25,.161,f)
        b.tag('oxygenw',local(q,f,0,-.088,.029),.311,.039,f)
    b.box((0,0,.855),(.311,.39,.059),'oxygen',.049,.01 if not far else 0)
    if not far: b.tag('oxygenwid',(0,0,.886),.256,.18,frame(-X,-Y))
    return b

def hydrogen(far):
    # Three tall violet bottles. The bridge is the inspection silhouette.
    b=tray('hydrogen',far)
    positions=[(-.146,-.185),(.146,-.185),(0,.162)]
    for j,(x,y) in enumerate(positions):
        p=V((x,y,.159))
        b.turn(p,Z,[(0,.108,'tray'),(.047,.142,'hydrogen'),(.534,.142,'hydrogen'),(.62,.136,'hydrogen'),
            (.662,.099,'shell'),(.69,.049,'titanium'),(.757,.049,'brass')],'hydrogen',10 if far else 18)
        if not far:
            for z in (.151,.523):
                annulus(b,p+Z*z,Z,.15,.02,.041,'ceramic',16)
            b.shaft(p+Z*.716,p+Z*.787,.056,'brass',12)
            b.shaft(p+Z*.771,p+Z*.812,.048,'rubber',10)
    b.box((0,0,.207),(.608,.786,.107),'hydrogen',.078,.016 if not far else 0)
    for s in (-1,1):
        b.box((s*.298,0,.506),(.052,.776,.178),'hydrogen',.016,.005 if not far else 0)
        b.box((s*.298,0,.716),(.072,.783,.061),'shell',.021,.007 if not far else 0)
        b.shaft((s*.257,.346,.217),(s*.257,.346,.968),.036,'tray',8)
        if far:
            b.shaft((s*.257,-.346,.217),(s*.257,-.346,.753),.043,'tray',8)
        else:
            b.tag('hydrogenwid',(s*.325,0,.508),.242,.152,side(s))
            b.pipe([(s*.256,.344,.943),(s*.256,-.342,.943),(s*.256,-.342,.214)],.027,'titanium')
            b.shaft((s*.222,-.319,.961),(s*.222,.316,.961),.036,'hydrogen',10)
    for s in (-1,1):
        b.box((0,s*.361,.491),(.512,.058,.213),'hydrogen',.027,.006 if not far else 0)
        if far:
            b.shaft((s*.257,-.346,.217),(s*.257,-.346,.753),.043,'tray',8)
        else:
            b.tag('hydrogenwid',(0,s*.393,.491),.215,.147,FRONT if s>0 else INSIDE)
    b.box((0,.293,.964),(.572,.178,.081),'hydrogen',.029,.009 if not far else 0)
    if not far:
        b.tag('hydrogenw',(0,.293,1.007),.46,.091,frame(-X,-Y))
        b.pipe([(-.143,-.188,.914),(-.143,.169,.918),(.146,.169,.918),(.146,-.188,.914)],.023,'brass')
    return b

def load(key,far=False):
    return {'water':water,'oxygen':oxygen,'hydrogen':hydrogen}[key](far)

def one_surface(ob):
    """Preserve broad color blocks in a single vertex-color draw for distant use."""
    mesh=ob.data
    colors=mesh.color_attributes.new(name='TransitColor',type='BYTE_COLOR',domain='CORNER')
    by_face=[tuple(mesh.materials[p.material_index].diffuse_color) for p in mesh.polygons]
    for f,c in zip(mesh.polygons,by_face):
        for loop in f.loop_indices:
            colors.data[loop].color=c
    shared=bpy.data.materials.get('TransitColor')
    if not shared:
        shared=bpy.data.materials.new('TransitColor')
        shared.use_nodes=True
        nodes=shared.node_tree.nodes
        color=nodes.new('ShaderNodeVertexColor')
        color.layer_name='TransitColor'
        color.location=(-411,345)
        shader=next(n for n in nodes if n.type=='BSDF_PRINCIPLED')
        shared.node_tree.links.new(color.outputs['Color'],shader.inputs['Base Color'])
        shared.diffuse_color=(1,1,1,1)
    mesh.materials.clear()
    mesh.materials.append(shared)
    for p in mesh.polygons: p.material_index=0
