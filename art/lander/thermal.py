"""Replaceable thermal shoes, end covers, utility doors and bus insulation."""
from tooling import *

def plate(b,p,f,outline,coat='ivory',depth=.054,bolt_points=(),scale=.967):
    """Dark gasket, floating ceramic layer and torqued countersunk screws."""
    b.prism(p,outline,depth*.67,'seal',f,min(.007,depth*.11))
    c=V(p)+f[2]*depth*.414
    cx=sum(x for x,y in outline)/len(outline)
    cy=sum(y for x,y in outline)/len(outline)
    new=[(cx+(x-cx)*scale,cy+(y-cy)*scale) for x,y in outline]
    b.prism(c,new,depth*.88,coat,f,min(.009,depth*.138))
    for x,y in bolt_points:
        a=local(c,f,x,y,depth*.439)
        b.turn(a,f[2],[(-.002,.019),(.002,.019,'ink'),(.003,.013,'titanium'),(.007,.012,'alloy')],'armor',10,False)

def ceramic(s):
    b=Batch('ThermalPort' if s<0 else 'ThermalStarboard')
    xc=3.324*s
    f=side(s)
    # Shoulder fairing on the visor. It rises clear of both moving leaves.
    p=(s*2.622,5.064,3.859)
    b.box(p,(.891,1.874,.082),'ink',.082,.012,f)
    for row,m in enumerate(('mist','ivory','bone')):
        h=[-.686,-.122,.548][row]
        outline=[
            [(-.419,-.15),(-.322,-.226),(.334,-.226),(.418,-.147),(.418,.168),(.301,.235),(-.21,.235),(-.419,.079)],
            [(-.419,-.451),(-.218,-.313),(.316,-.313),(.419,-.383),(.419,.245),(.29,.321),(-.316,.321),(-.419,.225)],
            [(-.419,-.403),(-.32,-.322),(.291,-.322),(.415,-.403),(.415,.201),(.298,.351),(-.276,.351),(-.418,.281)]
        ][row]
        plate(b,local(p,f,0,h,.043),f,outline,m,.067,[(-.313,.02),(.321,.02)])
    q=local(p,f,0,-.122,.11)
    b.box(q,(.492,.293,.029),'ink',.041,.006,f)
    b.box(local(q,f,0,0,.021),(.387,.189,.031),'armor',.029,.006,f)
    b.box(local(q,f,.092,0,.042),(.096,.103,.042),'orange',.014,.005,f)
    b.tag('grip',local(q,f,-.073,.001,.038),.197,.041,f)
    b.tag('rescue',local(p,f,0,.713,.102),.419,.082,f)
    b.tag('port' if s<0 else 'star',local(p,f,0,-.741,.105),.361,.064,f)
    for j in range(6):
        b.box(local(p,f,(j-2.5)*.078,.462,.102),(.039,.152,.021),'ink',.015,.004,f)
    # The landing threshold has a graphite kickplate and a pair of service
    # receptacles for an astronaut standing at the foot of the ramp.
    f=FRONT
    p=V((s*1.543,5.420,2.38))
    b.prism(p,[(-.296,-.296),(.249,-.296),(.441,-.046),(.417,.263),(.192,.365),(-.334,.352),(-.421,.183)],.11,'ink',f,.017)
    b.box(local(p,f,0,0,.065),(.603,.467,.095),'armor',.073,.012,f)
    b.turn(local(p,f,-.099,0,.103),Y,[(0,.156),(.037,.149,'brass'),(.064,.137,'titanium'),
        (.087,.112,'ink'),(.101,.093,'seal')],'black',12)
    b.bolt(local(p,f,-.099,0,.205),Y,.064,'titanium',True)
    b.tag('aux',local(p,f,.166,.127,.119),.178,.047,f)
    for i in range(2):
        b.box(local(p,f,.181,-.106+.087*i,.116),(.149,.038,.031),'alloy',.008,.003,f)
    # Turning plate inboard of the cameras.
    f=side(s)
    p=V((s*4.464,1.834,3.801))
    # Splash guards are clipped around the mount. Reflect the profile as well
    # as the fasteners so the canted edge follows the front leg.
    line=[(-.84,.602),(-.706,.621),(.873,.621),(.874,.233),(.728,.074),(.719,-.101),
        (.344,-.546),(-.556,-.548),(-.852,-.281)]
    b.prism(p,[(x*s,y) for x,y in line],.029,'armor',f,.005)
    line=[(-.827,.581),(-.706,.60),(.853,.60),(.855,.252),(.706,.095),(.694,-.108),
        (.327,-.528),(-.552,-.526),(-.838,-.274)]
    b.prism(p+f[2]*.022,[(x*s,y) for x,y in line],.036,'bone',f,.008)
    b.tag('07b' if s>0 else 'wingb',local(p,f,-.046*s,.122,.043),.907,.709,f)
    b.tag('cargob',local(p,f,-.083*s,-.339,.045),.701,.057,f)
    for dx,dz in ((-.736,.474),(.726,.483),(-.706,-.216),(.261,-.418)):
        b.bolt(local(p,f,dx*s,dz,.044),f[2],.024,'titanium',True)
    for i in range(4):
        q=local(p,f,-.236*s+(i-1.5)*.123,-.714,-.004)
        b.box(q,(.084,.187,.031),'armor',.019,.005,f)
        b.box(local(q,f,0,0,.018),(.034,.126,.013),'seal',.009,.003,f)
    # Angled cap joints follow the leading-edge sweep rather than a world grid.
    normal=V((s,.073,0)).normalized()
    axis=V((-.073*s,1,-.261)).normalized()*s
    f=frame(axis,normal.cross(axis))
    p=V((s*4.38,3.526,4.674))
    plate(b,p,f,[(-.794,-.136),(-.693,-.201),(.818,-.156),(.894,-.054),(.746,.136),(-.633,.179),(-.793,.085)],
          'orange' if s<0 else 'mist',.064,[(-.649,-.034),(.657,-.034)])
    b.tag('cam',local(p,f,-.084,-.002,.058),.401,.082,f)
    for i in range(2):
        b.bolt(local(p,f,-.497+.94*i,0,.059),f[2],.029,'titanium',True)
    f=side(s)
    p=V((4.365*s,1.749,4.919))
    plate(b,p,f,[(-.762,-.092),(-.644,-.17),(.437,-.17),(.729,-.083),(.677,.158),(-.685,.163)],
          'ivory',.079,[(-.637,-.059),(.534,.044)])
    for i in range(4):
        b.box(local(p,f,-.23+i*.136,.005,.072),(.069,.196,.017),'titanium',.016,.004,f)
    # Double curvature is divided into interlocking top cassettes.
    f=frame(X,(0.,1.,-.306))
    p=V((xc,3.503,5.196))
    b.box(p,(1.383,1.601,.049),'ink',.073,.009,f)
    plate(b,local(p,f,0,0,.026),f,[(-.676,-.666),(-.571,-.781),(.539,-.781),(.675,-.664),(.675,-.211),(.414,.025),(-.667,.025)],
          'orange' if s<0 else 'ivory',.051,[(-.573,-.636),(.576,-.621),(-.546,-.113),(.414,-.095)])
    plate(b,local(p,f,0,0,.027),f,[(-.674,.047),(.423,.047),(.674,-.174),(.674,.656),(.529,.779),(-.525,.779),(-.674,.636)],
          'orange' if s<0 else 'bone',.051,[(-.568,.147),(.548,.551),(-.536,.575),(.522,.126)])
    b.tag('wingb' if s>0 else 'wingw',local(p,f,0,.383,.074),.582,.423,f)
    b.tag('panel',local(p,f,0,-.384,.074),.519,.081,f)
    for j in (-1,1):
        p=V((xc+j*.782,4.288,4.741))
        b.pipe([p-Y*.571+Z*.159,p-Y*.542+Z*.261,p+Z*.09,p-Z*.056],.024,'alloy',.054,10)
    # Copper shielding and locks are visible behind the threshhold and nozzles.
    f=FRONT
    p=V((3.36*s,4.137,2.526))
    b.box(p,(1.492,.582,.178),'ink',.11,.017,f)
    for j in (-1,1):
        b.box(local(p,f,.335*j,0,.093),(.623,.433,.115),'copper',.071,.019,f)
        for k in (-1,1):
            b.box(local(p,f,.335*j+k*.239,0,.154),(.037,.351,.038),'titanium',.009,.005,f)
    b.tag('nozzle',local(p,f,.317,0,.155),.378,.071,f)

