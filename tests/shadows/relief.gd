extends "res://tests/visual/flight.gd"
## Compare the terrain against its own unshadowed reference on two sunlit
## patches. Also visit three steep crater walls in the original survey.
const Region:=preload("res://scripts/world/region.gd")
const Valley:=preload("res://scripts/world/valley.gd")
const Options:=preload("res://scripts/core/options.gd")
var field:=Region.new()
var valley:=Valley.new()
var eye:=Camera3D.new()
var prefs:=Options.new()
var test_level:=0
var original_taa:=false


func observe(position:Vector3,aim:Vector3,angle:float) -> void:
	eye.position=position
	eye.look_at(aim)
	eye.fov=angle
	eye.reset_physics_interpolation()
	eye.force_update_transform()
	RenderingServer.camera_set_transform(eye.get_camera_rid(),eye.global_transform)
	valley.update_view(position,position)
	await tick(3)


func exposure(label:String) -> Image:
	capture(label)
	if not captures or not selection.is_empty() and label not in selection:return null
	return root.get_texture().get_image()


func difference(ref:Image,lit:Image,rect:Rect2) -> Dictionary:
	var error:=0.
	var pixels:=0
	var striped:=0
	var delta_x:=lit.get_width()/1280.
	var delta_y:=lit.get_height()/720.
	for j in range(int(rect.position.y*delta_y),int(rect.end.y*delta_y)):
		for i in range(int(rect.position.x*delta_x),int(rect.end.x*delta_x)):
			var value:=ref.get_pixel(i,j).get_luminance()
			var difference:=maxf(0.,value-lit.get_pixel(i,j).get_luminance())*255.
			pixels+=1
			error+=difference
			if difference>4.:striped+=1
	return {"mean":error/maxi(pixels,1),"dark":float(striped)/maxi(pixels,1)}


func grazed() -> void:
	var light=valley.lighting
	# Disable the temporal history, debris and post effects for both
	# readings. No objects should cast onto these scraps of bare soil.
	root.use_taa=false
	light.contacts.enabled=false
	light.env.ssil_enabled=false
	light.env.ssr_enabled=false
	light.env.glow_enabled=false
	light.env.ssao_enabled=false
	light.set_phase(.038)
	valley.geology.hide()
	await observe(Vector3(44.,17.26,65.),Vector3(10.,6.76,-21.),44.)
	light.sun.shadow_enabled=false
	await tick(2)
	var base:=exposure("open")
	light.sun.shadow_enabled=true
	await tick(2)
	var lit:=exposure("bench")
	if base and lit:
		var readout:=difference(base,lit,Rect2(45,530,383,160))
		print("Relief strip  ",test_level,"  first ",readout)
		if readout.dark>.04:fail("Low-angle streaks on bare soil")
	await observe(Vector3(-53.,14.26,3.),Vector3(-39.,.76,-11.),52.)
	light.sun.shadow_enabled=false
	await tick(2)
	base=exposure("reference")
	light.sun.shadow_enabled=true
	await tick(2)
	lit=exposure("trench")
	if base and lit:
		var readout:=difference(base,lit,Rect2(800,568,367,116))
		print("Relief strip  ",test_level,"  second ",readout)
		if readout.dark>.04:fail("Low-angle streaks by the trench")
	valley.geology.show()
	light.set_quality(test_level)
	root.use_taa=original_taa


func wall(location:Vector2,phase:float,label:String) -> void:
	var point:=field.ground(location)
	var n:=field.up(point.x,point.z)
	if n.y>.53:fail("The selected scarp is no longer steep at "+label)
	var along:=Vector3.UP.cross(n).normalized()
	valley.lighting.set_phase(phase)
	print("Outcrop ",label,"   incidence ",n.dot(valley.lighting.direction),
		" clear ",field.sun_visible(point+Vector3.UP*.6,valley.lighting.direction))
	await observe(point+n*3.6+along*1.9,point,61.)
	capture(label)
	await observe(point+n*22.+along*17.+Vector3.UP*5.,point,51.)
	capture(label+"_wide")


func landscapes() -> void:
	valley.lighting.set_phase(.038)
	await observe(Vector3(44.,17.26,65.),Vector3(10.,6.76,-21.),44.)
	capture("landing")
	var bed:=field.site("Cold Cut")
	valley.lighting.set_phase(.84)
	await observe(bed+Vector3(45.,91.,62.),bed+Vector3(10,40.,-181.),51.)
	capture("basin")
	var rim:=field.site("Switchback Pass")
	valley.lighting.set_phase(.68)
	await observe(rim+Vector3(64.,29.,-86.),rim+Vector3(-118.,66.,-245.),61.)
	capture("climb")
	var east:=field.site("Glass Flats")
	valley.lighting.set_phase(.13)
	await observe(east+Vector3(-67.,66.,45.),east+Vector3(-218.,31.,84.),54.)
	capture("walls")


func _run() -> void:
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--frames="):
			out=option.trim_prefix("--frames=")
			captures=DisplayServer.get_name()!="headless"
			DirAccess.make_dir_recursive_absolute(out)
		if option.begins_with("--select="):selection=option.trim_prefix("--select=").split(",",false)
	if captures:RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_DISABLED)
	if not field.read():
		fail("Missing landscape")
		quit(1)
		return
	prefs.load_player()
	prefs.render(root)
	test_level=maxi(0,prefs.data.shadow-1)
	original_taa=root.use_taa
	root.add_child(valley)
	valley.prepare(field,prefs.data.relief)
	valley.lighting.set_quality(test_level)
	root.add_child(eye)
	eye.near=.04
	eye.far=8200.
	eye.current=true
	var rock:Texture2D=valley.terrain.material.get_shader_parameter("breccia")
	if not rock or rock.get_size()!=Vector2(2048,2048):fail("Missing scarp texture")
	if captures and rock:
		var packed:=rock.get_image()
		if not packed or not packed.has_mipmaps() or packed.detect_alpha()!=Image.ALPHA_BLEND:
			fail("Scarp texture lost its mip chain or cavities")
	await grazed()
	await wall(Vector2(-1563,1556),.607,"spur")
	await wall(Vector2(-676,-937),.87,"cut")
	await wall(Vector2(1035,-1229),.12,"glass")
	await landscapes()
	print("Surface shadows and scarps. Errors ",failed)
	quit(int(failed>0))
