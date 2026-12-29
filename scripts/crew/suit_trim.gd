extends RefCounted
## Supplemental fittings for the Traverse EVA skin. The glove and the
## driver's glove share the same mould. All dimensions are bind-space metres.
const Service:=preload("res://scripts/vehicles/kestrel_service.gd")
static var _gloves:WeakRef
static var _glove_skin:WeakRef


static func apply(source:MeshInstance3D,level:int,boots:=false)->MeshInstance3D:
	var part:=source.get_node_or_null(^"TraverseTrim") as MeshInstance3D
	if level<2:
		if part:part.hide()
		return part
	if not part:
		var trim:ArrayMesh
		if not boots and _gloves and _glove_skin.get_ref()==source.skin:
			trim=_gloves.get_ref() as ArrayMesh
		if not trim:
			trim=_cast(source,boots)
			if not boots:
				_gloves=weakref(trim)
				_glove_skin=weakref(source.skin)
		# Keeping the skin below its original shell makes the entire
		# assembly disappear together for daywear and hides the driver's
		# gloves from the rear lens. No extra bone updates or attachments.
		part=MeshInstance3D.new()
		part.name="TraverseTrim"
		part.mesh=trim
		part.skin=source.skin
		part.skeleton=NodePath("../"+String(source.skeleton))
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		part.ignore_occlusion_culling=source.ignore_occlusion_culling
		part.extra_cull_margin=source.extra_cull_margin
		source.add_child(part)
	part.layers=source.layers
	part.show()
	return part


static func _cast(source:MeshInstance3D,boots:bool)->ArrayMesh:
	var rig:=source.get_node(source.skeleton) as Skeleton3D
	var skin:=source.skin
	# Vertex indices address the Skin's bind table, which may be in a
	# different order to Skeleton3D. Handle both numeric and named imports.
	var slot:Dictionary[String,int]={}
	for i in skin.get_bind_count():
		var key:=skin.get_bind_name(i)
		if key==&"":key=rig.get_bone_name(skin.get_bind_bone(i))
		slot[String(key)]=i
	var d:=Service.Drawing.new()
	for side:float in [-1.,1.]:
		var hand:="Left" if side<0. else "Right"
		if boots:
			_boot(d,side,slot[hand+"Toe"],slot[hand+"Kneecap"])
		else:
			_glove(d,side,hand,slot,skin)
			_flexion(d,hand,side,slot,skin)
	return d.mesh()


static func _glove(d:Service.Drawing,side:float,hand:String,slot:Dictionary[String,int],skin:Skin)->void:
	d.bind=slot[hand+"Hand"]
	var wrist:=skin.get_bind_pose(d.bind).affine_inverse().origin
	var axis:=Vector3(side*.004,-.094,-.021).normalized()
	var across:=(Vector3.RIGHT*side).slide(axis).normalized()
	var thumb:=across.cross(axis)*side
	var along:=(axis+thumb*.075).normalized()
	var face:=(thumb-axis*.075).normalized()
	# A woven pull between the thumb web and the outer knuckle runs
	# through a rolled ferrule. The fingers and thumb can still flex past
	# it independently. Two inset seams catch grazing light at arm's reach.
	var tab:=wrist+axis*.052+across*.003+thumb*.0518
	d.plate(tab,face,along,Vector3(.018,.048,.0062),Service.WEBBING)
	d.plate(tab+face*.0036,face,along,Vector3(.0088,.042,.0021),Service.ORANGE)
	for s:float in [-1.,1.]:
		var seam:=tab+across*s*.0065+face*.0031
		for i in 5:
			var p:=seam+along*((i-2)*.0074)
			d.rod(p-along*.0023,p+along*.0023,.00059,Service.CLOTH,5)
	var clasp:=tab-along*.0062+face*.0044
	d.plate(clasp,face,along,Vector3(.018,.009,.003),Service.ALLOY)
	d.plate(clasp+face*.0016,face,along,Vector3(.011,.0046,.0013),Service.RUBBER)
	d.plate(clasp+face*.0023,face,along,Vector3(.0083,.0036,.0009),Service.ORANGE)
	var head:=tab+along*.0162
	d.rod(head+face*.0039,head+face*.0058,.0027,Service.NICKEL)
	d.rod(head+face*.0056,head+face*.006,.00115,Service.RUBBER,6)

	# Chamfered protectors on the three long fingers, with a separate
	# abrasion strip along the exposed index. Never bridge a hinge.
	for finger:String in ["Index","Middle","Ring"]:
		var joint:=hand+finger
		d.bind=slot[joint+"1"]
		var start:=skin.get_bind_pose(d.bind).affine_inverse().origin
		var end:=skin.get_bind_pose(slot[joint+"2"]).affine_inverse().origin
		var u:=start.direction_to(end)
		var out:=(Vector3.RIGHT*side).slide(u).normalized()
		var lateral:=out.cross(u)*side
		var pad:=start.lerp(end,.463)+out*.01475
		d.plate(pad,out,u,Vector3(.0128,.013,.0027),Service.CLOTH)
		for s:float in [-1.,1.]:
			var edge:=pad+out*.0015+u*s*.0025
			d.rod(edge-lateral*.0048,edge+lateral*.0048,.0008,Service.IVORY,6)
		if finger=="Index":
			var wrap:=start.lerp(end,.478)+out*.0028+lateral*.0109
			d.plate(wrap,lateral,u,Vector3(.0105,.021,.0036),Service.GRAPHITE)
			d.plate(wrap+lateral*.0018,lateral,u,Vector3(.006,.014,.0016),Service.IVORY)
			d.plate(wrap+lateral*.0026-u*.0038,lateral,u,Vector3(.006,.003,.0011),Service.ORANGE)

	# Locate the safety dog on the outer side of the pressure seal.
	# The pressure tag and the Echo reader on the other side remain clear.
	d.bind=slot[hand+"Forearm"]
	var sleeve:=wrist.direction_to(skin.get_bind_pose(d.bind).affine_inverse().origin)
	var radial:=(Vector3.RIGHT*side).slide(sleeve).normalized().rotated(sleeve,.78*side)
	var tangent:=sleeve.cross(radial)
	var lug:=wrist+sleeve*.026+radial*.059
	d.plate(lug,radial,sleeve,Vector3(.026,.021,.0068),Service.GRAPHITE)
	d.plate(lug+radial*.004,radial,sleeve,Vector3(.017,.013,.004),Service.ALLOY)
	for s:float in [-1.,1.]:
		var pin:=lug+tangent*s*.004
		d.rod(pin+radial*.005,pin+radial*.0066,.002,Service.RUBBER,6)


