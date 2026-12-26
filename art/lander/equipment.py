"""Cabin outfitting. Keep the center aisle and both hatch pockets clear."""
from tooling import *

class Wall:
    def __init__(self,b,p,f):
        self.obj=b
        self.f=f
        self.center=V(p)
    def pt(self,x,y,d=0):
        return local(self.center,self.f,x,y,d)
    def block(self,x,y,d,w,h,t,m,c=.025,r=.005):
        self.obj.box(self.pt(x,y,d),(w,h,t),m,c,r,self.f)
    def small(self,x,y,d,w,h,t,m):
        self.block(x,y,d,w,h,t,m,.003,0)
    def tag(self,key,x,y,d,w,h):
        self.obj.tag(key,self.pt(x,y,d),w,h,self.f)
    def pin(self,x,y,d,r=.011,m='alloy',fine=False):
        self.obj.bolt(self.pt(x,y,d),self.f[2],r,m,fine)
    def knobs(self,x,y,w,h,d,r=.011):
        for i in (-1,1):
            for j in (-1,1): self.pin(x+i*w*.5,y+j*h*.5,d,r)
    def display(self,key,x,y,d,w,h):
        self.block(x,y,d,w,h,.054,'seal',.022,.007)
        self.block(x,y,d+.024,w-.032,h-.032,.02,'glass',.01,.004)
        self.tag(key,x,y,d+.035,w-.055,h-.055)
        self.knobs(x,y,w-.025,h-.025,d+.029,.0075)
    def dial(self,x,y,d,r,angle=0):
        self.obj.turn(self.pt(x,y,d),self.f[2],
            [(0,r*1.16),(.006,r*1.16,'seal'),(.009,r*.96,'armor'),
             (.048,r*.87,'alloy'),(.054,r*.81,'black'),(.055,r*.68,'black')],'chrome',16)
        self.obj.shaft(self.pt(x,y,d+.056),self.pt(x+r*.72*sin(angle),y+r*.72*cos(angle),d+.056),.0038,'ceramic',6)

