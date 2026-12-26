"""Interchangeable T01 pallets. Run with Blender 4.5 LTS to author masters and GLBs."""
from argparse import ArgumentParser
from pathlib import Path
import sys,json,tempfile
import bpy
from mathutils import Vector

HERE=Path(__file__).resolve().parent
STUDY=Path(tempfile.gettempdir())/'lf-art'/'cargo'
OUT=HERE.parents[1]/'assets'/'cargo'
sys.dont_write_bytecode=True
sys.path[:0]=[str(HERE)]+[str(HERE.parent/name) for name in ('metals','industry','habitat')]
import fabricate as fab
import common,metallurgy,materials,distant
from generate import inspect
from packages import ORDERS,make


def colored_meshes(meshes,far):
    """Keep the visible finishes in three PBR passes and a separate tint strip.

    The master links the colour attribute to the shader. On export we use the
    active colour stream and near-white base factors for both Blender and Godot.
    """
    if far:
        distant.coat(meshes)
        return
    slots=[]
    for category,source in [('Enamel','shell'),('Cut','titanium'),('Gasket','rubber')]:
        mat=fab.MATERIALS[source].copy()
        mat.name='Cargo'+category
        graph=mat.node_tree
        shader=graph.nodes.get('Principled BSDF')
        shader.inputs['Base Color'].default_value=(.998,.998,.998,1)
        color=graph.nodes.new('ShaderNodeVertexColor')
        color.layer_name='Pigment'
        color.location=(-403,294)
        graph.links.new(color.outputs['Color'],shader.inputs['Base Color'])
        slots.append(mat)
    body=next(obj for obj in meshes if obj.name=='CargoBody').data
    band=next(obj for obj in meshes if obj.name=='ColorBand').data
    assert len(band.materials)==1
    band.materials[0].name='ColorBand'
    colors=body.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='CORNER')
    index=[]
    for material in body.materials:
        key=material.name.removeprefix('LFI_')
        if key in ('void','chute','rubber','ink','paper','fiber','clay'):
            index.append(2)
        elif materials.PALETTE[key][2]>.53:
            index.append(1)
        else:
            index.append(0)
    selection=[]
    for face in body.polygons:
        pigment=body.materials[face.material_index].diffuse_color[:]
        for k in face.loop_indices:
            colors.data[k].color=pigment
        selection.append(index[face.material_index])
    body.materials.clear()
    for mat in slots:
        body.materials.append(mat)
    for face,idx in zip(body.polygons,selection):
        face.material_index=idx
    body.color_attributes.active_color_index=0
    body.update()


def build(model,study):
    far=model.endswith('_far')
    name=model.removesuffix('_far')
    source,folder=(STUDY,STUDY) if study else (HERE,OUT)
    source.mkdir(parents=True,exist_ok=True)
    folder.mkdir(parents=True,exist_ok=True)
    print('Building',model,flush=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    scene=bpy.context.scene
    scene.unit_settings.system='METRIC'
    scene.name='Freight / '+model
    collection=bpy.data.collections.new('T01 load')
    scene.collection.children.link(collection)
    metallurgy.reset()
    materials.PALETTE.update({
        'route':(ORDERS[name][1],.379,.115,'paint',1.17),
        'fiber':('DDBA83',.698,.039),
        'paper':('F0E2B8',.688,.015),
        'clay':('AC6C44',.573,.052),
        'wine':('943844',.49,.084),
        'brine':('86C5E5',.38,.177),
        'gasket':('28404C',.37,.236),
        'bronze':('99532E',.312,.811,'metal',1.1),
    })
    metallurgy.setup(far)
    make(name,far)
    meshes=fab.finish(collection)
    colored_meshes(meshes,far)
    for key,p in common.MARKERS.items():
        marker=bpy.data.objects.new(key,None)
        marker.location=p
        marker.empty_display_type='PLAIN_AXES'
        marker.empty_display_size=.051
        collection.objects.link(marker)
    for group in (bpy.data.materials,bpy.data.images):
        for item in list(group):
            if not item.users:
                group.remove(item)
    scene['interface']='T01. Base on LoadPad. Local Godot X faces carry optional live plate codes.'
    bpy.context.view_layer.update()
    corners=[obj.matrix_basis @ Vector(v) for obj in meshes for v in obj.bound_box]
    coords=[(p.x,p.z,-p.y) for p in corners]
    bounds=[[round(op(p[i] for p in coords),6) for i in range(3)] for op in [min,max]]
    bpy.ops.wm.save_as_mainfile(filepath=str(source/(model+'.blend')),compress=True,check_existing=False)
    if not far:
        for material in bpy.data.objects['CargoBody'].data.materials:
            graph=material.node_tree
            for link in list(graph.nodes.get('Principled BSDF').inputs['Base Color'].links):
                graph.links.remove(link)
    for obj in meshes:
        tri=obj.modifiers.new('Export end caps','TRIANGULATE')
        tri.min_vertices=5
        tri.ngon_method='CLIP'
    path=folder/(model+'.glb')
    result=bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',export_yup=True,
        export_normals=True,export_tangents=True,export_apply=True,export_texcoords=True,
        export_materials='EXPORT',export_vertex_color='MATERIAL' if far else 'ACTIVE',
        export_animations=False,export_extras=True,export_lights=False,export_cameras=False,
        use_selection=False,export_image_format='AUTO',check_existing=False)
    if 'FINISHED' not in result:
        raise RuntimeError('Could not export '+model)
    stats=inspect(path)
    assert set(common.MARKERS).issubset(stats['nodes'])
    meta=dict(model=model,glb='assets/cargo/'+model+'.glb',source='art/cargo/'+model+'.blend',
        generator='art/cargo/pack.py',blender=bpy.app.version_string,metres_per_unit=1,
        provenance='Original pallet hardware and cargo silhouettes with seeded workshop surface maps.',
        cargo=ORDERS[name][0],interface='T01',mount=[0,1.35,0],godot_envelope=[.742,1.025,1.066],
        godot_aabb=bounds,godot_markers=list(common.MARKERS),mesh=stats,
        label=dict(width=.48,height=.114,front='CargoLabelRight faces +X and CargoLabelLeft faces -X.',
                   visible=not far),
        default_srgb='#'+ORDERS[name][1],tint_node=None if far else 'ColorBand',
        lod=('Single vertex-colour surface.' if far else 'Swap to '+name+'_far.glb at distance.'))
    path.with_suffix('.json').write_text(json.dumps(meta,indent=2)+'\n')
    print('Complete',model,stats['triangles'],'triangles',stats['bytes'],'bytes',bounds,flush=True)


if __name__=='__main__':
    models=list(ORDERS)+[m+'_far' for m in ORDERS]
    p=ArgumentParser()
    p.add_argument('--study',action='store_true')
    p.add_argument('--asset',choices=models,nargs='+',default=models)
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    for m in args.asset:
        build(m,args.study)
