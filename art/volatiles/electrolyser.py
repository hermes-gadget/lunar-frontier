"""P06. Twin pressure trains flanking a copper-fed plate stack."""
from plantkit import *

def pressure_train(s):
    key='oxygen' if s<0 else 'hydrogen'
    b=Module(key.title()+'Bank')
    x=s*1.562
    # Offset heads keep the gas type legible if colour is lost in shadow.
    h=2.982 if s<0 else 3.658
    z=1.226
    for sy in (-1,1):
        y=1.218*sy
        p=V((x,y,z))
        b.turn(p,Z,[(0,.356,'ink'),(.129,.482,'armor'),(.203,.494,'titanium'),(.278,.504,'ink'),(.387,.493,'ivory'),
            (.601,.488,'ivory'),(.72,.488,key),(.936,.489,'ivory'),(h-.813,.487,'ivory'),(h-.73,.49,key),
            (h-.577,.492,'ivory'),(h-.449,.49,'ivory'),(h-.328,.474,'ivory'),(h-.223,.414,key),
            (h-.134,.328,key),(h-.072,.191,'titanium'),(h,.127,'brass'),(h+.127,.121,'black')],'armor',32)
        f=FRONT if sy>0 else INSIDE
        # Compression straps with separate turnbuckles and protective hoops.
        for dz in (.646,h-.884):
            q=p+Z*dz
            annulus(b,q,Z,.519,.042,.111,'armor',28)
            b.box(q+Y*sy*.509,(.276,.083,.146),'titanium',.023,.009)
            for i in (-1,1): b.bolt(q+Y*sy*.556+X*i*.086,Y*sy,.026,'chrome',True)
            b.box(q+X*s*.505,(.143,.393,.144),'ink',.031,.011)
            b.bolt(q+X*.585*s,X*s,.034,'alloy',True)
        q=p+Z*(1.569 if s<0 else 1.817)+Y*sy*.457
        b.box(q,(.637,.846,.111),key,.085,.016,f)
        b.box(q+Y*sy*.052,(.553,.715,.086),'ink',.056,.011,f)
        b.tag(key+'wid',local(q,f,0,.074,.097),.43,.288,f)
        b.tag(key+'w',local(q,f,0,-.176,.098),.436,.079,f)
        ringposts(b,q+Y*sy*.094,f,.456,.613,.015)
        b.box(p+X*s*.48+Z*1.403,(.12,.242,1.313),'armor',.055,.012)
        for i in range(11):
            b.box(p+X*s*.545+Z*(.929+.095*i),(.029,.146,.039),key if i<6 else 'alloy',.007,.004)
        q=p+Z*h
        b.turn(q,Z,[(0,.149,'titanium'),(.062,.179,'brass'),(.115,.164,'seal'),(.141,.127,'alloy'),(.184,.107,'brass')],'brass',14)
        b.pipe([q+X*.323*s-Z*.189,q+X*.329*s+Z*.242,q-X*.329*s+Z*.242,q-X*.331*s-Z*.189],
                .028,'alloy',.116,12)
        b.shaft(q+Y*sy*.103,q+Y*sy*.224,.062,'ink',12)
        b.shaft(q+Y*sy*.226,q+Y*sy*.254,.093,key,14)
        b.bolt(q+Y*sy*.26,Y*sy,.041,'chrome')
    # Header crosses above the track, complete with flexible isolation sections.
    top=h+z
    b.pipe([(x,-1.218,top+.119),(x,-.879,top+.263),(x,.883,top+.263),(x,1.218,top+.119)],.056,'titanium',.173,14)
    for j in (-1,1):
        flanged(b,(x,.638*j,top+.263),(x,1.024*j,top+.219),.071,'armor',key)
        q=V((x+.487*s,1.23*j,2.427))
        b.pipe([q,q+X*.168*s,q+X*.185*s+Z*.559,q+X*.178*s+Z*.618-Y*j*.328,
            q+X*.084*s+Z*.77-Y*j*.344],.037,'brass',.106)
    b.pipe([(x,.081,top+.258),(1.061*s,.081,top+.255),(.892*s,.081,4.139),(.68*s,.08,3.962)],
        .082,key,.17,14)