def consoles():
    b=Batch('DescentStation')
    w=Wall(b,(1.838,3.437,3.75),side(-1))
    w.block(0,0,-.11,1.708,1.78,.288,'ink',.18,.027)
    w.block(0,.186,.037,1.701,1.19,.128,'ivory',.142,.021)
    w.block(0,.186,.117,1.58,.911,.077,'armor',.064,.012)
    w.block(0,.17,.147,1.527,.796,.064,'black',.053,.01)
    for i in range(3):
        x=(i-1)*.491
        w.display(i,x,.205,.189,.454,.467)
        w.tag(['nav','tele','gear'][i],x,.503,.182,.248,.044)
        for k in range(6):
            w.small(x+(k-2.5)*.063,-.113,.187,.049,.041,.023,'armor')
            w.small(x+(k-2.5)*.063,-.113,.20,.023,.007,.005,
                    'pilot' if k==i+1 else 'alloy')
    for i in (-1,1):
        w.knobs(.77*i,.195,.012,.714,.161,.008)
        w.block(.655*i,.697,.101,.192,.044,.015,'black',.007,.003)
        for j in range(4):
            w.small(.655*i+(j-1.5)*.046,.697,.112,.021,.014,.01,'pilot' if j!=3 else 'mist')
    w.tag('shipb',0,.701,.105,.469,.049)
    # Hood and its narrow underslung work light.
    w.block(0,.783,.111,1.561,.118,.251,'ink',.05,.015)
    w.block(0,.783,.22,1.443,.065,.058,'armor',.014,.009)
    w.block(0,.722,.187,.898,.014,.037,'lamp',.006)
    # The console rises towards the wall, leaving room for knees underneath.
    for s in (-1,1):
        b.prism((1.735,3.437+s*.668,3.011),[(-.365,.32),(-.304,.073),(.085,-.324),(.234,-.324),(.234,.424)],.073,'armor',INSIDE,.016)
        b.pipe([(1.873,3.437+s*.647,2.823),(1.595,3.437+s*.647,2.737),(1.442,3.437+s*.647,3.125)],.027,'titanium')
    w=Wall(b,(1.546,3.437,3.351),frame(-Y,(.835,0,.551)))
    w.block(0,0,-.103,1.662,.58,.216,'ivory',.078,.016)
    w.block(0,0,.006,1.586,.509,.061,'ink',.057,.012)
    for i,x in enumerate([-.565,-.184,.198,.565]):
        w.block(x,.012,.047,.343,.406,.036,'armor',.022,.006)
        w.tag(['power','aux','link','mains'][i],x,.159,.068,.201,.038)
        w.knobs(x,.012,.302,.36,.067,.007)
        if i==3:
            for j in range(2):
                w.dial(x+(j-.5)*.138,.035,.067,.052,[-1.13,.52][j])
            for j in range(3):
                w.small(x+(j-1)*.082,-.101,.081,.064,.033,.028,['pilot','seal','orange'][j])
        elif i==2:
            for j in range(3):
                for k in range(4):
                    w.small(x+(j-1)*.085,(k-1.84)*.061-.024,.079,.07,.045,.024,'black')
                    w.small(x+(j-1)*.085,(k-1.84)*.061-.024,.096,.06,.038,.019,'mist' if k else 'teal')
        else:
            for j in range(3):
                u=x+(j-1)*.097
                b.shaft(w.pt(u,.043,.066),w.pt(u,.043,.082),.031,'seal',12)
                b.shaft(w.pt(u,.043,.08),w.pt(u,.059 if j!=i else .022,.134),.009,'chrome',8)
                b.shaft(w.pt(u,.059 if j!=i else .022,.13),w.pt(u,.06 if j!=i else .021,.147),.014,'orange' if i==j else 'black',8)
                w.small(u,-.102,.076,.072,.054,.024,'black')
                w.small(u,-.102,.09,.05,.032,.013,'pilot' if i==j else 'titanium')
    b.pipe([(1.559,2.684,3.04),(1.249,2.684,3.04),(1.249,4.19,3.04),(1.559,4.19,3.04)],.032,'orange',.088,12)
    for j in range(5):
        y=2.969+j*.209
        b.pipe([(1.82,y,3.468),(1.63,y,3.22),(1.722,y,2.912),(1.93,y,2.791)],.018,
               ['ink','orange','seal','armor','seal'][j],.12,10)
    # Inboard communications rack, closer to the player's right hand.
    w=Wall(b,(1.92,1.45,3.643),side(-1))
    w.block(0,0,-.066,1.63,1.765,.239,'ink',.123,.02)
    for i in range(2):
        x=(i-.5)*.785
        w.block(x,.308,.083,.738,.914,.127,'mist' if i else 'ivory',.072,.012)
        w.display(3+i,x,.33,.159,.609,.429)
        w.tag('link' if not i else 'suit',x,.656,.148,.32,.064)
        w.knobs(x,.308,.678,.801,.149,.012)
        for j in range(3):
            w.dial(x+.172*(j-1),-.014,.15,.044,.618*j-1)
        for j in range(2):
            y=-.346-j*.278
            w.block(x,y,.11,.726,.249,.151,'armor',.034,.008)
            for s in (-1,1):
                w.block(x+s*.304,y,.197,.055,.163,.042,'black',.011,.004)
                w.pin(x+.304*s,y,.218,.017,'chrome',True)
            if i==j:
                for k in range(12):
                    w.small(x+(k-5.5)*.037,y,.189,.016,.131,.017,'seal')
            else:
                w.tag('aux' if j else 'panel',x,y,.19,.286,.055)
                w.small(x+.196,y,.198,.024,.076,.025,'pilot')
    for j in range(2):
        x=(j-.5)*1.357
        w.obj.pipe([w.pt(x,-.866),w.pt(x,-.866,.317),w.pt(x,-.651,.317),w.pt(x,-.65,.189)],.026,'alloy')

