extends "res://tests/frontier/first_light.gd"
## Real archive boundary with a fresh profile. Visual impressions are not a
## source of position, travel, power, tyre or resource state.
const Pressure:=preload("res://scripts/frontier/geo/contact_pressure.gd")

func capture(_label:String):
	pass


func _pose(at:Vector2)->Transform2D:
	return Transform2D(Vector2.RIGHT*.227,Vector2.DOWN*.382,at)


func _pages()->void:
	var h:=Pressure.new()
	h.set_detail(4)
	for i in 3100:
		h.stamp(_pose(Vector2(i,-7076.)),42.,-1.,.382,.74)
	var raw:=h.recent()
	verify(raw.size()==1024*10 and raw[4]==2076. and raw[-6]==3099.,"Tail of a wrapped pressure buffer")
	h.erase(AABB(Vector3(3098.9,41.9,-7076.1),Vector3.ONE*.2))
	verify(h.recent()[-6]==3098.,"An erased contact cannot be archived")
	h.free()
	var r:=Pressure.new()
	r.set_detail(1)
	for invalid in [null,{},true,PackedInt32Array([1]),PackedFloat32Array([1.]),raw+raw]:
		r.restore_recent(invalid)
		verify(r.pages.is_empty(),"Reject inappropriate optional record")
	for column in 10:
		for value in [INF,-INF,NAN,100000.]:
			var damaged:=raw.duplicate()
			damaged[-10+column]=value
			r.restore_recent(damaged)
			verify(r.pages.is_empty(),"Check all values before stamping a single mark")
	r.restore_recent(raw)
	var newest:=raw.slice(-7680)
	verify(r.recent()==newest,"Low trims only the oldest marks")
	r.set_detail(3)
	r.restore_recent(raw)
	verify(r.recent()==newest,"No duplicate import on a quality change")
	r.set_detail(0)
	r.restore_recent(raw)
	verify(r.pages.is_empty() and r.recent().is_empty(),"Off frees the history and ignores stored marks")
	r.free()


func exercise():
	await cold()
	if not verify(DisplayServer.get_name()=="headless","Headless regression only"):
		finish()
		return
	_pages()
	if not await fresh(1):
		finish()
		return
	var current:Node=shell.world
	var plain:Dictionary=current.snapshot()
	verify(not plain.has("visual_pressure"),"The simulation has no pressure field")
	verify(shell.archive.save("slot1",plain,current.sector(),current.visor.order),"Previous format save")
	var map:Pressure=current.traces.maps
	var p:Vector3=current.actor.position
	var q:=Vector2(p.x,p.z)
	map.stamp(_pose(q),p.y,-2.,.382,.99)
	map.stamp(Transform2D(Vector2.RIGHT*.556,Vector2.DOWN*.52,q+Vector2.ONE),p.y,.021,.53,.68)
	var original:=map.recent()
	verify(original.size()>=20 and not current.snapshot().has("visual_pressure"),"Boot and tyre retained independently")
	if not verify(shell._save("quick",true),"Save real active field"):
		finish()
		return
	var state:Dictionary=shell.archive.read("quick").state
	verify(state.get("visual_pressure")==original,"Pressure survives archive encoding")
	await shell._load("quick")
	if not await settle():
		finish()
		return
	verify(shell.world.traces.maps.recent()==original,"Reload both kinds of mark")
	verify(shell._save("slot2",true) and shell.archive.read("slot2").state.get("visual_pressure")==original,"Stable re-save")
	await shell._load("slot1")
	if not await settle():
		finish()
		return
	verify(shell.world.traces.maps.recent().is_empty(),"An older slot has no inherited marks")
	var corrupt:=original.duplicate()
	corrupt[-4]=NAN
	state.visual_pressure=corrupt
	verify(shell.archive.save("slot3",state,shell.world.sector(),shell.world.visor.order),"Optional data independent of schema")
	await shell._load("slot3")
	if await settle():
		verify(shell.world.traces.maps.recent().is_empty(),"Malformed pressure does not prevent loading")
		verify(shell._save("slot4",true) and not shell.archive.read("slot4").state.has("visual_pressure"),"Re-save omits bad data")
		var w:Node=shell.world
		var at:Vector3=w.geo.ground(Vector2(49,92))
		w.traces.maps.stamp(_pose(Vector2(at.x,at.z)),at.y,-1.,.382,.74)
		verify(w.traces.maps.recent().size()==10,"One mark before excavation")
		var cut:Dictionary=w.geo.edit({"mode":"tunnel","pos":at-Vector3.UP*.85,"size":Vector3(6,6,8)})
		verify(cut.ok,"Excavate the marked ground")
		if verify(shell._save("slot5",true),"Save immediately after excavation"):
			var changed:Dictionary=shell.archive.read("slot5").state
			verify(not changed.has("visual_pressure") and changed.geography.edits==w.geo.bed.edits,"Save keeps the cut and drops the erased mark")
	finish()
