extends CanvasLayer
## Two presentations per Forward+ scene render. When a new scene arrives,
## show the motion-compensated midpoint. On the next presentation, keep the
## 3D view idle, show its actual image and cache that image for the next pair.
## The root viewport still receives input and draws the live UI every frame.
const Flow := preload("res://scripts/world/motion_field.gd")
const Device := preload("res://scripts/core/graphics_device.gd")
const BLEND := preload("res://shaders/half_frame.gdshader")
var generated := 0
var presented := 0
var scene_draws := 0
var midpoint := false
var failed := false
var _current := SubViewport.new()
var _earlier := SubViewport.new()
var _mirror := Camera3D.new()
var _markers := Camera3D.new()
var _display := TextureRect.new()
var _store := TextureRect.new()
var _blend := ShaderMaterial.new()
var _flow: Flow
var _lens := Compositor.new()
var _camera: Camera3D
var _window: Window
var _stop: Callable
var _active := false
var _seen := false
var _cache := false
var _first := true
var _parent_passes: Compositor
var _old_pose := Transform3D.IDENTITY
var _rover: Node3D
var _last_rover := Transform3D.IDENTITY
var _shown_rover := Transform3D.IDENTITY
var _old_fov := 0.
var _last_frame := -1
var _pending := 0


static func _cover(rect: TextureRect, source: SubViewport) -> void:
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect.focus_mode=Control.FOCUS_NONE
	rect.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode=TextureRect.STRETCH_SCALE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.texture=source.get_texture()
	rect.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR


func start(camera: Camera3D, suspend: Callable = Callable()) -> void:
	name="MotionPresentation"
	layer=-8
	process_priority=110
	process_mode=PROCESS_MODE_ALWAYS
	visible=false
	_window=camera.get_window()
	_camera=camera
	_stop=suspend
	camera.add_child(self)
	# Project labels against the actual scene on display. This camera is
	# never current and lives in the root canvas coordinate system.
	_markers.name="DisplayedPose"
	_markers.current=false
	_markers.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_markers)
	for view in [_current,_earlier]:
		view.gui_disable_input=true
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		view.physics_object_picking=false
		add_child(view)
	_earlier.disable_3d=true
	_current.add_child(_mirror)
	_mirror.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mirror.current=true
	_earlier.add_child(_store)
	_cover(_store,_current)
	add_child(_display)
	_cover(_display,_current)
	_blend.shader=BLEND
	_blend.set_shader_parameter("earlier",_earlier.get_texture())
	_refresh()


# The route chevrons must clear the vehicle that is on screen, including
# during a held frame or a generated midpoint in a tight turn.
func follow_rover(rover: Node3D) -> void:
	if _rover == rover:return
	_rover=rover
	_first=true
	_cache=false
	_seen=false


func _record_rover(pose: Transform3D, blend: bool) -> void:
	_shown_rover=_last_rover.interpolate_with(pose,.5) if blend else pose
	_last_rover=pose


func presentation_rover(rover: Node3D) -> Transform3D:
	if _active and not _first and rover == _rover:return _shown_rover
	return rover.global_transform


func presentation_camera() -> Camera3D:
	return _markers if _active and not _first else _camera


func _marker_pose(pose: Transform3D, fov: float) -> void:
	_markers.global_transform=pose
	_markers.keep_aspect=_mirror.keep_aspect
	_markers.h_offset=_mirror.h_offset
	_markers.v_offset=_mirror.v_offset
	_markers.set_perspective(fov,_mirror.near,_mirror.far)


func _rays(rotation:Basis,fov:float)->Basis:
	# Convert [u,v,1] to an unnormalised world ray. This is the optical
	# perspective at the real display aspect, independent of scene scale.
	var aspect:=float(_current.size.x)/_current.size.y
	var half_height:=tan(deg_to_rad(fov)*.5)
	if _mirror.keep_aspect==Camera3D.KEEP_WIDTH:half_height/=aspect
	var half_width:=half_height*aspect
	return rotation*Basis(Vector3.RIGHT*2.*half_width,Vector3.DOWN*2.*half_height,
		Vector3(-half_width,half_height,-1.))


func _drop_flow() -> void:
	if not _flow:return
	_display.material=null
	_blend.set_shader_parameter("flow_map",null)
	_mirror.compositor=null
	_lens.compositor_effects=[]
	_flow.enabled=false
	var retired:=_flow
	RenderingServer.call_on_render_thread(func() -> void:retired.dispose())
	_flow=null


func _passes() -> void:
	_parent_passes=_camera.compositor
	var effects: Array[CompositorEffect]=[]
	if _parent_passes:effects.append_array(_parent_passes.compositor_effects)
	effects.append(_flow)
	_lens.compositor_effects=effects
	_mirror.compositor=_lens


