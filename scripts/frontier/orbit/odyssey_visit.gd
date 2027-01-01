extends Node3D
## A paid Harrier rendezvous in berth-local metres. The port and both
## vessels are independent instances. No campaign inventory is touched.
const Craft:=preload("res://scripts/vehicles/flight_art.gd")
const Coupler:=preload("res://scripts/vehicles/coupler.gd")
const Spray:=preload("res://scripts/vehicles/plume.gd")
const Finish:=preload("res://scripts/frontier/industry/coatings.gd")
const SEAT:=8.19
const CAPTURE:=14.60
const DURATION:=18.
const CONTACT:=6.2
const RELEASE:=14.55
var source:Craft
var link:Coupler
var _jets:Spray
var _quality:=0


# The parent may already be on a private orbital render layer when a
# visitor or plume is instantiated. Inherit the actual layer of its berth.
static func isolate(branch:Node,mask:int)->void:
	if branch is GeometryInstance3D:branch.layers=mask
	if branch is Light3D:
		branch.light_cull_mask=mask
		branch.shadow_caster_mask=mask
	for child in branch.get_children():isolate(child,mask)


static func gap(seconds:float)->float:
	var a:=maxf(0.,CONTACT-seconds)
	var b:=maxf(0.,seconds-RELEASE)
	return .135*a+.165*a*a*a+.17*b+.64*b*b


static func origin(seconds:float)->Vector3:
	return Vector3.DOWN*(SEAT+CAPTURE+gap(seconds))


static func locking(seconds:float)->float:
	return smoothstep(6.44,7.75,seconds)-smoothstep(13.,14.39,seconds)


static func received(seconds:float)->Vector2:
	return Vector2(smoothstep(8.5,12.07,seconds),smoothstep(8.72,12.31,seconds))


func make(receiver:Craft,quality:int,mask:int)->void:
	_quality=quality
	source=Craft.make("tanker") as Craft
	add_child(source)
	source.assemble(Craft.HOLD)
	Finish.apply(source,quality)
	link=Coupler.new()
	add_child(link)
	if not link.setup(source,receiver,quality):
		link.free()
		link=null
	# Port work lights are fixed to the upper collar. The source lights
	# and the sealed-coupling inspection lens still use the original rig.
	for s:float in [-1.,1.]:
		var spot:=SpotLight3D.new()
		var p:=Vector3(s*2.22,-7.946,-1.581)
		var target:=Vector3(s*.959,-9.105,.68)
		spot.transform=Transform3D(Basis.looking_at(target-p),p)
		spot.light_energy=1.28
		spot.light_color=Color("eed9b8") if s>0. else Color("b2d6fe")
		spot.light_specular=.44
		spot.spot_range=5.41
		spot.spot_angle=43.
		spot.spot_angle_attenuation=.64
		spot.shadow_enabled=false
		add_child(spot)
	isolate(self,mask)


func sample(seconds:float,clock_s:float,mask:int)->void:
	source.position=origin(seconds)
	var capture:=smoothstep(.8,3.1,seconds)-smoothstep(15.3,16.6,seconds)
	source.command(0.,0.,capture,0.)
	if link:
		var stroke:=smoothstep(7.86,8.5,seconds)-smoothstep(12.4,12.89,seconds)
		var cargo:=received(seconds)*24.
		link.sample(stroke,cargo.x,cargo.y,clock_s)
	if not is_inside_tree():return
	if not _jets:
		_jets=Spray.new()
		_jets.name="AttitudeControl"
		add_child(_jets)
		_jets.setup(source,_quality)
		isolate(_jets,mask)
	var brake:=smoothstep(2.526,2.728,seconds)-smoothstep(2.932,3.328,seconds)
	var pulse:=smoothstep(15.131,15.337,seconds)-smoothstep(15.759,16.033,seconds)
	_jets.sample(clock_s,0.,Vector4.ONE*(.68*brake+.89*pulse))
