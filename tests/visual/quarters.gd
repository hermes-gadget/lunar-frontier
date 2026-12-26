extends "res://tests/visual/continuity.gd"
## Fixture for a completed pressure string. The camera and walker are the
## normal field player. Other tests cover manual placement in a new campaign.
const Grid := preload("res://scripts/sim/grid.gd")
var home:=0
var bunks:=0
var lab:=0
var base:=Vector3.ZERO
var seen: Dictionary={}


func install(kind: String, p: Vector3, yaw:=0.) -> int:
	var id: int=game.yard.construct(kind,p,yaw)
	check(id>0,kind+" / "+game.yard.last_error)
	return id


func through(target: float, id: String) -> void:
	var goal:=base+Vector3(.0,.9,target)
	var towards: float=signf(goal.z-game.actor.position.z)
	await face(goal+Vector3.UP*1.54)
	key(KEY_W,true)
	var last:=steps
	while steps-last<690 and (goal.z-game.actor.position.z)*towards>0.35:
		await tick(3)
		var c: Dictionary=game.yard.units[home].lock
		check(c.outer<.0001 or c.inner<.0001,"Airlock isolation")
		if not game.camp.door_status.is_empty(): seen[game.camp.door_status.left(5)]=true
	key(KEY_W,false)
	await tick(45)
	print("Walked to ",id," | ",game.actor.position," | ",game.camp.zone,"  ",game.camp.door_status)
	check(absf(game.actor.position.z-goal.z)<.46,"Walk through "+id)
	capture(id)


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	while root_app.loading: await tick(2)
	game=root_app.world
	await tick(10)
	home=install("hearth",Vector3(17.,0.,-8.))
	if home<0:
		await root_app.shutdown(1)
		return
	base=game.yard.units[home].position
	var bad: Dictionary=game.yard.preview("workshop",Vector3.ZERO,0.)
	check(not bad.ok and "collar" in bad.message,"No disconnected laboratory")
	bunks=install("crew_wing",base+Vector3.BACK*9.1,.5)
	lab=install("workshop",base+Vector3.BACK*20.2,.7)
	if failed:
		await root_app.shutdown(1)
		return
	check(game.yard.units[bunks].position==base+Vector3.BACK*10.,"C02 snapped to H01")
	check(game.yard.units[lab].yaw==game.yard.units[home].yaw,"W03 snap yaw")
	check(game.yard.dismantle(home)<0,"No exposure by detaching living room")
	check(game.yard.dismantle(bunks)<0,"No exposure by detaching crew wing")
	var pv1:=install("solar",Vector3(99,0,-76),Grid.face_sun(0.))
	var pv2:=install("solar",Vector3(101,0,-84),Grid.face_sun(180.))
	check(game.yard.wire(pv1,pv2)>0,"Feed link")
	check(game.yard.wire(home,pv1)>0,"Primary cable")
	var outside: Vector3=game.field.ground(Vector2(base.x+9.5,base.z-15.))
	game.actor.warp(outside+Vector3.UP*.16)
	game.visor.compact=true
	await tick(5)
	await face(base+Vector3(0,2.,.4))
	await tick(131)
	check(game.actor.position.distance_to(outside)<1.,"Stable engineer footing")
	check((-game.camera.basis.z).dot(game.camera.position.direction_to(base+Vector3(0,2.,.4)))>.99,"Aim through visor")
	capture("erect")
	await tick(300)
	capture("corridor")
	check(game.camp.effects.is_empty(),"Finish reveal")
	check(game.yard.units[lab].powered,"Rear collar power bus")
	game.actor.warp(base+Vector3(0.,.025,-14.2),PI)
	await tick(32)
	game.oxygen=.68
	await through(.6,"hab")
	check(game.camp.zone=="habitat","Hearth volume")
	await through(8.3,"enter_bunks")
	check(game.camp.zone=="crew_wing","C02 volume")
	await face(base+Vector3(-2.75,1.98,10.))
	await tick(8)
	capture("before")
	check(game.camp.residents==3,"Sandbox assigns a crew to the built quarters")
	check(game.provisions.enrolled==3,"Shared stores ready")
	capture("after")
	await through(12.3,"crew")
	await face(base+Vector3(-2.63,1.75,6.54))
	await tick(5)
	capture("mess")
	await face(base+Vector3(2.6,1.91,8.2))
	await tick(5)
	capture("berth")
	await through(16.6,"enter_lab")
	check(game.camp.zone=="workshop","W03 volume")
	await face(base+Vector3(0,2.16,23.))
	await tick(5)
	capture("workshop")
	await through(20.2,"test_rig")
	await face(base+Vector3(-2.8,2.22,21.))
	await tick(6)
	capture("nursery")
	check(game.camp.pressure>.95 and game.oxygen>.95,"Sealed environment refills suit")
	check(game.yard.units[lab].lock.rear==0.,"Never open a rear hatch into vacuum")
	tap(KEY_F5)
	await tick(4)
	await quickload()
	check(game.camp.rigs.size()==5 and game.camp.zone=="workshop","Restore pressure string")
	await through(12.3,"aft")
	await through(2.6,"through")
	await through(-6.62,"airlock")
	check(game.camp.zone=="airlock","Airlock volume")
	await tick(310)
	var c: Dictionary=game.yard.units[home].lock
	check(c.inner==0. and c.outer==1.,"Lock waits to exit without cycling")
	await through(-14.4,"exit")
	check(game.camp.zone=="","Vacuum outside")
	print("Automatic lock transitions ",seen)
	print("Collars, lighting, atmosphere and walkable extensions. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
