extends "res://tests/frontier/first_light.gd"
## Two real service tubes, the EVA movement controller and the actual
## pressure suit. Measure the rigid shell and pack vertices in motion.
const Actor:=preload("res://scripts/actors/eva.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
const Fittings:=preload("res://scripts/frontier/industry/fittings.gd")
const Boots:=preload("res://scripts/crew/field_lower.gd")
const Hands:=preload("res://scripts/crew/field_hands.gd")
const Body:=preload("res://scripts/crew/field_body.gd")
const STEP:=1./60.
var scene:=Node3D.new()
var actor:=Actor.new()
var eye:=Camera3D.new()
var observer:=Camera3D.new()
var boots:=Boots.new()
var hands:=Hands.new()
var suit:=Body.new()
var lamp:=SpotLight3D.new()
var gear:={}
var worst:={}
var peaks:={}
var low:=false
var tucked:=0
var centre:=Vector2(1.34,0.)
var shown:=Body.View.SURVEY
var shadow_cost:=PackedInt32Array()

func _setup()->void:
	root.add_child(scene)
	var deck:=Solid.fixed(scene,"Deck")
	var top:=Vector3.DOWN*.25
	var slab:=Vector3(14.,.5,14.)
	Solid.box(deck,top,slab)
	var kit:=Fittings.new()
	kit.put("box","alloy",top,slab)
	kit.flush(scene)
	for p:Vector2 in [centre,Vector2(1.17,-3.)]:
		var pipe:=PackedVector3Array([Vector3(-4.,p.x,p.y),Vector3(4.,p.x,p.y)])
		scene.add_child(kit.route({"kind":"pipe","id":41,"path":pipe}))
	var sun:=DirectionalLight3D.new()
	sun.light_energy=1.66
	sun.light_cull_mask=1
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=12.
	scene.add_child(sun)
	sun.look_at(Vector3(-.5,-.54,-.35))
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("101727")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b3c7e3")
	env.ambient_light_energy=.56
	world.environment=env
	scene.add_child(world)
	scene.add_child(actor)
	actor.make()
	actor.warp(Vector3.BACK*2.)
	scene.add_child(eye)
	eye.add_child(lamp)
	hands.setup(eye,0)
	boots.setup(actor,eye,0)
	suit.setup(actor,boots,hands,lamp)
	scene.add_child(observer)
	observer.current=true
	observer.fov=40.
	for part:StringName in [&"Helmet",&"Rucksack"]:
		var mesh:Mesh=suit._layers[part].mesh
		var points:=PackedVector3Array()
		for s in mesh.get_surface_count():points.append_array(mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
		var joint:=suit.skeleton.find_bone("Head" if part==&"Helmet" else "Chest")
		gear[part]=[joint,suit.skeleton.get_bone_global_rest(joint).affine_inverse()*points]
		worst[part]=INF
		peaks[part]=0.

func _check_gear()->void:
	if absf(actor.position.z-centre.y)>.72:return
	for part in gear:
		var item:Array=gear[part]
		var pose:=suit.skeleton.global_transform*suit.skeleton.get_bone_global_pose(item[0])
		var points:PackedVector3Array=pose*item[1]
		var closest:=INF
		var peak:=-INF
		for vertex in points:
			var d:=Vector2(vertex.y,vertex.z)-centre
			closest=minf(closest,d.length_squared())
			peak=maxf(peak,vertex.y)
		var gap:=sqrt(closest)-.145
		if gap<worst[part]:
			worst[part]=gap
			peaks[part]=[actor.position.z,actor.shape.shape.height,peak,eye.position.y]

func _step(direction:Vector2,precision:bool)->void:
	await physics_frame
	actor.travel(STEP,direction,false,false,precision,true)
	eye.transform=actor.eye_transform()
	hands.sample(STEP,actor,false,shown==Body.View.SHADOW,1.)
	var started:=Time.get_ticks_usec()
	boots.sample(STEP,shown==Body.View.SHADOW,false,true,shown==Body.View.SURVEY)
	suit.sample(STEP,shown,boots,hands,actor.pitch)
	if shown==Body.View.SHADOW:shadow_cost.append(Time.get_ticks_usec()-started)
	if actor.tucked:tucked+=1
	low=low or actor.line_blocked>0.
	_check_gear()

func _shot(label:String,at:Vector3,focus:Vector3)->void:
	if not images:return
	observer.position=at
	observer.look_at(focus)
	RenderingServer.render_loop_enabled=true
	await capture(label)
	RenderingServer.render_loop_enabled=false

func _distance(label:String)->void:
	print("GEAR ",label," minimum clearance ",worst," near [z, capsule, crown, eye] ",peaks)
	for part in worst:
		verify(worst[part]>=0. and worst[part]<.5,label+" clears "+part)
		worst[part]=INF

func exercise()->void:
	_setup()
	for i in 30:await _step(Vector2.ZERO,false)
	await _shot("01-upright",Vector3(3.,1.3,3.3),Vector3(0.,.95,2.))
	var passing:=false
	for i in 190:
		# Release beneath the pipe. The last centimetres of the pack
		# swing beyond the rounded capsule as the knees straighten.
		await _step(Vector2.UP,not passing)
		if actor.position.z< -1.36:break
		if passing or actor.position.z>.03:continue
		passing=true
		verify(actor.tucked and actor.is_on_floor(),"Tuck while walking through a narrow span")
		for leg in boots.legs:
			verify(absf(leg.hip.distance_to(leg.knee)-leg.a)<.001 and absf(leg.knee.distance_to(leg.ankle)-leg.b)<.001,"Bend both leg segments without scaling")
		verify(eye.position.y>.76 and eye.position.y<.86,"Visor remains at the tucked sight line")
		await _shot("02-under",Vector3(2.8,.62,1.05),Vector3(0.,.69,0.))
		await _shot("02-front",Vector3(1.5,.7,-2.4),Vector3(0.,.69,0.))
	for i in 36:await _step(Vector2.ZERO,false)
	verify(passing and actor.position.z< -1. and not actor.crouched,"Walk through 1.195 m")
	verify(tucked>10 and not low,"No false low-span warning")
	_distance("through")
	centre=Vector2(1.17,-3.)
	for i in 122:await _step(Vector2.UP,true)
	verify(actor.line_blocked>0. and actor.tucked and actor.position.z> -2.9,"Stay out of 1.025 m")
	await _shot("03-low",Vector3(2.6,.84,-1.5),Vector3(0.,.7,-2.72))
	shown=Body.View.SHADOW
	for i in 22:await _step(Vector2.UP,false)
	verify(actor.tucked and actor.line_blocked>0.,"Release is not a collision bypass")
	for part in Body.EVA:
		var mesh:MeshInstance3D=suit._layers[part]
		verify(mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and not (mesh.layers&lamp.shadow_caster_mask),"Shadow and helmet lamp "+part)
	for i in 27:await _step(Vector2.DOWN,false)
	for i in 40:await _step(Vector2.ZERO,false)
	verify(not actor.crouched and not actor.tucked and actor.line_blocked<=0.,"Back out safely")
	_distance("reverse")
	centre=Vector2(1.34,0.)
	tucked=0
	for i in 175:await _step(Vector2.DOWN,true)
	for i in 36:await _step(Vector2.ZERO,false)
	verify(tucked>10 and not actor.crouched and actor.position.z>.85,"Cross from the other side with the pack leading")
	_distance("backwards")
	eye.current=true
	actor.look(Vector2(-.96,.52))
	for i in 20:await _step(Vector2.ZERO,false)
	if images:
		RenderingServer.render_loop_enabled=true
		await capture("04-helmet")
		RenderingServer.render_loop_enabled=false
	actor.look(Vector2(0.,.75))
	for i in 32:await _step(Vector2.ZERO,true)
	verify(boots.visible and actor.crouched and not actor.tucked,"See both boots while crouching normally")
	if images:
		RenderingServer.render_loop_enabled=true
		await capture("05-boots")
		RenderingServer.render_loop_enabled=false
	suit.sample(STEP,Body.View.OFF,boots,hands,0.)
	verify(not suit.visible,"No duplicate when seated")
	shadow_cost.sort()
	print("Boot and shadow pose   median ",shadow_cost[shadow_cost.size()/2]," μs on CPU")
	scene.free()
	await process_frame
	print("Service passage   ",checks," checks   ",failures," failures")
	quit(int(failures>0))