static func _boot(d:Service.Drawing,side:float,toe:int,knee:int)->void:
	# The forward shoe box and kneecap have their own rigid regions in
	# Pressure. Stay above the tread and off the deforming ankle bellows.
	d.bind=toe
	var n:=Vector3(0,1.,-.429).normalized()
	var up:=Vector3(0,-n.z,1.).normalized()
	var centre:=Vector3(side*.136,.1257,-.158)
	d.plate(centre,n,up,Vector3(.071,.023,.008),Service.GRAPHITE)
	for s:float in [-1.,1.]:
		var cheek:=centre+Vector3.RIGHT*s*.038+Vector3.DOWN*.0025
		d.plate(cheek,n,up,Vector3(.02,.028,.009),Service.ALLOY)
		d.rod(cheek+n*.004,cheek+n*.006,.0045,Service.RUBBER,6)
		var stripe:=centre+Vector3.RIGHT*s*.0108+n*.004
		d.plate(stripe,n,up+Vector3.RIGHT*s*.29,Vector3(.009,.016,.003),Service.ORANGE)
	d.bind=knee
	for s:float in [-1.,1.]:
		var guide:=Vector3(side*.123+s*.039,.532,-.161)
		d.plate(guide,Vector3.FORWARD,Vector3.UP,Vector3(.013,.047,.005),Service.GRAPHITE)
		for t:float in [-.015,.015]:
			var stud:=guide+Vector3.UP*t
			d.rod(stud,stud+Vector3.FORWARD*.004,.0045,Service.NICKEL,6)


# Overlapping phalanges would foul the trigger when curled. Each of these
# saddles is inset from the turn at either end and follows only its own
# phalanx. The reader, yoke and sampler share identical local coordinates.
static func _flexion(d:Service.Drawing,hand:String,side:float,slot:Dictionary[String,int],skin:Skin)->void:
	for digit in ["Index","Middle","Ring","Little","Thumb"]:
		var stem:=hand+String(digit)
		d.bind=slot[stem+"2"]
		var a:=skin.get_bind_pose(d.bind).affine_inverse().origin
		var b:=skin.get_bind_pose(slot[stem+"3"]).affine_inverse().origin
		var axis:=a.direction_to(b)
		var out:=(Vector3.RIGHT*side).slide(axis).normalized()
		var tangent:=axis.cross(out)
		var radius:=.0126
		if digit=="Thumb":
			radius=.0158
			out=Vector3(.36*side,.37,-.68).slide(axis).normalized()
			tangent=axis.cross(out)
		elif digit=="Little":radius=.0112
		var at:=a.lerp(b,.41)
		var arch:=PackedVector3Array()
		for j in 8:
			var angle:=lerpf(-.91,.91,j/7.)
			arch.append(at+(out*cos(angle)+tangent*sin(angle))*radius)
		d.hose(arch,.0029,Service.GRAPHITE,6)
		var pad:=at+out*(radius+.002)
		d.plate(pad,out,axis,Vector3(.013,.010,.003),Service.ALLOY if digit in ["Index","Thumb"] else Service.CLOTH)
		var line:=pad+out*.0016
		d.rod(line-tangent*.0043,line+tangent*.0043,.00096,Service.ORANGE if digit=="Thumb" else Service.RUBBER,6)
	# Reinforced dorsal knuckles. Protect the webbing and leave the
	# fingertip pad and the original first-segment data tag untouched.
	d.bind=slot[hand+"Hand"]
	var wrist:=skin.get_bind_pose(d.bind).affine_inverse().origin
	var outward:=Vector3.RIGHT*side
	for j in 4:
		var p:=wrist+Vector3(.0288*side,-.076-.003*j,-.017-(j-1.5)*.022)
		d.plate(p,outward,Vector3.UP,Vector3(.016,.023,.005),Service.GRAPHITE)
		d.plate(p+outward*.0027,outward,Vector3.UP,Vector3(.012,.016,.003),Service.IVORY)
		var seam:=p+outward*.0041
		for offset:float in [-.003,.003]:
			var q:=seam+Vector3.UP*offset
			d.rod(q+Vector3.FORWARD*.0042,q+Vector3.BACK*.0042,.0008,Service.ALLOY,6)
