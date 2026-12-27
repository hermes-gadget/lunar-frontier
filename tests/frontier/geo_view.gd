extends SceneTree
## Tiny art review frame from an isolated profile. Use -- --district=1 or
## -- --gallery=3 for another site. The observer is at actual eye height.
const Region=preload("res://scripts/frontier/geo/region.gd")
const Lighting=preload("res://scripts/world/lighting.gd")


func _initialize()->void:
	_show.call_deferred()


func _show()->void:
	if DisplayServer.get_name()=="headless":
		quit()
		return
	var site:=0
	var cave:=-1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--district="):site=int(arg.get_slice("=",1))
		if arg.begins_with("--gallery="):cave=int(arg.get_slice("=",1))
	var region:=Region.new()
	region.configure(7118,site)
	region.set_quality(0)
	root.add_child(region)
	var sun:=Lighting.new()
	root.add_child(sun)
	sun.setup(region.material,0,region.rock_material)
	var camera:=Camera3D.new()
	camera.near=.04
	camera.far=19500.
	camera.fov=62.
	root.add_child(camera)
	camera.position=region.spawn+Vector3.UP*1.69
	camera.rotation.x=-.12
	if cave>=0:
		var gallery:Dictionary=region.caves[cave]
		var pos:Vector3=gallery.pos
		var target:Vector3=gallery.center
		camera.position=pos+Vector3.UP*1.7
		camera.look_at(target)
		var light:=OmniLight3D.new()
		camera.add_child(light)
		light.omni_range=34.
		light.light_energy=4.
	region.follow(camera.position)
	await RenderingServer.frame_post_draw
	var path:="user://terrain.png"
	root.get_texture().get_image().save_png(path)
	print(ProjectSettings.globalize_path(path))
	quit()
