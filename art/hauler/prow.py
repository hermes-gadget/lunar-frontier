"""Forward power house, survey bridge, lamp housings and docking winch."""
from math import pi,tau,cos,sin,radians
from geometry import (V,X,Y,Z,O,empty,batch,panel,cyl,prism,rod,tube,beam,
                      ring,annulus,bolt,bezel,edge_loop,lathe,curve,poly,shell)
import geometry as g
from insignia import ink,text,code,hazard,mark


def profile(z,front,back,width,cut):
    return [V((x,y,z)) for x,y in ((width-cut,front),(-width+cut,front),
              (-width,front-cut),(-width,back+.13),(-width+.13,back),
              (width-.13,back),(width,back+.13),(width,front-cut))]


def nose(root):
    with batch('PowerWedge',root):
        shell([profile(.717,3.452,1.844,1.232,.251),
               profile(.967,3.667,1.761,1.308,.274),
               profile(1.44,3.573,1.787,1.309,.337),
               profile(1.638,3.414,1.808,1.188,.322)],'Carbon')
        shell([profile(1.531,3.526,1.676,1.822,.376),
               profile(1.636,3.58,1.656,1.906,.372),
               profile(1.742,3.596,1.664,1.922,.394),
               profile(1.807,3.561,1.698,1.838,.385)],'Ochre')
        shell([profile(1.812,3.534,1.68,1.805,.345),
               profile(1.861,3.535,1.662,1.863,.355),
               profile(1.978,3.492,1.663,1.882,.353),
               profile(2.565,2.816,1.685,1.686,.324),
               profile(2.628,2.748,1.722,1.611,.334)],'Bone')
        for s in (-1,1):
            p=V((s*1.18,3.525,1.899))
            panel(p,Y,.674,.262,.166,'Carbon',.079,.013)
            panel(p+Y*.084,Y,.628,.207,.084,'Iron',.051,.009)
            for i in range(5):
                x=(i-2)*.111
                panel(p+Y*.133+X*x,Y,.084,.144,.036,'Lamp',.018,.006)
            panel((.754*s,3.555,1.16),Y,.415,.474,.224,'Iron',.08,.021)
            panel((.754*s,3.643,1.17),Y,.354,.413,.113,'Ochre',.078,.017)
            cyl((.754*s,3.666,1.182),Y,.126,.134,'Carbon',20)
            cyl((.754*s,3.726,1.182),Y,.093,.042,'Titanium',12)
            panel((1.76*s,2.329,2.131),s*X,1.163,.394,.197,'Gunmetal',.057,.011)
            panel((1.874*s,2.329,2.13),s*X,1.031,.322,.097,'Ceramic',.035,.009)
            text((1.925*s,2.329,2.13),X*s,'T18',.229,'Seal',weight=.194,tracking=3.71)
        slope=V((0,.658,.753)).normalized()
        p=V((0,3.148,2.298))
        panel(p,slope,2.682,.78,.081,'Gunmetal',.074,.012)
        panel(p+slope*.044,slope,2.512,.692,.071,'Ceramic',.076,.009)
        rangefinder(p,slope)
        panel((0,3.563,1.887),Y,1.507,.134,.158,'Carbon',.047,.008)
        panel((0,3.65,1.887),Y,.823,.023,.041,'Aqua',.009,.002)
        for s in (-1,1):
            panel((s*.775,2.183,2.632),Z,1.327,.744,.083,'Iron',.079,.012)
            for j in range(15):
                panel((s*(.216+.077*j),2.18,2.694),Z,.038,.611,.062,'Titanium',.009,.003)
    with batch('ServiceBridge',root):
        # Cantilevered terrain radar and work lights.
        for s in (-1,1):
            beam((s*1.474,1.832,1.947),(s*1.283,2.127,3.318),.181,.224,'Iron',Y,.028,.009)
            beam((s*1.665,2.147,2.288),(s*1.302,2.098,3.195),.099,.117,'Ochre',Y,.022,.006)
            cyl((s*1.287,2.122,3.144),s*X,.163,.271,'Carbon',24)
            cyl((s*1.427,2.122,3.144),s*X,.119,.073,'Titanium',20)
            panel((s*1.274,2.13,3.328),Y,.511,.229,.376,'Gunmetal',.068,.013)
            panel((s*1.274,2.329,3.322),Y,.369,.129,.061,'Exchange',.038,.008)
        panel((0,2.119,3.313),Z,2.618,.24,.134,'Carbon',.042,.017)
        panel((0,2.142,3.418),Z,2.199,.251,.087,'Ochre',.027,.007)
    sight=empty("Scanner",root,(.628,2.107,3.426))
    with batch('Guidance',sight):
        cyl((.628,2.104,3.534),Z,.207,.202,'Titanium',32)
        cyl((.628,2.104,3.639),Z,.196,.093,'Optic',32)
        cyl((.628,2.104,3.718),Z,.225,.082,'Bone',32)
        panel((.628,2.142,3.541),Y,.553,.192,.388,'Carbon',.051,.009)
        for s in (-1,1):
            cyl((.628+s*.173,2.375,3.537),Y,.073,.107,'Copper',24)
            cyl((.628+s*.173,2.437,3.537),Y,.053,.062,'Optic',24)


