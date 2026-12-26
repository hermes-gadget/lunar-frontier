"""Rest anatomy and the one armature used by pressure and station gear.

All measurements are in metres. In Blender the crew member looks down +Y.
Their right side is +X. The armature origin remains between the boot soles.
"""
import bpy
from dataclasses import dataclass
from math import radians, pi
from mathutils import Vector as V, Matrix, Quaternion

X,Y,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))
SIDES=(-1,1)
NAMES={-1:'Left',1:'Right'}
DIGITS=('Index','Middle','Ring','Little','Thumb')
ID=Quaternion()

def name(s,bone):
    return NAMES[s]+bone

@dataclass
class Joint:
    head: V
    tail: V
    parent: str
    @property
    def axis(self): return (self.tail-self.head).normalized()
    @property
    def length(self): return (self.tail-self.head).length

joints={}
def add(key,head,tail,parent=None):
    assert key not in joints
    if parent: assert parent in joints
    joints[key]=Joint(V(head),V(tail),parent)

def centreline():
    add('Pelvis',(0,-.014,.976),(0,-.002,1.089))
    add('Spine',(0,-.002,1.089),(0,-.015,1.264),'Pelvis')
    add('Chest',(0,-.015,1.264),(0,-.031,1.481),'Spine')
    add('Neck',(0,-.031,1.481),(0,.005,1.568),'Chest')
    add('Head',(0,.005,1.568),(0,.024,1.785),'Neck')
    add('FaceShield',(0,.011,1.691),(0,.109,1.691),'Head')

def limbs(s):
    for kind,y,z in [('Eye',.092,1.698),('Lid',.076,1.685)]:
        p=V((s*.032,y,z))
        add(name(s,kind),p,p+Y*.021,'Head')
    hip=V((s*.105,-.012,.951))
    knee=V((s*.123,.029,.527))
    ankle=V((s*.133,-.011,.124))
    ball=V((s*.14,.105,.042))
    shoulder=V((s*.205,-.004,1.425))
    elbow=V((s*.302,-.045,1.133))
    wrist=V((s*.347,.054,.889))
    fingers=V((s*.351,.075,.795))
    add(name(s,'Thigh'),hip,knee,'Pelvis')
    add(name(s,'Shin'),knee,ankle,name(s,'Thigh'))
    add(name(s,'Kneecap'),knee,knee+Y*.074,name(s,'Thigh'))
    add(name(s,'Foot'),ankle,ball,name(s,'Shin'))
    add(name(s,'Toe'),ball,ball+Y*.089,name(s,'Foot'))
    add(name(s,'Clavicle'),(s*.059,-.022,1.439),shoulder,'Chest')
    add(name(s,'Arm'),shoulder,elbow,name(s,'Clavicle'))
    add(name(s,'Forearm'),elbow,wrist,name(s,'Arm'))
    add(name(s,'ElbowGuard'),elbow,elbow-Y*.066,name(s,'Arm'))
    add(name(s,'Hand'),wrist,fingers,name(s,'Forearm'))
    # Neutral hand. Palms face inward, thumbs project towards the wearer’s front.
    for j,identifier in enumerate(DIGITS):
        if j<4:
            p=fingers+V((-.005*abs(j-1.4)*s,(1.5-j)*.024,.004*abs(j-1)+.008*(j==3)))
            lengths=[(.042,.025,.021),(.046,.029,.023),(.043,.026,.021),(.035,.021,.019)][j]
            directions=[V((-.108*s,(1.5-j)*.056+.036,-1)),V((-.46*s,.075-j*.029,-1)),V((-.716*s,-.044,-1))]
        else:
            p=wrist+V((-.017*s,.031,-.034))
            lengths=(.038,.033,.027)
            directions=[V((-.511*s,1,-.43)),V((-.48*s,.57,-1)),V((-.32*s,.12,-1))]
        for k,(length,axis) in enumerate(zip(lengths,directions)):
            end=p+axis.normalized()*length
            add(name(s,identifier+str(k+1)),p,end,name(s,'Hand' if k==0 else identifier+str(k)))
            p=end

centreline()
for side in SIDES: limbs(side)

def head(s,key): return joints[name(s,key)].head
def end(s,key): return joints[name(s,key)].tail

def make_armature():
    skin=bpy.data.armatures.new('Traverse')
    rig=bpy.data.objects.new('Traverse',skin)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active=rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for key,j in joints.items():
        b=skin.edit_bones.new(key)
        b.head=j.head
        b.tail=j.tail
        if j.parent:
            b.parent=skin.edit_bones[j.parent]
            b.use_connect=(j.head-joints[j.parent].tail).length<.00001
        # Keep the rest roll deterministic even for nearly vertical joints.
        b.align_roll(Y if abs(j.axis.dot(Y))<.89 else Z)
    bpy.ops.object.mode_set(mode='OBJECT')
    rig.show_in_front=False
    rig.data.display_type='OCTAHEDRAL'
    rig.select_set(False)
    return rig
