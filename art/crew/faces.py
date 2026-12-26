"""Portrait layer. Continuous skin from scalp to mask with real lid openings.

The authoring space here uses millimetres. Rim weights solve for a specified
closure distance at each point. Both eyes retain their own corneal highlights,
gaze pivot and blink weights on the common skinned rig.
"""
from random import Random
from suitkit import *
from portrait_data import CAST, TOP, BOTTOM, HALF, SIDE, TILE, ATLAS, LENS, EYE, opening, brow

def surface():
    skin=bpy.data.images.load(str(MAPS/'portraits.png'))
    pores=bpy.data.images.load(str(MAPS/'portraits_n.png'))
    pores.colorspace_settings.name='Non-Color'
    for pigment,rough in [('Complexion',.633),('Cornea',.197)]:
        m=mat(pigment,'ffffff',0.,rough)
        tree=m.node_tree
        base=tree.nodes.new('ShaderNodeTexImage')
        base.location=(-720,410)
        base.image=skin
        shader=next(n for n in tree.nodes if n.type=='BSDF_PRINCIPLED')
        tree.links.new(base.outputs[0],shader.inputs['Base Color'])
        if pigment=='Complexion':
            tex=tree.nodes.new('ShaderNodeTexImage')
            tex.image=pores
            tex.location=(-720,70)
            normal=tree.nodes.new('ShaderNodeNormalMap')
            normal.inputs['Strength'].default_value=.63
            normal.location=(-381,-22)
            tree.links.new(tex.outputs[0],normal.inputs['Color'])
            tree.links.new(normal.outputs[0],shader.inputs['Normal'])
    mat('TearLine','9b5544',0.,.319)
    mat('Lash','301c1b',0.,.492)
    mat('Catchlight','d1d7d8',.17,.119)
    for key in ('thread_grain','thread_n'):
        images[key]=bpy.data.images.load(str(MAPS/(key+'.png')))
    images['thread_n'].colorspace_settings.name='Non-Color'
    for role,m in CAST.items():
        mat(role+'Base',m['hair_dark'],0.,.642,'thread',.026,normal=.82)
        mat(role+'Strand',m['hair_light'],.019,.524,'thread',.026,normal=.76)
    for key,(m,_) in materials.items(): m.name='LF_Suit_'+key

def gaussian(a,h,s,v): return exp(-((a/s)**2+(h/v)**2))

def eye_y(m,x,z):
    # Off-axis sphere. The outer canthus rolls back slightly around the cheek.
    d=abs(x)-m['centre']
    h=z-m['z']
    return m['depth']-.207*d-.0168*d*d-.0257*h*h

def face_y(m,x,z):
    a=abs(x)
    s=1 if x>=0 else -1
    d=a-m['centre']
    h=z-m['z']
    y=122.*sqrt(max(.025,1-(a/89.2)**2-((z-1692.)/135.)**2))-2.5
    y+=6.1*gaussian(d-8,h+20,23,14)
    y-=4.9*gaussian(d,h-3,22,11)
    y+=4.12*gaussian(d,h-16,21,6.71)
    y-=3.16*gaussian(d-29,h-2,11,16)
    y+=16.8*gaussian(a,h+18,m['nasal'],18.3)
    y+=4.26*gaussian(a,h+2,8.1,17.33)
    y+=1.53*gaussian(a,h-22,13.,16.3)
    y+=.51*sin(.132*x+.087*h)+.11*cos(.164*h-.288*x)
    y-=27.9*easing(z,1732.,1756.)+33.6*easing(z,1661.,1640.)
    # Shape the exposed lids with a rolled lip, crease and orbital shelf.
    u=d/m['aperture']
    low,high=opening(m,s,max(-1.,min(u,1.)))
    dy=max(low-z,0.,z-high)
    influence=easing(abs(u),1.42,.986)
    upper=z>(high+low)/2
    y_lid=eye_y(m,x,z)+.72
    y_lid+=1.13*exp(-((dy-1.52)/1.07)**2)
    if upper:
        y_lid+=1.05*exp(-((dy-2.91)/1.22)**2)
        y_lid-=.49*exp(-((dy-4.64)/.91)**2)
        # Soft tissue over the upper lid rolls in front of the cornea during closure.
        y_lid+=(3.18+.58*easing(m['depth'],112.,113.6))*exp(-((dy-4.91)/2.62)**2)
    t=easing(dy,9.7 if upper else 7.1,.61)*influence
    y+=1.24*gaussian(d,h-12,15.7,4.91)
    return y+(y_lid-y)*t

def face_point(m,x,z,lift=0.):
    return V((x,face_y(m,x,z)+lift,z))*.001

def lid(m):
    def weights(p):
        x,y,z=p*1000
        s=1 if x>0 else -1
        u=(abs(x)-m['centre'])/m['aperture']
        if abs(u)>=1.: return [('Head',1.)]
        low,high=opening(m,s,u)
        if z<high-.23: return [('Head',1.)]
        # Full X rotation of the lid marker displaces the lash line this far.
        drop=sin(.39)*(y-76)+(1.-cos(.39))*(z-1685.)
        amount=clamp((high-low+1.086)/max(.21,drop))
        w=amount*easing(z-high,10.8,.54)*easing(abs(u),1.,.994)
        return [('Head',1.-w),(name(s,'Lid'),w)]
    return weights

def globe(m,s):
    def weights(p):
        d=(p.x*1000.-s*m['centre'])**2+(p.z*1000.-m['z'])**2
        t=easing(d,12.7**2,6.4**2)
        return [('Head',1.-t),(name(s,'Eye'),t)]
    return weights

