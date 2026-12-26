extends SceneTree
const Lander = preload("res://scripts/structures/lander.gd")
const Rover = preload("res://scripts/vehicles/kestrel_art.gd")
var failed := 0


func check(ok: bool, why: String) -> void:
	if not ok:
		failed += 1
		push_error(why)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var craft := Lander.new()
	root.add_child(craft)
	craft.make()
	craft.fit_physics()
	craft.set_hatch(1)
	check(is_equal_approx(craft.left.position.x,-1.87),"left hatch")
	check(is_equal_approx(craft.right.position.x,1.87),"right hatch")
	var a := craft.crates[0].position
	var b := craft.crates[1].position
	for frame in range(237):
		var t := frame*.1
		craft.pose_crane(t)
		if t < 5.5 or (t>=12.5 and t<18.):
			var c := craft.crates[int(t>=12.5)].global_position
			var stop := craft.hook.global_position
			check(Vector2(c.x,c.z).distance_to(Vector2(stop.x,stop.z))<.004,"hoist not vertical at "+str(t))
		check(craft.crates[0].position.y>=0 and craft.crates[1].position.y>=0,"crate below grade")
	check(craft.crates[0].position.distance_to(Vector3(5.63,.001,.105))<.003,"crate A staging")
	check(craft.crates[1].position.distance_to(Vector3(7.948,.001,.105))<.003,"crate B staging")
	craft.pose_crane(23.6,1)
	check(not craft.crates[0].visible and craft.crates[0].get_node("Shell").collision_layer==0,"unpacked crate blocks")
	craft.pose_crane(0)
	check(craft.crates[0].position.distance_to(a)<.001 and craft.crates[1].position.distance_to(b)<.001,"unload reset")
	var car := Rover.new()
	root.add_child(car)
	car.make()
	car.display_speed(7.2)
	check(car.speed.text=="7.2","speed readout")
	for i in 6:
		var m: MeshInstance3D = car.wheels[i]
		var low := (m.global_transform * m.mesh.get_aabb()).position.y
		check(absf(low)<.02,"wheel ground alignment: "+str(low))
	check(car.bogies.size()==6 and car.eye.position.y>2.,"wheel pivots and eye")
	print("Checked 237 crane poses, doors, cargo and wheel contacts. Failures: ",failed)
	quit(int(failed>0))
