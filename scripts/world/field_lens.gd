extends Node
## Optional physical camera controls. All three are disabled on Low,
## Medium, High and Ultra. Only a requested effect needs a render resource.
const Shutter:=preload("res://scripts/world/shutter.gd")
const GLINT:=preload("res://shaders/solar_glint.gdshader")
const CENTRES:=[1.,.34,-.16,-.63]
const DIAMETERS:=[.38,.074,.127,.044]
const FILTERS:=[Color(1.,.84,.69),Color(.47,.76,1.),Color(1.,.67,.35),Color(.53,1.,.91)]
var _iris:CanvasLayer
var _shutter:Shutter
var _passes:Compositor
var _installed:Compositor
var _focus:CameraAttributesPractical
var _old:CameraAttributes
var _camera:Camera3D
var _glare:=false
var _distance:=32.
var _target:=32.
var _delay:=0.


func configure(camera:Camera3D,data:Dictionary)->void:
	_camera=camera
	_glare=data.get("flare",false)
	if not _glare and _iris:_iris.visible=false
	var strength:int=data.get("focus",0)
	if strength>0:
		if not _focus:
			_old=camera.attributes
			_focus=CameraAttributesPractical.new()
			camera.attributes=_focus
		_focus.dof_blur_far_enabled=true
		_focus.dof_blur_amount=[0.,.018,.037,.06][strength]
		_focus.dof_blur_near_enabled=false
		_depth()
	elif _focus:
		if camera.attributes==_focus:camera.attributes=_old
		_focus=null
	var angle:int=data.get("shutter",0)*45
	if _shutter and _shutter.angle!=angle:_remove_shutter()
	if angle>0 and not _shutter:
		_shutter=Shutter.new()
		_shutter.angle=angle
		_attach()


func _attach()->void:
	if not _camera.compositor:
		if not _passes:_passes=Compositor.new()
		_camera.compositor=_passes
	_installed=_camera.compositor
	var list:=_installed.compositor_effects
	if _shutter not in list:
		list.append(_shutter)
		_camera.compositor.compositor_effects=list


func _remove_shutter()->void:
	if not _shutter:return
	_shutter.enabled=false
	if is_instance_valid(_camera):
		for stack:Compositor in [_camera.compositor,_passes,_installed]:
			if not stack:continue
			var list:=stack.compositor_effects
			if _shutter in list:
				list.erase(_shutter)
				stack.compositor_effects=list
		if _passes and _camera.compositor==_passes and _passes.compositor_effects.is_empty():
			_camera.compositor=null
	_installed=null
	var old:=_shutter
	_shutter=null
	RenderingServer.call_on_render_thread(old.dispose)


func _depth()->void:
	_focus.dof_blur_far_distance=_distance*1.18+.42
	_focus.dof_blur_far_transition=_distance*2.6+1.6


func _build()->void:
	_iris=CanvasLayer.new()
	_iris.layer=-7
	_iris.name="VisorOptics"
	add_child(_iris)
	for i in CENTRES.size():
		var tile:=ColorRect.new()
		var lens:=ShaderMaterial.new()
		lens.shader=GLINT
		lens.set_shader_parameter("glass",0. if i==0 else 1.)
		tile.color=FILTERS[i]
		tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
		tile.material=lens
		_iris.add_child(tile)


func _sun(world:Node)->void:
	var eye:=_camera.global_position
	var light:Vector3=world.lighting.direction
	var rim:=eye+light*120.
	if _iris:_iris.hide()
	if light.y<=0. or _camera.is_position_behind(rim):return
	var view:=_camera.get_viewport().get_visible_rect()
	var sun:=_camera.unproject_position(rim)
	if not view.has_point(sun):return
	if not world.geo.sun_visible(eye,light) or not world.cast_ray(eye,rim).is_empty():return
	if not _iris:_build()
	_iris.show()
	var centre:=view.get_center()
	var pos:=(sun-view.position)/view.size
	var through:=smoothstep(0.,.07,minf(minf(pos.x,pos.y),minf(1.-pos.x,1.-pos.y)))
	for i in CENTRES.size():
		var tile:ColorRect=_iris.get_child(i)
		tile.size=Vector2.ONE*view.size.y*DIAMETERS[i]
		tile.position=centre+(sun-centre)*CENTRES[i]-tile.size*.5
		tile.modulate.a=through


func tick(world:Node,dt:float)->void:
	# A solar pass can temporarily own the camera. A quality change
	# can also rebuild or restore a non-null compositor without us.
	if _shutter and (_camera.compositor!=_installed or not _installed):_attach()
	if not _glare and not _focus:return
	if not _camera.current or not _camera.cull_mask or world.port.in_flight() or world.descent>0.:
		if _iris:_iris.hide()
		if _focus:_focus.dof_blur_far_enabled=false
		return
	if _glare:_sun(world)
	if not _focus:return
	_focus.dof_blur_far_enabled=true
	_delay-=dt
	if _delay<=0.:
		_delay=.083
		var eye:=_camera.global_position
		var hit:Dictionary=world.cast_ray(eye,eye-_camera.global_basis.z*32.)
		_target=maxf(.72,eye.distance_to(hit.position)) if not hit.is_empty() else 32.
	# Follow a change of subject in dioptres for an even focus pull.
	_distance=1./lerpf(1./_distance,1./_target,1.-exp(-dt*7.))
	_depth()


func _exit_tree()->void:
	_remove_shutter()
