extends "res://scripts/frontier/orbit/structure_drawing.gd"
## A 96-flat barrel. The frame is local to the moving wheel, with +Z
## along the axle. Yard time never changes the shape of a collision hull.
const FLOOR := 40.
const HEIGHT := 5.2
const INSIDE := 3.1
const PITCH := TAU/96.
const QUARTER := PI*.5
const NAMES := ["GARDEN","COMMONS","OBSERVATORY","WORKSHOP"]
const LETTERS := ["A","B","C","D"]
const DYE := [JADE,ORANGE,INDIGO,HONEY]
const HUB := 3.16
const LANDING := 34.8


static func pose(i: int, z := 0., height := 0.) -> Transform3D:
	var radial := Basis(Z,(i+.5)*PITCH)
	return Transform3D(Basis(radial.y,-radial.x,Z),radial.x*(FLOOR-height)+Z*z)


func steelwork() -> void:
	_axle()
	_spokes()
	_cylinder()
	_rim_glass()
	_mullions()
	_markers()


func _axle() -> void:
	# A round throat always clears the fixed spine's rectangular opening.
	# Four square radial ports interrupt the casing, one per spoke.
	for index in 4:
		frame = Transform3D(Basis(Z,(index-1)*QUARTER),Vector3.ZERO)
		for s: float in SIDES:
			casing(Vector3(s*2.44,3.32,0),Vector3(2.08,.32,3.),GRAPHITE)
			casing(Vector3(0,3.32,s*3.087),Vector3(6.96,.32,3.174),MICA)
			lid(Vector3(0,3.084,s*2.481),Vector3(3.316,.873,.192),.166,INK,DOWN)
			block(Vector3(0,2.978,s*2.087),Vector3(2.277,.042,.049),DYE[index])
			handle(Vector3(s*1.729,3.121,0),1.93,.213,ORANGE,DOWN*Basis(Z,QUARTER))
			for t: float in SIDES:
				var line := Vector3(s*2.623,3.064,t*2.463)
				sleeve(line,Z,3.793,.109,STEEL if t>0. else COPPER)
				for k: float in SIDES:
					sleeve(line+Z*k*1.266,Z,.113,.139,SEAL)
				var tank := Vector3(s*2.251,3.596,t*3.094)
				sleeve(tank,Z,2.368,.389,STEEL,12)
				sleeve(tank,Z,1.992,.413,COAT,12)
				sleeve(tank+Z*t*.518,Z,.309,.421,DYE[index],12)
				pillar(tank,Z,2.391,.398)
			var label: String = LETTERS[index]+"   /   "+NAMES[index]
			print_face(Vector3(0.,2.975,s*2.497),label,.271,2.773,Assembly.PAPER,DOWN)
	release("RotaryHub")
	for b: Basis in [Basis.IDENTITY,AFT]:
		frame = Transform3D(b,Vector3.ZERO)
		var ring := PackedVector3Array()
		var rim := PackedVector3Array()
		var lip := PackedVector3Array()
		for i in 32:
			var axis := Basis(Z,i*TAU/32.).x
			var reach := 3.482/maxf(absf(axis.x),absf(axis.y))
			ring.append(axis*2.12+Z*4.674)
			rim.append(axis*reach+Z*4.674)
			lip.append(axis*reach+Z*4.966)
		for i in 32:
			var j := (i+1)%32
			prism(PackedVector3Array([ring[i],rim[i],rim[j],ring[j]]),Z*.292)
			var rot := Basis(Z,(i+.5)*TAU/32.)
			guard(rot.x*2.249+Z*5.482,Vector3(.272,.486,1.036),rot)
		# Finish the closing collision wedge before lifting the near edge.
		for i in 32:ring[i] += Z*.292
		band(ring,lip,FACE)
		band(lip,rim,GRAPHITE)
		for i in 32:ring[i] -= Z*.292
		band(rim,ring,INK)
		hoop(Z*5.329,2.12,2.381,1.324,SEAL,Basis.IDENTITY,48)
		hoop(Z*5.653,2.368,2.621,.314,COPPER,Basis.IDENTITY,48)
		hoop(Z*5.169,2.371,3.051,.346,STEEL,Basis.IDENTITY,48)
		hoop(Z*5.191,2.998,3.193,.216,CARBON,Basis.IDENTITY,48)
		hoop(Z*4.663,2.174,2.321,.091,LENS,Basis.IDENTITY,48)
		for k in 16:
			var bearing := Basis(Z,k*TAU/16.)
			var p := bearing.y*2.937+Z*5.338
			lid(p,Vector3(.651,.537,.219),.083,COAT,bearing)
			block(p+Z*.124,Vector3(.381,.116,.029),ORANGE,bearing)
			var grip := bearing.y*2.584+Z*4.571
			if k%2 == 0:
				handle(grip,.791,.107,COPPER,bearing*AFT)
			else:
				lid(grip,Vector3(.639,.42,.183),.064,FACE,bearing*AFT)
				sleeve(grip-Z*.12,Z,.166,.139,STEEL,12)
	release("RotaryBearings")
	unit.lamp(Z*.218)


