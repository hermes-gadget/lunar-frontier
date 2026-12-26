extends SceneTree
## Hold Kestrel against actual Jolt fixtures and the splitter's own collision tile.
const Pilot:=preload("res://scripts/session/pilot.gd")
const Controls:=preload("res://scripts/input/bindings.gd")
const Geology:=preload("res://scripts/world/geology.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
const Suit:=preload("res://scripts/actors/eva.gd")
const DT:=1./60.
var pilot:=Pilot.new()
var inputs:=Controls.new()
var notes:Array[String]=[]
var errors:=0
var checks:=0


func _initialize() -> void:
	call_deferred("_run")


func check(ok:bool,why:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error("%s at %v, blocked %s, notes %s"%[why,pilot.rover.position,pilot.rover.blocked_by_rock,notes])


func drive(n:int,can_split:=true) -> void:
	for i in n:
		pilot.tick(DT,inputs,true,can_split)
		await physics_frame


func key(code:Key) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	inputs.observe(event,true)


func _run() -> void:
	var world:=Node3D.new()
	root.add_child(world)
	Solid.box(Solid.fixed(world,"Ground"),Vector3.DOWN,Vector3(80,2,80))
	Solid.box(Solid.fixed(world,"Wall"),Vector3(12,1.5,-5),Vector3(6,3,2))
	Solid.box(Solid.fixed(world,"Slope"),Vector3(-12,1,-5),Vector3(6,6,1),-.51)
	var geology:=Geology.new()
	world.add_child(geology)
	var stone:=BoxMesh.new()
	stone.size=Vector3(6,3,2)
	geology.hulls.append(stone.create_convex_shape())
	var tile:=Vector2i.ZERO
	var id:=Vector3i.ZERO
	var poses:=[[Transform3D(Basis.IDENTITY,Vector3(0,1.5,-5)),0,.2,id]]
	geology._zones[tile]=poses
	geology._collision[tile]=geology._solid_rock(poses)
	var actor:=Suit.new()
	world.add_child(actor)
	actor.make()
	actor.seat(true)
	pilot.setup(world,actor,null,null,0)
	pilot.driving=true
	pilot.unlocked=true
	pilot.rover.low_range=true
	pilot.alert.connect(func(note:String):notes.append(note))
	inputs.configure({"south":KEY_K,"use":KEY_U})

	pilot.rover.recover(Transform3D(Basis.IDENTITY,Vector3(-12,.04,0)))
	await drive(60)
	key(KEY_W)
	await drive(270)
	check(notes.is_empty() and pilot.rover.position.z< -1.,"Steep ground is not a boulder")
	inputs.clear()
	pilot.rover.recover(Transform3D(Basis.IDENTITY,Vector3(12,.04,0)))
	await drive(60)
	key(KEY_W)
	await drive(310)
	check(notes.is_empty() and pilot.rover.position.z< -1.,"Machine wall is not a boulder")
	inputs.clear()
	pilot.rover.recover(Transform3D(Basis.IDENTITY,Vector3(0,.04,0)))
	await drive(60)
	key(KEY_W)
	await drive(50)
	check(notes.is_empty(),"Ordinary start")
	await drive(305)
	check(notes.size()==1 and "Reverse (K)" in notes[0] and "exit (U)" in notes[0] and "Dismantle" in notes[0],"Pinned against a breakable rock")
	inputs.clear()
	await drive(35)
	key(KEY_W)
	await drive(180)
	check(notes.size()==1,"No repeated alert after releasing the throttle")
	inputs.clear()
	key(KEY_K)
	await drive(320)
	check(notes.size()==1 and pilot.rover.position.z>4.,"Reversing releases the obstruction")
	inputs.clear()
	pilot.rover.recover(Transform3D(Basis(Vector3.UP,PI),Vector3(0,.04,0)))
	await drive(60)
	var trigger:=InputEventJoypadMotion.new()
	trigger.axis=JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value=1.
	inputs.observe(trigger,true)
	await drive(125,false)
	Input.action_press(Controls.id("jump"))
	await drive(155,false)
	check(notes.size()==1,"Braking suppresses the cue")
	Input.action_release(Controls.id("jump"))
	pilot.charge=0.
	await drive(125,false)
	check(notes.size()==2 and "battery" in notes[-1],"Zero charge produces only the battery warning")
	pilot.charge=32.
	await drive(245,false)
	check(notes.size()==3 and "Pull forward (RT)" in notes[-1] and "Dismantle" not in notes[-1],"Reverse pin on gamepad before the splitter unlocks")
	check(geology.clear_rock(id),"The same rock can be cleared")
	await drive(245)
	check(pilot.rover.position.z< -6. and notes.size()==3,"Clear road")
	print("Kestrel obstruction. Checks ",checks,"  Errors ",errors)
	quit(int(errors>0))
