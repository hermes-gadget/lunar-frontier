"""The folded Hearth silkscreen shell, deep observation ports and MLI jackets."""
import math
from math import pi, cos, sin, tau
from fabricate import X,Y,Z,V, Basis,TOP,part, wall, sheet, rod, bar,hose,flex,connect
from hatches import bulkhead, crest, pipe_union, lamps, instrument
import fabricate as fab

BAYS=(-3.51,-1.17,1.17,3.51)


def arc_shell(x,z,side,r_outer,r_inner,y,length,a1,a2,m,steps):
    """Rolled quarter shell. The UV axis follows its actual circumferential length."""
    if side<0:
        a1,a2=pi-a2,pi-a1
    arc=[a1+(a2-a1)*j/steps for j in range(steps+1)]
    ys=(y-length/2,y+length/2)
    loops=[]
    for r in (r_outer,r_inner):
        ends=[]
        for u in ys:
            ends.append(fab.ACTIVE.loop(V((x+r*cos(a),u,z+r*sin(a))) for a in arc))
        dist=[r*a for a in arc]
        connect(ends[0],ends[1],m,True,False,reverse=r==r_outer,uv=(dist,*ys))
        loops.append(ends)
    outer,inner=loops
    connect(outer[0],inner[0],m,False,False)
    connect(outer[1],inner[1],m,False,False,True)
    fab.ACTIVE.face((inner[0][0],inner[1][0],outer[1][0],outer[0][0]),m)
    fab.ACTIVE.face((outer[0][-1],outer[1][-1],inner[1][-1],inner[0][-1]),m)


def port(f,center,w,h,zext,zint,lock):
    """An open tunnel through the complete wall, between two bolted bezels."""
    x,y=center
    radius=.134 if lock else .225
    # The facing trim and reveal both wrap the pressure window.
    for view in [-1,1]:
        g=f.at(x,y,zext if view>0 else zint)
        if view<0:
            g=Basis(g.o,-g.u,g.v)
        g.frame((0,0,.008),(w+.206,h+.206,.08),(w-.015,h-.015),'graphite',radius+.101,radius,.014,7)
        g.frame((0,0,.053),(w+.115,h+.115,.032),(w-.049,h-.049),'titanium',radius+.059,radius-.022,.006,7)
        g.frame((0,0,.057),(w-.044,h-.044,.035),(w-.112,h-.112),'seal',radius-.022,radius-.055,.005,7)
        for j in [-1,1]:
            g.stud(j*(w/2+.024),0,.072,.012,hero=True)
            for index in range(5 if not lock else 2):
                q=index/(4 if not lock else 1)-.5
                g.stud(q*(w-2*radius),j*(h/2+.019),.072,.011,hero=True)
        if view>0:
            # Launch-dust visor and paired defog plenum.
            g.plate((0,h*.5+.113,.061),(w+.285,.053,.204),'shell',.023,.009)
            g.plate((0,h*.5+.083,.116),(w-.11,.021,.071),'chute',.008,.002)
            g.plate((0,-h*.5-.111,.066),(w*.71,.046,.063),'shadow',.014,.004)
        else:
            g.plate((0,-h/2-.085,.106),(w+.128,.059,.275),'linen',.019,.006)
            g.plate((0,-h/2-.104,.238),(w-.091,.037,.028),'blue',.012,.005)
    f.frame((x,y,(zext+zint)/2),(w+.045,h+.045,zext-zint),(w-.10,h-.10),
            'graphite',radius+.02,radius-.052,.006,7)
    f.frame((x,y,zint+.044),(w-.047,h-.047,.027),(w-.117,h-.117),
            'linen',radius-.022,radius-.057,.005,7)
    f.ink([(x+a,y+b) for a,b in fab.rect_loop(w-.058,h-.058,radius-.028,7)],zext-.10,'pane')


