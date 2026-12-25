extends Node3D
## The polar vista used for art review and the title screen.
const Region = preload("res://scripts/world/region.gd")
const Valley = preload("res://scripts/world/valley.gd")
var region := Region.new()
var valley := Valley.new()
var camera := Camera3D.new()


func _ready() -> void:
	if not region.read():
		push_error("Cannot load the polar highlands. Check the game archive.")
		get_tree().quit(1)
		return
	var preview := OS.get_cmdline_user_args().has("--preview")
	add_child(valley)
	valley.prepare(region, 0 if preview else 2)
	add_child(camera)
	camera.position = Vector3(0,3.99,-4.6)
	camera.look_at(Vector3(0,5,-110))
	camera.far = 8500
	camera.fov = 52
	camera.current = true
	valley.update_view(camera.position,camera.position)
