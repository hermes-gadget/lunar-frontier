"""Harbor. Recessed stock boxes with a through-running, sealed transfer lane."""
from fieldkit import *

def base():
    b=Module('DepotPallet')
    for s in (-1,1):
        for x in (-1.897,0,1.897):
            cleat(b,x,s*1.508,.276,.326,'orange')
            p=V((x,s*1.506,.298))
            b.box(p+Z*.133,(.477,.464,.267),'ink',.074,.011)
            b.box(p+Z*.199,(.523,.513,.103),'titanium',.045,.014)
        b.box((s*1.939,0,.497),(.563,3.573,.256),'armor',.088,.016)
        b.box((s*2.246,0,.741),(.266,3.412,.402),'ivory',.112,.032)
        b.box((0,1.641*s,.574),(4.413,.426,.326),'ink',.063,.024)
        b.box((0,1.828*s,.564),(4.191,.152,.184),'armor',.04,.011)
        for i in range(5):
            x=(i-2)*.793
            b.box((x,1.911*s,.566),(.651,.169,.044),'ink',.032,.006,FRONT if s>0 else INSIDE)
            for dx in (-1,1):
                b.bolt((x+.243*dx,1.94*s,.566),Y*s,.024,'alloy',True)
            b.box((x,1.94*s,.564),(.296,.029,.039),'orange',.008,.003)
    b.box((0,0,.727),(4.649,3.598,.434),'armor',.315,.032)
    b.box((0,0,.946),(4.687,3.721,.097),'titanium',.304,.021)
    b.box((0,0,.981),(4.746,1.327,.058),'ink',.041,.009)
    for j in range(15):
        x=(j-7)*.287
        b.shaft((x,-.319,.969),(x,.319,.969),.055,'alloy',12)
        for s in (-1,1):
            b.box((x,s*.657,.988),(.068,.126,.077),'armor',.02,.008)
    for s in (-1,1):
        p=V((2.50*s,0,1.05))
        name='RailLeft' if s<0 else 'RailRight'
        a=Module(name,p)
        a.socket=('rail_input' if s<0 else 'rail_output',p,X*s)
        for k in (-1,1):
            # Half-track ends join the external carrier rails without a lip.
            a.box((s*1.25,.41*k,.997),(2.5,.141,.106),'ink',0,.007)
            a.box((s*1.25,.41*k,1.035),(2.5,.099,.03),'alloy',0,.004)
            a.box((s*1.25,.49*k,1.019),(2.5,.016,.047),'orange',0,.003)
        a.box((s*2.397,0,.946),(.189,1.074,.107),'ink',.028,.008)
        a.box((s*2.427,0,.781),(.127,.526,.266),'armor',.04,.017)
        a.tag('in' if s<0 else 'out',(s*2.493,0,.814),.397,.084,side(s))
        chevrons(a,(s*2.283,0,1.013),PLAN,.254,.179)
        for k in (-1,1):
            a.box((2.417*s,k*.614,.901),(.117,.106,.249),'ink',.025,.008)
            a.box((2.476*s,k*.609,.891),(.028,.079,.152),'pilot',.011,.004)

