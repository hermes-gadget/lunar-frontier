extends Node
## A camera-specific, pre-opaque sun visibility buffer for the expedition.
## It supplements cascades on geology and the close-up hard finishes.
## No frame readback, canvas pass or access to playback/simulation state.
const Geometry := preload("res://scripts/world/solar_geometry.gd")
const Secondary := preload("res://scripts/world/secondary_pipeline.gd")
const Device := preload("res://scripts/core/graphics_device.gd")
const SAMPLES := [0,1,4,12]


class RayPass extends CompositorEffect:
	var pipeline := preload("res://scripts/world/solar_pipeline.gd").new()
	var _guard := Mutex.new()
	var _packet := {}
	var _ready: Texture2DRD
	var _current: Texture2DRD
	var _size := Vector2i.ZERO
	var _pending: Array[Texture2DRD] = []
	var _failed := false
	var _dispatches := 0
	var _rays: Secondary
	var _indirect: Texture2DRD
	var _published: Texture2DRD
	var _retired: Array[Texture2DRD]=[]
	var _extent:=Vector2i.ZERO
	var _unavailable:=false
	var _reported:=false
	var _gathers:=0

	func _init() -> void:
		effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_OPAQUE
		access_resolved_depth = true

	func exchange(request: Dictionary) -> Dictionary:
		_guard.lock()
		_packet = request
		var state := {"mask":_ready,"failed":_failed,"dispatches":_dispatches,
			"indirect":_published,"unavailable":_reported,"gathers":_gathers}
		_guard.unlock()
		return state

	func _clear(texture:Texture2DRD, color:Color) -> void:
		if not texture or not pipeline.rd:return
		var rid:=texture.texture_rd_rid
		if rid.is_valid() and pipeline.rd.texture_is_valid(rid):
			pipeline.rd.texture_clear(rid,color,0,1,0,1)

	func _invalidate(fatal:=false) -> void:
		# The previous targets can still be bound for this opaque pass.
		# Clear them now and withdraw publication until the next good frame.
		_clear(_current,Color.WHITE)
		for old in _pending:_clear(old,Color.WHITE)
		_clear(_indirect,Color.TRANSPARENT)
		for old in _retired:_clear(old,Color.TRANSPARENT)
		_guard.lock()
		_failed = fatal
		_ready = null
		_published = null
		_guard.unlock()

	func _fail() -> void:
		push_warning("Ray-traced sunlight unavailable. Retaining sun maps. "+pipeline.error)
		_invalidate(true)

	func _close_secondary() -> void:
		if _indirect:
			_retired.append(_indirect)
			_indirect=null
		_extent=Vector2i.ZERO
		if _rays:
			_rays.dispose()
			_rays=null

	func _reflected(request:Dictionary,depth:RID,scene:RenderSceneData) -> bool:
		if _unavailable or request.modes==0:
			if _rays:_close_secondary()
			return true
		if not _rays:
			_rays=Secondary.new()
			if not _rays.prepare(pipeline.rd):return false
		var size:=Secondary.extent(_size)
		if size!=_extent:
			var target:=_rays.target(size)
			if not target.is_valid():return false
			if _indirect:_retired.append(_indirect)
			_indirect=Texture2DRD.new()
			_indirect.texture_rd_rid=target
			_extent=size
		var dst:=_indirect.texture_rd_rid
		if request.poses.is_empty():
			pipeline.rd.texture_clear(dst,Color.TRANSPARENT,0,1,0,1)
			return true
		return _rays.gather(pipeline,request.colors,depth,dst,size,scene.get_cam_transform(),
				scene.get_cam_projection(),request.sun,request.samples,request.modes)

	func _render_callback(stage: int, data: RenderData) -> void:
		if stage!=EFFECT_CALLBACK_TYPE_PRE_OPAQUE or _failed:return
		_guard.lock()
		var request:=_packet
		_guard.unlock()
		if request.is_empty():
			_invalidate()
			return
		var buffers:=data.get_render_scene_buffers() as RenderSceneBuffersRD
		if not buffers or buffers.get_view_count()!=1:
			_invalidate()
			return
		var extent:=buffers.get_internal_size()
		if extent.x<=2 or extent.y<=2:
			_invalidate()
			return
		var depth:=buffers.get_depth_layer(0)
		if not depth.is_valid():
			_invalidate()
			return
		if not pipeline.rd and not pipeline.prepare(RenderingServer.get_rendering_device()):
			_fail()
			return
		if extent!=_size:
			var target:=pipeline.target(extent)
			if not target.is_valid():
				_fail()
				return
			if _current:_pending.append(_current)
			_current=Texture2DRD.new()
			_current.texture_rd_rid=target
			_size=extent
		# During a terrain swap leave unassigned pixels completely lit.
		# Never keep the previous camera's projection on a new surface.
		var mask:=_current.texture_rd_rid
		var scene:=data.get_render_scene_data()
		if request.poses.is_empty():
			pipeline.rd.texture_clear(mask,Color.WHITE,0,1,0,1)
		else:
			# Borrow the two linear survey textures on the render thread.
			# Never copy the 4001 x 4001 height map per camera.
			var massif:=RenderingServer.texture_get_rd_texture(request.massif)
			var drift:=RenderingServer.texture_get_rd_texture(request.drift)
			if not pipeline.horizon.survey(massif,drift,scene.get_cam_transform().origin,request.sun,request.samples):
				pipeline.error=pipeline.horizon.error
				_fail()
				return
			if not pipeline.scene(request.shapes,request.poses) or not pipeline.trace(depth,mask,extent,
					scene.get_cam_transform(),scene.get_cam_projection(),request.sun,request.samples):
				_fail()
				return
		if not _reflected(request,depth,scene):
			push_warning("Secondary rays unavailable. Retaining sunlight and sky. "+_rays.error)
			_unavailable=true
			_clear(_indirect,Color.TRANSPARENT)
			for old in _retired:_clear(old,Color.TRANSPARENT)
			_close_secondary()
		_guard.lock()
		_ready=_current
		_published=_indirect
		_reported=_unavailable
		if _rays:_gathers=_rays.submissions
		_dispatches=pipeline.submissions
		_guard.unlock()

	func _release(texture: Texture2DRD) -> void:
		var rid:=texture.texture_rd_rid
		texture.texture_rd_rid=RID()
		if rid.is_valid() and pipeline.rd.texture_is_valid(rid):pipeline.rd.free_rid(rid)

	func bound(texture: Texture2DRD) -> void:
		# This command follows the material update on the render queue.
		# A still newer size may already be waiting for the scene thread.
		while not _pending.is_empty() and _pending.front()!=texture:
			_release(_pending.pop_front())

	func bound_return(texture:Texture2DRD) -> void:
		while not _retired.is_empty() and _retired.front()!=texture:
			_release(_retired.pop_front())

	func dispose() -> void:
		if not pipeline.rd:return
		_close_secondary()
		bound_return(null)
		for old in _pending:_release(old)
		_pending.clear()
		if _current:_release(_current)
		_current=null
		pipeline.dispose()


