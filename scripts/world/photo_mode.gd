extends CanvasLayer
## A single isolated lens on the current World3D. Pausing stops both the
## expedition clock and the menu's autosave clock. No terrain streaming,
## replay advance, global graphics changes or player movement while framing.
const Finder:=preload("res://scripts/world/photo_finder.gd")
const Inputs:=preload("res://scripts/input/bindings.gd")
const DIRECTORY:="user://captures"
const HD:=Vector2i(1920,1080)
const UHD:=Vector2i(3840,2160)
const HALF_GATE:=10.125 # 36 mm wide full-frame sensor cropped to 16:9
const TRAVEL:=120.
enum Dial { LENS, EV, FOCUS, BLUR, SIZE }
# Same order as _keys. Camera controls stay local even on a remapped gamepad.
const PAD_KEYS:=[JOY_BUTTON_Y,JOY_BUTTON_A,JOY_BUTTON_RIGHT_STICK,
	JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_BACK]
var active:=false
var _was_paused:=false
var _device:=0
var _root_camera:Camera3D
var _camera:Camera3D
var _film:SubViewport
var _finder:Finder
var _study:ColorRect
var _controls:Inputs
var _hidden:Array[Node]=[]
var _beds:Array[AudioStreamPlayer]=[]
var _lighting:Node
var _optics:CameraAttributesPractical
var _home:=Transform3D.IDENTITY
var _base_exposure:=1.
var _lens:=35.
var _ev:=0.
var _focus:=6.
var _blur:=0.
var _dof:=false
var _dial:=Dial.LENS
var _keys:Array[Key]=[]
var _size:=HD
var _pending:=false
var _save_callback:Callable
var _flight_view:SubViewport
var _flight_view_update:=SubViewport.UPDATE_DISABLED
var _mouse_mode:=Input.MOUSE_MODE_VISIBLE
var _last_file:=""


func _ready()->void:
	layer=90
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_process(false)


static func preview_size(window:Vector2i)->Vector2i:
	var steps:=clampi(floori(minf(window.x/16.,window.y/9.)),1,120)
	return Vector2i(16,9)*steps


static func field_angle(mm:float)->float:
	return rad_to_deg(2.*atan(HALF_GATE/mm))


func can_frame(w:Node)->bool:
	return w.live and w.free_look and not w.fast and not w.book.visible and not w.map.visible and \
		w.wheel.pressed_at<0 and w.camera.current


func open_from_pause(w:Node,audio:Node,counter:Label,menu:Node)->void:
	if active or not get_tree().paused or not menu.visible or not can_frame(w):return
	_open(w,audio,counter,w.controls.pad)
	_hide_part(menu)


func _labels(event:InputEvent)->void:
	var pad:bool=_finder.pad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value)>.38):
		pad=true
		_device=event.device
	elif event is InputEventKey or event is InputEventMouseButton or (
		event is InputEventMouseMotion and not event.screen_relative.is_zero_approx()):
		pad=false
	if _finder.pad!=pad:
		_finder.pad=pad
		_finder.queue_redraw()


func feed(event:InputEvent,w:Node,audio:Node,counter:Label)->bool:
	var key:=KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key=event.physical_keycode if event.physical_keycode else event.keycode
	if not active:
		if key!=KEY_F12 or get_tree().paused or not can_frame(w):
			return false
		_open(w,audio,counter)
		return true
	_labels(event)
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index in [JOY_BUTTON_B,JOY_BUTTON_START]:
			key=KEY_ESCAPE
		else:
			var index:=PAD_KEYS.find(event.button_index)
			if index>=0:key=_keys[index]
	if key in [KEY_ESCAPE,KEY_F12] or Inputs.pressed(event,"pause"):
		close()
		return true
	if _pending:return true
	if event is InputEventMouseMotion:
		var delta:Vector2=event.screen_relative*_controls.mouse_gain
		if _controls.invert:delta.y=-delta.y
		_turn(delta)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:_adjust(1)
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:_adjust(-1)
	elif key==_keys[0]:
		_finder.mode=(_finder.mode+1)%3
		_finder.queue_redraw()
	elif key==_keys[1]:
		_capture(_size)
	elif key==_keys[2]:
		if _study:
			_study.reset(_study.body)
			_refresh()
		else:_camera.global_transform=_home
	elif key==_keys[7]:
		_select((_study.body+1)%_study.TITLES.size() if _study else 1)
	elif key in [_keys[3],_keys[4]]:
		_dial=wrapi(_dial+(1 if key==_keys[4] else -1),0,Dial.size()) as Dial
		_refresh()
	elif key in [_keys[5],_keys[6]]:
		_adjust(1 if key==_keys[5] else -1)
	return true