func _refresh() -> void:
	_drop_flow()
	var size:=_window.size.max(Vector2i(2,2))
	_current.size=size
	_earlier.size=size
	_current.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
	_current.scaling_3d_scale=_window.scaling_3d_scale
	_current.use_taa=_window.use_taa
	_current.msaa_3d=_window.msaa_3d
	_current.screen_space_aa=_window.screen_space_aa
	_current.scaling_3d_mode=_window.scaling_3d_mode
	_current.fsr_sharpness=_window.fsr_sharpness
	_current.texture_mipmap_bias=_window.texture_mipmap_bias
	_current.use_debanding=_window.use_debanding
	_current.anisotropic_filtering_level=_window.anisotropic_filtering_level
	_current.mesh_lod_threshold=_window.mesh_lod_threshold
	_current.positional_shadow_atlas_size=_window.positional_shadow_atlas_size
	_current.positional_shadow_atlas_16_bits=_window.positional_shadow_atlas_16_bits
	_flow=Flow.new()
	_passes()
	_first=true
	_seen=false
	_cache=false
	_pending=0


func _resume_window() -> void:
	_current.render_target_update_mode=SubViewport.UPDATE_DISABLED
	_earlier.render_target_update_mode=SubViewport.UPDATE_DISABLED
	_display.material=null
	visible=false
	if _active and is_instance_valid(_window):_window.disable_3d=false
	_active=false
	_first=true
	_seen=false
	_cache=false
	midpoint=false


func _fallback(reason: String) -> void:
	failed=true
	Device.motion_failed=true
	_resume_window()
	_drop_flow()
	set_process(false)
	push_warning("Motion frame generation unavailable. Restored native presentation. "+reason)
	queue_free()


func _process(_dt: float) -> void:
	if not is_instance_valid(_camera) or not _camera.current or get_tree().paused or \
			(_stop.is_valid() and _stop.call()) or _window.size.x<2 or _window.size.y<2:
		_resume_window()
		return
	if not RenderingServer.render_loop_enabled:return
	var frame:=Engine.get_frames_drawn()
	if _last_frame==frame:return
	_last_frame=frame
	if not _active:
		if _window.disable_3d:return
		_active=true
		_window.disable_3d=true
		visible=true
	if _current.size!=_window.size:_refresh()
	if _parent_passes!=_camera.compositor:_passes()
	var info:=_flow.state()
	if info.error!="":
		_fallback(info.error)
		return
	if info.field:_blend.set_shader_parameter("flow_map",info.field)
	elif _pending>6:
		_fallback("No image buffers")
		return
	var pose:=_camera.get_global_transform_interpolated()
	# A camera cut, sudden zoom or a new room never shares an interval
	# with its previous pose. Draw a full, current view immediately.
	if not _first and (pose.origin.distance_squared_to(_old_pose.origin)>16. or \
			pose.basis.z.dot(_old_pose.basis.z)<.966 or absf(_old_fov-_camera.fov)>4. or \
			_mirror.cull_mask!=_camera.cull_mask or _mirror.near!=_camera.near):
		_seen=false
		_cache=false
	midpoint=false
	presented+=1
	if _cache:
		_marker_pose(_old_pose,_old_fov)
		_shown_rover=_last_rover
		_display.material=null
		_current.render_target_update_mode=SubViewport.UPDATE_DISABLED
		_earlier.render_target_update_mode=SubViewport.UPDATE_ONCE
		_cache=false
		_seen=true
		return
	_mirror.transform=pose
	_mirror.environment=_camera.environment
	_mirror.attributes=_camera.attributes
	_mirror.cull_mask=_camera.cull_mask
	_mirror.keep_aspect=_camera.keep_aspect
	_mirror.h_offset=_camera.h_offset
	_mirror.v_offset=_camera.v_offset
	_mirror.set_perspective(_camera.fov,_camera.near,_camera.far)
	_current.render_target_update_mode=SubViewport.UPDATE_ONCE
	_earlier.render_target_update_mode=SubViewport.UPDATE_DISABLED
	scene_draws+=1
	_pending+=1
	midpoint=_seen and info.field!=null
	if is_instance_valid(_rover):_record_rover(_rover.get_global_transform_interpolated(),midpoint)
	if midpoint:
		var halfway:=_old_pose.interpolate_with(pose,.5)
		var angle:=lerpf(_old_fov,_camera.fov,.5)
		_marker_pose(halfway,angle)
		var rays:=_rays(halfway.basis,angle)
		_blend.set_shader_parameter("to_before",_rays(_old_pose.basis,_old_fov).inverse()*rays)
		_blend.set_shader_parameter("to_after",_rays(pose.basis,_camera.fov).inverse()*rays)
	else:
		_marker_pose(pose,_camera.fov)
	_old_pose=pose
	_old_fov=_camera.fov
	_display.material=_blend if midpoint else null
	if midpoint:generated+=1
	_cache=true
	_first=false


func _exit_tree() -> void:
	_resume_window()
	_drop_flow()