func _spokes() -> void:
	# A 2.80 by 3.00 m free shaft. Rails, access panels and lamps
	# are recessed beyond the flight envelope on all four sides.
	var frames := []
	var panels := []
	var y := (HUB+34.929)*.5
	var run := 34.929-HUB
	for i in 4:
		frame = Transform3D(Basis(Z,(i-1)*QUARTER),Vector3.ZERO)
		frames.append(frame)
		for s: float in SIDES:
			guard(Vector3(s*1.556,y,0),Vector3(.312,run,3.033))
			guard(Vector3(0,y,s*1.649),Vector3(3.411,run,.298))
		for k in 10:
			panels.append(frame*Transform3D(Basis.IDENTITY,Y*(4.846+k*3.137)))
		# Each diagonal truss has two force paths into the rim.
		for s: float in SIDES:
			for t: float in SIDES:
				var heel := Vector3(s*1.632,8.732,t*1.692)
				var foot := Vector3(s*8.473,33.511,t*2.237)
				var strut := Vector3(s*1.608,28.433,t*1.69)
				rod(heel,foot,.148,STEEL)
				rod(strut,foot,.119,GRAPHITE)
				rod(heel,heel.lerp(foot,.117),.192,COPPER)
				rod(foot,foot.lerp(heel,.111),.201,DYE[i])
				if unit.body:
					Solid.strut(unit.body,frame*heel,frame*foot,.147)
					Solid.strut(unit.body,frame*strut,frame*foot,.118)
				for k in 4:
					var joint := heel.lerp(foot,k*.201+.18)
					var root := Vector3(s*1.611,joint.y-2.067,t*1.699)
					rod(joint,root,.063,FACE)
					rod(joint,root+Y*4.084,.068,STEEL)
		for k in 3:
			var here := Vector3(0.,9.+k*9.58,1.506)
			print_face(here,LETTERS[i]+"  /  "+str(3-k),.212,.974,Assembly.PAPER,AFT)
	release("RimStays")
	for s: float in SIDES:
		block(Vector3(s*1.601,y,0),Vector3(.217,run,3.126),SEAL)
		block(Vector3(0,y,s*1.69),Vector3(3.424,run,.241),INK)
		for t: float in SIDES:
			sleeve(Vector3(s*1.696,y,t*1.737),Y,run-.18,.112,SILVER)
			sleeve(Vector3(s*1.472,y,t*1.327),Y,run-.084,.061,COPPER)
	release("PressureShafts",frames)
	for s: float in SIDES:
		var side := X*1.48*s
		var p := Z*1.561*s
		block(side,Vector3(.092,3.027,2.471),FACE)
		block(side+X*.243*s,Vector3(.117,2.964,3.137),MICA)
		block(p,Vector3(2.874,3.027,.092),GRAPHITE)
		block(p+Z*.271*s,Vector3(3.118,2.994,.125),COAT)
		for t: float in SIDES:
			block(side+Z*t*.963-X*s*.054,Vector3(.028,2.671,.096),LENS)
			block(p+X*t*1.071-Z*s*.043,Vector3(.057,2.669,.029),ORANGE)
			block(p+X*t*.817+Z*s*.337,Vector3(1.136,2.371,.046),FACE)
		block(side+X*s*.336,Vector3(.064,.279,3.306),COPPER)
		block(p+Z*s*.421,Vector3(3.914,.279,.053),GRAPHITE)
	release("SpokeLinings",panels)