func _hide_part(part:Node)->void:
	if is_instance_valid(part) and part.visible:
		_hidden.append(part)
		part.hide()


func _open(w:Node,audio:Node,counter:Label,pad:=false)->void:
	_controls=w.controls
	_device=_controls.device
	_controls.clear()
	active=true
	_was_paused=get_tree().paused
	get_tree().paused=true
	_mouse_mode=Input.mouse_mode
	if DisplayServer.get_name()!="headless":Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	for bed:AudioStreamPlayer in audio.beds.values():
		if not bed.stream_paused:
			_beds.append(bed)
			bed.stream_paused=true
	if is_instance_valid(w.freight.hands):_hide_part(w.freight.hands)
	for part:Node in [counter,w.visor.get_parent(),w.hands,w.lower,w.work]:
		_hide_part(part)
	# Both first-person shadow rigs belong to the actor, outside the
	# boot hierarchy. Keep the fully visible engineer at a survey mast.
	if w.silhouette and w.silhouette.view==w.Suit.View.SHADOW:_hide_part(w.silhouette)
	_hide_part(w.lower._shadow)
	_root_camera=w.camera
	var source:=_root_camera
	# The orbital insert belongs to a separate, metre-scale world. Follow
	# the last composed shot, including Director cuts and recorded flights.
	var film:Node=w.port._film
	if film:
		# Control uses a live surface monitor outside orbital inserts.
		_flight_view=film.orbit if film._insert else film.views._relay
	if _flight_view:
		_flight_view_update=_flight_view.render_target_update_mode
		_flight_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		if film._insert and film.views._last_mode in [film.views.DIRECTOR,film.views.ORBITAL]:source=_flight_view.eye
	# Keep the surface compositor and interpolated presentation dormant.
	_root_camera.clear_current(false)
	_film=SubViewport.new()
	_film.gui_disable_input=true
	_film.use_hdr_2d=false
	_film.world_3d=source.get_world_3d()
	_film.size=preview_size(get_window().size)
	_film.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
	_film.scaling_3d_scale=1.
	_film.screen_space_aa=get_window().screen_space_aa
	_film.use_debanding=get_window().use_debanding
	_film.anisotropic_filtering_level=get_window().anisotropic_filtering_level
	_film.mesh_lod_threshold=get_window().mesh_lod_threshold
	_film.positional_shadow_atlas_size=get_window().positional_shadow_atlas_size
	_film.positional_shadow_atlas_16_bits=get_window().positional_shadow_atlas_16_bits
	_film.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(_film)
	_camera=Camera3D.new()
	_camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	_film.add_child(_camera)
	_home=source.get_camera_transform()
	_camera.global_transform=_home
	_camera.cull_mask=source.cull_mask
	_camera.set_perspective(source.fov,source.near,source.far)
	_camera.make_current()
	var env:=source.environment if source.environment else source.get_world_3d().environment
	if not env:_camera.environment=Environment.new()
	elif source==_root_camera:_camera.environment=w._optics.still_lens(env)
	else:_camera.environment=env.duplicate()
	_base_exposure=_camera.environment.tonemap_exposure
	if source==_root_camera and w.lighting.has_method("set_star_exposure"):_lighting=w.lighting
	var attrs:=source.attributes if source.attributes else source.get_world_3d().camera_attributes
	_optics=attrs.duplicate() if attrs is CameraAttributesPractical else CameraAttributesPractical.new()
	_optics.auto_exposure_enabled=false
	_camera.attributes=_optics
	_dof=RenderingServer.get_current_rendering_method() in ["forward_plus","mobile"]
	_blur=0.
	_focus=6.
	if _dof and (_optics.dof_blur_near_enabled or _optics.dof_blur_far_enabled):
		_blur=_optics.dof_blur_amount
		_focus=clampf((_optics.dof_blur_near_distance+_optics.dof_blur_far_distance)*.5,.25,500.)
	_lens=HALF_GATE/tan(deg_to_rad(source.fov)*.5)
	_ev=0.
	_dial=Dial.LENS
	_size=HD
	_finder=Finder.new()
	_finder.pad=pad
	_finder.preview=_film.get_texture()
	_finder.interface_scale=w.visor.interface_scale
	_finder.mint=w.visor.ok
	_finder.accent=w.visor.warn
	_bind()
	add_child(_finder)
	_refresh()
	set_process(true)


