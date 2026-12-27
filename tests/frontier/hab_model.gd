extends SceneTree
const Hab:=preload("res://scripts/frontier/hab/habitat.gd")
const View:=preload("res://scripts/frontier/hab/view.gd")
const Eva:=preload("res://scripts/actors/eva.gd")
var h:=Hab.new()
var display:=View.new()
var n:=0
var failures:=0
func check(value:bool,description:String)->void:
	n+=1
	if not value:
		failures+=1
		push_error(description)

func _initialize()->void:
	_start.call_deferred()

func _start()->void:
	root.add_child(display)
	var id:=0
	var origin:=Vector3(0,.9,0)
	for kind in h.catalog:
		id+=1
		var pos:=origin if id==1 else Vector3(32.*id,1,0)
		h.place({"kind":kind,"id":id,"pos":pos,"yaw":id%3 if id>1 else 0,"color":id%7})
	h.place({"kind":"corridor","id":101,"pos":origin+Vector3.BACK*7})
	h.tick(15)
	display.setup(h)
	await physics_frame
	check(display.models.size()==h.pieces.size(),"all models spawn")
	for key in h.pieces:
		var obj=display.models[key]
		check(obj.find_children("*","MeshInstance3D",true,false).size()>0,h.pieces[key].kind+" visible")
		var proxies=obj.find_children("*","CollisionObject3D",true,false)
		check(proxies.size()>0,h.pieces[key].kind+" collidable")
		for body in proxies:
			check(body.get_meta("piece_id")==key,h.pieces[key].kind+" pickable")
	var eva:=Eva.new()
	root.add_child(eva)
	eva.make()
	eva.warp(origin+Vector3(0,-.8,-12.28),PI)
	h.interact(1,eva.position)
	for i in 192:
		await physics_frame
		h.tick(1./60.,{},[eva.position])
		var move:=Vector2.UP if eva.position.z< -7.33 else Vector2.ZERO
		eva.travel(1./60.,move,false,false)
	check(h.chamber_at(eva.position)==1,"walk up ramp and enter lock "+str(eva.position))
	h.interact(1,eva.position)
	for i in 180:
		await physics_frame
		h.tick(1./60.,{},[eva.position])
	check(h.breathable(eva.position),"pressurise occupied chamber")
	for i in 400:
		await physics_frame
		h.tick(1./60.,{},[eva.position])
		eva.travel(1./60.,Vector2.UP,false,false)
	check(eva.position.z>6. and h.breathable(eva.position),"pass rear collar into next module "+str(eva.position))
	h.remove(101)
	display.sync()
	check(not display.models.has(101),"dismantle")
	display.queue_free()
	eva.queue_free()
	await process_frame
	print("Habitat art and collision ",n," checks, ",failures," failures")
	quit(1 if failures else 0)
