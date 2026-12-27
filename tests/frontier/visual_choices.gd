extends "res://tests/frontier/roadheader.gd"
## Apply custom values on either side of installation. The lights and
## steering gear must respond even while the operator remains seated.
const Options:=preload("res://scripts/core/options.gd")
var prefs:=Options.new()

func shadows(enabled:bool)->bool:
	if not w.freight.rover or w.freight.rover.art.lights.is_empty():return false
	for lamp in w.freight.rover.art.lights:
		if lamp.shadow_enabled!=enabled:return false
	return w.lamp.shadow_enabled==enabled

func configure(surface:int,stones:int,lamps:int,gloves:bool)->void:
	prefs.data.preset=4
	prefs.data.detail=0
	prefs.data.relief=surface
	prefs.data.debris=stones
	prefs.data.lights=lamps
	prefs.data.view_hands=gloves
	prefs.world_effects(w,true)
	w.geo.follow(w.actor.position)
	check(w.geo._quality==surface and w.geo._galleries._quality==surface,"Terrain and cavern detail follow the relief setting")
	check(w.geo._geology._level==stones,"Outcrop quality follows the debris setting")

func verify_early_settings()->void:
	var region:=preload("res://scripts/frontier/geo/region.gd").new()
	region.set_quality(0,2)
	region.configure(115810,0)
	root.add_child(region)
	check(region._quality==0 and region._galleries._quality==0 and region._geology._level==2,"Set rock detail before the initial stream")
	region.free()

func _run()->void:
	verify_early_settings()
	controls.configure()
	root.add_child(mix)
	mix.library.clear()
	_world()
	prefs.defaults()
	prefs.native=false
	configure(0,0,3,false)
	var geology=w.geo._geology
	var nearby:Dictionary=geology._physical.duplicate()
	var low:int=geology._zones.size()
	var grid=w.geo._surface._grid
	var state:=w.geo.snapshot()
	configure(0,3,3,false)
	var high:int=geology._zones.size()
	print("Rock batches at Low and Ultra   ",low," / ",high)
	check(high>low*2,"More distant rock batches at high debris quality")
	check(w.geo._surface._grid==grid,"Rock detail alone keeps the existing terrain mesh")
	check(not nearby.is_empty() and nearby==geology._physical,"Retain local rock collision bodies")
	configure(2,0,3,false)
	check(geology._zones.size()==low and w.geo._surface._grid!=grid,"Return to the Low rock radius with High terrain")
	check(w.geo.snapshot()==state,"Drawing changes never alter geology records")
	var id:=w.allocate()
	var vehicle:={"id":id,"kind":"kestrel","pos":w.actor.position+Vector3(6,0,0),"yaw":0}
	w.freight.install(vehicle)
	check(shadows(true),"New Kestrel obeys lamp setting independently of model detail")
	w.freight.chase=false
	w.freight.board(id)
	w.freight.drive(1./60.,false)
	var wheel=w.freight.hands
	check(w.freight.driving and wheel.yoke!=null,"Board the new rover")
	check(not wheel.visible,"Hide suit at the wheel")
	var neutral:Transform3D=wheel.yoke.transform
	wheel.sample(.7,0.,false,true)
	check(not wheel.visible and not wheel.yoke.transform.is_equal_approx(neutral),"The physical yoke still turns with hidden gloves")
	wheel.sample(0.,0.,false,true)
	configure(0,0,0,true)
	w.freight.drive(1./60.,false)
	check(not shadows(true) and shadows(false),"Disable vehicle and helmet shadows together")
	check(wheel.visible,"Show cockpit gloves without moving the wheel")
	w.freight.switch_view()
	w.freight.drive(1./60.,false)
	check(not wheel.visible,"No steering rig in chase mode")
	configure(0,0,2,false)
	w.freight.switch_view()
	w.freight.drive(1./60.,false)
	check(not wheel.visible and shadows(true),"Visible lights and hidden gloves survive a camera change")
	w.free()
	mix.stand_down()
	mix.queue_free()
	await process_frame
	print("%d independent graphics checks · %d failures"%[checks,failures])
	quit(1 if failures else 0)