def crown(sign,center,w,lock):
    """Four overlapping layers, with a separately exposed insulation band."""
    x=2.062 if lock else 3.10
    z=3.075 if lock else 3.18
    top=4.018 if lock else 4.4
    bottom=.59 if lock else .42
    low=1.36 if lock else 1.42
    thickness=.29 if lock else .37
    # Overlapping structural panels on top of a pressure-rated liner.
    for upper,opposite in [(True,top),(False,bottom)]:
        r=abs(opposite-(z if upper else low))
        cx=sign*(x-r)
        cz=z if upper else low
        start,end=(0,pi/2) if upper else (-pi/2,0)
        arc_shell(cx,cz,sign,r-.076,r-thickness+.035,center,w,start,end,'graphite',13)
        arc_shell(cx,cz,sign,r-thickness+.038,r-thickness,center,w-.012,start,end,'linen' if upper else 'blue',13)
        # Segments are real separate extrusions. Joint gaps reveal the liner.
        if upper:
            strips=[(.004,.112,'thermal'),(.128,.737,'shell'),(.754,1.277,'frost'),
                    (1.292,1.522,'linen'),(1.539,1.569,'iron')]
        else:
            strips=[(-1.567,-1.08,'graphite'),(-1.06,-.604,'thermal'),
                    (-.59,-.179,'shadow'),(-.166,-.005,'linen')]
        for a,b,mt in strips:
            depth = r-.025 if mt=='thermal' else r+.006
            arc_shell(cx,cz,sign,depth,r-.082,center,w-.021,a,b,mt,max(2,round((b-a)*14)))
        if upper:
            for y in [center-w*.38,center+w*.38]:
                for a in [.198,.674,1.166]:
                    pt=V((cx+sign*r*cos(a),y,cz+r*sin(a)))
                    ft=Basis(pt,sign*Y,(-sign*sin(a),0,cos(a)))
                    ft.disc((0,0,.004),.037,.015,'shadow',16)
                    ft.stud(0,0,.012,.017,hero=True)
            # Ceramic straps cover the vents only along the high shoulder.
            pt=(cx+sign*r*cos(.976),center,cz+r*sin(.976))
            f=Basis(pt,sign*Y,(-sign*sin(.976),0,cos(.976)))
            f.plate((0,0,.013),(w*.63,.206,.033),'shadow',.042,.008)
            f.plate((0,0,.031),(w*.57,.133,.024),'graphite',.012,.004)
            for j in range(19):
                f.plate(((j-9)*w*.028,0,.048),(.017,.148,.025),'linen',.005,.002,1)


def service_blind(f,x,bay):
    """Thermal-control cassettes on the two blind bays of each side."""
    if bay==3:
        f.plate((x+.127,2.44,3.104),(1.876,1.222,.05),'frost',.068,.011)
        f.plate((x-.839,2.27,3.137),(.155,1.502,.081),'bay',.029,.008)
        f.label('H01',x+.137,2.548,3.132,.584,'ink',width=.655,weight=.132,gap=.188)
        f.label('HEARTH',x+.129,2.035,3.132,.137,'ink',gap=.43,weight=.144)
        crest(f,x+.163,1.657,3.106,.295,'bay')
        f.studs(x+.132,2.445,3.130,1.725,1.086,.018)
        for i in range(2):
            f.handhold(x-.838,1.934+.65*i,3.19,.395,.108,.022,vertical=True)
    else:
        f.plate((x,2.337,3.151),(1.892,1.317,.183),'graphite',.119,.018)
        for s in [-1,1]:
            h=f.at(x+s*.46,2.35,3.247)
            h.frame((0,0,0),(.88,1.18,.06),(.744,1.017),'linen',
                    .088,.05,.009,6)
            h.plate((0,0,-.008),(.801,1.056,.034),'rubber',.054,.006)
            for i in range(12):
                y=(i-5.5)*.076
                # Splayed, overlapping slats. The lips catch the rim light.
                q=Basis(h.p(0,y,.061),h.u,h.v*.69-h.n*.722)
                q.plate((0,0,0),(.742,.101,.024),'slate',.009,.004,2)
                q.plate((0,-.045,.014),(.736,.012,.009),'bright',.003,.002,1)
            for i in (-.25,.274):
                h.plate((i,0,.111),(.032,.985,.031),'iron',.012,.004)
            h.studs(0,0,.033,.789,1.089,.012)
            h.label('RAD 02' if s==1 else 'RAD 01',0,.551,.032,.031,'ink')
        f.plate((x,1.53,3.115),(.841,.104,.031),'orange',.025,.005)
        f.stripes(x,1.53,3.132,.764,.086,'ink',11)


