extends SceneTree
## Exercise the player capsule against the actual hatch and proxy surfaces.
const Suit := preload("res://scripts/actors/eva.gd")
const Craft := preload("res://scripts/structures/lander.gd")
const Home := preload("res://scripts/structures/hearth.gd")
const Pieces := preload("res://scripts/structures/solid.gd")
const DT := 1./60.
var actor := Suit.new()
var ship := Craft.new()
var hab := Home.new()
var failed := 0
var measured := 0
var misses := 0
var footfalls := [0,0]


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, what: String) -> void:
	measured += 1
	if not ok:
		failed += 1
		push_error("%s at %v" % [what,actor.position])


func walk(ticks: int, move := Vector2.ZERO, run := false) -> void:
	for i in ticks:
		await physics_frame
		actor.travel(DT,move,run,false)


func _step(_foot: Vector3, _normal: Vector3, _left: bool, metal: bool, _force: float) -> void:
	footfalls[int(metal)] += 1


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	Pieces.box(Pieces.fixed(stage,"Bedrock"),Vector3(0,-2,0),Vector3(180,4,180))
	stage.add_child(ship)
	ship.make()
	ship.fit_physics()
	stage.add_child(hab)
	hab.position = Vector3(-30,0,0)
	hab.make()
	hab.fit_physics()
	stage.add_child(actor)
	actor.make()
	actor.step.connect(_step)
	actor.rail_miss.connect(func():misses+=1)
	actor.warp(ship.BERTH)
	await walk(12)
	expect(is_equal_approx(Suit.GRAVITY, float(ProjectSettings.get_setting("physics/3d/default_gravity"))),"gravity")
	expect(actor.is_on_floor() and absf(actor.position.y-2.4)<.01,"landing deck")
	expect(actor.floor_is_deck,"landing material")
	await walk(175,Vector2.UP)
	expect(actor.position.z>-5.1 and actor.position.z<-4.2,"closed landing hatch blocks")
	ship.set_hatch(1.)
	await walk(320,Vector2.UP)
	expect(actor.position.z<-15. and absf(actor.position.y)<.01,"walk down to bench")
	expect(not actor.floor_is_deck,"soil material")
	expect(footfalls[0]>0 and footfalls[1]>0,"metal/soil footsteps")
	await walk(18)
	actor.yaw = PI
	await walk(348,Vector2.UP)
	expect(actor.position.z>-5. and actor.position.y>2.39,"walk up landing ramp")
	actor.warp(Vector3(-30,.05,-16),PI)
	await walk(240,Vector2.UP)
	expect(actor.position.z< -8.5 and actor.position.z>-9.1 and absf(actor.position.y-(actor.position.z+12.6)*.225)<.024,"walk up lock ramp")
	hab.set_doors(0.,1.)
	await walk(127,Vector2.UP)
	expect(hab.zone(actor.position)=="airlock" and actor.position.z< -4.9,"inside lock")
	hab.set_doors(1.,0.)
	await walk(200,Vector2.UP)
	expect(hab.zone(actor.position)=="habitat" and actor.position.z>1.,"walk between workstations")
	await walk(340,Vector2.DOWN)
	expect(actor.position.z<-6.9 and actor.position.z>-8.45,"inside return")
	actor.warp(Vector3(30,.03,10))
	await walk(10)
	await walk(70,Vector2.UP)
	var p0 := actor.position
	var initial := actor.velocity.z
	var highest := 0.
	var duration := 0.
	for i in 150:
		await physics_frame
		actor.travel(DT,Vector2.RIGHT,true,i==0)
		duration += DT
		highest = maxf(highest,actor.position.y-p0.y)
		if actor.is_on_floor(): break
	var expected := 2.*Suit.JUMP/Suit.GRAVITY
	expect(absf(duration-expected)<.035,"uncorrected lunar air time")
	expect(absf(highest-Suit.JUMP*Suit.JUMP/(2.*Suit.GRAVITY))<.017,"jump apex")
	expect(absf(actor.position.x-p0.x)<.24 and absf((actor.position.z-p0.z)-initial*duration)<.23,"flight path")
	actor.warp(Vector3(4.,.06,35.))
	await walk(12)
	await walk(62,Vector2.UP,true)
	p0=actor.position
	initial=actor.velocity.z
	var base:=p0+Vector3.FORWARD*6.16
	Pieces.box(Pieces.fixed(stage,"Track"),base+Vector3.UP*.535,Vector3(5.,1.07,1.14))
	var peak:=0.
	var flight:=0.
	for i in 180:
		await physics_frame
		actor.travel(DT,Vector2.UP,true,i==0)
		flight+=DT
		peak=maxf(peak,actor.position.y-p0.y)
		if actor.is_on_floor():break
	expect(absf(flight-2.*Suit.BOUND/Suit.GRAVITY)<.035,"running lunar bound")
	expect(absf(peak-Suit.BOUND*Suit.BOUND/(2.*Suit.GRAVITY))<.017,"running apex")
	expect(absf(actor.position.z-p0.z-initial*flight)<.23,"full stride clears a 1.07 m empty rail")
	print("Running jump  %.3f s  %.3f m high  %.3f m range"%[flight,peak,p0.z-actor.position.z])
	expect(misses==0,"Clear rail without a warning")
	actor.warp(base+Vector3.BACK*3.+Vector3.UP*.05)
	await walk(12)
	await walk(30,Vector2.UP,true)
	await physics_frame
	actor.travel(DT,Vector2.UP,true,true)
	await walk(145,Vector2.UP,true)
	expect(misses==1 and actor.position.z>base.z,"Short run-up hits the rail exactly once")
	await walk(40,Vector2.UP,true)
	expect(misses==1,"No extra warning on foot")
	actor.look(Vector2(99.,83.))
	expect(actor.pitch>=-PI*.5 and actor.yaw<=PI and actor.yaw>=-PI,"pitch clamp")
	print("EVA  ·  %.3f s airborne, %.3f m apex, %d deck and %d soil contacts. %d failed / %d." %
			[duration,highest,footfalls[1],footfalls[0],failed,measured])
	quit(int(failed>0))
