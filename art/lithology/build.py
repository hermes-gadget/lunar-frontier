"""Generate native Blender study and game mesh kits from metric drawings."""
from pathlib import Path
import json, struct, sys, tempfile
import bpy
HERE = Path(__file__).resolve().parent
OUT = HERE.parents[1]/'assets/lithology'
sys.path.insert(0,str(HERE))
import strata, archives


def publish(low):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system='METRIC'
    bpy.context.preferences.filepaths.save_version=0
    archives.setup()
    surface=bpy.data.materials.new("Regolith")
    surface.use_nodes=True
    graph=surface.node_tree
    shader=graph.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value=.56
    color=graph.nodes.new('ShaderNodeVertexColor')
    color.layer_name='Mineral'
    color.location=(-605,318)
    graph.links.new(color.outputs['Color'],shader.inputs['Base Color'])
    kit=strata.suite(low)
    objects=[s.finish(surface) for s in kit]
    objects += [archives.record(low),archives.optical(low),archives.mount(low)]
    for i,o in enumerate(objects):
        o.location=((i%3-1)*2.7,(i//3-1)*2.45,0.)
    bpy.context.view_layer.update()
    name='lithology_low' if low else 'lithology'
    with tempfile.TemporaryDirectory() as tmp:
        file=Path(tmp)/(name+'.glb')
        assert 'FINISHED' in bpy.ops.export_scene.gltf(filepath=str(file),export_format='GLB',
            export_texcoords=True,export_normals=True,export_yup=True,
            export_materials='EXPORT',export_vertex_color='ACTIVE',export_all_vertex_colors=False,
            export_animations=False,export_lights=False,export_cameras=False)
        glb=file.read_bytes()
    length=struct.unpack_from('<I',glb,12)[0]
    data=json.loads(glb[20:20+length])
    assert not data.get('images')
    counts={}
    for node in data['nodes']:
        mesh=data['meshes'][node['mesh']]
        n=0
        for draw in mesh['primitives']:
            if node['name'] in [s.name for s in kit]:
                assert {'NORMAL','TEXCOORD_0','COLOR_0'}<=set(draw['attributes'])
            n+=data['accessors'][draw['indices']]['count']//3
        counts[node['name']]=n
    assert set(counts)=={o.name for o in objects}
    print(name,len(glb),counts)
    (OUT/file.name).write_bytes(glb)
    if not low:bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'lithology.blend'),compress=True)
    return {'file':file.name,'triangles':counts}


if __name__=='__main__':
    OUT.mkdir(parents=True,exist_ok=True)
    index={'source':'art/lithology/lithology.blend','blender':bpy.app.version_string,
           'low':publish(True),'high':publish(False)}
    (OUT/'manifest.json').write_text(json.dumps(index,indent=2)+'\n')
