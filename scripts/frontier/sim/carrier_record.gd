extends RefCounted
const Returns:=preload("res://scripts/frontier/transit/return_cargo.gd")
const MOUNT:=Vector3(0,.94,3.04)
const ARM:=3.42
const EYE:=Vector3(0,MOUNT.y,-ARM)

# Optional attachment data must be safe to pass into a live Jolt constraint.
# Keep the archive reader independent of the vehicle's visual resources.
static func valid(freight:Dictionary)->bool:
	if freight.has("transit") and (not freight.transit is Dictionary or not Returns.valid(freight.transit)):return false
	if freight.has("upgrade_paid") and not freight.upgrade_paid is bool:return false
	if not freight.has("carrier"):return true
	if not freight.carrier is Dictionary or not freight.get("vehicle") is int or freight.vehicle<=0:return false
	var trailer:Dictionary=freight.carrier
	if not trailer.get("paid") is bool:return false
	for body:Dictionary in [freight,trailer]:
		if not body.get("pose") is Transform3D or not body.pose.is_finite():return false
		var frame:Basis=body.pose.basis
		if absf(frame.determinant()-1.)>.002 or not frame.is_equal_approx(frame.orthonormalized()):return false
		for key in ["linear","angular"]:
			if not body.get(key) is Vector3 or not body[key].is_finite():return false
	var anchor:Vector3=freight.pose*MOUNT
	if anchor.distance_to(trailer.pose*EYE)>.6:return false
	for key in ["heights","spin","rate"]:
		if not trailer.get(key) is Array or trailer[key].size()!=2:return false
		for v in trailer[key]:
			if not v is float or not is_finite(v):return false
	return true
