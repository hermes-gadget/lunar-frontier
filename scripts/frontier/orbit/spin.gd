extends RefCounted
## Constant angular speed about local +Z. Positions are metres relative to
## the hub, velocity in m/s, phase in radians. All deck inputs are local.
const AXIS := Vector3.BACK
const APOTHEM := 40.


static func rpm_to_rad(rpm: float) -> float:
	return rpm*TAU/60.


static func acceleration(p: Vector3, v: Vector3, omega: float) -> Vector3:
	# Centrifugal acceleration vanishes continuously at the axle. Motion
	# across the axle still contributes Coriolis acceleration there.
	var w := AXIS*omega
	return -w.cross(w.cross(p)+2.*v)


static func to_world_velocity(p: Vector3, v: Vector3, phase: float, omega: float) -> Vector3:
	return Basis(AXIS,phase)*(v+AXIS.cross(p)*omega)


static func from_world_velocity(p: Vector3, v: Vector3, phase: float, omega: float) -> Vector3:
	return Basis(AXIS,-phase)*v-AXIS.cross(p)*omega


static func floor_basis(p: Vector3) -> Basis:
	var radial := Vector3(p.x,p.y,0.)
	if radial.length_squared() < 1.0e-10:return Basis.IDENTITY
	radial = radial.normalized()
	return Basis(AXIS.cross(radial),-radial,AXIS)


static func free_flight(p: Vector3, v: Vector3, omega: float, dt: float) -> Dictionary:
	# The instantaneous inertial axes can start aligned with this frame.
	# Transport the ballistic point and velocity back to the advanced deck.
	if dt <= 0.:return {"position":p,"velocity":v}
	var u := v+AXIS.cross(p)*omega
	var back := Basis(AXIS,-omega*dt)
	var q := back*(p+u*dt)
	return {"position":q,"velocity":back*u-AXIS.cross(q)*omega}


static func is_deck(hit: Vector3, normal: Vector3) -> bool:
	# Use the actual contact, not the capsule centre. The deck consists of
	# 96 tangent flats. Its corners sit about 21 mm outside the apothem.
	if normal.is_zero_approx():return false
	var inward := normal.normalized()
	return absf(hit.dot(inward)+APOTHEM) < .065 and inward.dot(floor_basis(hit).y) > .997


static func ground_velocity(v: Vector3, wish: Vector3, normal: Vector3,
		dt: float, traction: float, jump_speed := 0.) -> Vector3:
	# Call only for an actual support contact. Remove the closing speed,
	# then approach the requested pace without snapping lateral momentum.
	if normal.is_zero_approx() or dt <= 0.:return v
	var up := normal.normalized()
	if v.dot(up) > .0001:return v
	var walk := v.slide(up).move_toward(wish.slide(up),maxf(0.,traction)*dt)
	return walk+up*maxf(0.,jump_speed)