def sidewall(side,center,w,index,lock):
    part(('Lock' if lock else 'Hab')+'PressureJacket')
    f=wall('x',side)
    x=center*side
    low,high=(1.36,3.075) if lock else (1.42,3.18)
    depth,inside=(2.062,1.772) if lock else (3.1,2.73)
    has_port=lock or index in (1,2)
    aw,ah=(.62,1.056) if lock else (1.49,1.043)
    px=x-.27 if lock else x
    py=2.447
    for zmin,zmax,width,mt in ((inside+.055,depth-.068,w,'chute'),
                              (inside,inside+.057,w-.012,'linen'),
                              (depth-.073,depth,w-.025,'shell' if index%2 else 'linen')):
        pos=(x,(low+high)*.5,(zmin+zmax)/2)
        size=(width,high-low,zmax-zmin)
        if has_port:
            f.frame(pos,size,(aw,ah),mt,.028,.135 if lock else .23,.008,7,(px-x,py-pos[1]))
        else:
            f.plate(pos,size,mt,.039,.008)
    crown(side,center,w,lock)
    part(('Lock' if lock else 'Hab')+'HullFixtures')
    for i in [-1,1]:
        for j in [1.542,2.31,3.063]:
            f.stud(x+i*(w/2-.161),j,depth+.001,.019,hero=True)
    if has_port:
        port(f,(px,py),aw,ah,depth,inside,lock)
        if not lock:
            f.label('OBS 0'+str(index),x-.666,1.672,depth+.001,.049,'ink',anchor=-1)
            f.plate((x+.558,1.672,depth+.008),(.424,.092,.026),'graphite',.018,.005)
            f.plate((x+.573,1.672,depth+.027),(.264,.031,.012),'aqua',.01,.002)
            f.handhold(x,1.625,depth+.012,.888,.123,.025)
        else:
            # Keep the letter panel behind the sight glass, clear of the O2 pod.
            key=-1.107*side
            f.plate((key,2.527,depth+.023),(.449,.651,.059),'frost',.055,.008)
            f.label('EVA',key,2.692,depth+.055,.133,'ink',gap=.242,weight=.136)
            f.label('L01',key,2.479,depth+.055,.133,'graphite',gap=.268,weight=.136)
            f.plate((key,2.311,depth+.054),(.342,.054,.014),'bay',.009,.003)
            f.plate((key,1.987,depth+.041),(.436,.29,.093),'graphite',.05,.012)
            f.plate((key,1.988,depth+.094),(.398,.188,.028),'shadow',.022,.006)
            for j in (-1,1):
                pipe_union(f,key+j*.095,1.99,depth+.116,.059,'orange' if j<0 else 'blue')
            f.handhold(key,1.673,depth+.024,.426,.103,.022)
    else:
        service_blind(f,x,index)
    # Shallow baseboard thermal blanket joint, with three tension straps.
    for x1 in (x-w*.365,x+w*.365):
        f.plate((x1,1.647,depth+.019),(.065,.284,.063),'graphite',.013,.004)
        f.stud(x1,1.738,depth+.051,.014)


def rib(y,lock=False,inner=True):
    q=wall('y',1,y)
    w,h,z,r=(4.303,3.56,2.304,.875) if lock else (6.353,4.137,2.41,1.172)
    part(('Lock' if lock else 'Hab')+'CompressionBands')
    q.frame((0,z,0),(w,h,.15),(w-.339,h-.353),'graphite',r,r-.158,.019,11)
    for i in (-1,1):
        q.frame((0,z,i*.074),(w-.028,h-.028,.025),(w-.246,h-.246),'titanium',
                r-.014,r-.098,.005,11)
    q.frame((0,z,0),(w+.022,h+.022,.047),(w-.053,h-.053),'iron',
            r+.011,r-.026,.007,9)
    if inner:
        # Outer edge of each structural hoop meets the sprung pressure lining.
        a,b,c,d=(3.606,2.904,2.337,.571) if lock else (5.58,3.30,2.376,.844)
        q.frame((0,c,0),(a,b,.177),(a-.286,b-.239),'blue',d,d-.134,.016,9)
        q.frame((0,c,.001),(a-.214,b-.196,.105),(a-.313,b-.264),'linen',d-.10,d-.146,.007,8)
        for side in [-1,1]:
            f=wall('x',-side,-(a-.313)/2,y*-side)
            f.plate((0,2.372,.006),(.105,1.171,.024),'slate',.032,.005)
            f.plate((0,2.43,.022),(.049,.563,.015),'soft',.015,.003)
            for z1 in (1.867,2.875):
                f.stud(0,z1,.017,.016,hero=True)
    for side in (-1,1):
        f=wall('x',side,w/2,side*y)
        for zv in (1.54,2.96):
            f.plate((0,zv,.023),(.277,.18,.093),'iron',.035,.009)
            f.plate((0,zv,.071),(.174,.119,.031),'shadow',.025,.005)
            for j in (-1,1):
                f.stud(j*.05,zv,.089,.019,hero=True)