def drum(root):
    with batch('ReelBay',root):
        panel((0,-2.951,1.577),Z,3.649,1.008,.416,'Bone',.136,.022)
        panel((0,-3.17,1.127),-Y,2.427,.723,.446,'Gunmetal',.138,.023)
        for s in (-1,1):
            panel((1.512*s,-2.935,2.007),Z,.546,1.014,.694,'Carbon',.122,.027)
            panel((1.497*s,-2.935,2.382),Z,.581,1.026,.128,'Ochre',.058,.01)
            panel((1.501*s,-3.45,2.105),-Y,.371,.086,.064,'Alert',.021,.007)
            beam((1.045*s,-3.292,1.798),(1.045*s,-2.913,2.443),.135,.147,'Iron',X,.016,.006)
            beam((1.045*s,-2.552,1.787),(1.045*s,-2.913,2.443),.135,.147,'Iron',X,.016,.006)
            cyl((1.051*s,-2.938,2.407),X,.163,.445,'Titanium',24)
    winch=empty("Drum",root,(0,-2.945,2.417))
    with batch('Reel',winch):
        p=V((0,-2.945,2.417))
        cyl(p,X,.45,1.692,'Carbon',48)
        # A continuous cable winds from the dead end to the fairlead.
        path=[]
        for i in range(23*42+1):
            phase=tau*i/42.
            path.append(p+X*(-.815+1.63*i/(23*42))
                        -Y*(.471*cos(phase))-Z*(.471*sin(phase)))
        tube(path,.035,'Ochre',10)
        for s in (-1,1):
            cyl(p+X*s*.888,X,.592,.127,'Iron',44,.023)
            cyl(p+X*s*.952,X,.511,.037,'Ceramic',44,.007)
            cyl(p+X*s*.978,X,.244,.091,'Carbon',32,.011)


def build(root):
    nose(root)
    drum(root)
    nosework(root)
    search_lights(root)
    if g.REV>=3:
        recovery(root)



def optic(p,d,r,material='Titanium'):
    p=V(p)
    d=V(d).normalized()
    lathe(p,d,[(-.64*r,.77*r),(-.51*r,.95*r),(-.44*r,r),
               (-.07*r,r),(0,r*.90),(.01*r,.78*r)],'Carbon',32)
    ring(p-.17*d*r,d,.98*r,.078*r,material,32,6)
    ring(p,d,.772*r,.071*r,'Iron',32,6)
    cyl(p,d,r*.716,r*.053,'Optic',32)
    cyl(p+.035*d*r,d,r*.324,r*.05,'Petrol',24)
    cyl(p+.064*d*r,d,r*.247,r*.048,'Optic',24)
    cyl(p+.092*d*r+X*r*.122,d,r*.048,r*.018,'Readout',14)
    for j in range(6):
        a=j*tau/6
        h=X*cos(a)+d.cross(X)*sin(a)
        bolt(p+h*r*.865,d,.058*r,'Nickel')


