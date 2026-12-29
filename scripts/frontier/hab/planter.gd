extends "res://scripts/frontier/hab/milling.gd"
## Two-tier rack and keepsake. Metres in the original kit's shelf frame.
## The fourth colour channel is roughness in the cabin fittings shader.
const FINISH := preload("res://shaders/cabin_fittings.gdshader")
const IVORY := Color("dbd5c5a1")
const BISQUE := Color("af9077af")
const CLAY := Color("97563398")
const PLUG := Color("463329ee")
const RING := 32
const BED := .32

# Radius, height, elevation of the outward normal and finish. The foot
# rests inside the shelf rebate. The lip rolls back over a dark insert.
const PROFILE := [
	[.167,.005,-45.,SEAL], [.176,.013,-12.,INK], [.177,.028,0.,INK],
	[.184,.031,-36.,CLAY], [.189,.042,-12.,BRASS], [.189,.049,30.,CLAY],
	[.184,.052,25.,SEAL], [.191,.061,-30.,BISQUE], [.196,.076,-12.,IVORY],
	[.225,.227,-10.,IVORY], [.227,.242,12.,BISQUE], [.221,.247,28.,INK],
	[.221,.283,0.,SEAL], [.238,.288,-50.,CLAY], [.241,.296,-9.,IVORY],
	[.239,.311,20.,IVORY], [.231,.32,74.,COAT], [.213,.32,90.,IVORY],
	[.207,.315,145.,INK], [.205,.309,155.,SEAL], [.174,.316,89.,PLUG],
	[.077,.319,90.,Color("77533de9")], [.05,.32,90.,PLUG],
]

# Alternating arcs leave breaks between the outer skirt and the crown.
# Azimuth, reach, rise at the tip, arch, half breadth, roll, light tint.
const LEAVES := [
	[7.,.299,.134,.103,.076,-.49,.17],
	[72.,.285,.212,.082,.081,.55,.43],
	[128.,.277,.149,.095,.079,-.41,.21],
	[191.,.295,.175,.084,.072,.22,.35],
	[250.,.279,.214,.097,.079,.62,.12],
	[306.,.292,.115,.099,.069,-.55,.45],
	[36.,.242,.351,.077,.079,-.75,.57],
	[114.,.248,.295,.109,.073,.57,.32],
	[214.,.249,.395,.086,.071,-.39,.48],
	[290.,.219,.344,.079,.072,.85,.29],
	[76.,.124,.538,.044,.059,.42,.71],
	[181.,.105,.574,.031,.062,-.71,.53],
	[324.,.164,.481,.036,.062,-.53,.79],
]
const SECTION := [-1.,-.58,-.11,0.,.11,.58,1.]
const WIDTH := [.085,.41,.81,1.,.94,.71,.375,.015]


func _vessel() -> void:
	for i in PROFILE.size():
		var row:Array = PROFILE[i]
		var tilt := deg_to_rad(row[2])
		var start := _points.size()
		for j in RING:
			var a := TAU*j/RING
			var radial := Vector3(cos(a),0,sin(a))
			_corner(radial*row[0]+Y*row[1],radial*cos(tilt)+Y*sin(tilt),row[3])
			if i>0:
				var k := start+(j+1)%RING
				_face(start+j-RING,start+j,k,k-RING)
		if i==0:_cap(_points.slice(start),-Y,SEAL,false)
		if i==PROFILE.size()-1:_cap(_points.slice(start),Y,PLUG,true)

	# Twelve short retainers bridge the recess, exposing the seal between
	# them. Seat their ends inside the shoulder and beneath the rolled lip.
	for i in 12:
		var a := i*TAU/12.
		var out := Vector3(cos(a),0,sin(a))
		var along := out.cross(Y)
		var p := out*.229+Y*.266
		var v := Y*.024
		var u := along*.038
		var bevel := out*.014
		_quad(p-u-v,p-u+v,p+u+v,p+u-v,FACE)
		var inset := u+along*.009
		_quad(p-u-v,p+u-v,p+inset-v-bevel,p-inset-v-bevel,INK)
		for side:float in SIDES:
			var q := p+u*side
			var edge := p+inset*side-bevel
			_quad(q-v*side,q+v*side,edge+v*side,edge-v*side,STEEL)


func _blade(row:Array,height:float,shade:Color,light:Color) -> void:
	var a := deg_to_rad(row[0])
	var out := Vector3(cos(a),0,sin(a))
	var reach:float = row[1]
	var rise:float = row[2]
	var arch:float = row[3]
	var breadth:float = row[4]
	var roll:float = row[5]
	var blade := shade.lerp(light,row[6])
	var vein := light.lerp(Color("efd485"),.38)
	var crown := Y*BED
	var joint := crown+out*reach*.23+Y*rise*.24*height
	rod(crown+out*.017-Y*.008,joint,.006,Color(shade.darkened(.31),.81),5)

	# A curved spine carries a twisting, folded section. The ribs and the
	# turned edges have actual relief on both faces, even at grazing angles.
	var first := _points.size()
	var cols := SECTION.size()
	for i in WIDTH.size():
		var t := float(i)/(WIDTH.size()-1)
		var p := joint+out*(reach*.77*t)+Y*((rise*.76*t+arch*sin(PI*t))*height)
		var tangent := (out*(reach*.77)+Y*((rise*.76+arch*PI*cos(PI*t))*height)).normalized()
		var side := out.cross(Y).rotated(tangent,roll*(1.4*t-.4))
		var up := side.cross(tangent)
		var width:float = WIDTH[i]*breadth
		for j in cols:
			var x:float = SECTION[j]
			var rib := j==3
			var edge := absf(x)==1.
			var curl := .22*x*x+.07*sin(PI*3.*t+a)*x
			if rib:curl += .061
			elif edge:curl += .068*sin(PI*4.*t+a+2.*x)
			var point := p+width*(x*side+curl*up)
			var tint := blade.lerp(vein,.21 if edge else .0)
			if rib:tint = vein
			var shadow := .29*(1.-t)+(.13 if j==2 or j==4 else .0)
			_corner(point,up,Color(tint.darkened(shadow),.61 if rib else .74))

	# Use the actual bent surface to shade both sides. A separate underside
	# keeps its own midrib colour without alpha, decals or extra draws.
	var count := _points.size()-first
	for i in WIDTH.size():
		for j in cols:
			var k := first+i*cols+j
			var across := _points[k+int(j<cols-1)]-_points[k-int(j>0)]
			var along := _points[k+cols*int(i<WIDTH.size()-1)]-_points[k-cols*int(i>0)]
			var n := across.cross(along).normalized()
			_normals[k] = n
			_corner(_points[k],-n,_pigments[k].lerp(Color(light,.78),.15))
			if i>0 and j>0:
				_face(k-cols-1,k-cols,k,k-1)
				var b := k+count
				_face(b-cols-1,b-1,b,b-cols)


func draw(height:float,shade:Color,light:Color) -> ArrayMesh:
	_vessel()
	for row:Array in LEAVES:_blade(row,height,shade,light)
	var mesh := model()
	var material := ShaderMaterial.new()
	material.shader = FINISH
	mesh.surface_set_material(0,material)
	return mesh
