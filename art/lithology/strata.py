"""Fracture sections in metres, +Z up. Each profile orders its contacts
from deepest to highest. Its third field is the exposed mineral above it."""
from math import cos, sin, tau, pi
from random import Random
from mathutils import Vector, noise as rock_noise
from mathutils.bvhtree import BVHTree
import bpy

# UV.x class numbers are also used by frontier_geo_lithology.gdshader.
MATRIX, FINES, ORE, LENS, FROST, QUARTZ, METAL, GLASS, RIND, FUSION = range(10)
# Neutral vein colour is multiplied by the regional survey tint in the game.
PIGMENT = [(.112,.11,.113),(.214,.206,.191),(.95,.94,.94),
           (.106,.329,.521),(.443,.638,.76),(.034,.429,.573),
           (.93,.352,.058),(.475,.485,.462),(.054,.05,.052),(.092,.085,.078)]


class Stratum:
    def __init__(self, name, low):
        self.name = name
        self.low = low
        self.points = []
        self.faces = []
        self.coats = []
        self.shells = []

    def face(self, ids, coat, gain):
        self.faces.append(tuple(ids))
        self.coats.append((coat,gain))

    def block(self, seed, center, size, profile, sides=9, yaw=0., dip=(0.,0.),
              shear=(0.,0.), fracture=.16, offset=0.):
        """Sheared, sloping sections of a broken lens. Correlated splits
        across the rings keep the pieces attached at every material boundary."""
        noise = Random(seed)
        n = sides if not self.low or sides < 9 else max(9, (sides*2)//3)
        rx,ry,h = size
        grid = []
        for i in range(n):
            t = tau/n*(i+noise.uniform(-.18,.18))
            r = 1+noise.uniform(-1.,1.)*fracture
            if sides>11 and min(i%n,n-i)<1:r *= .79
            grid.append((r*cos(t),r*sin(t),noise.uniform(-.41,.41)*fracture))
        start = len(self.faces)
        origin = len(self.points)
        for k,(z,r,m) in enumerate(profile):
            for x,y,dz in grid:
                gain = r*(1.+fracture*noise.uniform(-.2,.2))
                u,v = x*gain*rx + z*shear[0], y*gain*ry + z*shear[1]
                altitude = h*(z+dz*(1.+.49*z)+fracture*.05*noise.uniform(-1.,1.))
                p = Vector((u*cos(yaw)-v*sin(yaw),u*sin(yaw)+v*cos(yaw),
                            altitude+u*dip[0]+v*dip[1]))
                self.points.append(Vector(center)+p)
            if k:
                for i in range(n):
                    a,b = origin+(k-1)*n+i,origin+(k-1)*n+(i+1)%n
                    self.face([a,b,b+n,a+n],profile[k-1][2],noise.uniform(.77,1.13))
        self.face(range(origin+n-1,origin-1,-1),MATRIX,.55)
        end = origin+(len(profile)-1)*n
        tip = len(self.points)
        crown=sum(self.points[-n:],Vector((0,0,0)))/n
        crown.z+=h*offset
        self.points.append(crown)
        for i in range(n):
            self.face([end+i,end+(i+1)%n,tip],profile[-1][2],noise.uniform(.83,1.24))

        if min(rx,ry)>.16 and self.name!='Spall':
            self._fracture(start,origin,max(rx,ry))
        # Each natural component must cross the ground plane or intersect
        # a previously rooted component. Seat high inclusions into the host.
        hull = None
        for step in range(32):
            piece = self.points[origin:]
            hull = BVHTree.FromPolygons(self.points,self.faces[start:])
            if min(v.z for v in piece)<0. or any(hull.overlap(parent) for parent in self.shells):break
            for v in piece:
                v.x*=.974
                v.y*=.974
                v.z-=.019
        else:raise ValueError(f"Unrooted fragment in {self.name}")
        self.shells.append(hull)

    def _fracture(self, start, origin, size):
        # Add break points to the larger clasts. Neighbouring beds share
        # vertices so that the strain field cannot open holes in a contact.
        cuts = {}
        def midpoint(a,b):
            edge = (min(a,b),max(a,b))
            if edge not in cuts:
                cuts[edge]=len(self.points)
                self.points.append((self.points[a]+self.points[b])*.5)
            return cuts[edge]
        if not self.low or size>.48:
            faces=self.faces[start:]
            coats=self.coats[start:]
            del self.faces[start:]
            del self.coats[start:]
            for ids,coat in zip(faces,coats):
                ring=[midpoint(ids[i-1],k) for i,k in enumerate(ids)]
                pivot=len(self.points)
                self.points.append(sum((self.points[k] for k in ids),Vector())/len(ids))
                for i,k in enumerate(ids):
                    self.face([ring[i],k,ring[(i+1)%len(ids)],pivot],*coat)
        for i in range(origin,len(self.points)):
            p=self.points[i]
            d=rock_noise.noise_vector(p*3.7)*.054 + rock_noise.noise_vector(p*9.6)*.023
            d+=rock_noise.noise_vector(p*26.4)*.010
            d.z*=1.31
            self.points[i]=p+d*min(1.,size*2.25)

    def talus(self, seed, spread, coat, count, gain=1.):
        """Partly buried spalls along the foot of the main exposure."""
        rng = Random(seed)
        for i in range(count//2 if self.low else count):
            t = i*2.39996+rng.random()*.47
            radius = rng.uniform(.53,1.)
            width = gain*rng.uniform(.04,.18)
            mineral = coat if i%4==1 else (MATRIX if i%3 else FINES)
            self.block(seed+37*i,(cos(t)*spread[0]*radius,sin(t)*spread[1]*radius,-.008),
                       (width,width*rng.uniform(.48,1.),width*rng.uniform(.41,1.12)),
                       [(-.67,.97,MATRIX),(.16,1.,mineral),(.77,.48,mineral)],
                       5,t+.2,(.12,-.16),fracture=.27,offset=.14)

    def finish(self, surface):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.points,[],self.faces)
        mesh.update()
        for p in mesh.polygons:
            p.use_smooth=self.coats[p.index][0] not in (QUARTZ,METAL)
        mesh.set_sharp_from_angle(angle=.91)
        tree = BVHTree.FromPolygons(self.points,self.faces)
        occlusion = []
        for v in mesh.vertices:
            n = v.normal
            u = n.cross(Vector((0,0,1)) if abs(n.z)<.94 else Vector((0,1,0))).normalized()
            w = n.cross(u)
            cavity = 1.
            for tangent in (u,-u,w,-w):
                hit = tree.ray_cast(v.co+n*.002,n*.62+tangent*.77,.197)[3]
                if hit is not None:cavity-=.171*(1.-hit/.197)
            occlusion.append(cavity)
        # Store the share of neighbouring mineral faces per corner. A
        # contact shared with dark host rock can then erode along a fissure.
        mix=[0.]*len(mesh.vertices)
        mass=[0]*len(mesh.vertices)
        for (phase,light),poly in zip(self.coats,mesh.polygons):
            for k in poly.vertices:
                mass[k]+=1
                if phase in (ORE,LENS,FROST,GLASS):mix[k]+=1.
        values, params = [], []
        for (phase,light),poly in zip(self.coats,mesh.polygons):
            for k in poly.vertices:
                p = self.points[k]
                params.extend((phase*.1+(p.x+.31*p.y)*.007,.5-.45*mix[k]/mass[k]+.002*(p.z+p.y)))
                shade = light*occlusion[k]
                values.extend([min(.997,shade*c) for c in PIGMENT[phase]]+[1.])
        mesh.uv_layers.new(name="Contact").data.foreach_set("uv",params)
        paint = mesh.color_attributes.new("Mineral","BYTE_COLOR","CORNER")
        mesh.color_attributes.active_color = paint
        paint.data.foreach_set("color",values)
        mesh.materials.append(surface)
        mesh.update()
        obj = bpy.data.objects.new(self.name,mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj


def lens(low,steep):
    """Frost over an exposed ice lens. The narrow dark beds represent
    intermittent burial in ejecta. The scalloped cap is the youngest crust."""
    a = Stratum('Scarp' if steep else 'Shelf',low)
    profile = [(-.6,.93,MATRIX),(-.05,1.02,MATRIX),(.17,.94,FROST),
               (.23,.91,LENS),(.39,.879,FROST),(.44,.858,RIND),(.52,.872,LENS),
               (.78,.81,FROST),(.84,.84,MATRIX),(.924,.79,FINES),(1.,.58,FINES)]
    if low:profile = [profile[k] for k in (0,2,3,5,6,7,8,10)]
    if steep:
        a.block(311,(-.073,.06,0.),(.66,.477,.562),profile,19,.22,
                (-.35,.135),(-.112,.091),.255,.064)
        a.block(852,(.378,-.081,0.),(.313,.295,.314),profile,11,.73,(-.37,.12))
    else:
        a.block(3114,(.033,0.,0.),(.847,.461,.381),profile,22,.073,
                (.153,-.198),(.18,.055),.241,.074)
        a.block(8811,(-.437,.191,0.),(.576,.28,.177),profile,10,-.378,(.15,.27))
    # Several exposed blocks break the parallel upper edge.
    chips = [(-.49,.66,MATRIX),(.13,1.,LENS),(.53,.94,FROST),(.97,.73,FROST)]
    for i in range(3 if low else 8):
        angle = i*2.426
        a.block(531+i,(.52*cos(angle),.38*sin(angle),.035),
                (.221,.148,.19*(1.+.55*cos(i*1.9))),chips,7,angle+.37,
                (sin(i)*.5,-.09),fracture=.21,offset=.01)
    a.talus(68,(.956,.605),FROST,18)
    return a


def resonance(low):
    """Split basalt socket with twinned prismatic growths and broken tips."""
    a = Stratum('Resonance',low)
    a.block(121,(0.,0.,0.),(.512,.462,.313),
            [(-.81,.88,MATRIX),(.25,1.,MATRIX),(.58,.873,MATRIX),
             (.74,.812,MATRIX),(.915,.543,RIND)],17,dip=(.18,-.18),fracture=.31,offset=-.19)
    for k in range(7):
        t=k*2.4
        s=.14+.067*cos(t*4)
        a.block(437+k,(.373*cos(t),.349*sin(t),.032),(s*1.12,s,.213+.067*sin(t*2.)),
                [(-.92,.97,MATRIX),(.114,1.,MATRIX),(.7,.89,MATRIX),(.94,.61,RIND)],
                7,t,(.15,.27),(.055,-.035),.226,.062)
    main = [(0.,0.,.169,1.137,-.147,.018),(.171,.063,.144,.867,.241,.063),
            (-.18,-.11,.121,.746,-.172,.031),(-.155,.179,.082,.664,-.016,.211),
            (.12,-.211,.127,.646,.067,-.213),(.39,-.021,.068,.556,.121,-.03)]
    rng = Random(677)
    for j in range(6 if low else 17):
        t = j*2.397
        main.append((.266*cos(t),.24*sin(t),rng.uniform(.041,.079),rng.uniform(.35,.56),
                     .148*cos(t),.16*sin(t)))
    for j,(x,y,r,h,dx,dy) in enumerate(main):
        # Flat cleavage at the crown alternates with irregular terminations.
        profile = [(-.08,.83,RIND),(.241,1.03,QUARTZ),(.722,.933,QUARTZ),
                   (.796,.969,QUARTZ),(.821,.952,QUARTZ),(.887,.89,FROST),
                   (1.,.72 if j%3==0 else .36,QUARTZ)]
        if low or j>=6:profile = [profile[k] for k in (0,1,5,6)]
        yaw=j*2.68
        fan=(dx*cos(yaw)+dy*sin(yaw),-dx*sin(yaw)+dy*cos(yaw))
        a.block(920+j,(x,y,.086),(r,r*.87,h),profile,6,yaw,
                (.29*cos(tau*j/7),.24*sin(j)),fan,.064,offset=.024 if j%3==0 else .071)
    a.talus(74,(.722,.621),QUARTZ,25,.88)
    return a


def xenolith(low):
    """Heavy refractory intergrowth, with a crust split by welded nodules."""
    a = Stratum('Inclusion',low)
    strata = [(-.42,.84,MATRIX),(.14,1.,FUSION),(.36,.959,FUSION),(.417,.941,FUSION),
              (.59,.942,FUSION),(.748,.741,FUSION),(.797,.708,FUSION),(.926,.519,FUSION)]
    a.block(881,(0.,0.,0.),(.523,.516,.863),strata,19,.08,(-.26,-.16),(-.084,.087),.284,.082)
    rng = Random(682)
    for j in range(17 if low else 39):
        t = 2.399963*j
        h = (.27+.093*cos(t*3.) if j%2 else .591)+rng.uniform(-.11,.16)
        length = .953-h*.63
        width = rng.uniform(.075,.161) if j<17 else rng.uniform(.043,.094)
        center = (.52*length*cos(t)-.097*h,.46*length*sin(t)+.143*h,h)
        profile = [(-.516,.62,RIND),(.154,1.,METAL),(.64,.832,METAL),(.887,.681,METAL)]
        a.block(935+j,center,(width,width*.773,width*1.49),profile,7,t,
                (rng.uniform(-.4,.59),-.28),fracture=.223,offset=.106)
    a.talus(83,(.74,.714),METAL,23,1.03)
    return a


def joint(low,silica):
    """Dark jointed basalt split by an intrusive sheet. The glass variant
    carries shorter parallel impact flakes embedded in welded crust."""
    a = Stratum('Vitreous' if silica else 'Strike',low)
    phase = GLASS if silica else ORE
    profile = [(-.5,.964,MATRIX),(.17,1.,MATRIX),(.29,.963,phase),(.49,.988,phase),
               (.585,.942,phase),(.851,.89,phase),(.939,.774,phase),(1.,.591,MATRIX)]
    if low:profile = [profile[k] for k in (0,2,3,4,6,7)]
    rng = Random(562)
    for i,(x,y,s) in enumerate([(0.,.03,1.),(-.37,.046,.71),(.34,.079,.66),(.14,-.26,.48),
                                (-.248,-.215,.393),(-.098,.369,.514)]):
        w = (.191 if silica else .324)*s**.46
        incline = (.426,-.361) if silica else (-.347,.239)
        height = s*rng.uniform(.66,.871) if silica else s*rng.uniform(.521,.736)
        a.block(67+i,(x,y,.014),(w,.354*s**.55,height),profile,10,
                rng.uniform(-.31,.31),incline,(.224*height,-.16*height),.268,.083)
    a.talus(643,(.676,.563),phase,17)
    return a


def suite(low):
    spall=Stratum('Spall',low)
    spall.block(87,(0.,0.,0.),(.51,.36,.49),[(-.54,.78,RIND),(.12,.96,ORE),
                (.53,.93,MATRIX),(.824,.75,ORE)],6 if low else 8,.16,(-.18,.23),
                (.016,-.084),.29,.094)
    return [lens(low,False),lens(low,True),resonance(low),xenolith(low),
            joint(low,True),joint(low,False),spall]
