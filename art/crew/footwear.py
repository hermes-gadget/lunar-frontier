"""Split-chevron tread, overshoe, instep harness and indoor deck shoe."""
from suitkit import *

def sole(b,s,small):
    x=s*.133
    plan=[(-.044,-.107),(.043,-.107),(.061,-.089),(.067,-.053),(.064,.023),(.076,.074),(.077,.148),
          (.069,.181),(.046,.202),(.018,.21),(-.036,.207),(-.059,.193),(-.073,.166),
          (-.075,.104),(-.066,.043),(-.052,-.018),(-.063,-.074)]
    def pad(width,h,z,m,bevel):
        outline=[(s*(u*width+.017*(v+.036)),v) for u,v in plan]
        b.prism((x,0,z),outline,h,m,PLAN,bevel)
    pad(1.008,.022,.022,'Gasket',.002)
    pad(.993,.012,.035,'Rubber' if not small else 'Canvas',.0025)
    pad(1.003,.007,.043,'Oxide' if not small else 'Dyneema',.0014)
    pad(.976,.014,.052,'Gasket',.0019)
    for j,(y,r) in enumerate([(-.087,.048),(-.061,.055),(-.033,.053),(-.004,.049),(.043,.055),
                              (.072,.065),(.101,.068),(.132,.069),(.161,.066),(.187,.048)]):
        # Individual tread bars leave real negative space for the foot print.
        for sign in SIDES:
            slope=-1 if j<4 else 1
            contour=[(.004,-.004),(.008,-.01),(r-.004,-.012),(r,-.008),(r,.005),(r-.003,.006),(.011,.009),(.004,.005)]
            b.prism((x+s*.002,y,.008),[(sign*u,v-slope*(u-r*.5)*.23) for u,v in contour],.016,'Rubber',PLAN,.0013)
            if j in (1,2,5,6,7,8):
                q=V((x+sign*(r+.004),y,.023))
                b.box(q,(.017,.019,.033),'Rubber',.003,.0018)
        if j in (0,1,2,6,7,8):
            b.box((x,y,.008),(.013,.014,.016),'Grip',.003,.001)
    for i in SIDES:
        b.box((x+.043*i,.021,.019),(.015,.014,.021),'RolePaint',.003,.0016)

def upper(b,s,small):
    p=V((s*.133,0,0))
    insock='Slate' if small else 'Cloud'
    outer='RoleCloth' if small else 'Canvas'
    # Foot last runs heel to toe. An asymmetric arch and raised toe cap leave
    # space for the flex line at the forefoot.
    profile=[(-.104,.038,.048,.094,'Rubber'),(-.094,.055,.06,.105,'Guard'),(-.074,.064,.069,.111,'Guard'),
          (-.046,.065,.072,.116,outer),(-.002,.064,.075,.115,outer),(.032,.063,.072,.109,outer),(.06,.068,.06,.099,insock),
          (.088,.07,.055,.094,insock),(.108,.069,.05,.091,'Tape'),(.119,.07,.05,.092,'Tape'),
          (.129,.071,.048,.09,'Rubber'),(.162,.069,.043,.084,'Grip'),(.182,.062,.038,.081,'Grip'),
          (.196,.052,.029,.076,'Guard'),(.204,.039,.018,.07,'Rubber')]
    def shape(i,a,pt,centre,r,axis):
        pt.z=max(.043,pt.z)
        if pt.z>.066:
            t=min(1.,(pt.z-.066)/.029)
            pt.x+=s*.008*sin(i*.246)*max(cos(a)*-s,0.)*t
            pt.z+=(.0024*sin(a*3+3.21*i)+.0018*cos(a-i*1.331))*t*(i not in (0,12,13,14))
        return pt
    surface=loft(b,[(p+Y*y+Z*z,r,h,m) for y,r,h,z,m in profile],insock,n=28,axis=Y,shape=.701,warp=shape)
    for j in (2,10,13): seam_loop(b,surface,j,.00158,'Tape' if j==2 else 'Rubber')
    b.box(p+V((0,.202,.069)),(.083,.015,.031),'Rubber',.006,.003)
    for j in (-2,-1,0,1,2):
        b.box(p+V((j*.015,.211,.069)),(.006,.005,.024),'Gasket',.001,.00075)
    for sign in SIDES:
        f=side(sign)
        # Lower suspension yoke and the flexible strap arch across the instep.
        q=p+X*.063*sign+Z*.109
        b.prism(q,[(sign*u,v) for u,v in [(-.087,-.05),(-.013,-.053),(.071,-.044),(.082,-.023),(.034,-.012),
               (-.011,.039),(-.043,.041),(-.08,.017)]],.014,'Guard' if not small else 'Slate',f,.0023)
        b.box(q+X*.008*sign-Y*.024,(.064,.029,.008),'Tape',.004,.0011,f)
        b.bolt(q+X*.013*sign-Y*.026,X*sign,.007,'Metal',True)
        for i in range(3):
            b.box(p+X*.07*sign+Y*(.143+.012*i)+Z*.062,(.006,.018,.009),'Rubber',.001,.0005,f)
    for i in range(2):
        y=.085-i*.038
        path=[p+V((sin(k*pi/12)*.071,y-.014*cos(k*pi/12),.094+(.078+i*.023)*cos(k*pi/12)))
                 for k in range(-6,7)]
        for j in (-1,0,1):
            cord(b,[q+Y*.005*j for q in path],.0042,'RoleCloth' if i==0 else 'Tape',7)
        toggle(b,path[6+s*4]+X*.003*s,side(s),.028,.019)
    f=INSIDE
    b.box(p-Y*.098+Z*.094,(.077,.042,.023),'Guard',.006,.0017,f)
    b.box(p-Y*.111+Z*.095,(.053,.012,.005),'RolePaint',.002,.00075,f)

