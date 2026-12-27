"""Author pressure-room furnishings and export colour-batched variants."""
from pathlib import Path
import bpy,sys,struct,tempfile,json,hashlib
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
OUT=ROOT/'assets'/'interiors'
OUT.mkdir(parents=True,exist_ok=True)
sys.path[:0]=[str(HERE),str(HERE.parent/'habitat')]
sys.dont_write_bytecode=True
import fabricate as art
import finish,forms,work,home

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
finish.make()
art.MATERIALS['pilot']=art.MATERIALS['aqua'].copy()
art.MATERIALS['pilot'].name='Fixture_pilot'
scene=bpy.context.scene
scene.unit_settings.system='METRIC'
scene['datum']='Metres. Origin on floor at fixture centre. Approach from +Y.'
items=[('Workbench',work.service,2.,1.5,.8),('Analysis',work.lab,2.,1.6,.9),
       ('Survey',work.survey,1.6,1.6,.75),('Treatment',home.clinic,2.25,1.5,1.),
       ('Galley',home.mess,2.,.92,1.5),('Welcome',home.guest,2.,.92,1.5)]
mesh_list=[]
for rich in (True,False):
    col=bpy.data.collections.new('01 / Workshop' if rich else '02 / Low')
    scene.collection.children.link(col)
    for i,(name,make,w,h,d) in enumerate(items):
        forms.begin(name,rich)
        make()
        ob=art.finish(col)[0]
        # A readable source sheet, with both LODs side by side.
        ob.location=(2.65*min(i,4),2. if rich else -2.,0.)
        ob['size_godot']=[w,h,d]
        mesh_list.append(ob)
        for j,(lo,hi) in enumerate([(-w/2,w/2),(-d/2,d/2),(0.,h)]):
            axis=[v.co[j] for v in ob.data.vertices]
            assert min(axis)>=lo-.0001 and max(axis)<=hi+.0001,(ob.name,j,min(axis),max(axis),lo,hi)
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'interiors.blend'),compress=True)

# Retain the exact metre-based unwrap of each manufacturing finish. Bake
# the different base pigments into the mesh's corner colours so the engine
# can submit all ceramic pieces together. Leave the repaintable trim and
# live electrical circuits as their own surfaces.
def srgb(v):
    return v*12.92 if v<=.0031308 else 1.055*pow(v,1./2.4)-.055

def batched(ob):
    mesh=ob.data
    surfaces=[]
    indices=[]
    colors=mesh.color_attributes.new('Pigment','FLOAT_COLOR','CORNER')
    lookup=[]
    for m in list(mesh.materials):
        key=m.name.removeprefix('Hearth_')
        if key in ('orange','smoke','pane','gold','task','aqua','soft','dim','Fixture_pilot'):
            lookup.append((m,(1.,1.,1.,1.)))
            continue
        group='iron' if key in ('iron','bright','brass','visor') else 'sheet' if key in ('quilt','sheet','grip','indigo','canvas','pale') else 'shell'
        if not group in mixers:
            mat=art.MATERIALS[group].copy()
            mat.name='Fixture_'+group
            mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(1.,)*4
            mixers[group]=mat
        # Store pigment as sRGB codes so dark coatings retain their
        # values in the mobile renderer's eight-bit vertex colours.
        lookup.append((mixers[group],(*map(srgb,m.diffuse_color[:3]),1.)))
    for p in mesh.polygons:
        material,pigment=lookup[p.material_index]
        if material not in surfaces:surfaces.append(material)
        indices.append(surfaces.index(material))
        for j in p.loop_indices:colors.data[j].color=pigment
    mesh.materials.clear()
    for m in surfaces:mesh.materials.append(m)
    mesh.polygons.foreach_set('material_index',indices)
    mesh.update()

mixers={}
for ob in mesh_list:
    ob.location=(0.,0.,0.)
    batched(ob)
    ob.modifiers.new('Cap faces','TRIANGULATE').min_vertices=5
path=OUT/'interiors.glb'
with tempfile.TemporaryDirectory(prefix='lf-fixtures-') as tmp:
    stage=Path(tmp)/path.name
    bpy.ops.export_scene.gltf(filepath=str(stage),export_format='GLB',export_tangents=True,export_normals=True,export_texcoords=True,
        export_vertex_color='ACTIVE',export_yup=True,export_apply=True,export_materials='EXPORT',export_animations=False,export_lights=False,export_cameras=False,check_existing=False)
    content=stage.read_bytes()
    size=struct.unpack_from('<I',content,12)[0]
    h=json.loads(content[20:20+size])
    data=content[28+size:]
    triangles={}
    for m in h['meshes']:
        triangles[m['name']]=sum(h['accessors'][p['indices']]['count']//3 for p in m['primitives'])
        assert all({'TEXCOORD_0','TANGENT','NORMAL','COLOR_0'}<=p['attributes'].keys() for p in m['primitives'])
    # Share the existing identical finish maps. Keep the scene self-contained
    # if the workshop has regenerated its maps with a newer Blender version.
    skip={}
    for page in h['images']:
        ref=ROOT/'assets'/'frontier_hab'/('kit_'+page['name']+'.png')
        if not ref.is_file(): continue
        v=h['bufferViews'][page['bufferView']]
        start=v.get('byteOffset',0)
        if data[start:start+v['byteLength']]==ref.read_bytes():
            skip[page.pop('bufferView')]=1
            page['uri']='../frontier_hab/'+ref.name
    compact=bytearray()
    retained=[]
    remap={}
    for i,view in enumerate(h['bufferViews']):
        if i in skip:continue
        a=view.get('byteOffset',0)
        compact.extend(bytes((-len(compact))%4))
        view['byteOffset']=len(compact)
        remap[i]=len(retained)
        retained.append(view)
        compact.extend(data[a:a+view['byteLength']])
    for a in h['accessors']:a['bufferView']=remap[a['bufferView']]
    for image in h['images']:
        if 'bufferView' in image:image['bufferView']=remap[image['bufferView']]
    h['bufferViews']=retained
    h['buffers'][0]['byteLength']=len(compact)
    page=json.dumps(h,separators=(',',':')).encode()
    page+=b' '*((-len(page))%4)
    compact.extend(bytes((-len(compact))%4))
    path.write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(page)+len(compact),len(page),b'JSON')+page+struct.pack('<I4s',len(compact),b'BIN\0')+compact)
    meta=dict(blender=bpy.app.version_string,sha256=hashlib.sha256(path.read_bytes()).hexdigest(),triangles=triangles,
            materials=len(h['materials']),maps=[image.get('uri',image['name']) for image in h['images']])
    (OUT/'interiors.json').write_text(json.dumps(meta,indent=2)+'\n')
