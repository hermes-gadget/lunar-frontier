"""Rangefinder, terrestrial relay horn, slip ring and preamplifier for Relay."""
from fieldkit import *

def fit_receiver(g):
    # The short-range survey unit is fixed below the telescopes. Its wide-set
    # lenses stay accessible from the ground for cleaning after dust events.
    b=Module('Rangefinder')
    q=V((0,.381,2.025))
    b.box(q,(.638,.438,.238),'ink',.085,.022,FRONT)
    b.box(q+Y*.104,(.669,.417,.184),'ivory',.077,.018,FRONT)
    b.box(q+Y*.198,(.572,.292,.079),'black',.051,.009,FRONT)
    b.box(q+Y*.149+Z*.213,(.544,.069,.223),'armor',.019,.007,FRONT)
    for s in (-1,1):
        p=q+X*.149*s+Y*.225
        b.turn(p,Y,[(0,.112,'titanium'),(.029,.115,'alloy'),(.061,.106,'black'),(.092,.109,'seal'),
            (.103,.083,'ink'),(.082,.075,'glass'),(.077,.051,'glass')],'armor',20)
        b.shaft(p+X*.022+Z*.037+Y*.075,p+X*.022+Z*.037+Y*.086,.016,'pilot' if s<0 else 'titanium',10)
        b.bolt(q+X*s*.271+Z*.151+Y*.205,Y,.018,'ink',True)
        b.pipe([(s*.293,.417,1.961),(s*.49,.422,1.948),(s*.493,.236,1.876),
               (s*.468,.218,1.354),(s*.361,.216,1.263)],.024,'orange' if s<0 else 'black',.102)
    b.tag('level',q+Z*.212+Y*.267,.181,.049,FRONT)
    # Detachable instrument box behind the column.
    q=V((0,-.45,1.87))
    b.box(q,(.673,.381,.685),'armor',.065,.022)
    b.box(q-Y*.16,(.629,.597,.159),'ivory',.098,.012,INSIDE)
    vent(b,q-Y*.238+Z*.087,INSIDE,.499,.271,5)
    b.tag('rx',q-Y*.244-Z*.165,.342,.076,INSIDE)
    for s in (-1,1):
        x=s*.365
        b.box((x,-.452,1.864),(.091,.249,.482),'ink',.028,.009)
        for i in range(5):
            b.box((x*1.107,-.457,1.714+i*.079),(.072,.174,.029),'alloy',.012,.005)
        p=q+X*s*.208-Z*.302
        b.shaft(p,p-Z*.114,.052,'brass',12)
        b.pipe([p-Z*.103,p-Z*.286,p-Z*.367+X*s*.159,p-Z*.827+X*s*.164,p-Z*.874+Y*.141],
              .028,'orange' if s>0 else 'ink',.147)
    # Captive folding service steps behind the pedestal.
    for s in (-1,1):
        b.pipe([(s*.16,-.362,.543),(s*.161,-.741,.544),(s*.161,-.738,1.312),(s*.161,-.321,1.349)],
               .029,'alloy',.078,10)
        b.bolt((s*.16,-.765,1.266),-Y,.026,'ink')
    for j in range(3):
        z=.605+j*.295
        b.shaft((-.18,-.736,z),(.18,-.736,z),.033,'armor',12)
        b.shaft((-.096,-.736,z),(.096,-.736,z),.035,'orange',12)
    for j in range(8):
        ang=(j+.5)*pi/4
        u=V((sin(ang),cos(ang),0))
        p=u*.321+Z*2.481
        b.box(p,(.069,.094,.139),'armor',.008,.005,frame(u,u.cross(Z)))
        b.bolt(p+u*.042,u,.025,'alloy',True)
    # High-frequency navigation beacon mechanically attached to the yaw ring.
    p=V((1.166,-.288,4.908))
    g.beam((.12,-.109,4.779),p,.16,.141,'armor',.019)
    g.beam((.21,-.125,4.942),p,.058,.056,'alloy',.009)
    g.box(p,(.252,.386,.292),'ink',.057,.014)
    g.box(p+Y*.186,(.218,.212,.089),'ivory',.062,.011,FRONT)
    g.turn(p+Y*.208,Y,[(0,.083,'armor'),(.047,.076,'titanium'),(.075,.046,'glass')],'titanium',18)
    g.turn(p,Z,[(.122,.111,'titanium'),(.254,.109,'orange'),(.36,.116,'ink'),(.389,.096,'armor'),
               (.417,.065,'alloy'),(.726,.062,'seal'),(.889,.053,'orange'),(.983,.068,'ink'),(1.002,.056,'amber'),
               (1.067,.054,'alloy'),(1.08,.029,'titanium')],'alloy',16)
    for j in range(5):
        g.shaft(p+Z*(.466+j*.047),p+Z*(.483+j*.047),.074,'ink',16)
    # Broad collar with fasteners and independent slip-ring seals.
    for k in range(12):
        ang=k*pi/6
        u=V((cos(ang),sin(ang),0))
        q=u*.329+Z*4.764
        g.bolt(q+u*.047,u,.024,'titanium',True)
    for s in (-1,1):
        p=V((s*.307,-.119,5.11))
        g.box(p,(.239,.273,.122),'ivory',.033,.013,side(s))
        g.bolt(p+X*.074*s,X*s,.05,'ink',True)
        g.pipe([(s*.221,-.183,4.81),(s*.323,-.354,4.737),(s*.559,-.382,4.719),
                ((1.146*s if s<0 else 1.166),-.322,4.828)],.028,'brass' if s>0 else 'ink',.101)
