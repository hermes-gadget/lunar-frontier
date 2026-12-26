"""Pack all authored pose tracks exactly once into the GLB's one skin.

Blender stores each bone's animation channels relative to the local rest
basis. glTF expects absolute local rotations and translations. Reusing the
exported rest basis avoids resampling every vertex for every action.
"""
import struct
from mathutils import Quaternion, Vector
from kinematics import joints, CLIPS, RATE

def orientation(node):
    x,y,z,w=node.get('rotation',[0.,0.,0.,1.])
    return Quaternion((w,x,y,z)).normalized()

def encode(head,chunk,actions):
    size,signature=struct.unpack_from('<I4s',chunk)
    assert signature==b'BIN\0' and size+8==len(chunk)
    data=bytearray(chunk[8:])
    indices={n['name']:i for i,n in enumerate(head['nodes'])}
    rest={k:orientation(head['nodes'][indices[k]]) for k in joints}
    for k in joints:
        # There is no bone scale animation. Remove round-off noise only.
        node=head['nodes'][indices[k]]
        assert all(abs(x-1.)<.0001 for x in node.get('scale',[]))
        node.pop('scale',None)
    def accessor(values,width):
        offset=len(data)
        assert offset%4==0
        data.extend(struct.pack('<'+str(len(values))+'f',*values))
        view={'buffer':0,'byteOffset':offset,'byteLength':len(data)-offset}
        a={'bufferView':len(head['bufferViews']),'componentType':5126,'count':len(values)//width,
           'type':{1:'SCALAR',3:'VEC3',4:'VEC4'}[width]}
        if width==1:
            a['min']=[values[0]]
            a['max']=[values[-1]]
        head['bufferViews'].append(view)
        head['accessors'].append(a)
        return len(head['accessors'])-1
    head['animations']=[]
    for key,frames in CLIPS.items():
        action=actions[key]
        curves={}
        for fc in action.fcurves:
            bone=fc.data_path.split('"')[1]
            kind=fc.data_path.rsplit('.',1)[1]
            curves[(bone,kind,fc.array_index)]=[p.co[1] for p in fc.keyframe_points]
        anim={'name':key,'samplers':[],'channels':[]}
        timing=accessor([i/RATE for i in range(frames+1)],1)
        def emit(bone,kind,values,width):
            j=len(anim['samplers'])
            anim['samplers'].append({'input':timing,'output':accessor(values,width),'interpolation':'LINEAR'})
            anim['channels'].append({'sampler':j,'target':{'node':indices[bone],'path':kind}})
        for bone in joints:
            values=[]
            last=None
            channels=[curves[bone,'rotation_quaternion',i] for i in range(4)]
            assert all(len(q)==frames+1 for q in channels)
            for q in zip(*channels):
                local=(rest[bone]@Quaternion(q)).normalized()
                if last and last.dot(local)<0: local.negate()
                values.extend((local.x,local.y,local.z,local.w))
                last=local
            emit(bone,'rotation',values,4)
        pelvis=head['nodes'][indices['Pelvis']]
        centres=[]
        for v in zip(*(curves['Pelvis','location',i] for i in range(3))):
            p=Vector(pelvis['translation'])+rest['Pelvis']@Vector(v)
            centres.extend(p)
        emit('Pelvis','translation',centres,3)
        head['animations'].append(anim)
    head['buffers'][0]['byteLength']=len(data)
    return struct.pack('<I4s',len(data),b'BIN\0')+bytes(data)
