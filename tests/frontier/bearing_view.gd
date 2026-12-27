extends "res://tests/frontier/inspection.gd"
## Disposable copy of the Frost Basin crew-air save, 3,167 seconds.
## Use --disable-render-loop for isolated full quality frames.
const SURVEY:="res://assets/footings/contacts.json"
var lens:Camera3D

func exposure(name:String,at:Vector3,aim:Vector3,angle:float):
	if not images:return
	lens.position=at
	lens.fov=angle
	lens.look_at(aim)
	lens.make_current()
	await capture(name)
	RenderingServer.render_loop_enabled=false

func review()->void:
	var feet:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(SURVEY))
	for p:Dictionary in w.hab.pieces.values():
		if not feet.profiles.has(p.kind):continue
		var heights:=[]
		for point:Array in feet.profiles[p.kind]:
			var pos:Vector3=p.pos+w.hab.turn(Vector3(point[0],0.,point[1]),p.yaw)
			heights.append(snappedf(p.pos.y-.9-w.hab.floor_level(pos),.01))
		var base:Node=w.hab_view.models[p.id]
		var anchor:Node=base.get_node_or_null("Piles")
		if not verify(anchor!=null,"The sloping surface requires landing piles"):return
		var stack:Array=anchor.get_meta("supports")
		if not verify(stack.size()==heights.size(),"All exported feet seated"):return
		for i in heights.size():
			verify(absf(stack[i].gap-heights[i])<.006,"Match the local terrain at each foot")
		print("STROKE  ",p.id," ",p.kind,"   ",heights)
	var c:=Vector3(3886.,-90.4,-3124.)
	var x:=Vector3.RIGHT
	var y:=Vector3.UP
	var z:=Vector3.BACK
	for layer in [w.visor,w.hands,w.lower]:
		if layer is CanvasItem or layer is Node3D:layer.hide()
	lens=Camera3D.new()
	w.add_child(lens)
	lens.near=.067
	await exposure("21-wing",c-z*10.3-x*5.4+y*.25,c-z*4.1-x*1.9-y*.29,58.)
	await exposure("22-profile",c-z*23.+x*9.+y*1.,c+x*5.+y*.8,58.)
	await exposure("23-walkup",c-z*18.5-x*14.7+y*1.68,c+x*4.+y*.93,61.)
	lens.queue_free()

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	if not verify(w.world_seed==798855 and 42 in w.hab.pieces,"Pilot's Frost Basin annex"):finish();return
	await wait(20)
	await review()
	finish()
