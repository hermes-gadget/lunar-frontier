extends RefCounted
## Traverse pressure gear. All measurements are in the shared bind frame.
## One extra near surface, no duplicate animation or new tracking nodes.
const Tool:=preload("res://scripts/vehicles/kestrel_service.gd")
const U:=Vector3.UP
const X:=Vector3.RIGHT
const F:=Vector3.FORWARD
const B:=Vector3.BACK
static var _kit:WeakRef
static var _skin:WeakRef

static func install(source:MeshInstance3D)->MeshInstance3D:
	var rig:=source.get_node(source.skeleton) as Skeleton3D
	var detail:=MeshInstance3D.new()
	detail.name="FieldService"
	detail.skin=source.skin
	detail.skeleton=NodePath("../"+String(source.skeleton))
	detail.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	detail.visibility_range_end=18.
	detail.visibility_range_end_margin=1.
	detail.extra_cull_margin=.65
	if _kit and _skin.get_ref()==source.skin:detail.mesh=_kit.get_ref() as Mesh
	if not detail.mesh:
		var slot:Dictionary[String,int]={}
		for i in source.skin.get_bind_count():
			var key:=source.skin.get_bind_name(i)
			if key==&"":key=rig.get_bone_name(source.skin.get_bind_bone(i))
			slot[String(key)]=i
		var draw:=Tool.Drawing.new()
		draw.bind=slot.Head
		_crown(draw)
		draw.bind=slot.Chest
		_canister(draw)
		for sign_:float in [-1.,1.]:
			var side:="Left" if sign_<0. else "Right"
			draw.bind=slot[side+"Kneecap"]
			_joint(draw,sign_)
		detail.mesh=draw.mesh()
		_kit=weakref(detail.mesh)
		_skin=weakref(source.skin)
	source.add_child(detail)
	return detail

static func _crown(d:Tool.Drawing)->void:
	# A projecting sun hood with a shadowed underside. Sweep a shallow
	# arch between the lamp housings. The existing crest remains visible.
	for s:float in [-1.,1.]:
		var race:=PackedVector3Array()
		var edge:=PackedVector3Array()
		for k in 11:
			var t:=k/10.
			var p:=Vector3(s*(.043+.107*t),1.812-.042*t*t,-.183+.073*t*t)
			race.append(p)
			edge.append(p+U*.009+F*.001)
		d.hose(race,.009,Tool.GRAPHITE,8)
		d.hose(edge,.0055,Tool.ALLOY,7)
		for j in [2,6,9]:
			var pin:=race[j]
			d.rod(pin,pin+F*.011,.0038,Tool.NICKEL,8)
		# The earpiece is independently latched to a ribbed chin yoke.
		var cheek:=PackedVector3Array([
			Vector3(.189*s,1.655,-.029),Vector3(.183*s,1.619,-.053),
			Vector3(.145*s,1.583,-.085),Vector3(.097*s,1.554,-.107),
			Vector3(.062*s,1.536,-.126)])
		d.hose(cheek,.013,Tool.GRAPHITE,10)
		var rail:=PackedVector3Array()
		for p in cheek:rail.append(p+Vector3(s*.006,.007,-.007))
		d.hose(rail,.006,Tool.IVORY,8)
		var out:=Vector3(.76*s,0.,-.65).normalized()
		var latch:=cheek[2]+out*.012
		d.plate(latch,out,U,Vector3(.052,.032,.011),Tool.ALLOY)
		d.plate(latch+out*.006,out,U,Vector3(.034,.014,.005),Tool.RUBBER)
		d.plate(latch+out*.009,out,U,Vector3(.022,.009,.003),Tool.ORANGE)
	# The left bank carries an offset recording lens and hood. Keep its
	# upper edge below the crown, leaving the helmet sweep unchanged.
	var axis:=Vector3(-.168,1.837,-.073)
	d.plate(axis,F,U,Vector3(.069,.037,.067),Tool.GRAPHITE)
	d.plate(axis+U*.016,U,F,Vector3(.068,.076,.009),Tool.IVORY)
	d.plate(axis+F*.034,F,U,Vector3(.062,.033,.007),Tool.RUBBER)
	var lens:=axis+F*.036+X*.009
	for stop:Array in [[.002,.016,Tool.ALLOY],[.005,.014,Tool.GRAPHITE],[.008,.011,Tool.COPPER],[.009,.0078,Tool.RUBBER]]:
		d.rod(lens,lens+F*float(stop[0]),stop[1],stop[2],18)
	d.plate(axis+F*.038-X*.019,F,U,Vector3(.009,.009,.005),Tool.ORANGE)
	d.hose(PackedVector3Array([axis+B*.026,axis+B*.067,axis+B*.092-U*.019,
		Vector3(-.161,1.793,.045),Vector3(-.138,1.765,.056)]),.0056,Tool.RUBBER)

static func _canister(d:Tool.Drawing)->void:
	# Serviceable return loop. The gauge sits inside the width of the
	# tank, the two keeper bands register with the original shoulders.
	var bottle:=Vector3(.115,1.254,.347)
	for i in [-.099,.067]:
		var band:=PackedVector3Array()
		for j in 13:
			var t:float=lerpf(-1.42,1.42,j/12.)
			band.append(bottle+U*float(i)+Vector3(sin(t),0,cos(t))*.053)
		d.hose(band,.0046,Tool.ALLOY,7)
		var cleat:=bottle+U*float(i)+B*.053
		d.plate(cleat,B,U,Vector3(.034,.021,.009),Tool.GRAPHITE)
		d.plate(cleat+B*.005,B,U,Vector3(.022,.009,.003),Tool.COPPER)
	d.hose(PackedVector3Array([bottle+U*.108+X*.022,bottle+U*.118+X*.055,
		bottle+U*.113+X*.082,bottle+U*.067+X*.093,
		bottle-U*.103+X*.093,bottle-U*.124+X*.076,
		bottle-U*.132+X*.041,bottle-U*.128]),.009,Tool.RUBBER,10)
	for t:float in [.083,-.091]:
		var clip:=bottle+X*.093+U*t
		d.rod(clip-U*.009,clip+U*.009,.0126,Tool.ALLOY,12)
		d.rod(clip,clip+F*.065,.008,Tool.GRAPHITE,8)
	# Standoff rails protect the display during prone service. Leave
	# the name strip and the curved connection below the dials clear.
	for s:float in [-1.,1.]:
		var u:=Vector3(.133*s,1.288,-.188)
		d.hose(PackedVector3Array([u+U*.071+B*.02,u+U*.063-F*.005,u+U*.043+F*.018,
			u-U*.043+F*.037,u-U*.064+F*.022,u-U*.07+B*.005]),.006,Tool.GRAPHITE)
		for h:float in [-.055,.055]:
			var bolt:=u+U*h+F*(.023-h*.22)
			d.rod(bolt+B*.013,bolt+F*.002,.0053,Tool.NICKEL,8)

static func _joint(d:Tool.Drawing,s:float)->void:
	# Recessed hinge and three separate retention lugs on the guard.
	var out:=X*s
	var pivot:=Vector3(s*.226,.527,-.029)
	d.rod(pivot-out*.006,pivot+out*.004,.025,Tool.GRAPHITE,16)
	d.rod(pivot+out*.004,pivot+out*.007,.019,Tool.ALLOY,16)
	d.rod(pivot+out*.007,pivot+out*.01,.012,Tool.RUBBER,12)
	for k in 3:
		var a:=TAU*k/3.
		var lug:=pivot+(U*cos(a)+F*sin(a))*.019
		d.rod(lug+out*.004,lug+out*.009,.0034,Tool.COPPER,6)
