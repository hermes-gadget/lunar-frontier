"""Reduced Traverse armature, grip-space basis, palette and local tools."""
import os
from suitkit import *
import rig as anatomy
import kinematics as motion

HERE=Path(__file__).resolve().parent
DRAFT=Path(os.environ.get('LF_HAND_OUT','/tmp/lf-art/hands'))
DELIVERY=HERE.parents[1]/'assets/hands'
FRAMES={'Poise':147,'Cabin':164,'Stride':32,'Run':28,'Float':69,'Lift':15,'Survey':46,'Build':89,
        'Place':17,'Reach':24,'Grab':30,'Touchdown':19,'Yoke':30,'Rockers':8}
LOOPS={'Poise','Cabin','Stride','Run','Float','Build'}
EYE=V((0,.083,1.665))
VFOV=71.
FRAME_WIDTH=16/9
# A convenient local coordinate system at the left wrist. +Y follows the
# relaxed metacarpals, +Z points toward the index finger, +X into the palm.
FORWARD=joints['LeftHand'].axis
TOP=X.cross(FORWARD).normalized()
RIGHT=FORWARD.cross(TOP).normalized()
TO_GRIP=Matrix((RIGHT,FORWARD,TOP)).transposed()
WRIST=head(-1,'Hand')
BASE=V((.044,.104,.094))
HINGE=BASE+V((0,-.046,.018))
DIAL=HINGE+V((0,.079,.000))
BUTTON=V((.077,.080,.059))

def grip(v):
    return WRIST+TO_GRIP@V(v)

def armature():
    # Keep the original rest roll and topology of both arm chains. Remove
    # unrelated leg, head and eyelid joints before creating the armature.
    arms=('Clavicle','Arm','Forearm','ElbowGuard','Hand')
    both={name(s,bone) for s in SIDES for bone in arms}
    fingers={name(s,k+str(i+1)) for s in SIDES for k in DIGITS for i in range(3)}
    for key in list(joints):
        if key not in {'Pelvis','Spine','Chest'}|both|fingers:
            del joints[key]
    for key,p,axis,parent in [
            ('Turntable',BASE,Z,'LeftHand'),('Hinge',HINGE,X,'Turntable'),
            ('Sweep',DIAL,Z,'Hinge'),('Key',BUTTON,X,'LeftHand')]:
        anatomy.add(key,grip(p),grip(p+axis*.028),parent)
    motion.CLIPS.clear()
    motion.CLIPS.update(FRAMES)
    body=anatomy.make_armature()
    body.name='FieldRig'
    body.data.name='FieldRig'
    return body

def paint():
    palette()
    mat('Marker','ff6f23',.201,.266)
    mat('Bumper','192833',.28,.413,'grip',.134,normal=.32)
    mat('SweepGlass','c0fff3',.091,.149,strength=1.49)
    mat('Sight','63fae0',.12,.25,strength=1.69)
    mat('AmberGate','ffad4a',.19,.27,strength=1.36)
    mat('Bronze','bc7350',.729,.381)
    img=bpy.data.images.load(str(HERE/'maps/echo.png'))
    images['echo']=img
    LABELS.update(json.loads((HERE/'maps/echo.json').read_text()))
    for k in ('Print','Graticule'):
        m=mat(k,'ffffff',.038,.239 if k=='Graticule' else .518)
        tree=m.node_tree
        b=next(n for n in tree.nodes if n.type=='BSDF_PRINCIPLED')
        n=tree.nodes.new('ShaderNodeTexImage')
        n.image=img
        n.location=(-517,283)
        tree.links.new(n.outputs[0],b.inputs['Base Color'])
        if k=='Graticule':
            b.inputs['Emission Strength'].default_value=.931
            tree.links.new(n.outputs[0],b.inputs['Emission Color'])
    for key,(m,_) in materials.items():
        if not m.name.startswith('LF_'): m.name='LF_Echo_'+key

def print_mark(b,label,p,w,h,f=PLAN):
    b.tag(label,p,w,h,f)
    b.target().colors[-1]='Graticule' if label=='graticule' else 'Print'

def fixtures():
    import tailoring,gloves,pressure
    for s in SIDES:
        tailoring.sleeve(s,False)
        for j in range(5): pressure.finger(s,j)
        pressure.saddle(s)
        gloves.palm('Gauntlets',s,False)
        gloves.wrist('Gauntlets',s,False)
