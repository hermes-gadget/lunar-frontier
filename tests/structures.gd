extends SceneTree
const Lander = preload("res://scripts/structures/lander.gd")
const Rover = preload("res://scripts/vehicles/kestrel_art.gd")
const Hearth = preload("res://scripts/structures/hearth.gd")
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
	var hab := Hearth.new()
	hab.position = Vector3(42,0,-18)
	hab.rotation.y = PI*.5
	root.add_child(hab)
	hab.make()
	hab.fit_physics()
	await physics_frame
	await physics_frame
	var space := hab.get_world_3d().direct_space_state
	for step in 18:
		var z := -12.5 + step * .22
		var pos := Vector3(0,0,z)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				hab.to_global(pos + Vector3.UP*2), hab.to_global(pos - Vector3.UP),1))
		check(hit and absf(hit.position.y - (z+12.6)*.225)<.006,"Hearth ramp "+str(step))
	check(hab.zone(hab.to_global(Vector3(0,.9,-6.8))) == "airlock","lock boundary")
	check(hab.zone(hab.to_global(Vector3(0,.9,-3.8))) == "habitat","deck boundary")
	check(hab.zone(hab.to_global(Vector3(0,.9,-9))) == "","lock apron is vacuum")
	for door in [Vector2.ZERO,Vector2(0,1),Vector2(1,0)]:
		hab.set_doors(door.x,door.y)
		await physics_frame
		await physics_frame
		for i in 2:
			for x: float in [-.53,.53]:
				var centre := Vector3(x,2.13,[-4.748,-8.351][i])
				var ray := PhysicsRayQueryParameters3D.create(
						hab.to_global(centre+Vector3.FORWARD),hab.to_global(centre+Vector3.BACK),1)
				check(space.intersect_ray(ray).is_empty()==(door[i]>0),"Seal "+str(centre))
	hab.set_crew(2)
	check(hab.tags[0].visible and hab.tags[1].visible and not hab.tags[2].visible,"Crew badges")
	hab.set_power(false)
	check(hab.bulbs[0].light_energy < .15,"Emergency power")
	hab.set_power(true)
	check(hab.bulbs[0].light_energy > 1.,"Habitat power")
	print("Checked 237 crane poses, doors, cargo, wheel contacts and habitat ramp/seals. Failures: ",failed)
	quit(int(failed>0))
