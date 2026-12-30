extends SceneTree
## Reproducible service lines, independent of a pilot's private save.
const Actor:=preload("res://scripts/actors/eva.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
const Visor:=preload("res://scripts/frontier/ui/visor.gd")
const FRAME:=1./60.
class Yard extends Node3D:
	var actor:=Actor.new()
	var pilot:={"pin":{}}
	var caches:={}

var yard:=Yard.new()
var engineer:=yard.actor
var checks:=0
var failed:=0

func _initialize():_run.call_deferred()

func check(pass_test:bool,note:String)->void:
	checks+=1
	if not pass_test:
		failed+=1
		push_error(note)

func move(ticks:int,direction:Vector2,slow:=false,jump:=false):
	for i in ticks:
		await physics_frame
		engineer.travel(FRAME,direction,false,jump,slow,true)

func groups()->void:
	var visor:=Visor.new()
	visor.w=yard
	for i in 25:
		yard.caches[i]={"id":i,"pos":Vector3(float(i/5)*10.,.25*(i%5),0),"rescue":false}
	yard.caches[30]={"id":30,"pos":Vector3.RIGHT*700.,"rescue":true}
	yard.caches[31]={"id":31,"pos":Vector3.RIGHT*500.,"rescue":false}
	yard.pilot.pin={"id":1}
	var labels:=visor.cargo_groups()
	check(labels.size()==4 and labels[0].rescue and labels[0].pos.x==700.,"Always keep a remote recovery case")
	check(labels[1].count==4 and labels[2].count==5 and labels[3].count==5,"Stack dropped markers and exclude an existing pin")
	check(yard.caches.size()==27,"Marker limits do not merge inventory")
	for i in 5:
		yard.caches[40+i]={"id":40+i,"pos":Vector3.BACK*[282.,272.,278.,90.,801.][i],"rescue":true}
	labels=visor.cargo_groups()
	check(labels.size()==4 and labels[0].id==43 and labels[0].count==1,"Show only the nearest lost pack alongside stacked cargo")
	check(labels[1].count==4 and yard.pilot.pin.id==1,"Unrelated pin and cargo stay separate")
	yard.caches[45]={"id":45,"pos":Vector3.BACK*90.,"rescue":true}
	labels=visor.cargo_groups()
	check(labels[0].count==2 and labels[0].id==45,"The newer serial identifies a stack at the same spot")
	yard.pilot.pin={"id":44}
	var before:=yard.caches.duplicate(true)
	labels=visor.cargo_groups()
	check(labels.size()==3 and labels.all(func(g):return not g.rescue),"A chosen lost pack replaces all automatic recovery bearings")
	check(yard.pilot.pin.id==44 and before==yard.caches,"Tracking lost equipment cannot mutate any case or pin")
	yard.pilot.pin.clear()
	yard.caches.erase(43)
	yard.caches.erase(45)
	check(visor.cargo_groups()[0].id==41,"The next nearest case returns after collection")
	visor.free()

func belt_pocket():
	# Drop between the side of a real-size sled, a service elbow and
	# the wall of a machine. The gap fits the suit but not a rising pack.
	var origin:=Vector3.RIGHT*14.
	var works:=Node3D.new()
	yard.add_child(works)
	var deck:=Solid.fixed(works,"Deck")
	var line:=Solid.fixed(works,"Line")
	var rail:=Solid.fixed(works,"Track")
	var cell:=Solid.fixed(works,"Cell")
	Solid.box(deck,origin+Vector3.DOWN*.2,Vector3(17.,.4,14.))
	var elbow:=origin+Vector3(0.,1.01,.58)
	Solid.strut(line,elbow+Vector3.LEFT*3.,elbow+Vector3.RIGHT,.145)
	Solid.strut(line,elbow+Vector3.RIGHT,elbow+Vector3(1.,0.,-5.),.145)
	Solid.box(rail,origin+Vector3(0.,.62,-.94),Vector3(8.,.35,1.07))
	Solid.box(rail,origin+Vector3(-1.51,.62,0.),Vector3(1.07,.35,5.))
	Solid.box(cell,origin+Vector3(1.32,1.,-.25),Vector3(1.6,2.,1.5))
	engineer.warp(origin+Vector3.UP*1.02)
	await move(90,Vector2.ZERO)
	check(engineer.is_on_floor() and not engineer.crouched,"Drop into the open service pocket")
	await move(38,Vector2.UP,true)
	await move(30,Vector2.UP)
	check(engineer.crouched and engineer.position.z>-.10,"The pack cannot stand into the return line")
	check(engineer.vault_available,"Offer a folded vault when pressing against the belt")
	await move(1,Vector2.UP,true,true)
	await move(12,Vector2.ZERO)
	check(engineer.is_on_floor() and engineer.rail_step==Vector3.ZERO,"Holding Precision keeps both boots planted")
	await move(1,Vector2.UP,false,true)
	check(engineer.velocity.y>0. and engineer.rail_step.z<0. and engineer.crouched,"Jump against the guide with the pack folded")
	await move(59,Vector2.UP)
	check(not engineer.is_on_floor() and engineer.position.y>1. and engineer.position.z<-.45 and engineer.crouched,"A physical arc clears the guide without extending the pack")
	await move(116,Vector2.UP)
	check(engineer.is_on_floor() and engineer.position.z< -2. and not engineer.crouched,"Land and stand on the far side without rescue")
	for offset:float in [0.,-.92]:
		var ceiling:=Solid.box(cell,origin+Vector3(0.,1.62,offset),Vector3(2.,.12,.64))
		engineer.warp(origin+Vector3.UP*.01)
		engineer.resume_crouch(true)
		await move(40,Vector2.UP)
		await move(1,Vector2.UP,false,true)
		await move(22,Vector2.UP)
		check(engineer.crouched and not engineer.vault_available and engineer.is_on_floor() and engineer.position.z>-.10,"Keep the ascent and landing clear of a low roof")
		ceiling.queue_free()
		await physics_frame

func _run():
	root.add_child(yard)
	yard.add_child(engineer)
	engineer.make()
	var floor_body:=Solid.fixed(yard,"Deck")
	Solid.box(floor_body,Vector3.DOWN*.2,Vector3(12.,.4,24.))
	var pipe:=Solid.fixed(yard,"Line")
	Solid.strut(pipe,Vector3(-4,1.7,0),Vector3(4,1.7,0),.145)
	Solid.strut(pipe,Vector3(-4,1.13,-4),Vector3(4,1.13,-4),.145)
	engineer.warp(Vector3.BACK*2.1)
	await move(30,Vector2.ZERO)
	groups()
	await move(110,Vector2.UP)
	check(engineer.position.z>.35 and engineer.pipe_contact>0.,"Standing obstruction and precision hint")
	await move(39,Vector2.UP,true)
	await move(25,Vector2.ZERO)
	check(absf(engineer.position.z)<.38 and engineer.crouched,"Do not stand into the pipe")
	check(engineer.shape.position.y==Actor.DUCK_HEIGHT*.5 and absf(engineer.eye_transform().origin.y-.94)<.04,"Feet stable and head inside capsule")
	await move(20,Vector2.ZERO,false,true)
	check(engineer.crouched and absf(engineer.position.y)<.04,"No jump through an overhead pipe")
	await move(40,Vector2.DOWN)
	await move(20,Vector2.ZERO)
	check(not engineer.crouched and is_equal_approx(engineer.shape.shape.height,Actor.HEADROOM),"Stand on reversing")
	await move(260,Vector2.UP,true)
	check(engineer.crouched and engineer.position.z> -3.7 and engineer.position.z< -3.2,"Even a crouched engineer cannot pass a low pipe")
	check(engineer.tucked and engineer.line_blocked>0. and not engineer.overhead_cable,"Explain a genuinely low tube")
	check(is_equal_approx(engineer.shape.shape.height,Actor.TUCK_HEIGHT) and is_equal_approx(engineer.shape.shape.radius,Actor.RADIUS),"Full suit width at the lowest stance")
	await move(30,Vector2.ZERO)
	# The rounded top of the shortened capsule can get closer to this
	# low pipe than straight shoulders. Check both sides of that limit.
	check(engineer.crouched and 4.+engineer.position.z<Actor.RADIUS+.145,"Protect the shoulders on release")
	await move(16,Vector2.DOWN)
	await move(20,Vector2.ZERO)
	check(not engineer.crouched and 4.+engineer.position.z>Actor.RADIUS+.145,"Stand once clear of the lower line")
	check(not engineer.tucked and engineer.line_blocked<=0.,"Clear the low-span warning when retreating")
	engineer.resume_crouch(true,true)
	engineer.seat(true)
	check(not engineer.crouched and not engineer.tucked and is_equal_approx(engineer.shape.shape.height,Actor.HEADROOM),"Check exits with standing dimensions")
	engineer.seat(false)
	engineer.resume_crouch(true)
	engineer.warp(Vector3.RIGHT*2.)
	check(not engineer.crouched,"Clear posture on rescue")
	# The outlet is high enough that the suit rounds under the shoulder
	# of the pipe. Jolt classifies this contact as ceiling, not wall.
	Solid.strut(pipe,Vector3(-4,2.004,5.),Vector3(4,2.004,5.),.145)
	engineer.warp(Vector3.BACK*6.75)
	await move(30,Vector2.ZERO)
	await move(95,Vector2.UP)
	check(engineer.is_on_ceiling() and engineer.is_on_floor() and not engineer.is_on_wall(),"Helmet-only line contact")
	check(engineer.position.z>5. and engineer.pipe_contact>0.,"A high outlet still hints at crouching")
	await move(28,Vector2.UP,true)
	check(engineer.crouched and engineer.pipe_contact<=0.,"Clear hint as helmet drops")
	await move(55,Vector2.UP,true)
	await move(25,Vector2.ZERO)
	check(not engineer.crouched and engineer.position.z<4. and engineer.pipe_contact<=0.,"No stale obstruction after crossing")
	check(not engineer.overhead_cable,"An untagged service tube uses the pipe hint")
	pipe.set_meta(&"power_line",true)
	await move(103,Vector2.DOWN)
	check(engineer.overhead_cable and engineer.pipe_contact>0.,"Recognise a power cable from the reverse side")
	engineer.warp(Vector3.RIGHT*2.)
	check(not engineer.overhead_cable and engineer.pipe_contact<=0.,"Rescue resets line hints")
	engineer.warp(Vector3.BACK*2.1)
	await move(30,Vector2.ZERO)
	await move(326,Vector2.UP,true)
	check(engineer.overhead_cable and engineer.line_blocked>0.,"Low cable uses the same full-width check")
	Solid.column(pipe,Vector3(0.,1.5,8.),.112,3.)
	engineer.warp(Vector3.BACK*9.3)
	await move(30,Vector2.ZERO)
	await move(57,Vector2.UP)
	check(engineer.position.z>8.4 and engineer.pipe_contact<=0.,"A power mast cannot be ducked under")
	await move(42,Vector2.UP,true)
	check(not engineer.tucked and engineer.line_blocked<=0.,"No false knee tuck or warning at a mast")
	Solid.strut(pipe,Vector3(-3.,.48,10.),Vector3(3.,.62,10.),.145)
	engineer.warp(Vector3.BACK*11.4)
	await move(30,Vector2.ZERO)
	await move(85,Vector2.UP,true)
	check(engineer.position.z>10.45 and not engineer.tucked and engineer.line_blocked<=0.,"A knee-high tube stays solid without an overhead hint")
	engineer.warp(Vector3.FORWARD*.58)
	engineer.resume_crouch(true)
	await move(25,Vector2.ZERO)
	check(engineer.crouched,"A clear helmet cannot raise the pack into a pipe behind the pilot")
	await move(28,Vector2.UP)
	check(not engineer.crouched,"Stand after the pack clears")
	await belt_pocket()
	print("Suit clearance   %d checks   %d failures"%[checks,failed])
	quit(1 if failed else 0)