var bounce := false
var reflection := false
var secondary_failed := false
var secondary_dispatches := 0
var _indirect_texture:Texture2DRD
var rays := 0
var stats := {}
var dispatches := 0
var _pass := RayPass.new()
var _lens := Compositor.new()
var _geometry := Geometry.new()
var _world: Node
var _camera: Camera3D
var _texture: Texture2DRD
var _previous: Compositor
var failed := false


func start(world: Node, quality: int) -> void:
	name="SolarVisibility"
	process_mode=PROCESS_MODE_ALWAYS
	process_priority=90
	_world=world
	_camera=world.camera
	_previous=_camera.compositor
	var passes:Array[CompositorEffect]=[_pass]
	if _previous:passes.append_array(_previous.compositor_effects)
	_lens.compositor_effects=passes
	_camera.compositor=_lens
	rays=SAMPLES[quality]
	world.lighting.add_child(self)


func _bind(texture: Texture2DRD) -> void:
	if texture==_texture:return
	_texture=texture
	# Bind one regular RenderingServer texture RID across all the
	# materials, including streaming equipment created after this frame.
	if not texture:RenderingServer.global_shader_parameter_set(&"lf_trace_eye",Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(&"lf_trace_clear",texture.get_rid() if texture else RID())
	if texture:RenderingServer.call_on_render_thread(_pass.bound.bind(texture))


func _bind_return(texture:Texture2DRD) -> void:
	if texture==_indirect_texture:return
	_indirect_texture=texture
	RenderingServer.global_shader_parameter_set(&"lf_trace_return",texture.get_rid() if texture else RID())
	RenderingServer.call_on_render_thread(_pass.bound_return.bind(texture))


func _process(dt: float) -> void:
	if not RenderingServer.render_loop_enabled:return
	if not is_instance_valid(_camera) or not _world.live or not _camera.current or _camera.cull_mask==0:
		_pass.enabled=false
		_bind(null)
		_bind_return(null)
		return
	_pass.enabled=true
	var modes:=0 if secondary_failed else (int(bounce)+2*int(reflection))
	var snapshot:=_geometry.snapshot(_world,dt,modes!=0)
	snapshot.massif=_world.geo.bed.relief.get_rid()
	snapshot.drift=_world.geo.bed.detail.get_rid()
	snapshot.modes=modes
	stats=_geometry.stats
	snapshot.samples=rays
	var state:=_pass.exchange(snapshot)
	dispatches=state.dispatches
	secondary_failed=state.unavailable
	secondary_dispatches=state.gathers
	_bind(state.mask)
	# Gate sampling immediately, then unbind after the render thread
	# has moved the final image to the disposal queue on disable.
	_bind_return(state.indirect if state.mask else null)
	if state.failed:
		failed=true
		Device.rays_failed=true
		_pass.enabled=false
		set_process(false)
		queue_free()
	elif _texture:
		# A rover mirror can see the same materials from another eye.
		var view:=_camera.get_camera_transform()
		var eye:=view.origin
		RenderingServer.global_shader_parameter_set(&"lf_trace_axis",view.basis.z)
		RenderingServer.global_shader_parameter_set(&"lf_trace_eye",Vector4(eye.x,eye.y,eye.z,2. if _indirect_texture and modes!=0 else 1.))


func _exit_tree() -> void:
	_bind(null)
	_bind_return(null)
	_pass.enabled=false
	if is_instance_valid(_camera) and _camera.compositor==_lens:
		# The shutter can change while rays own the pilot stack. Restore
		# the lens with its live effects, including the near contact pass.
		if _previous:
			var current:=_lens.compositor_effects.duplicate()
			current.erase(_pass)
			_previous.compositor_effects=current
		_camera.compositor=_previous
	var retired:=_pass
	RenderingServer.call_on_render_thread(func() -> void:retired.dispose())
