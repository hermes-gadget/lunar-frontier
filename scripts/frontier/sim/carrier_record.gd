extends RefCounted
const Returns:=preload("res://scripts/frontier/transit/return_cargo.gd")
const Swing:=preload("res://scripts/frontier/sim/jack_arc.gd")
const Trace:=preload("res://scripts/frontier/play/track_log.gd")
const Stretch:=preload("res://scripts/frontier/play/drive_stretch.gd")
const MOUNT:=Vector3(0,.94,3.04)
const ARM:=3.42
const EYE:=Vector3(0,MOUNT.y,-ARM)

# Optional attachment data must be safe to pass into a live Jolt constraint.
# Keep the archive reader independent of the vehicle's visual resources.
static func valid(freight:Dictionary)->bool:
	if freight.has("transit") and (not freight.transit is Dictionary or not Returns.valid(freight.transit)):return false
	if freight.has("upgrade_paid") and not freight.upgrade_paid is bool:return false
	if not _recording(freight):return false
	if not freight.get("vehicle",0) is int or freight.get("vehicle",0)<0:return false
	if freight.get("vehicle",0):
		if not _rigid(freight):return false
	elif freight.has("carrier") or freight.has("parked_axles") or freight.has("jack_arc"):return false
	if freight.has("jack_arc"):
		if freight.get("driving",true) or freight.has("carrier") or freight.has("parked_axles"):return false
		if not _axles(freight,true):return false
		if not freight.jack_arc is Dictionary or not Swing.valid(freight.jack_arc,freight.pose):return false
	elif freight.has("jack_axles"):return false
	if freight.has("parked_axles") and not _axles(freight,false):return false
	if not freight.has("carrier"):return true
	if not freight.carrier is Dictionary:return false
	var trailer:Dictionary=freight.carrier
	if not trailer.get("paid") is bool or not _rigid(trailer):return false
	var anchor:Vector3=freight.pose*MOUNT
	if anchor.distance_to(trailer.pose*EYE)>.6:return false
	for key in ["heights","spin","rate"]:
		if not trailer.get(key) is Array or trailer[key].size()!=2:return false
		for v in trailer[key]:
			if not v is float or not is_finite(v):return false
	return true

static func _rigid(body:Dictionary)->bool:
	if not body.get("pose") is Transform3D or not body.pose.is_finite():return false
	var frame:Basis=body.pose.basis
	if absf(frame.determinant()-1.)>.002 or not frame.is_equal_approx(frame.orthonormalized()):return false
	for key in ["linear","angular"]:
		if not body.get(key) is Vector3 or not body[key].is_finite():return false
	return true

static func _axles(freight:Dictionary,pumping:bool)->bool:
	var name:="jack_axles" if pumping else "parked_axles"
	if not freight.get(name) is Dictionary or freight.get("driving",true):return false
	if not freight.linear.is_zero_approx() or not freight.angular.is_zero_approx():return false
	if freight.get("jack_stroke",0.)!=0. or freight.get("jack_remaining",0.)!=0.:return false
	var axle:Dictionary=freight[name]
	for key in ["heights","pressure","steer","spin"]:
		if not axle.get(key) is PackedFloat32Array or axle[key].size()!=6:return false
		for n in axle[key]:
			if not is_finite(n):return false
	for key in ["points","normals"]:
		if not axle.get(key) is PackedVector3Array or axle[key].size()!=6:return false
		for p in axle[key]:
			if not p.is_finite():return false
	if not axle.get("ground") is Array or axle.ground.size()!=6:return false
	for i in 6:
		if not axle.ground[i] is bool or axle.heights[i]<(.069 if pumping else .37) or axle.heights[i]>.85:return false
		if axle.pressure[i]<0. or axle.pressure[i]>9100. or absf(axle.steer[i])>1.:return false
		if (pumping or not axle.ground[i]) and axle.pressure[i]!=0.:return false
		if axle.spin[i]<0. or axle.spin[i]>TAU+.001:return false
		if axle.ground[i]:
			if not axle.normals[i].is_normalized() or axle.points[i].distance_to(freight.pose.origin)>4.:return false
	return axle.ground.count(true)>=(1 if pumping else 4)

static func _recording(freight:Dictionary)->bool:
	if freight.has("trail_id") and (not freight.trail_id is int or freight.trail_id<0):return false
	if not freight.get("recording",false) is bool or not freight.get("trail",[]) is Array:return false
	for p in freight.get("trail",[]):
		if not p is Vector3 or not p.is_finite():return false
	if freight.has("stretch") and not Stretch.valid(freight):return false
	if not freight.has("trail_join"):return true
	if not freight.trail_join is Vector3 or not freight.trail_join.is_finite():return false
	if not freight.get("recording",false) or freight.get("trail",[]).is_empty():return false
	return freight.trail_join.distance_to(freight.trail.back())<=Trace.RESUME_RADIUS