def heat_exchanger():
    b=Batch('HeatExchanger')
    # Quarter circle guide plates and a bay of thermal blankets under the aft bus.
    f=INSIDE
    for s in (-1,1):
        p=V((s*1.775,-5.827,3.405))
        b.box(p,(.628,.848,1.831),'titanium',.166,.021)
        f=frame((.707,-.707 if s<0 else .707,0),Z)
        p=V((s*1.929,-6.041,3.546))
        b.box(p,(.621,1.742,.272),'ink',.113,.017,f)
        for j in range(3):
            b.box(local(p,f,0,(j-1)*.517,.137),(.527,.456,.121),'copper',.071,.029,f)
        b.pipe([local(p,f,.153,dy,.219) for dy in (-.641,.629)],.022,'alloy',.077)
        for i in (-1,1):
            b.box(local(p,f,0,.258*i,.145),(.552,.036,.096),'alloy',.015,.007,f)
        b.tag('service',local(p,f,0,.031,.203),.372,.074,f)
    f=frame(X,(0,1,.761))
    p=V((0,-5.838,4.891))
    b.box(p,(3.056,1.414,.168),'ink',.148,.024,f)
    for i in range(4):
        q=local(p,f,(i-1.5)*.707,0,.082)
        b.box(q,(.648,1.202,.211),'copper' if i!=1 else 'silver',.083,.039,f)
        for k in (-1,1):
            b.box(local(q,f,0,k*.391,.109),(.611,.057,.022),'armor',.012,.003,f)
        for j in (-1,1):
            b.bolt(local(q,f,j*.254,-.391,.125),f[2],.025,'alloy')
    for s in (-1,1):
        b.pipe([local(p,f,x*s,y,z) for x,y,z in [(1.003,-.647,.059),(1.154,-.632,.29),
                (1.316,-.529,.275),(1.317,.539,.278),(1.109,.654,.291),(1.044,.654,.064)]],
                .049,'alloy',.112,12)
    f=INSIDE
    p=(.006,-6.364,4.218)
    b.box(p,(2.419,.186,.092),'ink',.04,.013,f)
    b.tag('cargow',local(p,f,0,0,.049),.943,.072,f)
    for k in (-1,1):
        b.box(local(p,f,k*.856,0,.054),(.453,.059,.046),'amber',.023,.006,f)

def thermal_pass():
    ceramic(-1)
    ceramic(1)
    heat_exchanger()