def face_sheet(role,m,idx):
    b=Piece('Face'+role,lid(m))
    g=b.target()
    a=m['centre']-m['aperture']
    c=m['centre']+m['aperture']
    positive=[a*i/10 for i in range(10)]
    positive.extend(m['centre']+m['aperture']*sin(i*pi/36) for i in range(-18,19))
    positive.extend(c+(86-c)*i/20 for i in range(1,21))
    grid=[-v for v in reversed(positive[1:])]+positive
    top=[0.,.24,.81,1.47,2.21,2.97,3.7,4.34,4.94,5.67,6.81,8.26,10.2,12.4,14.7,17.,19.8,22.2,25.,28.,31.,34.,37.,41.,46.,51.]
    bottom=[0.,.39,.97,1.96,3.09,4.32,5.66,7.21,8.8,10.72,13.3,16.4,20.,24.,28.,32.,36.,41.,46.,51.]
    def uv(p): return (.5+p.x*500/HALF,1-(idx+(TOP-p.z*1000)/(TOP-BOTTOM))*TILE/ATLAS)
    ids=[]
    for x in grid:
        s=1 if x>=0 else -1
        u=(abs(x)-m['centre'])/m['aperture']
        if abs(u)>1.-1.e-5: u=copysign(1.,u)
        lo,hi=opening(m,s,u)
        col=[]
        for z in [lo-d for d in reversed(bottom)]+[hi+d for d in top]:
            p=face_point(m,x,z)
            if col and (g.points[col[-1]]-p).length<.000001: col.append(col[-1])
            else: col.append(g.add([p]))
        ids.append(col)
    for a,c in zip(ids,ids[1:]):
        for j in range(len(a)-1):
            if j==len(bottom)-1: continue
            pts=(a[j],a[j+1],c[j+1],c[j])
            g.face(pts,'Complexion',True,[uv(g.points[k]) for k in pts])

def eyes(role,m,s,idx,rng):
    layer='Face'+role
    b=Piece(layer,globe(m,s))
    g=b.target()
    centre=s*m['centre']
    def p(x,z,dy=0.):
        x=x+centre
        z=z+m['z']
        low,high=opening(m,s,max(-1.,min(1.,(abs(x)-m['centre'])/m['aperture'])))
        margin=max(abs(x-centre)-m['aperture'],low-z,z-high)
        y=min(eye_y(m,x,z)+dy,face_y(m,x,z)-.51)-6.7*easing(margin,.02,2.91)
        return V((x,y,z))*.001
    # A curved sclera extends beyond both corners under the opaque skin.
    nx,ny=28,14
    start=g.add([p(35.5*(j/nx-.5),19.*(i/ny-.5)) for i in range(ny+1) for j in range(nx+1)])
    def uv(pt):
        u=(pt.x*1000-centre+.127*s)/(2*EYE)+.5
        v=.5-(pt.z*1000-m['z']-.419)/(2*EYE)
        return ((idx+u)*LENS/SIDE,1.-(TILE*3+v*LENS)/ATLAS)
    for i in range(ny):
        for j in range(nx):
            a=start+i*(nx+1)+j
            pts=(a,a+nx+1,a+nx+2,a+1)
            g.face(pts,'Cornea',True,[uv(g.points[k]) for k in pts])
    # The two corneal pin-pricks augment real reflections in dim interiors.
    for x,z,r in [(2.46,2.13,.694),(-2.88,1.26,.227)]:
        oval(b,p(x,z,.156),r*.001,r*.00082,.000196,'Catchlight',FRONT,9,5,.771)
    upper=Piece(layer,lid(m))
    lower=Piece(layer,'Head')
    lip=[]
    canal=[]
    for j in range(41):
        u=sin((j/40-.5)*pi)
        x=s*(m['centre']+u*m['aperture'])
        lo,hi=opening(m,s,u)
        lip.append(face_point(m,x,hi+.18,.112))
        canal.append(face_point(m,x,lo-.03,.093))
    cord(upper,lip,.000511,'Lash',6)
    cord(lower,canal,.000243,'TearLine',5)
    # Individual tapered upper lashes cast a soft line on the cornea.
    for j in range(43):
        u=-.786+1.733*(j+rng.random())/44.
        x=s*(m['centre']+u*m['aperture'])
        lo,hi=opening(m,s,u)
        p0=face_point(m,x,hi+.27,.18)
        length=(.58+.52*(u+1.)/2)*rng.uniform(1.2,2.31)
        spread=rng.uniform(-.26,.19)+.43*u
        p1=p0+V((s*spread,.96,.22))*length*.00056
        p2=p1+V((s*spread,.68,.63))*length*.00051
        loft(upper,[(p0,.000108,.0001),(p1,.000073,.000073),(p2,.000019,.00002)],'Lash',4)
    for j in range(24):
        t=.026+.932*(j+rng.random())/24.
        x=s*(m['centre']-19.5+46.*t)
        z=brow(m,t,s)+rng.uniform(-1.8,1.11)*(1.-t*t)
        a=face_point(m,x,z,.084)
        b=face_point(m,x+s*(1.3+1.1*t),z+1.1-2.*t,.197)
        c=face_point(m,x+s*(2.52+1.4*t),z+1.8-3.8*t,.114)
        loft(lower,[(a,.000136,.000125),(b,.000098,.000089),(c,.000025,.000026)],role+'Base',4)

def build():
    surface()
    for idx,(role,m) in enumerate(CAST.items()):
        rng=Random(2306+idx)
        face_sheet(role,m,idx)
        for s in SIDES:
            eyes(role,m,s,idx,rng)
        from hair import style
        style(Piece('Face'+role,'Head'),role,m,rng,face_y)