def press():
    b=Module('PlateStack')
    # A service bridge carries the stack clear of the rail line.
    b.box((0,0,2.804),(3.71,2.274,.39),'armor',.151,.021)
    b.box((0,0,2.617),(2.021,1.243,.076),'ink',.091,.017)
    for j in range(3):
        b.box(((j-1)*.641,0,2.571),(.286,.916,.026),'lamp',.019,.005)
    for s in (-1,1):
        b.box((0,s*1.228,1.865),(1.744,.748,1.324),'ink',.106,.019)
        f=FRONT if s>0 else INSIDE
        b.box((0,s*1.613,1.892),(1.714,1.194,.149),'mist',.096,.013,f)
        b.box((0,s*1.699,1.887),(1.54,1.033,.096),'armor',.079,.011,f)
        b.tag('dc',(0,s*1.753,2.198),.342,.079,f)
        b.tag('isolator',(0,s*1.754,1.529),.587,.116,f)
        handwheel(b,(0,s*1.746,1.891),f,.157,'Diverter' if s>0 else 'RearValve')
        for j in (-1,1):
            if s==1:
                key='hydrogen' if j>0 else 'oxygen'
                instrument(b,(j*.522,1.786,1.91),FRONT,key,key+'wid','H2Level' if j>0 else 'O2Level')
            else: vent(b,(j*.523,-1.776,1.897),INSIDE,.348,.813,8)
    # Suppressed copper flanges and tie rods sandwich a membrane stack.
    q=V((0,0,3.528))
    b.box(q,(1.756,1.37,.964),'black',.062,.019)
    for i in range(19):
        x=(i-9)*.084
        b.box(q+X*x,(1.582,1.121,.057),'titanium' if i%2 else 'armor',.131,.009,side(1))
        if i%3==0:
            b.box(q+X*x,(1.612,1.15,.033),'brass',.14,.005,side(1))
    for s in (-1,1):
        p=q+X*.914*s
        b.box(p,(1.817,1.328,.251),'ivory',.212,.022,side(s))
        b.box(p+X*s*.126,(1.607,1.142,.146),'ink',.146,.015,side(s))
        b.tag('stack',p+X*s*.206,.719,.137,side(s))
        for k in (-1,1):
            for j in (-1,1):
                pt=p+Y*j*.602+Z*k*.469
                b.bolt(pt+X*s*.201,X*s,.063,'chrome',True)
                b.pipe([pt+Y*.126*j,pt+Y*.379*j,pt+Y*.379*j+X*s*.256,pt+Y*.299*j+X*s*.369],
                       .043,'alloy',.103)
            b.shaft(q+Y*.791*s+Z*k*.492-X*.961,q+Y*.791*s+Z*k*.492+X*.961,.066,'brass',16)
        b.box(q+Y*s*.901+Z*.183,(1.523,.121,.216),'ink',.042,.009)
        b.tag('electrolyserw',(0,s*.966,3.712),1.178,.151,FRONT if s>0 else INSIDE)
    for j in (-1,1):
        # Encased linear pump. Only the indicator rod and two guide shoes move.
        p=q+Y*1.047+X*j*.721-Z*.218
        b.box(p,(.136,.252,.376),'ivory',.043,.011)
        b.shaft(p-X*.104,p+X*.104,.122,'titanium',14)
        b.pipe([p,p+Y*.161,p+X*j*.205+Y*.213,p+X*j*.232+Y*.209-Z*.311,
            p+X*j*.396+Y*.203-Z*.349],.039,'hydrogen' if j==1 else 'oxygen',.121)
    for z in (3.228,3.396):
        b.shaft((-.71,1.07,z),(.71,1.07,z),.043,'chrome',16)
    pump=Module('PumpCarriage',(0,1.067,3.316),motion={'axis':'X','mode':'oscillate','min_m':-.431,'max_m':.431})
    pump.box(pump.origin,(.251,.192,.349),'orange',.029,.014)
    pump.box(pump.origin+Y*.076,(.193,.143,.232),'ink',.031,.009)
    for k in (-1,1): pump.bolt(pump.origin+Y*.149+Z*k*.056,Y,.029,'alloy',True)

def build():
    transfer('electrolyser')
    pressure_train(-1)
    pressure_train(1)
    press()
