"""Three reversible transfer tables, each carries three industrial cargo footprints."""
from math import radians
import bpy
from geometry import (V,X,Y,Z,O,empty,batch,duplicate,panel,cyl,prism,rod,shell,tube,beam,
                      ring,annulus,bolt,bezel,edge_loop,lathe,curve,poly)
import geometry as g
from insignia import ink,text,code,hazard,mark

STATIONS=(1.032,-.367,-1.766)
CARGO=(-.873,0,.873)
EXTEND=1.846
LIFT=.268
DECK=2.065


def container(p):
    # Standard exchange dimensions. Leave four corner shoes clear for the lift dogs.
    panel(p+Z*.087,Z,.748,1.056,.171,'Gunmetal',.068,.016)
    panel(p+Z*.12,Z,.765,1.036,.083,'Iron',.061,.009)
    panel(p+Z*.481,Z,.704,.979,.657,'MLI',.089,.032)
    for s in (-1,1):
        for q in (-1,1):
            a=p+X*s*.327+Y*q*.447
            panel(a+Z*.464,Z,.105,.137,.756,'Bone',.032,.009)
            panel(a+Z*.146,Z,.105,.14,.107,'Carbon',.032,.006)
            panel(a+Z*.753,Z,.111,.143,.106,'Iron',.036,.011)
            panel(a+Z*.847,Z,.098,.136,.089,'Titanium',.017,.006)
            bolt(a+Z*.895,Z,.017,'Carbon')
    panel(p+Z*.788,Z,.735,1.028,.087,'Carbon',.067,.011)
    panel(p+Z*.838,Z,.748,1.041,.078,'Bone',.075,.013)
    panel(p+Z*.882,Z,.637,.956,.036,'Gunmetal',.055,.006)
    panel(p+Z*.921,Z,.579,.889,.052,'Ceramic',.037,.006)
    # Two pairs of retaining bands terminate at lift handles on the upper flange.
    for k in (-1,1):
        bezel(p+Y*.303*k+Z*.502,Y,.75,.934,.069,'Aramid',.043,.052)
        bezel(p+Y*.303*k+Z*.502,Y,.756,.94,.039,'Iron',.038,.055)
        panel(p+Y*.303*k+Z*.965,Z,.241,.109,.043,'Gunmetal',.018,.004)
        q=p+Y*.303*k+Z*.979
        tube([q-X*.087,q-X*.083+Z*.022,q+X*.083+Z*.022,q+X*.087],
              .014,'Ochre',10)
        for j in (-1,1):
            bolt(q+X*j*.103+Z*.008,Z,.009,'Titanium')
            t=p+Y*k*.504+X*j*.173+Z*.481
            panel(t,Y*k,.164,.481,.033,'Titanium',.029,.006)
            for k2 in range(4):
                ink(t+Y*k*.018+Z*(k2-1.5)*.089,Y*k,.077,.017,'Iron')
    for s in (-1,1):
        n=X*s
        q=p+X*s*.356+Z*.481
        panel(q,n,.438,.423,.026,'Carbon',.048,.005)
        panel(q+n*.014,n,.401,.381,.019,'Bone',.035,.004)
        for y in (-1,1):
            for z in (-1,1):
                bolt(q+n*.024+Y*y*.166+Z*z*.155,n,.009,'Graphite')
            u=q+Y*.312*y
            panel(u,n,.094,.132,.05,'Gunmetal',.015,.004)
            panel(u+n*.024,n,.059,.094,.011,'Ochre',.009,.002)
        text(q+n*.0255-Z*.07,n,'660 KG',.037,'Graphite',weight=.144)
        code(q+n*.0255-Z*.127,n,.218,.039)
    # Base and sprung clamps form an exchange footprint 0.77 × 1.064 m.
    panel(p+Z*.947,Z,.434,.328,.021,'Bone',.019,.003)
    panel(p+Z*.959,Z,.387,.289,.021,'Petrol',.018,.003)
    mark(p+Z*.972+X*.091,Z,.168,'Porcelain')
    text(p+Z*.972-X*.089,Z,'LF',.083,'Porcelain',weight=.165)
    for j in (-1,1):
        ink(p+X*.235*j+Z*.949,Z,.017,.336,'Ochre')
        for y in (-1,1):
            bolt(p+X*.254*j+Y*.395*y+Z*.948,Z,.015,'Gunmetal')