# Every radial strip uses the same endpoint formula, so neighbouring
# sections meet even where the window material or the finish changes.
func _skin(a: Vector2, b: Vector2, normal: Vector3, hue: Color,
		left := 0., right := 0.) -> void:
	var wa := (FLOOR-a.x)*tan(PITCH*.5)
	var wb := (FLOOR-b.x)*tan(PITCH*.5)
	var p := Vector3(-wa+left,a.x,a.y)
	var q := Vector3(wa-right,a.x,a.y)
	var r := Vector3(wb-right,b.x,b.y)
	var s := Vector3(-wb+left,b.x,b.y)
	if (q-p).cross(s-p).dot(normal)>0.:_quad(p,q,r,s,hue)
	else:_quad(q,p,s,r,hue)


func _floor(view: bool) -> void:
	if view:
		for s: float in SIDES:
			_skin(Vector2(0,s*1.21),Vector2(0,s*3.1),Y,GRAPHITE)
			_skin(Vector2(-.36,s*1.21),Vector2(-.36,s*3.41),-Y,SEAL)
			_skin(Vector2(0,s*1.21),Vector2(-.36,s*1.21),-Z*s,STEEL)
			block(Vector3(0,-.037,s*1.251),Vector3(2.614,.108,.103),COPPER)
		block(Vector3(0,-.19,0),Vector3(.072,.352,2.517),STEEL)
	else:
		_skin(Vector2(0,-3.1),Vector2(0,3.1),Y,INK)
		_skin(Vector2(-.36,-3.41),Vector2(-.36,3.41),-Y,MICA)
		for s: float in SIDES:
			block(Vector3(0,0,s*.616),Vector3(2.547,.014,1.19),GRAPHITE)
			block(Vector3(0,.008,s*1.131),Vector3(2.437,.014,.033),STEEL)
	for s: float in SIDES:
		block(Vector3(0,.013,s*1.354),Vector3(2.548,.026,.039),TAPE)
		block(Vector3(0,.013,s*1.431),Vector3(1.873,.025,.021),SATIN)
		block(Vector3(0,-.399,s*2.99),Vector3(2.638,.14,.158),STEEL)
	block(Vector3(-1.262,-.166,0),Vector3(.094,.351,2.433),SEAL)


func _ceiling(k: int) -> void:
	var a := HEIGHT
	var b := HEIGHT+.36
	var left := 1.411 if k == 0 else 0.
	var right := 1.411 if k == 23 else 0.
	_skin(Vector2(a,-1.516),Vector2(a,1.516),-Y,COAT,left,right)
	_skin(Vector2(b,-1.516),Vector2(b,1.516),Y,INK,left,right)
	if left>0. or right>0.:
		# The two cuts straddle the boundary at each true spoke axis.
		var x := .697 if left>0. else -.697
		block(Vector3(x,5.166,0.),Vector3(.796,.103,2.988),FACE)
	else:
		block(Vector3(0,5.169,0.),Vector3(2.191,.093,1.96),FACE)
	for s: float in SIDES:
		_skin(Vector2(a,1.516*s),Vector2(a,3.1*s),-Y,INK)
		_skin(Vector2(b,1.516*s),Vector2(b,3.41*s),Y,MICA)
		block(Vector3(0,5.103,s*1.996),Vector3(2.176,.184,.474),STEEL)
		block(Vector3(0,4.994,s*1.996),Vector3(1.987,.058,.216),LENS)
		block(Vector3(0,5.577,s*2.657),Vector3(2.258,.186,.217),COPPER)


