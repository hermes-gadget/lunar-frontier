extends Node
## A camera-specific, pre-opaque sun visibility buffer for the expedition.
## It supplements cascades on geology and the close-up hard finishes.
## No frame readback, canvas pass or access to playback/simulation state.
const Geometry := preload("res://scripts/world/solar_geometry.gd")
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

	func _init() -> void:
		effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_OPAQUE
		access_resolved_depth = true

	func exchange(request: Dictionary) -> Dictionary:
		_guard.lock()
		_packet = request
		var state := {"mask":_ready,"failed":_failed,"dispatches":_dispatches}
		_guard.unlock()
		return state

	func _fail() -> void:
		push_warning("Ray-traced sunlight unavailable. Retaining sun maps. "+pipeline.error)
		_guard.lock()
		_failed = true
		_ready = null
		_guard.unlock()

	func _render_callback(stage: int, data: RenderData) -> void:
		if stage!=EFFECT_CALLBACK_TYPE_PRE_OPAQUE or _failed:return
		_guard.lock()
		var request:=_packet
		_guard.unlock()
		if request.is_empty():return
		var buffers:=data.get_render_scene_buffers() as RenderSceneBuffersRD
		if not buffers or buffers.get_view_count()!=1:return
		var extent:=buffers.get_internal_size()
		if extent.x<=2 or extent.y<=2:return
		var depth:=buffers.get_depth_layer(0)
		if not depth.is_valid():return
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
		if request.poses.is_empty():
			pipeline.rd.texture_clear(mask,Color.WHITE,0,1,0,1)
		else:
			var scene:=data.get_render_scene_data()
			if not pipeline.scene(request.shapes,request.poses) or not pipeline.trace(depth,mask,extent,
					scene.get_cam_transform(),scene.get_cam_projection(),request.sun,request.samples):
				pipeline.rd.texture_clear(mask,Color.WHITE,0,1,0,1)
				_fail()
				return
		_guard.lock()
		_ready=_current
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

	func dispose() -> void:
		if not pipeline.rd:return
		for old in _pending:_release(old)
		_pending.clear()
		if _current:_release(_current)
		_current=null
		pipeline.dispose()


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
	_lens.compositor_effects=[_pass]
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


func _process(dt: float) -> void:
	if not RenderingServer.render_loop_enabled:return
	if not is_instance_valid(_camera) or not _world.live or not _camera.current or _camera.cull_mask==0:
		_pass.enabled=false
		_bind(null)
		return
	_pass.enabled=true
	var snapshot:=_geometry.snapshot(_world,dt)
	stats=_geometry.stats
	snapshot.samples=rays
	var state:=_pass.exchange(snapshot)
	dispatches=state.dispatches
	_bind(state.mask)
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
		RenderingServer.global_shader_parameter_set(&"lf_trace_eye",Vector4(eye.x,eye.y,eye.z,1.))


func _exit_tree() -> void:
	_bind(null)
	_pass.enabled=false
	if is_instance_valid(_camera) and _camera.compositor==_lens:_camera.compositor=_previous
	var retired:=_pass
	RenderingServer.call_on_render_thread(func() -> void:retired.dispose())
