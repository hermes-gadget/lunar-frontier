extends "res://scripts/frontier/industry/machining.gd"
## Downlights bolted to four service cabinets. These are distinct from the
## GLB pilot lenses, die glow and conveyor lamps inside the loading tunnel.
## One pool serves the district, with no polling on individual machines.
const CAP:=[1,2,3,4]
const REACH:=[7.4,10.5,14.,18.]
const RESERVE:=.9
const RAMP:=.21
const WARM:=Color("ffe5c7")
# One private receiver bit per active lamp. Keep world/cabin layers and
# bits 16 through 19 (body caster, indirect, mirrors, gloves) intact.
const FIRST_BIT:=11
# Optical centre, reference point on the service face, receiver node and
# intensity. Axes are in the original plant's local drawing, in metres.
const SEATS:={
	"press":[Vector3(-.31,2.726,2.392),Vector3(-.023,1.731,1.93),"PressFurnace",1.25],
	"digger":[Vector3(-.507,2.616,2.735),Vector3(-.307,1.617,2.337),"DiggerHousing",1.03],
	"smelter":[Vector3(-1.676,2.396,-2.315),Vector3(-1.618,1.614,-1.83),"SmelterServices",.68],
	"assembler":[Vector3(-1.688,2.387,-2.308),Vector3(-1.698,1.573,-1.901),"AssemblerHousing",.63],
}
var _level:=1
var _detail:=1
var _fixtures:Array[Fixture]=[]
var _wanted:Array[Fixture]=[]
var _slots:Array[PoolLamp]=[]
var _lens:=BoxMesh.new()


class Fixture extends MeshInstance3D:
	var machine:Dictionary
	var mount:Transform3D
	var aim:Basis
	var power:float
	var receivers:Array[GeometryInstance3D]=[]
	var strength:=0.
	var rank:=0.
	var allocated:=false
	var chosen:=false
	var flag:="hood"


class PoolLamp extends Node3D:
	var fixture:Fixture
	var spot:=SpotLight3D.new()
	var strip:=MeshInstance3D.new()
	var glass:=StandardMaterial3D.new()
	var phase:=0.
	var mask:=0
	var touched:Array[GeometryInstance3D]=[]

	func build(bit:int,lens:BoxMesh)->void:
		mask=1<<bit
		spot.light_color=WARM
		spot.light_cull_mask=mask
		spot.shadow_caster_mask=mask
		spot.spot_range=1.83
		spot.spot_angle=25.
		spot.spot_attenuation=1.12
		spot.spot_angle_attenuation=1.3
		spot.light_specular=.24
		spot.light_energy=0.
		add_child(spot)
		glass.albedo_color=Color("363739")
		glass.emission_enabled=true
		glass.emission=WARM
		strip.mesh=lens
		strip.position.y=.021
		strip.material_override=glass
		strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(strip)
		hide()

	func connect_to(seat:Fixture,shadows:bool)->void:
		fixture=seat
		seat.allocated=true
		var moved:=transform!=seat.mount
		transform=seat.mount
		spot.basis=seat.aim
		if moved:reset_physics_interpolation()
		spot.shadow_enabled=shadows
		# Restrict direct *and* shadow passes to this rigid drawing. The
		# meter, status lamps, room walls and second LOD never gain the bit.
		for part in seat.receivers:
			if part.layers&mask:continue
			part.layers|=mask
			touched.append(part)

	func disconnect_from_seat()->void:
		if is_instance_valid(fixture):fixture.allocated=false
		fixture=null
		for part in touched:
			if is_instance_valid(part):part.layers&=~mask
		touched.clear()
		phase=0.
		spot.light_energy=0.
		glass.emission_energy_multiplier=0.
		hide()

	func blend(dt:float)->void:
		phase=move_toward(phase,1. if fixture.chosen else 0.,dt/RAMP)
		if phase<=0.:
			disconnect_from_seat()
			return
		var strength:=fixture.strength*smoothstep(0.,1.,phase)
		var energy:=fixture.power*strength
		if strip.layers!=fixture.layers:strip.layers=fixture.layers
		if visible and is_equal_approx(spot.light_energy,energy):return
		spot.light_energy=energy
		glass.emission_energy_multiplier=1.45*strength
		show()


func _init()->void:
	_lens.size=Vector3(.376,.012,.092)


func _draw(key:String)->void:
	# Cast hood, recessed strip, rear arm and two fasteners. Mounting
	# planes on the four GLB shells are 481 to 529 mm from the source.
	put("panel","dark",Vector3(0,.109,-.497),Vector3(.319,.158,.126))
	put("box","alloy",Vector3(0,.108,-.275),Vector3(.124,.087,.442))
	put("panel","shell",Vector3(0,.116,0),Vector3(.541,.088,.234))
	put("panel","dark",Vector3(0,.07,0),Vector3(.498,.071,.212))
	put("box","rubber",Vector3(0,.037,0),Vector3(.422,.022,.123))
	# A passive, spring-loaded trip flag remains readable after power
	# disconnects. The entire hood is still a single shared surface.
	put("box","rubber",Vector3(0,.119,.12),Vector3(.32,.062,.018))
	if key!="hood":
		var drop:=.17 if key=="trip" else .065
		var face:=Vector3(0,.15-.5*drop,.137)
		put("panel","dark",face,Vector3(.304,drop,.028))
		put("box","needle" if key=="trip" else "amber",face+Vector3.BACK*.016,Vector3(.282,drop-.015,.008))
		for side:float in SIDES:
			put("box","index",face+Vector3(.093*side,0,.022),Vector3(.022,drop-.018,.006),Basis(Vector3.BACK,-.28))
		if key=="trip":
			put("box","shell",face+Vector3(0,.023,.022),Vector3(.029,.067,.006))
			put("box","shell",face+Vector3(0,-.044,.022),Vector3(.029,.026,.006))
	finer(.026)
	for side:float in SIDES:
		put("box","cold",Vector3(side*.224,.055,0),Vector3(.052,.088,.168))
		bolt(Vector3(side*.109,.106,-.437),Vector3.BACK,.051)


