extends RefCounted
## Survey the current build once. The vehicles still fly from the actual
## paid pad, even if the main production yard and Hearth are far apart.
const HOME_CUT:=5.4
const HEARTH_PASS:=6.2
const YARD_RADIUS:=115.
var yard:=Vector3.ZERO
var distance:=72.
var departure:=Vector3.BACK
var shelter:=false
var entry:=Vector3.ZERO
var exit:=Vector3.ZERO
var aim:=Vector3.ZERO
var name:=""

func setup(w:Node,pad:Vector3,home:Vector3,hub:int,roofs:Array[AABB])->void:
	yard=pad
	if not w.works.has_method("box"):return
	# Follow real footprints. An outlying mine or a long run of pylons
	# should not pull the frame away from the machines beside the port.
	var points:=PackedVector3Array([pad,pad,pad])
	var total:=pad*3.
	for p:Dictionary in w.works.sites.values():
		if p.pos.distance_squared_to(pad)>YARD_RADIUS*YARD_RADIUS:continue
		if not w.net.machines.has(p.id) or p.kind in ["power","junction","pylon","pad"]:continue
		if p.pos.y+4.<w.geo.height(p.pos.x,p.pos.z):continue
		points.append(p.pos)
		total+=p.pos
	yard=total/points.size()
	var spread:=0.
	for p in points:spread+=p.distance_squared_to(yard)
	distance=clampf(2.68*sqrt(spread/points.size()),65.,116.)
	var outward:=pad-yard
	outward.y=0.
	if outward.length_squared()>9.:departure=outward.normalized()
	if not hub:return
	# Look back across the pressure deck with Earth and the burn above
	# the ridge. Try a second approach if a new hall occupies the dolly.
	var focus:=home+Vector3(0.,1.6,0.)
	for lift:float in [0.,6.]:
		for yaw:float in [.54,.25,.72,-.09]:
			# Pull back with the raised camera to keep the sky and the
			# front of the shelter together inside the letterbox.
			var start:=home+Vector3(sin(yaw),0.,cos(yaw))*(27.+1.5*lift)+Vector3.UP*(4.8+lift)
			var end:=home+Vector3(sin(yaw-.09),0.,cos(yaw-.09))*(18.5+1.8*lift)+Vector3.UP*(3.15+lift)
			if not _clear(w,start,end,focus,roofs):continue
			entry=start
			exit=end
			aim=home+Vector3(-.65,2.32+lift,-4.)
			shelter=true
			name=w.works.site_name(hub)
			return

static func burn_ray(t:float)->Vector3:
	return Vector3(-.59+t*.026,.254+t*.003,-1.).normalized()

func _clear(w:Node,start:Vector3,end:Vector3,focus:Vector3,roofs:Array[AABB])->bool:
	for u:float in [0.,.5,1.]:
		var eye:=start.lerp(end,u*(1.67-.67*u))
		var ray:=burn_ray(HOME_CUT+HEARTH_PASS*u)
		if eye.y<w.geo.height(eye.x,eye.z)+1.8:return false
		if w.geo.covers_ray(eye,focus) or not w.geo.sun_visible(eye,ray):return false
		for box in roofs:
			if box.intersects_segment(eye,eye+ray*160.)!=null:return false
			if box.has_point(focus):continue
			if box.grow(.25).intersects_segment(eye,focus)!=null:return false
	return true

func return_view(views:RefCounted,t:float)->void:
	if shelter and t>=HOME_CUT:
		var u:=clampf((t-HOME_CUT)/HEARTH_PASS,0.,1.)
		var eye:=entry.lerp(exit,u*(1.67-.67*u))
		views.direct("hearth",views._look(views.exterior(eye),aim),52.-u*3.)
		return
	# Crane down from a plan of the operating yard to the skyline. If
	# Hearth is buried or crowded, complete the whole pass here instead.
	var u:=clampf(t/(HOME_CUT if shelter else HOME_CUT+HEARTH_PASS),0.,1.)
	var sweep:=u*(1.5-.5*u)
	var bearing:=.62-.36*sweep
	var offset:=Vector3(sin(bearing),0.,cos(bearing))*distance*(1.24-.22*sweep)
	offset.y=distance*lerpf(.65,.215,sweep)
	var eye:Vector3=views.exterior(yard+offset)
	var target:=yard+Vector3.UP*distance*lerpf(.048,.13,sweep)
	views.direct("colony",views._look(eye,target),48.+5.*sweep)
