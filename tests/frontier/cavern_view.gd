extends SceneTree
## Capture both the natural opening and the field instrument under a normal
## EVA headlamp. Use -- --site=3 for the ice gallery.
const Region=preload("res://scripts/frontier/geo/region.gd")
const Lighting=preload("res://scripts/world/lighting.gd")


func _initialize()->void:_run.call_deferred()


func _run()->void:
	var site:=3
	var quality:=2 if "--quality=high" in OS.get_cmdline_user_args() else 0
	var folder:=OS.get_environment("LF_FRAMES")
	if folder=="":folder="user://"
	else:DirAccess.make_dir_recursive_absolute(folder)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--site="):site=int(arg.get_slice("=",1))
	var region:=Region.new()
	region.configure(7118,0)
	region.set_quality(quality)
	root.add_child(region)
	var daylight:=Lighting.new()
	root.add_child(daylight)
	daylight.setup(region.material,quality,region.rock_material)
	var camera:=Camera3D.new()
	camera.near=.04
	camera.far=19500.
	camera.fov=62.
	root.add_child(camera)
	var lamp:=SpotLight3D.new()
	camera.add_child(lamp)
	lamp.position=Vector3(-.15,.1,0)
	lamp.spot_range=47.
	lamp.spot_angle=35.
	lamp.spot_attenuation=.9
	lamp.light_energy=18.
	lamp.light_color=Color("f5fbff")
	var c:Dictionary=region.caves[site]
	var op:Dictionary=c.passages[0]
	var bend:=Region.Bed.Cavern.axis_point(op,.5)
	var shoulder:Vector2=op.side*signf(op.reach)
	var entry:Vector2=Vector2(c.pos.x,c.pos.z)-c.axis*13.
	for i in 3:
		if i==0 and DisplayServer.get_name()=="headless":continue
		var p:Vector2=[entry,Region.Bed.Cavern.axis_point(op,.39),bend-shoulder*.77][i]
		var target:Vector2=[Vector2(c.pos.x,c.pos.z)+c.axis*12.,bend,bend+shoulder*1.88][i]
		camera.position=Vector3(p.x,region.bed.column(p.x,p.y)[0]+1.69,p.y)
		camera.look_at(Vector3(target.x,region.bed.column(target.x,target.y)[0]+1.42,target.y))
		lamp.visible=i>0
		region.follow(camera.position)
		for f in range(500):
			region._surface._drain()
			if region._surface._tasks.is_empty():break
			OS.delay_msec(12)
		if DisplayServer.get_name()=="headless":continue
		await RenderingServer.frame_post_draw
		var path:=folder.path_join("gallery%d.png"%i)
		if root.get_texture().get_image().save_png(path)!=OK:quit(1);return
		print(ProjectSettings.globalize_path(path))
	quit()