func _bind()->void:
	# Rebound motion keys keep their function, even cursor keys. Only
	# camera-local shortcuts move. Never change InputMap or stored bindings.
	var used:Array=[]
	var labels:=PackedStringArray()
	for op:String in ["north","west","south","east","use","wheel","run","slow"]:
		used.append(_controls.keys[op])
		labels.append(_controls.key_name(op))
	_finder.motion=labels
	_keys.clear()
	var spare:=[KEY_N,KEY_L,KEY_J,KEY_K,KEY_Y,KEY_U,KEY_I,KEY_O]
	for default_key:Key in [KEY_H,KEY_ENTER,KEY_HOME,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_P]:
		var key:=default_key
		while key in used:key=spare.pop_front()
		_keys.append(key)
		_finder.shortcuts.append(OS.get_keycode_string(key))


func _select(which:int)->void:
	if _pending:return
	if which==0:
		if _study:_study.free()
		_study=null
		_film.disable_3d=false
	elif not _study:
		_study=load("res://scripts/world/photo_study.gd").new()
		_film.disable_3d=true
		_film.add_child(_study)
	if _study:_study.reset(which)
	_finder.mode=0
	_refresh()


func _turn(delta:Vector2)->void:
	if _study:
		_study.turn(delta*minf(1.,20./_study.lens))
		return
	if delta.is_zero_approx():return
	var pose:=_camera.global_basis
	delta*=minf(1.,24./_lens)
	_camera.global_basis=(Basis(Vector3.UP,-delta.x)*pose*Basis(Vector3.RIGHT,-delta.y)).orthonormalized()


func _process(dt:float)->void:
	if _pending:return
	var size:=preview_size(get_window().size)
	if size!=_film.size:_film.size=size
	dt=minf(.1,dt)
	var aim:=_controls.aim()*dt*_controls.pad_gain
	if _controls.invert:aim.y=-aim.y
	_turn(aim)
	var walk:=_controls.walk()
	var lift:=float(Inputs.held("use"))-float(Inputs.held("wheel"))
	var speed:=.6 if Inputs.held("slow") else (24. if Inputs.held("run") else 4.)
	if _finder.pad:
		lift=float(Input.is_joy_button_pressed(_device,JOY_BUTTON_X))-float(Input.is_joy_button_pressed(_device,JOY_BUTTON_LEFT_SHOULDER))
		var slow:=Input.get_joy_axis(_device,JOY_AXIS_TRIGGER_LEFT)>.38
		speed=.6 if slow else (24. if Input.is_joy_button_pressed(_device,JOY_BUTTON_LEFT_STICK) else 4.)
	if _study:
		_study.move(walk,lift,speed*dt*.18)
		if lift!=0.:_refresh()
		return
	var offset:=_camera.global_position-_home.origin
	var travel:=_camera.global_basis*Vector3(walk.x,0.,walk.y)+Vector3.UP*lift
	_camera.global_position=_home.origin+(offset+travel.limit_length()*speed*dt).limit_length(TRAVEL)


func _adjust(step:int)->void:
	if _study and _dial!=Dial.SIZE:
		_study.adjust(_dial,step)
		_refresh()
		return
	match _dial:
		Dial.LENS:_lens=clampf(roundf(_lens)+step*(5. if _lens>75. else 1.),10.,200.)
		Dial.EV:
			_ev=clampf(_ev+step*.25,-3.,3.)
			_camera.environment.tonemap_exposure=_base_exposure*pow(2.,_ev)
			if _lighting:_lighting.set_star_exposure(_camera.environment.tonemap_exposure/_lighting.BASE_EXPOSURE)
		Dial.FOCUS,Dial.BLUR:
			if not _dof:return
			if _dial==Dial.FOCUS:
				_focus=clampf(_focus*pow(1.12,step),.25,500.)
				if _blur==0.:_blur=.06
			else:_blur=clampf(snappedf(_blur+step*.02,.02),0.,.4)
			_optics.dof_blur_near_distance=_focus*.88
			_optics.dof_blur_far_distance=_focus*1.12
			_optics.dof_blur_near_transition=_focus*.64
			_optics.dof_blur_far_transition=_focus*1.4
			_optics.dof_blur_amount=_blur
			_optics.dof_blur_near_enabled=_blur>0.
			_optics.dof_blur_far_enabled=_blur>0.
		Dial.SIZE:_size=HD if _size==UHD else UHD
	_refresh()