def rangefinder(p,n):
    # Hooded baseline stereo cameras plus a larger, isolated time-of-flight sensor.
    up=n.cross(-X)
    q=p+n*.085+up*.041
    panel(q,n,1.582,.552,.074,'Titanium',.132,.01)
    panel(q+n*.043,n,1.509,.489,.071,'Carbon',.109,.009)
    panel(q+n*.081,n,1.43,.422,.034,'Void',.093,.012)
    for j in (-1,0,1):
        w=q+X*.459*j+n*.114
        r=.152 if j!=0 else .193
        annulus(w,n,r*1.034,r*.879,.043,'Iron',28)
        optic(w+Y*.09+Z*.013,(0,1,.014),r*.869,'Titanium' if j else 'Ochre')
        if j:
            for k in (-1,1):
                a=w+X*j*.225+up*.123*k
                bolt(a-n*.021,n,.014,'Titanium')
            panel(w+X*j*.192,n,.031,.118,.03,'Petrol',.012,.003)
    # A projecting visor casts a readable recess even under a high sun.
    panel(q+up*.242+n*.143,up,1.591,.262,.064,'Iron',.054,.009,up=n)
    panel(q+up*.263+n*.164,up,1.461,.122,.061,'Bone',.032,.011,up=n)
    for s in (-1,1):
        pp=p+X*s*1.022+n*.084
        panel(pp,n,.345,.521,.059,'Bone',.036,.007)
        panel(pp+n*.035,n,.305,.361,.047,'Iron',.021,.004)
        for j in range(7):
            panel(pp+n*.062+up*(j-3)*.044,n,.262,.021,.031,'Titanium',.007,.004)
        for j in (-1,1):
            bolt(pp+n*.033+up*.216*j,n,.012,'Gunmetal')
        for k in (-1,1):
            for j in range(5):
                bolt(p+X*s*(.167+j*.227)+n*.085+up*k*.309,n,.011,'Carbon')
    text(p+n*.087-up*.286,n,'TERN  /  H8',.042,'Carbon',weight=.146,tracking=3.12)