def gaiter(layer,s,small):
    key=name(s,'Shin')
    x=s*.133
    b=Piece(layer,blend(name(s,'Foot'),key,V((x,-.02,.123)),Z,.073))
    src=[(.082,.057,.073,'Tape'),(.125,.07,.083,'Rubber'),(.145,.073,.079,'Tape'),
       (.154,.072,.081,'Canvas'),(.161,.076,.08,'Cloud'),(.177,.079,.08,'Cloud'),(.188,.072,.071,'Tape'),
       (.202,.081,.077,'Canvas'),(.22,.074,.082,'Cloud'),(.235,.079,.08,'Canvas'),(.249,.083,.081,'Cloud'),
       (.266,.079,.078,'Tape'),(.272,.071,.071,'Tape')]
    if small: src=src[:7]
    def wrinkle(i,t,p,c,rad,n):
        a=i*.76
        pinch=exp(-((c.z-(.158 if small else .229))/.036)**2)
        return p+Z*.0051*sin(a+2*t)+rad*(.039*cos(t*3+1.2*a)+.027*sin(t*6-.87*a)-.104*pinch)
    panel=loft(b,[(V((x,-.008,h)),ru,rv,k if not small else 'Slate') for h,ru,rv,k in src],
                'Tape',n=26,shape=.921,warp=wrinkle)
    for i in (3,-2): seam_loop(b,panel,i,.00183,'Slate')
    for j in (3,16):
        cord(b,[row[j] for row in panel],.0022,'Canvas' if not small else 'Tape')
    b=Piece(layer,key)
    q=V((x,-.011,.158 if small else .229))
    tape(b,q,Z,.084,.023 if small else .034,'Tape')
    tape(b,q,Z,.0847,.007,'RoleCloth' if small else 'Canvas')
    for sign in SIDES:
        p=q+X*sign*.086
        toggle(b,p,side(sign),.042,.03)
    p=q+Y*.083
    b.box(p,(.047,.023,.037),'Rubber',.004,.0018,FRONT)
    b.box(p+Y*.018,(.026,.012,.006),'RolePaint',.002,.0007,FRONT)
    strap=q-Y*.076
    b.pipe([strap-Z*.019,strap-Y*.03+Z*.006,strap-Y*.027+Z*.048,strap+Z*.029],.0058,'Tape',.014)

def build():
    for small,layer in [(False,'Overshoes'),(True,'DeckShoes')]:
        for s in SIDES:
            b=Piece(layer,blend(name(s,'Foot'),name(s,'Toe'),head(s,'Toe'),Y,.04))
            sole(b,s,small)
            upper(b,s,small)
            gaiter(layer,s,small)
        if small:
            for b in pieces[layer]:
                for buf in b.buffers.values():
                    pts=[]
                    for v in buf.points:
                        sx=.133 if v[0]>0 else -.133
                        pts.append(((v[0]-sx)*.879+sx,v[1]*.927,v[2]*.918))
                    buf.points=pts