def rack():
    b=Module('DepotFrame')
    for s in (-1,1):
        f=FRONT if s>0 else INSIDE
        for t in (-1,1):
            x=t*2.104
            y=s*1.534
            b.box((x,y,1.803),(.226,.612,1.862),'armor',.056,.014)
            b.box((x,y+s*.215,1.763),(.336,.368,1.731),'ivory',.076,.016)
            b.box((x,s*1.932,1.903),(.186,1.12,.071),'ink',.054,.012,f)
            for k in range(2):
                b.box((x,s*1.975,1.588+k*.62),(.077,.302,.031),'alloy',.021,.006,f)
            for z in (1.249,2.497):
                b.bolt((x,s*1.967,z),Y*s,.046,'titanium',True)
            b.pipe([(t*2.048,s*1.489,1.109),(t*2.184,s*1.363,1.139),(t*2.192,s*1.362,2.429),
                   (t*2.069,s*1.384,2.532)],.033,'orange')
            # Vertical throat tracks leave the central 1.5 m transfer lane clear.
            p=V((s*2.178,t*.841,1.793))
            b.box(p,(.173,.131,1.691),'ink',.026,.011)
            b.box(p+X*s*.035,(.129,.081,1.556),'alloy',.013,.006)
        # Split glazing behind the stock bays gives access to the transfer line
        # while keeping fragile cargo in a protected side cassette.
        b.box((0,s*.786,1.809),(4.119,.113,1.662),'ink',.034,.016)
        b.box((0,s*.719,1.887),(3.944,.054,.969),'armor',.025,.009)
        for k in (-1,1):
            b.box((k*.963,s*.686,1.798),(1.804,.029,.113),'orange',.01,.004)
        b.box((0,s*1.377,1.808),(.195,1.076,1.856),'armor',.046,.014)
        b.box((0,s*1.896,1.837),(.249,.161,1.581),'ink',.042,.011)
        b.box((0,s*1.983,2.133),(.083,.031,.669),'orange',.009,.003)
        b.box((0,s*1.913,1.56),(.196,.12,.229),'mist',.024,.009)
        b.bolt((0,s*1.974,1.566),Y*s,.048,'titanium')
        for k in (-1,1):
            p=V((k*1.025,s*1.817,2.578))
            b.box(p,(1.837,.277,.247),'ink',.054,.011)
            b.box(local(p,f,0,-.076,.134),(1.336,.053,.024),'lamp',.013,.004,f)
            b.box(local(p,f,0,.041,.117),(1.524,.109,.059),'armor',.016,.006,f)
            for j in range(6):
                b.box(local(p,f,(j-2.5)*.204,.039,.156),(.124,.038,.024),'titanium',.009,.004,f)
    for x in (-2.067,0,2.067):
        b.box((x,0,2.689),(.326,3.54,.278),'armor',.073,.02)
        b.box((x,0,2.553),(.199,1.087,.061),'ink',.024,.009)
        b.box((x,0,2.529),(.121,.721,.041),'lamp',.021,.006)
    for x in (-1.839,1.839):
        couple('PowerPort' if x<0 else 'DataPort',(x,1.993,1.05),FRONT,'power' if x<0 else 'data')
    for x in (-1.688,1.688):
        b.box((x,1.762,1.054),(.541,.339,.482),'mist',.054,.018)
        b.tag('port' if x<0 else 'stbd',(x*.872,1.941,1.066),.221,.051,FRONT)

def bay(i,j):
    x=i*1.008
    y=j*1.287
    p=V((x,y,1.037))
    f=FRONT if j==1 else INSIDE
    name='Stock'+('Front' if j>0 else 'Rear')+('Right' if i>0 else 'Left')
    b=Module(name,p,motion='Show or hide this storage cassette to represent fill.')
    b.box(p+Z*.639,(1.607,.864,1.21),'ink',.131,.025)
    for z in (.15,1.303):
        b.box(p+Z*z,(1.674,.953,.154),'ivory',.123,.024)
        b.box(p+Z*(z+.067),(1.528,.912,.063),'alloy',.077,.014)
    for s in (-1,1):
        b.box(p+X*s*.698+Z*.718,(.126,.944,1.138),'titanium',.032,.009)
        for z in (.312,1.133):
            b.box(p+X*s*.701+Z*z,(.147,.976,.159),'orange',.038,.013)
            b.bolt(local(p,f,s*.701,z,.496),f[2],.041,'alloy',True)
    q=local(p,f,0,.748,.465)
    b.box(q,(1.19,.848,.113),'copper' if i*j>0 else 'mist',.098,.022,f)
    b.box(q+f[2]*.066,(1.092,.77,.076),'ivory',.092,.016,f)
    b.box(local(q,f,.318,0,.116),(.347,.613,.052),'armor',.063,.014,f)
    b.box(local(q,f,.317,.002,.142),(.201,.477,.066),'ink',.043,.011,f)
    b.pipe([local(q,f,.318,v,d) for v,d in [(-.139,.151),(-.139,.191),(.139,.191),(.139,.151)]],.028,'orange')
    key='depotbid' if i*j==1 else 'wingb'
    b.tag(key,local(q,f,-.174,.066,.107),.512,.379,f)
    b.tag('cargo',local(q,f,-.178,-.222,.108),.412,.079,f)
    ringposts(b,q+f[2]*.108,f,.939,.627,.017,True)