def nosework(root):
    with batch('BreachShield',root):
        # Two protected close-focus cameras cover the ground ahead of the wheels.
        for s in (-1,1):
            p=V((s*1.225,3.398,1.363))
            d=V((s*.13,.864,-.486)).normalized()
            panel(p,d,.328,.31,.244,'Iron',.075,.014)
            panel(p+d*.104,d,.276,.251,.11,'Carbon',.06,.012)
            optic(p+d*.216,d,.11,'Copper')
            a=p+Y*.203
            tube([a-X*.159-Z*.104,a-X*.159+Z*.071,a-X*.12+Z*.116,
                  a+X*.12+Z*.116,a+X*.159+Z*.071,a+X*.159-Z*.104],
                 .024,'Titanium',10)
            for k in (-1,1):
                rod(a+X*.159*k-Z*.104,p+X*.13*k-Z*.118,.026,'Titanium',12)
            beam(p-X*.187*s,p-X*.401*s,.134,.186,'Carbon',Z,.021,.004)
            q=V((s*.754,3.668,1.166))
            for j in (-1,1):
                for k in (-1,1):
                    bolt(q+X*.132*j+Z*.159*k+Y*.037,Y,.012,'Carbon')
            ring(q+Y*.058+Z*.016,Y,.119,.009,'Ochre',24,8)
            cyl(q+Y*.076+Z*.016,Y,.057,.017,'Carbon',16)
            bolt(q+Y*.087+Z*.016,Y,.031,'Titanium')
            # Sacrificial skids, corner stays and insulated mainbus.
            beam((s*.725,3.551,.83),(s*1.168,2.728,.646),.142,.107,'Titanium',Z,.023,.006)
            beam((s*.725,3.558,.83),(s*.476,2.724,.626),.111,.092,'Iron',Z,.024,.006)
            cyl((s*.725,3.528,.796),X,.118,.317,'Carbon',18)
            cyl((s*.859,3.529,.797),X,.086,.116,'Titanium',16)
            tube([(s*.733,3.41,1.242),(s*.985,3.493,1.076),
                  (s*1.174,3.41,.999),(s*1.355,3.147,.979)],.043,'Ochre',12)
            tube([(s*.733,3.39,1.22),(s*.981,3.456,.963),
                  (s*1.144,3.415,.913),(s*1.318,3.138,.898)],.037,'Titanium',12)
            panel((s*1.295,3.269,1.063),Y,.089,.295,.185,'Gunmetal',.024,.008)
        # Open underbody truss with removable expanded-metal plates.
        panel((0,3.518,.745),Z,1.336,.387,.092,'Bone',.074,.011)
        panel((0,3.554,.797),Z,1.043,.288,.043,'Carbon',.036,.008)
        for j in range(11):
            panel(((j-5)*.085,3.551,.821),Z,.022,.24,.034,'Iron',.005,.003)
        panel((0,3.623,1.164),Y,1.069,.602,.116,'Iron',.092,.013)
        panel((0,3.688,1.17),Y,.913,.513,.062,'Bone',.065,.009)
        panel((0,3.728,1.202),Y,.797,.291,.033,'Gunmetal',.021,.004)
        for j in range(9):
            p=V(((j-4)*.083,3.747,1.207))
            panel(p,Y,.036,.224,.027,'Seal',.012,.004)
            panel(p+X*.017+Y*.013,Y,.007,.201,.011,'Iron',.002,.001)
        text((0,3.725,.992),Y,'BUS  /  560V',.047,'Graphite',weight=.134)
        for j in (-1,1):
            for k in (-1,1):
                bolt((.411*j,3.72,1.169+.177*k),Y,.016,'Carbon')
        # Multi-part front rubbing strip with small hands-off markings.
        panel((0,3.564,1.667),Y,2.884,.173,.113,'Gunmetal',.041,.008)
        for s in (-1,1):
            p=V((s*.361,3.627,1.671))
            panel(p,Y,.647,.128,.048,'Ceramic',.022,.004)
            if s==-1:
                text(p+Y*.026,Y,'TERN / H8',.064,'Graphite',weight=.173)
            else:
                text(p+Y*.026,Y,'6000 KG',.064,'Graphite',weight=.173)
            for j in (-1,1):
                bolt(p+Y*.026+X*j*.296,Y,.011,'Iron')
            hazard((s*1.07,3.625,1.668),Y,.593,.097,8,'Ochre')
            panel((s*1.176,3.668,1.902),Y,.696,.273,.032,'Iron',.052,.007)
            for j in range(5):
                q=V((s*1.176+(j-2)*.115,3.689,1.902))
                panel(q,Y,.093,.203,.038,'Carbon',.021,.005)
                panel(q+Y*.024,Y,.066,.146,.033,'Lamp',.017,.004)
                for k in (-1,1):
                    ink(q+Y*.042+Z*.022*k,Y,.067,.004,'Iron')
            # Intakes astride the power wedge. Dark perimeter gasket carries the ID.
            n=X*s
            q=V((1.662*s,2.296,2.399))
            panel(q,n,1.161,.228,.175,'Titanium',.043,.007)
            panel(q+n*.079,n,1.097,.16,.127,'Carbon',.027,.008)
            for k in range(14):
                panel(q+n*.146+Y*.071*(k-6.5),n,.037,.099,.041,'Iron',.007,.004)
            p=V((s*1.913,2.329,2.130))
            for j in (-1,1):
                for k in (-1,1):
                    bolt(p+n*.015+Y*.451*j+Z*.103*k,n,.015,'Gunmetal')
            panel(p-Z*.223-X*s*.014,n,.865,.077,.042,'Titanium',.017,.004)
            text(p-Z*.223+X*s*.009,n,'MINE    /    H8',.043,'Graphite',weight=.15)
            # Reach handles, cable guides, hinge pins.
            tube([(s*1.74,2.936,1.672),(s*1.936,2.921,1.745),
                  (s*1.938,2.919,2.18),(s*1.799,2.793,2.434),
                  (s*1.674,2.661,2.545)],.028,'Gunmetal',10)
        for j in range(10):
            bolt(((j-4.5)*.141,3.646,1.888),Y,.009,'Titanium')