func _refresh()->void:
	_camera.fov=field_angle(_lens)
	_finder.selected=_dial
	_finder.values=["%.1f mm"%_lens,"%+.2f EV"%_ev,"%.2f m"%_focus if _dof else "Fixed",
			("%d %%"%roundi(_blur*100.) if _blur>0. else "Off") if _dof else "Unavailable",
			"%d × %d"%[_size.x,_size.y]]
	_finder.simulation=""
	_finder.transit=false
	if _study:
		_finder.simulation=_study.TITLES[_study.body]
		_finder.surface=_study.body==3
		_finder.transit=_study.body==4
		_finder.values[0]="%.1f mm"%_study.lens
		_finder.values[1]="%+.2f EV"%_study.ev
		_finder.values[2]="%+.1f°"%_study.elevation
		_finder.values[3]="%.1f ×"%_study.dust if _finder.surface else "%+.1f°"%_study.bearing
		if _finder.transit:
			_finder.values[2]="%+.2f°"%_study.elevation
			_finder.values[3]="%+.1f min"%_study.bearing
			_finder.simulation+="   /   %.1f%% Sun"%(_study.clear_sun*100.)
	_finder.queue_redraw()


func _capture(size:Vector2i)->void:
	if not active or _pending or size.x<16 or size.y<9 or size.x>UHD.x or size.y>UHD.y:return
	if DisplayServer.get_name()=="headless" or not RenderingServer.render_loop_enabled:
		_finder.note("No display available")
		return
	if size==UHD:
		# Godot exposes driver limits, not remaining dedicated VRAM.
		var device:=RenderingServer.get_rendering_device()
		var available:=int(OS.get_memory_info().get("available",-1))
		if (available>=0 and available<1073741824) or (device and (
				device.limit_get(RenderingDevice.LIMIT_MAX_VIEWPORT_DIMENSIONS_X)<size.x or
				device.limit_get(RenderingDevice.LIMIT_MAX_VIEWPORT_DIMENSIONS_Y)<size.y)):
			_finder.note("4K unavailable   /   Choose 1920 × 1080")
			return
	_pending=true
	_film.size=size
	_film.render_target_update_mode=SubViewport.UPDATE_ONCE
	_save_callback=_save_frame.bind(size)
	RenderingServer.frame_post_draw.connect(_save_callback,CONNECT_ONE_SHOT)


func _save_frame(size:Vector2i)->void:
	# Read only this lens. HUD, bars, guides, sharpening and desktop
	# scaling never touch the PNG. No full-sized buffer is retained.
	if not _pending:return
	var image:=_film.get_texture().get_image()
	_film.size=preview_size(get_window().size)
	_film.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	_pending=false
	if image==null or image.is_empty() or image.get_size()!=size:
		_finder.note("Capture failed   /   Try a lower resolution")
		return
	if DirAccess.make_dir_recursive_absolute(DIRECTORY)!=OK:
		_finder.note("Cannot create "+DIRECTORY)
		return
	var stamp:=Time.get_datetime_string_from_system().replace(":","-")
	var prefix:="Frontier-Study-%d"%_study.body if _study else "Frontier"
	var filename:="%s-%s-%d.png"%[prefix,stamp,Time.get_ticks_usec()]
	var path:=DIRECTORY.path_join(filename)
	if FileAccess.file_exists(path) or image.save_png(path)!=OK:
		_finder.note("Cannot save in "+DIRECTORY)
		return
	_last_file=path
	_finder.note("Saved   /   "+path)


func close()->void:
	if not active:return
	active=false
	set_process(false)
	if _pending:
		RenderingServer.frame_post_draw.disconnect(_save_callback)
		_pending=false
	_finder.free()
	_film.free()
	_study=null
	_camera=null
	_optics=null
	if is_instance_valid(_lighting):_lighting.set_star_exposure(_base_exposure/_lighting.BASE_EXPOSURE)
	_lighting=null
	if is_instance_valid(_flight_view):_flight_view.render_target_update_mode=_flight_view_update
	_flight_view=null
	if is_instance_valid(_root_camera) and _root_camera.is_inside_tree():_root_camera.make_current()
	_root_camera=null
	for part:Node in _hidden:
		if is_instance_valid(part):part.show()
	_hidden.clear()
	for bed:AudioStreamPlayer in _beds:
		if is_instance_valid(bed):bed.stream_paused=false
	_beds.clear()
	if DisplayServer.get_name()!="headless":Input.mouse_mode=_mouse_mode
	# Input updates held actions before _input dispatch. Do not let a
	# held shutter or photo key also start a tool or accelerate on exit.
	for op:String in Inputs.ACTIONS:
		if op!="pause" and Inputs.held(op):Input.action_release(Inputs.id(op))
	_controls.clear()
	_controls=null
	get_tree().paused=_was_paused
