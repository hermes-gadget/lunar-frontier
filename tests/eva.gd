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


func vault(base: Vector3, side: float, resume: bool) -> void:
	var distance:=1.36 if resume else .94
	actor.warp(base+Vector3.BACK*distance*side+Vector3.UP*.05,0. if side>0. else PI)
	await walk(12)
	var start:=actor.position
	var previous:=start
	var max_step:=0.
	var apex:=0.
	var metal:int=footfalls[1]
	var time:=0.
	for i in 180:
		await physics_frame
		actor.travel(DT,Vector2.ZERO if i==0 else Vector2.RIGHT,false,i==0)
		time+=DT
		if i==0:expect(actor.rail_step!=Vector3.ZERO,"Brace at the side of the track")
		if resume and i==18:
			var pending:=actor.rail_step
			var v:=actor.velocity
			actor.warp(actor.position,actor.yaw)
			expect(actor.rail_step==Vector3.ZERO,"Recovery releases the rail")
			actor.velocity=v
			actor.resume_step(pending)
			expect(actor.rail_step==pending,"Restore a saved push before the apex")
		apex=maxf(apex,actor.position.y-start.y)
		max_step=maxf(max_step,previous.distance_to(actor.position))
		previous=actor.position
		if actor.is_on_floor():break
	expect((actor.position.z-base.z)*side<-.94 and actor.position.y<.05,"Standing jump crosses both edges of a waist-high guide")
	expect(absf(2.*Suit.BOUND/Suit.GRAVITY-time)<.04 and absf(apex-Suit.BOUND*Suit.BOUND/(2.*Suit.GRAVITY))<.017,"Vault follows the lunar arc")
	expect(max_step<.055 and absf(actor.position.x-start.x)<.01,"Continuous motion without air steering")
	expect(actor.rail_step==Vector3.ZERO and footfalls[1]==metal+1,"One metal push per crossing")
	print("Standing vault %.3f s  %.3f m high  %.3f m travel"%[time,apex,start.distance_to(actor.position)])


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
	expect(not actor.vault_available,"No conveyor hint at a hatch")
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
	for side in [1.,-1.]:
		actor.warp(base+Vector3.BACK*1.25*side+Vector3.UP*.05,0. if side>0. else PI)
		await walk(14)
		expect(not actor.vault_available,"No standing hint after warping")
		await walk(18,Vector2.UP)
		expect(not actor.vault_available,"Brief contact does not prompt")
		await walk(45,Vector2.UP)
		expect(actor.vault_available,"Sustained contact offers the standing jump on either side")
		expect(actor.rail_step==Vector3.ZERO and actor.is_on_floor() and absf(actor.position.z-base.z)>.85,"Hint changes no movement or brace state")
		await walk(2)
		expect(not actor.vault_available,"No stale crossing prompt when the player stops")
	await vault(base,1.,false)
	await vault(base,-1.,true)
	expect(misses==1,"Standing vault needs no warning")
	actor.warp(base+Vector3.BACK+Vector3.UP*.04,PI)
	await walk(12)
	await physics_frame
	actor.travel(DT,Vector2.ZERO,false,true)
	expect(actor.rail_step==Vector3.ZERO and actor.velocity.y<Suit.JUMP,"Facing away retains the usual jump")
	var crossing:=base+Vector3.LEFT*9.
	var lanes:=Node3D.new()
	stage.add_child(lanes)
	Pieces.box(Pieces.fixed(lanes,"Track"),crossing+Vector3.UP*.81,Vector3(5.,.35,1.07))
	var above:=Node3D.new()
	stage.add_child(above)
	Pieces.box(Pieces.fixed(above,"Track"),crossing+Vector3.UP*.94+Vector3.FORWARD*.08,Vector3(5.,.35,1.07))
	actor.warp(crossing+Vector3.BACK*.94+Vector3.UP*.04)
	await walk(24)
	await physics_frame
	actor.travel(DT,Vector2.ZERO,false,true)
	expect(actor.rail_step.y>1.11,"Use the higher lip when two rails overlap")
	await walk(170)
	expect(actor.position.z<crossing.z-.94 and actor.is_on_floor(),"Jump clears the nested guides")
	# The return side of an open track can sit 30 cm higher than the
	# installation grade. A nearby handhold allows a stronger push.
	var raised:=base+Vector3.RIGHT*5.5
	var edge:=Node3D.new()
	stage.add_child(edge)
	Pieces.box(Pieces.fixed(edge,"Track"),raised+Vector3.UP*1.195,Vector3(4.,.35,1.07))
	actor.warp(raised+Vector3.BACK*.94+Vector3.UP*.04)
	await walk(24)
	var start_y:=actor.position.y
	await physics_frame
	actor.travel(DT,Vector2.ZERO,false,true)
	var push:Vector3=actor.rail_step
	var lift:=actor.velocity.y+.5*Suit.GRAVITY*DT
	expect(push.y-start_y>1.35 and lift>Suit.BOUND,"Brace on the raised conveyor")
	actor.resume_step(push)
	expect(actor.rail_step==push,"Resume a reach above the standard guide")
	var maximum:=0.
	for i in 190:
		await physics_frame
		actor.travel(DT,Vector2.ZERO,false,false)
		maximum=maxf(maximum,actor.position.y-start_y)
		if actor.is_on_floor():break
	expect(absf(maximum-lift*lift/(2.*Suit.GRAVITY))<.017,"Follow the measured ballistic arc")
	expect(actor.position.z<raised.z-.94 and actor.is_on_floor(),"Clear a raised conveyor without clipping")
	# A long belt between a splitter and a depot can skim a low ridge.
	# Both rails sit below the knee probe. Test both sides of the ridge.
	var low:=base+Vector3.RIGHT*15.
	var bed:=Node3D.new()
	stage.add_child(bed)
	var guides:=Pieces.fixed(bed,"Track")
	Pieces.box(guides,low+Vector3.UP*.215,Vector3(4.,.35,1.07))
	await vault(low,1.,false)
	await vault(low,-1.,true)
	var toe:=base+Vector3.RIGHT*21.
	Pieces.box(guides,toe-Vector3.UP*.035,Vector3(4.,.35,1.07))
	actor.warp(toe+Vector3.BACK*1.36+Vector3.UP*.04)
	await walk(12)
	await physics_frame
	actor.travel(DT,Vector2.ZERO,false,true)
	expect(actor.rail_step!=Vector3.ZERO and absf(actor.velocity.z)<=Suit.WALK+.0001,"Shallow edge cannot launch the player forward")
	await walk(170)
	expect(actor.position.z<toe.z-.94 and actor.is_on_floor(),"Clear a belt at boot height")
	var high:=base+Vector3.RIGHT*10.
	var slope:=Node3D.new()
	stage.add_child(slope)
	Pieces.box(Pieces.fixed(slope,"Track"),high+Vector3.UP*.85,Vector3(5.,1.70,1.14))
	actor.warp(high+Vector3.BACK+Vector3.UP*.04)
	await walk(12)
	await walk(42,Vector2.UP)
	expect(not actor.vault_available,"No standing jump suggestion for an unreachable lip")
	await physics_frame
	actor.travel(DT,Vector2.ZERO,false,true)
	expect(actor.rail_step==Vector3.ZERO and actor.velocity.y<Suit.JUMP,"High spans remain out of reach")
	actor.look(Vector2(99.,83.))
	expect(actor.pitch>=-PI*.5 and actor.yaw<=PI and actor.yaw>=-PI,"pitch clamp")
	print("EVA  ·  %.3f s airborne, %.3f m apex, %d deck and %d soil contacts. %d failed / %d." %
			[duration,highest,footfalls[1],footfalls[0],failed,measured])
	quit(int(failed>0))