def gates():
    for s in (-1,1):
        f=side(s)
        base=Module('InputHousing' if s<0 else 'OutputHousing')
        p=V((s*2.302,0,2.692))
        base.box(p,(3.417,.297,.307),'ink',.095,.021,f)
        base.box(local(p,f,0,.009,.136),(2.252,.259,.097),'ivory',.074,.011,f)
        base.tag('in' if s<0 else 'out',local(p,f,0,.01,.188),.593,.129,f)
        for k in (-1,1):
            for i in range(3):
                base.box(local(p,f,k*(.704+i*.109),.013,.188),(.058,.126,.019),
                          'pilot' if i<2 else 'armor',.012,.004,f)
            base.box((2.228*s,k*1.669,1.811),(.393,.326,1.754),'ivory',.068,.019)
            base.box((2.408*s,k*1.643,1.796),(.248,1.507,.086),'ink',.054,.011,f)
            for j in range(7):
                base.box((2.461*s,k*1.645,1.233+j*.183),(.145,.088,.05),'armor',.027,.006,f)
            # True side-sliding leaves. One closes from each side.
            q=V((2.326*s,k*1.13,1.792))
            b=Module(('In' if s<0 else 'Out')+('FrontGate' if k>0 else 'RearGate'),q,
                  motion={'axis':'Z','stowed_offset_m':.756*k,'deployed_offset_m':0})
            b.box(q,(.744,1.512,.092),'ink',.046,.011,f)
            b.box(local(q,f,0,.012,.047),(.657,1.412,.081),'mist',.082,.012,f)
            b.box(local(q,f,0,.016,.083),(.558,1.311,.057),'ivory',.068,.011,f)
            b.box(local(q,f,0,.026,.123),(.424,.706,.049),'armor',.041,.009,f)
            b.tag('depotbid' if k==1 else 'wingb',local(q,f,0,.508,.114),.284,.219,f)
            b.tag('wait',local(q,f,0,-.499,.116),.407,.086,f)
            # End-face indicator arrows point down toward the captive runners.
            mark=frame(-Z,f[0])
            chevrons(b,local(q,f,0,.053,.152),mark,.35,.279)
            for z in (-.567,.588):
                b.bolt(local(q,f,.234,z,.116),X*s,.018,'titanium')
            b.box(q+Y*k*(-.351)+X*s*.074,(.036,.038,1.33),'orange',.009,.004)

def upper():
    b=Module('HarborRoof')
    b.box((0,0,2.799),(4.63,3.71,.277),'armor',.186,.029)
    for i in range(4):
        x=(i-1.5)*1.117
        for s in (-1,1):
            y=s*1.055
            b.box((x,y,2.983),(1.092,1.594,.238),'ivory',.099,.021)
            b.box((x,y,3.104),(.941,1.42,.093),'mist',.073,.013)
            if i in (0,3):
                vent(b,(x,y,3.152),PLAN,.769,1.14,9)
            else:
                b.box((x,y,3.149),(.837,1.214,.056),'bone',.063,.011)
                ringposts(b,(x,y,3.178),PLAN,.659,1.048,.023,True)
                b.tag('depotbid' if i==1 else 'wingb',(x,y,3.181),.552,.433,PLAN)
        b.box((x,0,2.975),(1.078,.388,.154),'ink',.061,.012)
    for y in (-.113,.113):
        b.shaft((-2.09,y,3.136),(2.09,y,3.136),.063,'brass',16)
        for x in (-1.983,-1.028,0,1.028,1.983):
            b.shaft((x-.065,y,3.138),(x+.065,y,3.138),.098,'titanium',12)
    for x in (-2.174,0,2.174):
        for s in (-1,1):
            b.box((x,s*.974,3.141),(.109,1.553,.164),'ink',.033,.015)
            b.pipe([(x,s*.551,3.175),(x,s*.551,3.304),(x,s*1.502,3.304),(x,s*1.502,3.179)],.032,'orange',.085)
    for s in (-1,1):
        f=FRONT if s>0 else INSIDE
        p=V((0,s*1.814,2.922))
        b.box(p,(4.039,.332,.131),'bone',.088,.022,f)
        b.tag('depotb',local(p,f,0,0,.07),1.027,.161,f)
        b.tag('index',local(p,f,-1.267,-.005,.07),.831,.181,f)
        b.tag('moving',local(p,f,1.291,-.003,.071),.921,.181,f)
    telltale('StatusLamp',(0,1.923,2.692),FRONT,.511)

def build():
    base()
    rack()
    gates()
    upper()
    for i in (-1,1):
        for j in (-1,1): bay(i,j)
    return [5,4]
