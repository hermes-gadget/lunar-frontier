extends SubViewport
## Render only the selected design. Rotate lighting and camera separately
## from the colony clock. The next view is requested only on selection.
const Miniature:=preload("res://scripts/frontier/play/miniature.gd")
var camera:=Camera3D.new()
var display:Node3D
var design:=""
var finish:=-1
var _base:=0.
var _model_origin:=Vector3.ZERO
var _radius:=1.
var projected:=Rect2()
var base_y:=0.

func _init()->void:
	size=Vector2i(640,480)
	own_world_3d=true
	transparent_bg=true
	handle_input_locally=false
	gui_disable_input=true
	msaa_3d=Viewport.MSAA_2X
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	camera.near=.02
	camera.far=240.
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("d1e3f3")
	env.ambient_light_energy=.74
	camera.environment=env
	add_child(camera)
	for spec in [[Vector3(-44,124,0),Color("fff0d4"),1.12],[Vector3(-22,39,0),Color("96c7ff"),.77],[Vector3(-28,-95,0),Color("fee1bf"),.51]]:
		var lamp:=DirectionalLight3D.new()
		lamp.rotation_degrees=spec[0]
		lamp.light_color=spec[1]
		lamp.light_energy=spec[2]
		add_child(lamp)

func present(w:Node,kind:String,colour:int)->void:
	if design==kind and finish==colour:return
	if display:
		remove_child(display)
		display.free()
		display=null
	design=kind
	finish=colour
	if kind=="":return
	var pos:Vector3=w.geo.spawn+Vector3.UP
	display=Miniature.meshes(w,{"kind":kind,"pos":pos,"yaw":0,"color":colour})
	if not display:return
	add_child(display)
	var bounds:=AABB()
	for item:GeometryInstance3D in display.get_children():
		var rect:=item.transform*item.get_aabb()
		bounds=rect if not bounds.has_volume() else bounds.merge(rect)
	base_y=bounds.position.y
	_model_origin=bounds.get_center()
	_radius=maxf(bounds.size.length(),.5)
	_base=-.81 if kind in ["hearth","crew_wing","workshop","kestrel"] else -.62
	view(0.)

func view(angle:float)->void:
	if not display:return
	var axis:=Vector3(sin(_base+angle),.49,-cos(_base+angle)).normalized()
	camera.look_at_from_position(_model_origin+axis*(_radius+5.),_model_origin,Vector3.UP)
	var inverse:=camera.transform.affine_inverse()
	var box:=AABB()
	for item:GeometryInstance3D in display.get_children():
		var rect:=inverse*item.transform*item.get_aabb()
		box=rect if not box.has_volume() else box.merge(rect)
	camera.size=maxf(.15,maxf(box.size.y,box.size.x*size.y/size.x)*1.1)
	camera.position+=camera.basis*Vector3(box.get_center().x,box.get_center().y,0.)
	var extent:=Vector2(box.size.x,box.size.y)*size.y/camera.size
	projected=Rect2((Vector2(size)-extent)*.5,extent)
	render_target_update_mode=SubViewport.UPDATE_ONCE

func on_sheet(p:Vector3)->Vector2:
	var local:=camera.transform.affine_inverse()*p
	return Vector2(size)*.5+Vector2(local.x,-local.y)*size.y/camera.size