func set_level(level:int)->void:
	_level=clampi(level,0,3)
	while _slots.size()>CAP[_level]:
		var old:PoolLamp=_slots.pop_back()
		old.disconnect_from_seat()
		old.free()
	for slot in _slots:slot.spot.shadow_enabled=_level>=2


func survey(stations:Dictionary,eye:Vector3,detail:int)->void:
	# Reuse the view's streaming interval (20 m of travel). No scene-tree
	# scans or mesh queries on a frame that only moves the observer.
	_detail=clampi(detail,0,3)
	_fixtures.clear()
	_wanted.clear()
	for entry:Dictionary in stations.values():
		var m:Dictionary=entry.model
		if m.kind not in SEATS or eye.distance_squared_to(m.pos)>46.*46.:continue
		var rig:Node3D=entry.rig
		var fixture:=rig.get_node_or_null(^"ServiceLamp") as Fixture
		if not fixture:
			var spec:Array=SEATS[m.kind]
			var origin:Vector3=spec[0]
			var target:Vector3=spec[1]
			var frame:=Basis(Vector3.UP,PI) if origin.z<0. else Basis.IDENTITY
			fixture=Fixture.new()
			fixture.name="ServiceLamp"
			fixture.machine=m
			fixture.mesh=drawing("hood")
			fixture.transform=Transform3D(frame,origin)
			fixture.aim=Basis.looking_at(frame.inverse()*origin.direction_to(target),Vector3.UP)
			fixture.power=spec[3]
			fixture.visibility_range_end_margin=.5
			var face:MeshInstance3D=rig.hinge[spec[2]]
			# A rig can already be in the rim's indirect layer by the
			# time its service housing is streamed.
			fixture.layers=face.layers
			fixture.receivers.append(face)
			rig.add_child(fixture)
		# FixedServices is installed lazily when detail is raised to High.
		var tools:=rig.get_node_or_null(^"FixedServices") as MeshInstance3D
		if tools and tools not in fixture.receivers:fixture.receivers.append(tools)
		fixture.visibility_range_end=minf(23.,Fittings.Detail.RANGE[_detail]-3.)
		fixture.mount=rig.transform*fixture.transform
		_fixtures.append(fixture)
	for slot in _slots:
		if not is_instance_valid(slot.fixture) or slot.fixture not in _fixtures:
			slot.disconnect_from_seat()
		else:
			# Include a newly visible service drawing without resetting fade.
			slot.connect_to(slot.fixture,_level>=2)


static func _nearer(a:Fixture,b:Fixture)->bool:
	if a.rank==b.rank:return a.machine.id<b.machine.id
	return a.rank<b.rank


func update(view:Node3D,eye:Vector3,dt:float)->void:
	if _fixtures.is_empty():return
	_wanted.clear()
	# The detail switch can be lower than local lighting under Custom.
	# Never throw a beam once its receiver has switched to DistanceShell.
	var reach:=minf(REACH[_level],Fittings.Detail.RANGE[_detail]-4.)
	var limit:int=CAP[_level]
	for seat in _fixtures:
		var m:=seat.machine
		var flag:="trip" if m.tripped else "warn" if m.heat>=75. else "hood"
		if seat.flag!=flag:
			seat.flag=flag
			seat.mesh=drawing(flag)
		seat.chosen=false
		seat.strength=0.
		if not m.powered or not m.enabled or m.tripped or not m.commissioned:continue
		var distance:=eye.distance_to(seat.mount.origin)
		if distance>=reach:continue
		seat.strength=1.-smoothstep(reach*.71,reach,distance)
		seat.rank=distance-(RESERVE if seat.allocated else 0.)
		_wanted.append(seat)
	if _wanted.size()>limit:_wanted.sort_custom(_nearer)
	var count:=mini(limit,_wanted.size())
	for i in count:_wanted[i].chosen=true
	# Power cuts win immediately. A distance/rank hand-off first dims the
	# previous station, then reuses its dark slot. Never overrun the cap.
	for slot in _slots:
		if not slot.fixture:continue
		if slot.fixture.strength<=0.:slot.disconnect_from_seat()
		else:slot.blend(dt)
	for i in count:
		var seat:=_wanted[i]
		if seat.allocated:continue
		var idle:PoolLamp
		for slot in _slots:
			if not slot.fixture:
				idle=slot
				break
		if not idle:
			if _slots.size()>=limit:break
			idle=PoolLamp.new()
			idle.build(FIRST_BIT+_slots.size(),_lens)
			_slots.append(idle)
			view.add_child(idle)
		idle.connect_to(seat,_level>=2)
		idle.blend(dt)