def floor(lock):
    part(('Lock' if lock else 'Hab')+'LandingDeck')
    width=3.496 if lock else 5.43
    length=3.6 if lock else 10
    TOP.plate((0,0,.768),(width,length,.198),'graphite',.06,.012)
    n=6 if lock else 16
    for i in range(n):
        y=(i-(n-1)/2)*length/n
        span=length/n-.012
        TOP.plate((0,y,.881),(1.805,span,.038),'slate' if lock else ('linen' if i%3 else 'shadow'),.035,.005)
        TOP.studs(0,y,.9,1.661,span-.132,.008,finish='iron')
        for side in (-1,1):
            x=side*(width/4+.492)
            TOP.plate((x,y,.882),(width/2-.99,span,.036),'blue' if lock else 'slate',.02,.005)
            TOP.plate((side*.943,y,.878),(.069,span+.004,.037),'titanium',.008,.003)
            for m in range(5):
                TOP.plate((side*.943,y+span*(m-2)/5,.896),(.026,.061,.004),'chute',.012,.001)
            if lock:
                for j in range(10):
                    TOP.plate((side*.491,y+(j-4.5)*span/10,.901),(.735,.022,.006),
                              'grip',.008,.001,1)
            if i%3==1:
                TOP.plate((x,y,.9),(.166,.083,.005),'iron',.024,.001)
                TOP.plate((x,y,.903),(.112,.038,.005),'rubber',.016,.001)
            TOP.line((side*.782,y-span/2+.021),(side*.782,y+span/2-.021),.9013,.018,
                     'saffron' if lock else 'white')
    if lock:
        for y in [-1.276,1.24]:
            TOP.plate((0,y,.905),(1.703,.159,.013),'graphite',.009,.002)
            TOP.stripes(0,y,.913,1.619,.133,'orange',14)
    else:
        for y in [-3.426,3.426]:
            p=TOP.at(0,y,.902,0 if y>0 else pi)
            for i in range(2):
                for s in (-1,1):
                    p.line((0,.014+i*.124),(s*.22,-.088+i*.124),0,.028,'white')


def shell(lock):
    prefix='Lock' if lock else 'Hab'
    if lock:
        centers=[-.151]
        width=3.198
        joins=[-1.701,1.401]
    else:
        centers=BAYS
        width=2.34
        joins=[-4.62,-2.34,0,2.34,4.62]
    for i,y in enumerate(centers):
        for s in [-1,1]:
            sidewall(s,y,width,i,lock)
        part(prefix+'PressureJacket')
        top,wroof,low,wbase=(4.018,2.238,.59,2.584) if lock else (4.40,3.76,.42,4.20)
        thickness=.29 if lock else .37
        TOP.plate((0,y,top-thickness/2-.034),(wroof+.052,width,thickness-.068),'linen',.013,.006)
        TOP.plate((0,y,top-.033),(wroof,width-.025,.08),'shell',.038,.011)
        TOP.plate((0,y,low+.156),(wbase,width,.32),'graphite',.018,.008)
        TOP.plate((0,y,top-thickness-.018),(wroof-.057,width-.028,.043),'frost',.052,.007)
    for i,y in enumerate(joins):
        rib(y,lock,inner=0<i<len(joins)-1)
    # Flush intermodule ring on the lock side. The habitat provides the inner door.
    if lock:
        f=wall('y',-1,1.751)
        f.frame((0,2.317,0),(4.109,3.398,.09),(3.54,2.887),
                'graphite',.82,.568,.007,9)
        f.frame((0,2.317,.038),(4.124,3.412,.016),(3.86,3.133),
                'thermal',.822,.692,.004,9)
    floor(lock)
    bulkhead('LockOuter' if lock else 'HabFront',1,lock)
    if not lock:
        bulkhead('HabRear',-1,False)