def search_lights(root):
    with batch('NavigationHead',root):
        for s in (-1,1):
            p=V((1.274*s,2.369,3.322))
            panel(p,Y,.47,.194,.04,'Carbon',.045,.009)
            for j in (-1,0,1):
                q=p+X*.138*j
                cyl(q+Y*.031,Y,.071,.049,'Titanium',20)
                cyl(q+Y*.058,Y,.059,.037,'Carbon',20)
                cyl(q+Y*.073,Y,.051,.021,'Exchange',20)
            # Two external cable ladders tether the bridge to the generator.
            curve([(s*1.228,1.971,3.327),(s*1.348,1.972,2.856),
                   (s*1.416,1.823,2.828),(s*1.121,1.809,2.599)],
                   .025,'Ochre',10)
            curve([(s*1.181,2.024,3.366),(s*1.302,1.981,2.821),
                   (s*1.332,1.871,2.893),(s*1.076,1.836,2.586)],
                   .019,'Gunmetal',8)
            n=X*s
            p=V((s*1.422,2.122,3.144))
            for j in range(6):
                t=tau*j/6
                bolt(p+n*.044+(Y*cos(t)+Z*sin(t))*.086,n,.013,'Graphite')
            cyl(p+n*.056,n,.053,.064,'Ochre',16)
            for j in range(3):
                q=p+Z*(j*.124-.545)+Y*(j*.021-.071)
                cyl(q,n,.054,.242,'Titanium',12)
                bolt(q+n*.129,n,.024,'Carbon')
            for j in range(2):
                y=1.898+.577*j
                for k in range(6):
                    x=s*(.334+.188*k)
                    bolt((x,y,2.695),Z,.015,'Graphite')
            for k in (0,1):
                x=s*(.12+1.307*k)
                rod((x,1.778,2.696),(x,2.533,2.696),.019,'Gunmetal')
        panel((0,2.245,3.313),Y,1.938,.142,.028,'Bone',.014,.005)
        panel((0,2.261,3.313),Y,.821,.112,.034,'Gunmetal',.018,.004)
        text((0,2.28,3.313),Y,'AUTONOMOUS',.068,'Bone',weight=.165)
        for s in (-1,1):
            for k in range(5):
                p=V((s*(.547+.076*k),2.267,3.315))
                panel(p,Y,.044,.065,.031,'Carbon',.008,.002)
                ink(p+Y*.017,Y,.021,.052,'Amber' if k>3 else 'Aqua')
        # Whip and rotating task beacon bias the bridge silhouette.
        p=V((-.779,2.096,3.442))
        cyl(p+Z*.063,Z,.115,.132,'Gunmetal',24)
        cyl(p+Z*.136,Z,.116,.056,'Bone',24)
        cyl(p+Z*.207,Z,.077,.099,'Beacon',24)
        cyl(p+Z*.267,Z,.086,.035,'Iron',24)
        rod((-.583,2.168,3.46),(-.583,2.131,3.928),.009,'Nickel',10)
        cyl((-.583,2.167,3.513),Z,.038,.146,'Carbon',14)
        cyl((-.583,2.132,3.931),Z,.017,.042,'Alert',10)
        for j in range(8):
            ring((-.583,2.165,3.491+.013*j),Z,.038,.006,'Titanium',20,6)
        q=V((.628,2.104,3.72))
        for i in range(10):
            a=tau*i/10
            bolt(q+Z*.041+(X*cos(a)+Y*sin(a))*.178,Z,.012,'Graphite')
    for s,side in ((-1,'L'),(1,'R')):
        empty('Beam_'+side,root,(s*1.176,3.786,1.902))
        empty('Work_'+side,root,(s*1.274,2.512,3.322))