def cradle_hardware(dock,lift,first,last,tray,p,i):
    suffix=str(i+1)
    with batch('CylinderGuide_'+suffix,dock):
        for s in (-1,1):
            q=p+X*s*1.803
            panel(q+Z*.069,X*s,1.261,.116,.141,'Iron',.019,.004)
            for k in (-1,1):
                t=p+X*s*1.395+Y*k*.389
                ring(t+Z*.03,Z,.102,.016,'Carbon',22,6)
                for j in range(4):
                    u=t+Z*.072+X*.082*(1 if j%2 else -1)+Y*.089*(1 if j>1 else -1)
                    bolt(u,Z,.013,'Nickel')
            for k in range(7):
                bolt(q+X*s*.074+Y*(k-3)*.165+Z*.068,X*s,.011,'Titanium')
    with batch('CrossSlide_'+suffix,lift):
        for s in (-1,1):
            n=Y*s
            q=p+n*.569+Z*.168
            panel(q,n,2.987,.106,.021,'Carbon',.015,.003)
            ink(q+n*.013,n,2.818,.015,'Titanium')
            for k in (-1,1):
                bolt(q+n*.014+X*1.443*k,n,.019,'Iron')
            for k in range(16):
                t=p+X*(k-7.5)*.186+n*.452+Z*.193
                cyl(t,n,.037,.137,'Titanium',12)
                cyl(t+n*.069,n,.021,.021,'Gunmetal',10)
    with batch('DriveScrew_'+suffix,first):
        for s in (-1,1):
            n=Y*s
            p0=p+n*.201+Z*.176
            rod(p0-X*1.388,p0+X*1.388,.033,'Titanium',16)
            for j in range(14):
                cyl(p0+X*(j-6.5)*.193,X,.041,.041,'Carbon',12)
            for k in (-1,1):
                q=p0+X*1.365*k
                panel(q,n,.188,.183,.113,'Gunmetal',.021,.003)
                bolt(q+n*.058,n,.026,'Nickel')
                panel(q+n*.153+Z*.064,Z,.139,.081,.047,'Bone',.012,.004)
                bolt(q+n*.153+Z*.091,Z,.012,'Graphite')
    with batch('CargoInterface_'+suffix,tray):
        for s in (-1,1):
            n=X*s
            q=p+n*1.562+Z*.283
            for k in (-1,1):
                bolt(q+Y*.545*k,n,.016,'Titanium')
                panel(q+Y*.444*k,n,.107,.088,.021,'Carbon',.013,.004)
                ink(q+n*.013+Y*.444*k,n,.071,.042,'Aqua')
        for j,x0 in enumerate(CARGO):
            q=p+X*x0+Z*(DECK-p.z-.03)
            panel(q+Z*.002,Z,.831,1.16,.019,'Carbon',.048,.004)
            panel(q+Z*.009,Z,.771,1.106,.023,'Iron',.042,.003)
            panel(q+Z*.016,Z,.651,.998,.019,'Gunmetal',.036,.004)
            for s in (-1,1):
                for k in range(8):
                    t=q+Y*.059*s+Y*.059*(k-3.5)+X*.266*s
                    ink(t+Z*.028,Z,.059,.013,'Titanium')
                panel(q+X*.352*s+Z*.027,Z,.041,.884,.031,'Titanium',.009,.003)
                for k in (-1,1):
                    u=q+X*.368*s+Y*.465*k
                    cyl(u+Z*.023,Z,.039,.048,'Ochre',12)
                    bolt(u+Z*.049,Z,.023,'Carbon')
                hazard(q+Y*.418*s+Z*.028,Z,.448,.054,8,'Ochre')
            text(q+Z*.027,Z,'%02d'%(i*3+j+1),.179,'Bone',weight=.165)