def supply():
    b=Batch('SuitStation')
    w=Wall(b,(-1.959,3.432,3.604),side(1))
    w.block(0,0,-.016,1.716,1.916,.28,'armor',.152,.024)
    w.block(0,-.044,.133,1.556,1.665,.083,'seal',.092,.012)
    w.block(0,.873,.155,1.391,.186,.136,'ivory',.035,.01)
    w.tag('suit',0,.871,.225,.519,.093)
    for i in range(2):
        x=-.45+i*.459
        p=w.pt(x,-.65,.389)
        b.turn(p,Z,[(.012,.083),(.025,.127),(.061,.163),(.109,.186),(.19,.194),(.631,.194),(.683,.19),(.724,.178),
            (.784,.132),(.82,.075),(.829,.061)],'bone' if i==0 else 'mist',24)
        for h in (.18,.64):
            b.turn(p+Z*h,Z,[(-.037,.194),(-.031,.207),(.031,.207),(.038,.194)],'armor',24)
            for s in (-1,1):
                b.beam(p+Y*s*.177-X*.237+Z*h,p+Y*s*.177+Z*h,.063,.056,'alloy')
        for h in (.254,.279):
            b.shaft(p+Z*h,p+Z*(h+.015),.197,'orange' if i else 'teal',24)
        b.turn(p,Z,[(.826,.064),(.91,.064,'brass'),(.923,.044),(.976,.044)],'alloy',12)
        b.shaft(p+Z*.911,p+Z*.911+Y*.094,.03,'brass',12)
        b.shaft(p+Z*.911+Y*.092,p+Z*.911+Y*.127,.058,'orange',10)
        b.pipe([p+Z*.971,p+Z*1.117,p+Y*.11+Z*1.198,p+Y*.445+Z*1.167,p+Y*.455-X*.233+Z*1.028],
               .022,'ink' if i else 'teal',.087)
        # Circumferential mounting yoke doubles as a flat label carrier.
        w.block(x,-.229,.583,.322,.13,.059,'ink',.022,.008)
        w.tag('oxygen' if not i else 'inert',x,-.227,.615,.268,.059)
    w.block(.486,-.023,.226,.429,1.511,.144,'ivory',.049,.013)
    w.tag('seal',.49,.582,.301,.373,.154)
    for i in range(3):
        y=.291-i*.306
        p=w.pt(.492,y,.289)
        b.turn(p,X,[(0,.127),(.049,.127,'titanium'),(.072,.114,'seal'),(.079,.091,'brass'),(.135,.087),(.152,.062,'ink'),(.161,.062)],'ink',12)
        for j in (-1,1): w.pin(.492+j*.146,y,.305,.014,'ink',True)
        if i!=2:
            b.pipe([p+X*.156,p+X*(.299+i*.051),p+X*(.331+i*.051)+Y*(.136-.366*i)-Z*.161,
                    p+X*.297+Y*(.133-.357*i)-Z*.572,p+Y*(.122-.367*i)-Z*.593],.026,'orange' if i else 'black',.085,12)
    w.block(0,-.831,.298,1.57,.241,.379,'mist',.041,.011)
    w.tag('pressure',-.119,-.817,.49,.431,.08)
    for s in (-1,1):
        w.block(s*.626,-.831,.493,.18,.091,.044,'ink',.02,.005)
        w.small(s*.626,-.831,.52,.067,.044,.016,'alloy')

