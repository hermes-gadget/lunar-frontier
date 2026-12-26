extends SceneTree

const Field = preload("res://scripts/world/region.gd")
const Rocks = preload("res://scripts/world/geology.gd")

func _initialize():
	var field := Field.new()
	if not field.read():
		push_error("Missing polar relief")
		quit(1)
		return
	var terrain := Rocks.new()
	terrain.prepare(field,0)
	var samples = {}
	for name in ["Cold Cut","Far Spur","Switchback Pass"]:
		var center: Vector2i = field.SITES[name]
		var entries: Array = []
		for z in range(floori((center.y-184.)/32.),ceili((center.y+184.)/32.)):
			for x in range(floori((center.x-184.)/32.),ceili((center.x+184.)/32.)):
				for rock: Array in terrain._population(Vector2i(x,z)):
					var tr: Transform3D = rock[0]
					var bb: AABB = tr * terrain.meshes[rock[1]*4].get_aabb()
					entries.append([bb.get_center().x,bb.get_center().z,Vector2(bb.size.x,bb.size.z).length()*.5])
		samples[name] = entries
		print(name," rock samples ",entries.size())
	terrain.free()
	DirAccess.make_dir_recursive_absolute("/tmp/lf-art/relics")
	var out := FileAccess.open("/tmp/lf-art/relics/rocks.json", FileAccess.WRITE)
	if not out:
		push_error("Could not write the boulder sample")
		quit(1)
		return
	out.store_string(JSON.stringify(samples))
	out.close()
	quit()