func _sidewall(s: float, solid: bool) -> void:
	var lip := 3.311
	if solid:
		_skin(Vector2(0,s*INSIDE),Vector2(HEIGHT,s*INSIDE),-Z*s,FACE)
		_skin(Vector2(-.36,s*3.41),Vector2(HEIGHT+.36,s*3.41),Z*s,MICA)
	else:
		for h: float in [.684,3.546]:
			var top := h>2.
			_skin(Vector2(HEIGHT if top else 0.,s*INSIDE),Vector2(h,s*INSIDE),-Z*s,COAT)
			_skin(Vector2(5.56 if top else -.36,s*3.41),Vector2(h,s*3.41),Z*s,FACE)
			_skin(Vector2(h,s*INSIDE),Vector2(h,s*3.41),-Y if top else Y,STEEL)
			block(Vector3(0,h,s*3.107),Vector3(2.4,.092,.217),SEAL)
	var dt := Vector3(-tan(PITCH*.5)*1.431,1.431,0.)
	var centre := Vector3(38.*tan(PITCH*.5),2.115,s*3.275)
	tie(centre-dt,centre+dt,.14,.437,STEEL)
	block(Vector3(0,4.163,s*lip),Vector3(2.29,.687,.391),GRAPHITE)
	block(Vector3(0,4.183,s*3.522),Vector3(2.19,.231,.045),COAT)
	block(Vector3(0,.351,s*3.431),Vector3(2.541,.242,.099),SEAL)
	block(Vector3(0,.348,s*3.476),Vector3(1.584,.097,.059),COPPER)
	block(Vector3(0,.37,s*3.061),Vector3(2.533,.267,.16),GRAPHITE)
	block(Vector3(0,.373,s*2.961),Vector3(.421,.044,.056),LENS)


func _cylinder() -> void:
	var copies := []
	for i in 4:copies.append(Transform3D(Basis(Z,i*QUARTER),Vector3.ZERO))
	for k in 24:
		frame = pose(k)
		_floor(k in [7,8,9,10,12,13])
		_ceiling(k)
		for s: float in SIDES:_sidewall(s,_opaque(k,s))
	release("WheelPressureShell",copies)
	for i in 96:
		frame = pose(i)
		guard(Vector3(0,-.18,0),Vector3(2.657,.36,6.823))
		for s: float in SIDES:
			guard(Vector3(0,2.6,s*3.255),Vector3(2.647,5.22,.31))
		if i%24 in [0,23]:
			var x := .714 if i%24 == 0 else -.714
			guard(Vector3(x,5.38,0),Vector3(.856,.36,3.026))
			for s: float in SIDES:
				guard(Vector3(0,5.38,s*2.455),Vector3(2.29,.36,1.91))
		else:
			guard(Vector3(0,5.38,0),Vector3(2.29,.36,6.81))
	frame = Transform3D.IDENTITY


func _opaque(k: int, s: float) -> bool:
	return k in [0,3,11,15,19,20,23] or (s<0. and k in [2,4,6,16,18])


func _rim_glass() -> void:
	# One tint on all panes, with separate floor and flank batches.
	# Small opaque mullions and the pressure blanks remain on-circuit.
	var pane_mat := StandardMaterial3D.new()
	pane_mat.albedo_color = Color(.31,.68,.791,.069)
	pane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane_mat.roughness = .17
	pane_mat.metallic = .094
	pane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pane_mat.rim_enabled = true
	pane_mat.rim = .29
	for signum: float in [-1.,0.,1.]:
		for i in 96:
			frame = pose(i)
			if signum == 0.:
				if i%24 in [7,8,9,10,12,13]:
					_skin(Vector2(-.121,-1.222),Vector2(-.121,1.222),Y,FACE)
			elif not _opaque(i%24,signum):
				_skin(Vector2(.68,signum*3.211),Vector2(3.55,signum*3.211),Z*signum,FACE)
		release("Laminate"+str(int(signum)+1),[],0.,false,pane_mat)


