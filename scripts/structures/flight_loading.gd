extends RefCounted
## L01 final paid transfer. The existing launch site owns the handling machinery
## and Harrier. This short presentation only owns a temporary T01 and its case.
## Use absolute seconds, including on a seek, skip or paused frame.
const Site := preload("res://scripts/structures/launch_site.gd")
const Flight := preload("res://scripts/vehicles/flight_art.gd")
const Sled := preload("res://scripts/structures/sled.gd")
const Freight := preload("res://scripts/structures/freight.gd")
const Way := preload("res://scripts/sim/guideway.gd")

const DURATION := 16.
const CUT_DELIVERY := 6.
const CUT_BOOMS := 12.6
const PICK := 5.14
const DROP := 9.40
const PRODUCT := "transfer"
const TURN := -PI * .5
const DIP := .238
const SPLIT := .265
const FIRST := 3.75
const STAGES := ["LaunchReachA", "LaunchReachB", "LaunchBeam"]
const MOTION := ["LaunchTable", "LaunchShuttle", "LaunchRack", "LaunchJawFront",
	"LaunchJawRear", "OxygenBoom", "HydrogenBoom", "OxygenFlow", "HydrogenFlow"]

var camera_mounts := {
	"lift":{"near_m":.04, "vertical_fov_deg":39.},
	"delivery":{"near_m":.035, "vertical_fov_deg":39.},
	"booms":{"near_m":.05, "vertical_fov_deg":65.}
}
var active := false
var elapsed := 0.
var carrier: Sled
var cargo: Node3D

var _site: Site
var _group: Node3D
var _saved: Array = []
var _reserved := false
var _rams: Array[String] = []
var _station := 0.
var _height := 0.
var _throw := 0.
var _lamp: SpotLight3D
var _pads: Array[MeshInstance3D] = []
var _saddle := Transform3D.IDENTITY
var _berth := Transform3D.IDENTITY
var _start := Vector3.ZERO
var _rise := 0.
var _reach := 0.


func setup(launch_site: Site, quality: int) -> bool:
	## Site.show_load has already banked the receipt and fitted both tanks.
	## Never issue a part, take stock or manufacture a missing consignment.
	if active or not is_instance_valid(launch_site) or launch_site.kind != "launch":
		return false
	var ship := launch_site.tanker
	if not is_instance_valid(ship) or launch_site._flown or not ship.visible:
		return false
	if launch_site.model.has_node("FinalConsignment"):
		return false
	for key: String in Flight.HOLD:
		if int(launch_site._load.get(key, 0)) < Flight.HOLD[key]:
			return false
	var apron := launch_site.parts
	var to_pad := launch_site.model.transform.affine_inverse() * ship.transform * ship.model.transform
	for key: String in ["CargoLip","OxygenPort","HydrogenPort","LoadPad"]:
		var target: Node3D = apron["Delivery" if key == "LoadPad" else key]
		var local: Vector3 = to_pad * ship.parts[key].position
		if local.distance_to(target.position) > .0002:
			return false
	_site = launch_site
	_reserved = _site.sequence
	_site.sequence = true
	_group = Node3D.new()
	_group.name = "FinalConsignment"
	_site.model.add_child(_group)
	# The actual straight rail markers drive both axle pairs, including the
	# run-in and the empty dispatch. The rail head sits 1.05 m above grade.
	var rail := Way.from_points(PackedVector3Array([apron.RailIn.position,
		apron.RailStation.position, apron.RailOut.position]))
	carrier = Sled.new()
	carrier.name = "T01"
	carrier.make(rail, [26.,35.,46.,56.][clampi(quality,0,3)])
	_group.add_child(carrier)
	# One physical package, on a common frame throughout the hand-off. Its
	# origin is the underside, and its graphics and F07 mark come from stock.
	cargo = Freight.item(PRODUCT)
	_group.add_child(cargo)
	_lamp = SpotLight3D.new()
	_lamp.name = "BeamWorkLight"
	_lamp.basis = Basis.looking_at(Vector3(1.11,-.715,.47))
	_lamp.light_color = Color("d7e5ff")
	_lamp.spot_angle = 47.
	_lamp.spot_range = 2.82
	_lamp.spot_angle_attenuation = .76
	_lamp.light_specular = .29
	_lamp.shadow_enabled = false
	_group.add_child(_lamp)
	_fingers()
	_saddle = carrier.car[0].find_child("LoadPad", true, false).transform
	_berth = Transform3D(Basis(Vector3.UP, TURN), apron.Delivery.position)
	_start = apron.LiftTop.position
	_station = rail.metres[1]
	_height = _start.y - apron.LoadPad.position.y
	_throw = _berth.origin.x - _start.x
	_rams.clear()
	for i in range(1,8):
		_rams.append("LiftRam%d" % i)
	for k: String in MOTION + STAGES + _rams:
		_save(apron[k])
	for k: String in ship.drives:
		_save(ship.parts[k])
	_save(ship.parts.EngineHot)
	_save(ship.light)
	active = true
	sample(0.)
	return true