def table(root,i,y):
    p=V((0,y,1.713))
    suffix=str(i+1)
    dock=empty('Dock_'+suffix,root,p)
    lift=empty('Lift_'+suffix,dock,p)
    first=empty('StageA_'+suffix,lift,p)
    last=empty('StageB_'+suffix,first,p)
    tray=empty('Pallet_'+suffix,last,(0,y,DECK))
    with batch('Beams_'+suffix,dock):
        panel(p,Z,3.498,1.276,.139,'Carbon',.104,.011)
        for side in (-1,1):
            for t in (-1,1):
                pos=p+X*1.395*side+Y*.389*t
                cyl(pos,Z,.101,.194,'Titanium',20)
                ring(pos+Z*.091,Z,.083,.021,'Ochre',20,6)
    with batch('LiftTable_'+suffix,lift):
        panel(p+Z*.107,Z,3.153,1.188,.085,'Titanium',.073,.009)
        for k in (-1,1):
            q=p+Y*.458*k+Z*.152
            panel(q,Z,3.143,.212,.155,'Iron',.031,.008)
            for s in (-1,1):
                cyl(q+X*s*1.429-Z*.206,Z,.071,.428,'Nickel',16)
    with batch('Extension_'+suffix,first):
        for k in (-1,1):
            q=p+Y*.312*k+Z*.175
            panel(q,Z,3.042,.207,.141,'Ochre',.035,.009)
    with batch('Transfer_'+suffix,last):
        panel(p+Z*.228,Z,2.922,.562,.133,'Gunmetal',.046,.008)
    with batch("Cradle_"+suffix,tray):
        panel(p+Z*.277,Z,2.978,1.204,.09,'Bone',.082,.009)
        for s in (-1,1):
            n=X*s
            q=p+X*s*1.493+Z*.283
            panel(q,n,1.196,.179,.123,'Gunmetal',.052,.007)
            panel(q+n*.071,n,.737,.156,.044,'Ceramic',.02,.006)
            text(q+n*.096,n,'BAY 0'+suffix,.084)
    for side,tag in ((-1,'L'),(1,'R')):
        n=X*side
        u=p+n*1.788-Z*.016
        # Each dog folds towards the centre of the bay. Its outer edge sweeps
        # below the transfer table before the drive screws start moving.
        for sign,ref in ((-1,'A'),(1,'F')):
            q=u+Y*.473*sign
            key=suffix+tag+ref
            clamp=empty('Lock_'+key,dock,q)
            with batch('LockJaw_'+key,clamp):
                panel(q+Z*.196,n,.138,.458,.093,'Ochre',.049,.007)
                panel(q+n*.052+Z*.21,n,.087,.342,.038,'Carbon',.026,.004)
                panel(q-n*.062+Z*.401,Z,.201,.129,.096,'Ochre',.019,.005)
                panel(q-n*.154+Z*.401,n,.119,.095,.05,'Titanium',.017,.005)
                for j in (-1,1):
                    bolt(q+n*.074+Z*(.241+.087*j),n,.012,'Nickel')
                cyl(q,n,.088,.166,'Gunmetal',18)
                cyl(q+n*.097,n,.057,.051,'Titanium',16)
                bolt(q+n*.131,n,.029,'Graphite')
                ink(q+n*.074+Z*.234,n,.026,.069,'Aqua')
    for j,x in enumerate(CARGO):
        name='Cargo_'+str(i*3+j+1).zfill(2)
        node=empty(name,tray,(x,y,DECK))
        if not i and not j:
            with batch('Pod_01',node):
                container(V((x,y,DECK)))
        else:
            duplicate(bpy.data.objects['Pod_01'],node,(x,y,DECK),'Pod_'+name[-2:])
        with batch('Manifest_'+name[-2:],node):
            for s in (-1,1):
                q=V((x+.382*s,y,DECK+.53))
                text(q,X*s,name[-2:],.115,'Graphite',weight=.165)
    cradle_hardware(dock,lift,first,last,tray,p,i)


def build(root):
    for i,y in enumerate(STATIONS):
        table(root,i,y)


def stage(shot):
    nodes=bpy.data.objects
    for i in range(1,10):
        hidden=shot=='empty' or (shot=='transfer' and i>6)
        for prefix in ('Manifest_','Pod_'):
            nodes[prefix+'%02d'%i].hide_render=hidden
    raised=shot=='transfer'
    nodes['Lift_2'].location.z=LIFT if raised else 0
    nodes['StageA_2'].location.x=-EXTEND*.96 if raised else 0
    nodes['StageB_2'].location.x=-EXTEND*.96 if raised else 0
    for s,side in ((-1,'L'),(1,'R')):
        for sign,ref in ((-1,'A'),(1,'F')):
            nodes['Lock_2'+side+ref].rotation_euler.x=sign*radians(90) if raised else 0
        if g.REV>=2:
            for tag in ('F'+side,'R'+side):
                nodes['Outrigger_'+tag].location.x=s*(1.927+(.852 if raised else 0))
                nodes['Ram1_'+tag].location.z=-.29-(.288 if raised else 0)
                nodes['Ram2_'+tag].location.z=-.337-(.575 if raised else 0)
                nodes['Shoe_'+tag].location.z=-.570-(.865 if raised else 0)
