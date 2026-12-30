extends SceneTree
## Exercise actual modular panels and furniture, including independent yaw.
const Contacts := preload("res://scripts/frontier/hab/deck_contacts.gd")
var failed := false


class Field extends Node:
	var camera := Camera3D.new()
	var hab := preload("res://scripts/frontier/hab/habitat.gd").new()
	var hab_view := preload("res://scripts/frontier/hab/view.gd").new()


func _initialize() -> void:
	_run.call_deferred()


func check(ok:bool,label:String) -> void:
	if not ok:
		failed=true
		printerr("FAIL ",label)


func _run() -> void:
	var w := Field.new()
	root.add_child(w)
	w.add_child(w.camera)
	w.add_child(w.hab_view)
	w.hab.place({"id":1,"kind":"room","pos":Vector3.ZERO,"yaw":1})
	w.hab.place({"id":2,"kind":"lab","pos":Vector3(2,0,-2),"yaw":2})
	w.hab.place({"id":3,"kind":"mess","pos":Vector3(-2,0,2),"yaw":1})
	w.hab.zone_at(Vector3.UP)
	w.hab_view.set_quality(0)
	w.hab_view.setup(w.hab)
	w.camera.position=Vector3.UP
	var contacts := Contacts.new()
	contacts.tick(w,.2)
	var hatches:Array = contacts._hatches.get(1,[]).duplicate()
	check(hatches.size()==4,"All four modular hatch frames")
	for frame:MeshInstance3D in hatches:
		check(frame.lod_bias==2.5,"Preserve nearby lettering")
	var slots:Array = contacts._active.get(1,[]).duplicate()
	check(slots.size()==4,"Four walk panels and no ceiling overrides")
	var found := 0
	for slot:Array in slots:
		var mat:ShaderMaterial = slot[2]
		var tile:Vector2 = mat.get_shader_parameter("tile")
		if tile==Vector2(2,2):
			var desk:Vector4 = mat.get_shader_parameter("foot0")
			check(desk.is_equal_approx(Vector4(2.0275,2,.3675,.932)),"Rotated desk offset and half extents")
			found+=1
		if tile==Vector2(-2,-2):
			var left:Vector4 = mat.get_shader_parameter("foot0")
			var right:Vector4 = mat.get_shader_parameter("foot1")
			check(left.is_equal_approx(Vector4(-2.646,-2,.088,.69)) and right.is_equal_approx(Vector4(-1.354,-2,.088,.69)),"Two independent runners")
			found+=1
	check(found==2,"Both occupied panels")
	w.camera.position=Vector3(25,1,0)
	contacts.tick(w,.2)
	for frame:MeshInstance3D in hatches:
		check(frame.lod_bias==1.,"Restore frame LOD on exit")
	for slot:Array in slots:
		check(slot[0].get_surface_override_material(slot[1])==w.hab_view.tread,"Restore exact tread on exit")
	w.camera.position=Vector3.UP
	contacts.tick(w,.2)
	contacts.clear()
	w.hab_view.set_quality(2)
	contacts.tick(w,.2)
	check(contacts._active.is_empty(),"Keep High finishes")
	w.hab_view.set_quality(0)
	for slot:Array in slots:
		check(slot[0].get_surface_override_material(slot[1])==w.hab_view.tread,"Round-trip materials")
	w.free()
	if not failed:print("PASS deck contacts")
	quit(int(failed))
