extends "res://tests/frontier/contact.gd"
## LF_FRAMES points at a temporary folder. Capture the same live walk and
## drive on both renderers, with -- --quality=high selecting denser traces.
const Daylight:=preload("res://scripts/world/lighting.gd")
var camera:=Camera3D.new()
var sun:=Daylight.new()
var lamp:=SpotLight3D.new()
var folder:=""

func _frame()->Image:
	RenderingServer.render_loop_enabled=true
	for i in 4:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	RenderingServer.render_loop_enabled=false
	return im

func _shot(label:String,eye:Vector3,target:Vector3,fov:float,measure:=false)->void:
	camera.position=eye
	camera.look_at(target)
	camera.fov=fov
	camera.reset_physics_interpolation()
	field.follow(target,eye)
	for frame in 500:
		field._surface._drain()
		if field._surface._tasks.is_empty():break
		await process_frame
	traces.maps.update(eye-camera.basis.z*1.35)
	var im:=await _frame()
	check(im.save_png(folder.path_join(label+".png"))==OK,"Save "+label)
	if measure:
		field.material.set_shader_parameter("traffic",false)
		var clean:=await _frame()
		field.material.set_shader_parameter("traffic",true)
		var changed:=0
		var center:=im.get_size()/2
		for y in range(center.y-55,center.y+55):
			for x in range(center.x-55,center.x+55):
				if absf(im.get_pixel(x,y).r-clean.get_pixel(x,y).r)>.02:changed+=1
		print(label,"   changed centre pixels  ",changed)
		if label=="roof":check(changed<20,"Tunnel print cannot cross the roof")
		else:check(changed>200,"Legible pressure under "+label+" lighting")

func _run()->void:
	folder=OS.get_environment("LF_FRAMES")
	if not folder.is_absolute_path() or DisplayServer.get_name()=="headless":
		printerr("Contact review needs a display and absolute LF_FRAMES path")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	quality=2 if "--quality=high" in OS.get_cmdline_user_args() else 0
	density=quality+1
	_setup(4)
	root.add_child(sun)
	sun.setup(field.material,quality,field.rock_material)
	sun.set_phase(.41)
	camera.near=.04
	camera.far=19500.
	root.add_child(camera)
	camera.current=true
	camera.add_child(lamp)
	lamp.position=Vector3(-.15,.1,0.)
	lamp.spot_range=47.
	lamp.spot_angle=35.
	lamp.spot_attenuation=.9
	lamp.light_energy=18.
	lamp.light_color=Color("f5fbff")
	lamp.visible=false
	await _walk(field.ground(Vector2(field.spawn.x,field.spawn.z+4.3)))
	if not traces.footsteps:
		check(false,"No strides recorded")
		await _finish()
		return
	var toe:=_last_foot()
	await _shot("boot",toe+Vector3(.26,.45,.37),toe,44.,true)
	await _shot("walk",toe+Vector3(.34,1.57,-.78),toe+Vector3.BACK*1.35,62.)
	await _tunnel()
	var tunnel:=_last_foot()
	lamp.visible=true
	await _shot("tunnel",tunnel+Vector3(.35,1.21,.78),tunnel,49.,true)
	lamp.visible=false
	var roof:=field.ground(Vector2(tunnel.x,tunnel.z))
	await _shot("roof",roof+Vector3(.35,1.21,.78),roof,49.,true)
	var start:=field.ground(Vector2(176.,-44.))
	field.follow(start)
	await physics_frame
	await _drive(start,27.3)
	car.freeze=true
	var wheel:=car.art.wheels[4].global_position-car.global_basis.y*Traces.Rover.RADIUS
	var anchor:=car.position
	await _shot("tyre",wheel+car.basis*Vector3(-1.26,.67,2.15),wheel+car.basis*Vector3(0.,.28,.84),51.)
	await _shot("chase",anchor+car.basis*Vector3(-3.55,2.52,8.1),anchor+car.basis*Vector3(0.,.68,2.8),57.)
	await _shot("fines",wheel+car.basis*Vector3(-1.86,.21,.78),wheel+car.basis*Vector3(0.,.13,.96),26.)
	await _shot("tread",wheel+car.basis*Vector3(.12,.74,2.75),wheel+car.basis*Vector3(0.,0.,2.14),46.)
	check(traces.segments>210 and traces.dust.generated>150,"High-speed surface contact")
	var kept:=traces.maps.resident
	traces.set_detail(1 if density==3 else 2)
	traces.maps.update(camera.position)
	await _frame()
	check(kept==traces.maps.resident and field.material.get_shader_parameter("traffic"),"Live density change preserves marks")
	traces.set_detail(0)
	check(not field.material.get_shader_parameter("traffic") and not traces.maps.fine,"Off disconnects both textures")
	sun.free()
	camera.free()
	await _finish()