func _mullions() -> void:
	var copies := []
	for i in 24:copies.append(pose(4*i))
	# Full-depth structural ribs every fourth flat. Cross-bay lighting and
	# signs are high enough to carry a standing worker and a suited visitor.
	for s: float in SIDES:
		block(Vector3(1.208,2.605,s*3.375),Vector3(.218,5.991,.47),SEAL)
		block(Vector3(1.222,2.595,s*3.631),Vector3(.19,5.899,.117),SILVER)
		block(Vector3(1.221,2.591,s*3.706),Vector3(.14,5.371,.062),COPPER)
		for t: float in SIDES:
			var anchor := Vector3(1.218,2.625+t*2.445,s*3.687)
			lid(anchor,Vector3(.487,.591,.229),.061,MICA)
			sleeve(anchor+Z*s*.132,Z,.093,.142,STEEL,8)
		block(Vector3(1.21,2.631,s*3.021),Vector3(.174,5.014,.251),STEEL)
		block(Vector3(1.206,2.964,s*2.879),Vector3(.074,1.223,.059),LENS)
	block(Vector3(1.271,-.431,0.),Vector3(.267,.179,6.789),GRAPHITE)
	release("CinchBands",copies)


func _markers() -> void:
	for i in 4:
		var label: String = LETTERS[i]+"   /   "+NAMES[i]
		for k in [0,12,23]:
			frame = pose(i*24+k)
			for s: float in SIDES:
				var b := RIGHT if s>0. else LEFT
				var h := 4.21
				if k == 12:
					lid(Vector3(0,h,s*2.997),Vector3(2.074,.694,.198),.108,INK,AFT if s>0. else Basis.IDENTITY)
					continue
				# Side signs leave the vertical spoke open even above the deck.
				var sign_pose := Vector3(0.,h,s*2.426)
				lid(sign_pose,Vector3(.993,.913,.198),.091,INK,b)
				block(sign_pose-Y*.318,Vector3(.222,.101,.961),DYE[i])
				print_face(sign_pose+X*s*.119,LETTERS[i],.613,.651,Assembly.PAPER,b,true)
			for s: float in SIDES:
				var face := AFT if s>0. else Basis.IDENTITY
				var z := 2.859 if k==12 else 3.001
				block(Vector3(0,4.211,s*z),Vector3(2.079,.566,.095),DYE[i])
				print_face(Vector3(0,4.215,s*(z-.059)),label,.181,1.882,Assembly.PAPER,face)
		for k in [0,3,6,9,12,15,18,21]:
			unit.lamp(pose(24*i+k,0.,3.43).origin)
	release("SectorIdentity",[],0.,false)


func gasket() -> void:
	# This part stays on the stationary pressure lock. Project each
	# rectangular edge into the bearing circle, preserving all four
	# corners of the fixed aisle during a full revolution.
	var mouth := PackedVector3Array()
	var edge := PackedVector3Array()
	var back := PackedVector3Array()
	var rim := PackedVector3Array()
	var corners := [Vector3(-1.4,-1.5,0),Vector3(1.4,-1.5,0),
		Vector3(1.4,1.5,0),Vector3(-1.4,1.5,0)]
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i+1)%4]
		for j in 8:
			var p := a.lerp(b,j/8.)
			var q := p.normalized()*2.367
			mouth.append(p)
			edge.append(q)
			back.append(p-Z*.098)
			rim.append(q-Z*.098)
	for i in 32:
		var j := (i+1)%32
		prism(PackedVector3Array([back[i],rim[i],rim[j],back[j]]),Z*.098)
	band(mouth,edge,SILVER)
	band(edge,rim,GRAPHITE)
	band(rim,back,COAT)
	band(back,mouth,SEAL)
	hoop(-Z*.06,2.326,2.47,.069,COPPER,Basis.IDENTITY,48)
	release("FixedRace")