func _fingers() -> void:
	# The four steel toes are at |X| .539 on the existing L01 spreader.
	# Only the small gripping surfaces need to take up the insertion gap.
	var finish_mat := StandardMaterial3D.new()
	finish_mat.albedo_color = Color("232932")
	finish_mat.roughness = .71
	var pad := BoxMesh.new()
	pad.size = Vector3(.011,.042,.099)
	pad.material = finish_mat
	for i in 4:
		var shoe := MeshInstance3D.new()
		shoe.name = "ContactShoe%d" % (i+1)
		shoe.mesh = pad
		shoe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_group.add_child(shoe)
		_pads.append(shoe)


func _grip() -> void:
	# 0.5 mm retracted into the steel during insertion, then 7 mm out
	# against the F07 enamel. No scale change to the case or actuator.
	var pressure := _step(PICK,5.24) - _step(DROP,9.46)
	var x := .545 - pressure*.0075
	for i in 4:
		var front := i<2
		var jaw: Node3D = _site.parts.LaunchJawFront if front else _site.parts.LaunchJawRear
		var offset := Vector3(-x if i%2==0 else x,.0845,-.232 if front else .232)
		_pads[i].visible = pressure>0.
		_pads[i].position = jaw.position+offset


func _save(node: Node3D) -> void:
	_saved.append([node, node.transform, node.visible, node.light_energy if node is Light3D else 0.])


func _step(first: float, last: float) -> float:
	return smoothstep(first, last, elapsed)


func _offset(key: String, displacement: Vector3) -> void:
	_site.parts[key].position = _site.origins[key].origin + displacement


func _lift() -> void:
	# Decelerate on the live rollers, stop, turn and rise in that order.
	var arrive := 1. - clampf(elapsed / 1.46, 0., 1.)
	var leave := clampf((elapsed - 15.32) / .68, 0., 1.)
	carrier.travel(_station - 3.15 * arrive * arrive + 1.15 * leave * leave)
	var yaw := TURN * (_step(1.50,2.56) - _step(14.43,15.28))
	var rotation := Basis(Vector3.UP, yaw)
	_rise = _height * (_step(2.62,4.55) - _step(12.79,14.39))
	var shift := Vector3.UP * _rise
	carrier.transform = Transform3D(rotation, carrier.position + shift)
	var deck: Transform3D = _site.origins.LaunchTable
	_site.parts.LaunchTable.transform = Transform3D(rotation * deck.basis, deck.origin + shift)
	for i in _rams.size():
		_offset(_rams[i], shift * (float(i+1) / _rams.size()))


func _arm() -> void:
	# Stop on the main carriage before extending the three nested slides.
	# The loaded stroke keeps the underside 238 mm above the empty cradle.
	var trolley := FIRST * (_step(6.0,7.42) - _step(11.52,12.68))
	var extra := (_throw - FIRST) * (_step(7.42,8.91) - _step(10.36,11.52))
	_reach = trolley + extra
	var low := _step(4.65,PICK) - _step(5.24,5.79) + _step(8.99,DROP) - _step(9.90,10.32)
	var spread := SPLIT * (_step(9.46,9.84) - _step(12.69,13.08))
	var down := Vector3.DOWN * (low * DIP)
	_offset("LaunchShuttle", Vector3.RIGHT*trolley)
	_offset("LaunchRack", Vector3.RIGHT*trolley + down)
	for i in STAGES.size():
		_offset(STAGES[i], Vector3.RIGHT*(trolley + extra*(i+1)/3.) + down)
	var head := Vector3.RIGHT*_reach + down
	_offset("LaunchJawFront", head + Vector3.FORWARD*spread)
	_offset("LaunchJawRear", head + Vector3.BACK*spread)
	_grip()
	if elapsed < PICK:
		cargo.transform = carrier.transform * _saddle
	elif elapsed < DROP:
		cargo.transform = Transform3D(_berth.basis, _site.parts.LaunchBeam.position)
	else:
		cargo.transform = _berth


