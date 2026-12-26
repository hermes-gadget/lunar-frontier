"""Publish the five original field contact fittings. No image or rig dependencies."""
import bpy, json, sys, tempfile
from pathlib import Path
HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent/'lander')]
from tooling import groups,V
from publish import read_glb,digest
from hardware import STYLE,PITCH,design
OUT=HERE.parents[1]/'assets/cables'


def author():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.context.scene.unit_settings.system='METRIC'
    design()
    offset=[(-.59,0,.0),(-.3,0,.0),(0,0,.0),(.292,0,.0),(.544,0,.0)]
    for g,origin in zip(groups,offset):
        obj=g.finish()
        obj.location=V(origin)
        obj['axis']='Metres. +Y out of the installation. +Z up.'
    bpy.context.view_layer.update()
    stage=HERE/'_fittings.blend'
    bpy.ops.wm.save_as_mainfile(filepath=str(stage),compress=True,relative_remap=True)
    stage.replace(HERE/'fittings.blend')


def compact():
    """Preserve each face's PBR parameters while combining surfaces into one draw."""
    shared=bpy.data.materials.new('LF_field_contact')
    shared.use_nodes=True
    shared.use_backface_culling=True
    p=shared.node_tree.nodes['Principled BSDF']
    pigment=shared.node_tree.nodes.new('ShaderNodeVertexColor')
    pigment.layer_name='Pigment'
    shared.node_tree.links.new(pigment.outputs['Color'],p.inputs['Base Color'])
    p.inputs['Roughness'].default_value=.429
    p.inputs['Metallic'].default_value=.334
    graph=bpy.context.evaluated_depsgraph_get()
    for g in groups:
        obj=g.obj
        obj.location=V((0,0,0))
        mesh=bpy.data.meshes.new_from_object(obj.evaluated_get(graph),depsgraph=graph)
        obj.modifiers.clear()
        obj.data=mesh
        mesh.name='Field_'+g.name
        # Adding a corner layer may reallocate all prior attribute pointers.
        mesh.color_attributes.new('Pigment','BYTE_COLOR','CORNER')
        mesh.uv_layers.new(name='Contact')
        tint=[]
        finish=[]
        for face in mesh.polygons:
            mat=mesh.materials[face.material_index]
            style=STYLE[mat.name.removeprefix('SW07_')]
            channel=style[3] if len(style)>3 else 0
            packed=(style[1],1.-(style[2]+channel)*.125)
            tint.extend(tuple(mat.diffuse_color)*len(face.vertices))
            finish.extend(packed*len(face.vertices))
        mesh.uv_layers['Contact'].data.foreach_set('uv',finish)
        mesh.color_attributes['Pigment'].data.foreach_set('color',tint)
        mesh.materials.clear()
        mesh.materials.append(shared)
        mesh.polygons.foreach_set('material_index',[0]*len(mesh.polygons))
        mesh.update()
    bpy.context.view_layer.update()


def ship():
    OUT.mkdir(exist_ok=True,parents=True)
    compact()
    with tempfile.TemporaryDirectory(prefix='lf_cuffs_') as temp:
        path=Path(temp)/'fittings.glb'
        status=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',
            export_materials='EXPORT',export_texcoords=True,export_normals=True,export_tangents=False,
            export_yup=True,export_apply=True,export_skins=False,export_animations=False,
            export_cameras=False,export_lights=False)
        assert 'FINISHED' in status
        head,_=read_glb(path)
        assert len(head['meshes'])==len(groups) and len(head['materials'])==1
        budgets={}
        for node in head['nodes']:
            if 'mesh' not in node:continue
            parts=head['meshes'][node['mesh']]['primitives']
            assert len(parts)==1
            part=parts[0]
            a=part['attributes']
            assert {'POSITION','NORMAL','TEXCOORD_0','TEXCOORD_1','COLOR_0'}<=set(a),a
            position=head['accessors'][a['POSITION']]
            budget={'triangles':head['accessors'][part['indices']]['count']//3,
                    'vertices':position['count'],'min':position['min'],'max':position['max']}
            budgets[node['name']]=budget
            print(node['name'],budget['triangles'],'tris',budget['vertices'],'points')
        assert set(budgets)=={'Receiver','Saddle','Bridge','Heel','Boot'}
        assert path.stat().st_size<2*1024**2
        runtime=OUT/'fittings.glb'
        if not runtime.exists() or digest(path)!=digest(runtime):
            temporary=OUT/'fittings.stage'
            temporary.write_bytes(path.read_bytes())
            temporary.replace(runtime)
        descriptor={'name':'Field contact irons','master':'art/cables/fittings.blend','source':'art/cables/build.py',
            'provenance':'Original Lunar Frontier geometry, per-corner material attributes and metric surface UVs.',
            'runtime':'assets/cables/fittings.glb','blender':bpy.app.version_string,'sha256':digest(runtime),
            'bytes':runtime.stat().st_size,'unit':'metres','frame':'Godot +Y up, local -Z away from each socket.',
            'outputs':budgets,'branch_pitch_m':PITCH,'boot_length_m':.231,
            'streams':{'COLOR_0':'linear pigment','TEXCOORD_0':'metric facets',
                'TEXCOORD_1':'metalness, (switch element + roughness) / 8'},
            'elements':{'0':'body','1':'closed strip','2':'raised open blade','3':'contacts'}}
        (OUT/'fittings.json').write_text(json.dumps(descriptor,indent=2)+'\n')
        print('FITTINGS',runtime.stat().st_size,'bytes',digest(runtime))


if __name__=='__main__':
    author()
    ship()