def recovery(root):
    winch=g.bpy.data.objects['Drum']
    center=V((0,-2.945,2.417))
    with batch('WindingGear',winch):
        for s in (-1,1):
            n=X*s
            p=center+n*.961
            ring(p+n*.015,n,.532,.013,'Titanium',48,8)
            ring(p+n*.021,n,.429,.014,'Gunmetal',48,6)
            for j in range(12):
                a=j*tau/12
                v=Y*cos(a)+Z*sin(a)
                bolt(p+n*.014+v*.473,n,.016,'Graphite')
                panel(p+n*.018+v*.327,n,.068,.146,.035,'Gunmetal',
                      .023,.005,up=v)
                if j%3==0:
                    panel(p+n*.018+v*.529,n,.056,.092,.026,'Ochre',
                          .008,.002,up=v)
            cyl(p+n*.039,n,.232,.06,'Titanium',26)
            cyl(p+n*.081,n,.169,.064,'Iron',24)
            cyl(p+n*.124,n,.071,.034,'Carbon',12)
            for j in range(8):
                a=tau*j/8
                bolt(p+n*.112+(Y*cos(a)+Z*sin(a))*.131,n,.015,'Nickel')
    with batch('FairleadFrame',root):
        # Service loop from the reel's leading winding to the four roller guides.
        curve([(.815,-3.416,2.417),(.842,-3.402,1.858),
               (.016,-3.555,2.106),(.007,-3.529,1.656)],.035,'Ochre',12,20)
        for s in (-1,1):
            p=V((s*1.49,-3.451,2.008))
            panel(p,-Y,.481,.58,.084,'Iron',.048,.01)
            panel(p-Y*.059,-Y,.428,.49,.063,'Gunmetal',.049,.006)
            panel(p-Y*.094+Z*.098,-Y,.387,.184,.042,'Carbon',.022,.005)
            for k in range(5):
                q=p-Y*.127+Z*.098+X*(k-2)*.067
                panel(q,-Y,.042,.128,.039,'Alert' if k<=3 else 'Lamp',.011,.004)
            for j in (-1,1):
                for k in (-1,1):
                    bolt(p+X*.19*k+Z*.216*j-Y*.094,-Y,.009,'Titanium')
            for j in range(4):
                panel(p-Y*.098+Z*(-.04-.043*j),-Y,.328,.016,.042,'Titanium',.005,.003)
            n=X*s
            q=V((s*1.795,-2.946,2.035))
            panel(q,n,.831,.509,.14,'Iron',.068,.013)
            panel(q+n*.084,n,.778,.458,.092,'Bone',.065,.007)
            for j in (-1,1):
                for k in (-1,1):
                    bolt(q+n*.132+Y*k*.338+Z*j*.176,n,.015,'Carbon')
            panel(q+n*.129+Z*.021,n,.591,.326,.041,'Carbon',.042,.008)
            text(q+n*.153+Z*.049,n,'T18',.179,'Ceramic',weight=.183,tracking=3.94)
            hazard(q+n*.153-Z*.087,n,.441,.034,12,'Ochre')
            # Narrow side work lights illuminate the table sweep at a station.
            panel((s*1.806,-2.945,2.367),n,.654,.117,.193,'Gunmetal',.033,.007)
            for j in (-1,0,1):
                panel((s*1.911,-2.945+.177*j,2.363),n,.134,.057,.039,'Lamp',.014,.003)
            q=V((s*1.504,-2.96,2.464))
            panel(q,Z,.487,.866,.06,'Carbon',.046,.007)
            for j in range(9):
                panel(q+Z*.036+Y*(j-4)*.082,Z,.343,.042,.027,'Titanium',.006,.002)
            for j in (-1,1):
                tube([(s*1.71,-2.926+j*.339,2.338),(s*1.801,-2.926+j*.339,2.551),
                      (s*1.776,-2.926+j*.31,2.606),(s*1.304,-2.926+j*.31,2.606),
                      (s*1.247,-2.926+j*.346,2.475)],.023,'Iron',12)
            # Ground lugs are welded to the tow backbone.
            p=V((s*.887,-3.369,1.091))
            panel(p,-Y,.564,.539,.207,'Bone',.059,.011)
            panel(p-Y*.112,-Y,.493,.487,.069,'Carbon',.051,.009)
            cyl(p-Y*.165,-Y,.191,.08,'Iron',24)
            annulus(p-Y*.201,-Y,.164,.119,.041,'Ochre',24)
            cyl(p-Y*.222,-Y,.104,.041,'Gunmetal',12)
            bolt(p-Y*.243,-Y,.059,'Nickel')
            for j in (-1,1):
                for k in (-1,1):
                    bolt(p+X*.201*k+Z*.189*j-Y*.146,-Y,.018,'Titanium')
            # High-voltage service wiring, retained above the wheels.
            curve([p+X*.241*s,p+X*.44*s-Y*.118+Z*.081,
                   p+X*.341*s-Y*.119+Z*.319,p+X*.516*s+Z*.442],
                   .028,'Ochre',10)
            curve([p+X*.214*s,p+X*.399*s-Y*.082,
                   p+X*.367*s-Y*.021+Z*.35,p+X*.539*s+Z*.407],
                   .032,'Iron',10)
            q=V((s*.719,-3.469,1.564))
            panel(q,-Y,.847,.289,.072,'Iron',.034,.005)
            panel(q-Y*.047,-Y,.783,.221,.039,'Ceramic',.031,.004)
            for j in (-1,1):
                bolt(q-Y*.067+X*.355*j,-Y,.012,'Carbon')
            text(q-Y*.069+Z*.036,-Y,'RECOVERY' if s<0 else 'BATTERY',.071,'Graphite',weight=.167)
            code(q-Y*.069-Z*.063,-Y,.328,.051)
            panel((s*.93,-3.448,1.864),-Y,.25,.181,.089,'Gunmetal',.021,.004)
            cyl((s*.93,-3.511,1.889),-Y,.056,.064,'Titanium',14)
            bolt((s*.93,-3.551,1.889),-Y,.022,'Carbon')
        # Hardened fairlead, upper return and lower guide.
        panel((0,-3.474,1.486),-Y,.518,.519,.207,'Gunmetal',.063,.012)
        panel((0,-3.582,1.486),-Y,.433,.399,.055,'Carbon',.053,.007)
        for j in (-1,1):
            p=V((j*.144,-3.602,1.486))
            cyl(p,Z,.045,.326,'Titanium',20)
            cyl((0,-3.594,1.486+j*.121),X,.036,.177,'Titanium',16)
            for sign in (-1,1):
                cyl(p+Z*(sign*.14),Z,.054,.034,'Iron',16)
        panel((0,-3.406,1.986),Z,2.231,.093,.085,'Iron',.023,.004)
        for i in (-1,1):
            x=.825*i
            rod((x,-3.419,1.942),(x,-3.556,1.752),.027,'Gunmetal')
        # Clevis pin for a disabled vehicle or a second sled.
        panel((0,-3.406,.932),-Y,1.034,.397,.201,'Titanium',.065,.009)
        panel((0,-3.516,.919),-Y,.617,.333,.083,'Carbon',.047,.008)
        for j in (-1,1):
            panel((0,-3.577,.912+.114*j),Z,.362,.237,.067,'Titanium',.063,.007)
            for k in (-1,1):
                bolt((.25*j,-3.562,.912+.108*k),-Y,.021,'Titanium')
        cyl((0,-3.612,.925),Z,.056,.423,'Iron',16)
        ring((0,-3.612,1.177),Y,.067,.011,'Ochre',24,8)
    empty('Tow',root,(0,-3.612,.925))
    empty('Fairlead',root,(0,-3.577,1.486))
    for s,side in ((-1,'L'),(1,'R')):
        empty('Apron_'+side,root,(s*1.986,-2.946,2.363))
    p=V((0,-3.577,1.486))
    # Modelled link points along +Y (Godot -Z). It becomes a MultiMesh run
    # between the fixed fairlead and a docked or travelling end fitting.
    with batch('TetherSection',root,p):
        cyl(p+Y*.060,Y,.033,.128,'Ochre',12,0)
        cyl(p+Y*.024,Y,.035,.015,'Iron',12,.001)
        cyl(p+Y*.039,Y,.034,.008,'Titanium',12,.001)
    with batch('TetherPlug',root,p):
        cyl(p-Y*.023,Y,.084,.119,'Carbon',16)
        cyl(p-Y*.067,Y,.092,.044,'Titanium',14)
        cyl(p-Y*.092,Y,.073,.043,'Ochre',16)
        cyl(p-Y*.114,Y,.057,.026,'Iron',12)
        bolt(p-Y*.132,-Y,.034,'Nickel')