func _service() -> void:
	# Both collars are already seated for conditioning. The final isolation
	# is staggered and each flow witness goes dark before its boom moves.
	var hatch := _step(5.11,6.43) - _step(11.36,12.42)
	_site.tanker.command(hatch,0.,0.,0.)
	_site.arm(1. - _step(13.07,14.54), 1. - _step(13.83,15.53))
	var live: bool = _site.parts.LaunchStatus.visible
	# Inspection light on the underside of the left slide. The tanker has
	# a second warm lamp inside the hatch, switched by Flight.command().
	_lamp.position = _site.parts.LaunchBeam.position + Vector3(-1.29,1.067,-.62)
	_lamp.light_energy = .88 * (_step(2.51,3.68) - _step(10.41,11.84))
	_lamp.visible = live and _lamp.light_energy > 0.
	_site.parts.OxygenFlow.visible = live and elapsed < 12.88
	_site.parts.HydrogenFlow.visible = live and elapsed < 13.64


func sample(seconds: float) -> void:
	if not active:
		return
	if not is_instance_valid(_group) or not is_instance_valid(_site.tanker):
		reset()
		return
	elapsed = clampf(seconds,0.,DURATION) if is_finite(seconds) else 0.
	_lift()
	_arm()
	_service()


func finish() -> void:
	## Skip and normal completion reach exactly the same equipment state.
	if not active:
		return
	sample(DURATION)
	_release()


func reset() -> void:
	## A cancelled attempt leaves the preflight pose, including all indicators.
	if not active:
		return
	_release(true)
	elapsed = 0.


static func _restore(entries: Array, group: Variant, site: Variant, reserved: bool) -> void:
	for item: Array in entries:
		if not is_instance_valid(item[0]):
			continue
		var node: Node3D = item[0]
		node.transform = item[1]
		node.visible = item[2]
		if node is Light3D:
			node.light_energy = item[3]
	if is_instance_valid(group):
		group.free()
	if is_instance_valid(site):
		site.sequence = reserved


func _release(cancelled := false) -> void:
	_restore(_saved if cancelled else [], _group, _site, _reserved)
	_saved.clear()
	_site = null
	_group = null
	carrier = null
	cargo = null
	_lamp = null
	_pads.clear()
	active = false


func _notification(what: int) -> void:
	# RefCounted has reached zero here. Never dispatch another method on self.
	if what == NOTIFICATION_PREDELETE and active:
		_restore(_saved, _group, _site, _reserved)


func current_view() -> String:
	if elapsed < CUT_DELIVERY:
		return "lift"
	return "delivery" if elapsed < CUT_BOOMS else "booms"


func field_of_view(key: String, aspect := 16. / 9.) -> float:
	var degrees: float = camera_mounts[key].vertical_fov_deg
	if not is_finite(aspect) or aspect >= 16. / 9.:
		return degrees
	var f := tan(deg_to_rad(degrees) * .5) * 16. / (9. * maxf(aspect, .75))
	return rad_to_deg(2. * atan(f))


func view(key: String) -> Transform3D:
	## Absolute camera pose for the current sample, including apron yaw.
	if not active or not is_instance_valid(_group):
		return Transform3D.IDENTITY
	var p: Vector3
	var aim: Vector3
	match key:
		"lift":
			var u := _step(.25,5.86)
			p = Vector3(-10.18-.73*u,2.40+_rise*.90,-4.12+.95*u)
			aim = Vector3(-10.72,1.84+_rise,cargo.position.z*.79)
		"delivery":
			var follow := _throw if elapsed >= DROP else _reach
			var u := follow / _throw
			var leave := _step(9.62,CUT_BOOMS)
			p = Vector3(_start.x + follow - lerpf(2.,3.08,u) - .36*leave,
				4.888+.14*u+.14*leave, lerpf(-1.216,-.98,u))
			aim = Vector3(_start.x + follow + lerpf(.276,-.144,u),5.084,0.)
		"booms":
			p = Vector3(4.285 + .275*_step(CUT_BOOMS,DURATION),9.10,-4.578)
			aim = Vector3(5.82,8.53,0.)
		_:
			return Transform3D.IDENTITY
	var base := _group.global_transform if _group.is_inside_tree() else _site.transform * _site.model.transform
	return base * Transform3D(Basis.looking_at(aim-p),p)
