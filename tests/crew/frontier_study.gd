extends "res://tests/crew/inspect.gd"
## Same studio as the Traverse rig inspection, with the playable Frontier
## wardrobe, exposed hands and unmasked portraits. Use LF_CREW_REVIEW.
const Portrait := preload("res://scripts/frontier/crew/portrait.gd")
const Sleeves := preload("res://scripts/frontier/crew/sleeves.gd")
const Rest := preload("res://scripts/frontier/crew/rest.gd")
const VIEWS := {
	"front": [Vector3(0, 1.69, -.79), Vector3(0, 1.668, 0), 29.0],
	"turn": [Vector3(.563, 1.75, -.60), Vector3(0, 1.667, 0), 31.0],
	"profile": [Vector3(-.86, 1.68, -.04), Vector3(0, 1.648, 0), 32.0],
	"back": [Vector3(.63, 1.74, 1.08), Vector3(0, 1.49, 0), 37.0],
	"work": [Vector3(.68, 1.5, -1.65), Vector3(0, 1.282, -.08), 43.0],
	"hands": [Vector3(-.42, 1.235, -.976), Vector3(0, .969, -.47), 27.0],
	"tea": [Vector3(.91, 1.12, -1.36), Vector3(0, 1.005, -.123), 41.0],
	"stride": [Vector3(1.46, 1.286, -2.83), Vector3(0, .946, 0), 37.0],
}
func _inspect() -> void:
	var output := OS.get_environment("LF_CREW_REVIEW")
	if output.is_empty():
		output = ProjectSettings.globalize_path("user://crew_review")
	DirAccess.make_dir_recursive_absolute(output)
	_scene()
	lamp_stage.hide()
	var requested := OS.get_cmdline_user_args()
	for i in members.size():
		var person: Art = members[i]
		person.set_inside(true)
		Sleeves.new().fit(person, i)
		var rest := Rest.new()
		person.skeleton.add_child(rest)
		rest.setup(i, Portrait.new().install(person.skeleton, i))
		for other in members:
			other.visible = other == person
		for view: String in VIEWS:
			var label := str(person.specialist) + "_" + view
			if not requested.is_empty() and not (view in requested or label in requested):
				continue
			var shot: Array = VIEWS[view]
			furniture.visible = view == "hands"
			var action: StringName = {"work": &"operate", "tea": &"seated", "hands": &"seated", "stride": &"walk"}.get(view, &"idle")
			person.player.stop()
			person.set_activity(action)
			rest.station="crew_wing" if view=="hands" else ("lab" if view=="work" else "")
			rest.sample(person, {"post":{"dining":view=="tea"}, "timer":18., "seat":1., "elapsed":3.8}, Vector3.INF, null)
			var offset := Vector3.UP * (person._model.scale.y - 1.) * 1.68
			camera.fov = shot[2]
			camera.position = shot[0] + offset
			camera.look_at(shot[1] + offset)
			person.player.advance(.5)
			person.player.seek(person.player.current_animation_length * .37, true)
			person.player.pause()
			person.reset_physics_interpolation()
			for frame in 3:
				await RenderingServer.frame_post_draw
			var path := output.path_join(label + ".png")
			if root.get_texture().get_image().save_png(path) != OK:
				quit(1)
				return
			print("CAPTURE ", path)
	quit()