def seats():
    b=Batch('JumpSeats')
    for j,(s,y) in enumerate(((-1,1.454),(-1,-.414),(1,-.44))):
        f=side(-s)
        w=Wall(b,(s*1.878,y,3.521),f)
        w.block(0,.023,-.06,.852,1.517,.191,'armor',.101,.022)
        w.block(0,.027,.042,.77,1.386,.151,'black',.077,.025)
        w.block(0,.046,.152,.622,1.191,.168,'web',.088,.037)
        for k in range(4):
            w.block(0,k*.177-.441,.221,.593,.173,.102,'web',.038,.023)
        for t in (-1,1):
            x=t*.358
            w.block(x,-.056,.172,.106,1.072,.231,'bag',.033,.022)
            w.block(t*.338,.503,.239,.111,.22,.119,'web',.036,.02)
            # Heavy shoulder webbing in two layers, with pressed slide buckles.
            path=[w.pt(t*.228,.452,.081),w.pt(t*.207,.461,.327),w.pt(t*.168,.098,.334),
                w.pt(t*.059,-.287,.343)]
            for a,p in zip(path,path[1:]):
                b.beam(a,p,.074,.018,'strap',.004,up=f[2] if abs((p-a).normalized().dot(f[2]))<.94 else Z)
            w.block(t*.197,.225,.343,.108,.107,.032,'alloy',.009,.004)
            w.small(t*.197,.225,.364,.069,.051,.013,'strap')
            w.block(t*.388,-.273,.433,.102,.124,.554,'ink',.024,.025)
            w.pin(t*.389,-.276,.716,.032,'alloy',True)
            b.beam(w.pt(t*.288,-.695,-.06),w.pt(t*.289,-.992,.609),.083,.09,'alloy',.008)
            b.shaft(w.pt(t*.279,-.778,.542),w.pt(t*.279,-1.12,.542),.039,'black')
        w.block(0,-.712,.364,.799,.117,.746,'titanium',.041,.019)
        w.block(0,-.602,.441,.74,.165,.612,'web',.074,.04)
        w.block(0,-.598,.744,.577,.031,.014,'strap',.008,.003)
        w.block(0,.573,.227,.495,.355,.171,'bag',.101,.04)
        w.tag('wingb',0,.578,.315,.203,.152)
        b.turn(w.pt(0,-.315,.311),f[2],[(0,.101),(.042,.101,'alloy'),(.054,.088,'orange'),(.07,.08,'seal'),(.073,.044)],'seal',16)
        for t in (-1,1):
            w.block(t*.566,.0,-.03,.151,1.58,.16,'ivory',.045,.014)
            b.pipe([w.pt(t*.561,.272,.041),w.pt(t*.561,.272,.184),w.pt(t*.561,.573,.184),w.pt(t*.561,.573,.041)],.026,'orange')
        w.block(0,.869,-.01,1.376,.226,.146,'mist',.065,.012)
        w.tag('anchor',0,.876,.065,.31,.058)

def lockers():
    b=Batch('PersonalStowage')
    for s in (-1,1):
        w=Wall(b,(1.825*s,-2.293,3.622),side(-s))
        w.block(0,0,-.081,1.428,1.913,.452,'armor',.101,.025)
        for j in range(2):
            x=(j-.5)*.688
            for k in range(2):
                y=(k-.5)*.892
                first=(s==1 and j==1 and k==1)
                w.block(x,y,.164,.664,.857,.119,'ivory' if k else 'mist',.065,.016)
                w.block(x,y,.236,.575,.742,.068,'bone' if first else 'ink',.049,.009)
                if first:
                    w.block(x,y+.02,.271,.269,.089,.016,'orange',.006,.003)
                    w.block(x,y+.02,.272,.089,.268,.016,'orange',.006,.003)
                else:
                    w.block(x,y,.29,.514,.677,.142,'bag' if j else 'web',.082,.04)
                    for t in (-1,1):
                        w.block(x+.149*t,y,.347,.048,.657,.047,'strap',.011,.008)
                        w.block(x+.149*t,y-.139,.375,.074,.089,.024,'alloy',.012,.004)
                        w.small(x+.149*t,y-.139,.389,.041,.043,.011,'seal')
                w.tag('medical' if first else ('pack' if k else 'stow'),x,y+.214,.274 if first else .366,.214,.043)
                w.block(x,y-.305,.367,.261,.039,.08,'ink',.009,.004)
                w.knobs(x,y,.598,.699,.227,.01)
        # Cabin-side liquid lines laid in three trays with captive clips.
        for j in range(3):
            x=s*(1.72+.096*j)
            b.pipe([(x,-2.903,2.853),(x,-2.903,2.631),(x,2.44,2.631),(x,2.44,3.231)],.033,['ink','brass','black'][j],.104)
        for y in (-1.42,.49,2.39):
            b.box((s*1.823,y,2.635),(.336,.054,.114),'titanium',.014,.007)

def furnish():
    consoles()
    supply()
    seats()
    lockers()
