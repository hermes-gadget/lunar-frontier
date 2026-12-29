extends RefCounted
## Rendering-only state. A room owns its capture, never the expedition save.
## Capture fixed room geometry only. The resulting reflection is available
## to everyone in the room, including moving people and equipment.
const CONTACTS := "rendering/lights_and_shadows/contact_shadow/enabled"
const Device := preload("res://scripts/core/graphics_device.gd")
const Solar := preload("res://scripts/world/solar_visibility.gd")
const Presentation := preload("res://scripts/world/frame_interpolation.gd")
const ROOMS := ["hearth", "room", "control", "workshop", "crew_wing"]

var _local := false
var _adapt := true
var _probe: ReflectionProbe
var _sample := 0.
var _revision := -1
var _setting := -1
var _finish := Vector2i(-1,-1)
var _roof_check := 0.
var _cover := 0.
var _ridge := preload("res://scripts/world/ridge_light.gd").new()
var _afterlight := preload("res://scripts/world/afterlight.gd").new()
var _solar: Solar
var _trace := 0
var _interpolate := false
var _presentation: Presentation


static func copy_lens(source: Environment, target: Environment) -> void:
	# Film and downlink lenses deliberately keep their own sky and fill.
	# Update the player's filter choices without replacing either resource.
	target.tonemap_mode = source.tonemap_mode
	target.tonemap_agx_white = source.tonemap_agx_white
	target.tonemap_agx_contrast = source.tonemap_agx_contrast
	target.tonemap_exposure = source.tonemap_exposure
	target.glow_enabled = source.glow_enabled
	target.ssao_enabled = source.ssao_enabled
	target.ssil_enabled = source.ssil_enabled
	target.ssr_enabled = source.ssr_enabled
	target.ssr_max_steps = source.ssr_max_steps


static func environment(weather: Node, data: Dictionary, forward: bool, survey: bool) -> void:
	var env: Environment = weather.env
	var sun: DirectionalLight3D = weather.sun
	weather.set_quality(maxi(0, data.shadow - 1), data.shadow > 0)
	var contact: bool = data.contact and forward and sun.shadow_enabled
	# The reference lander's independent camera already updates its own
	# short-range compositor. Never multiply two contact solutions.
	weather.contacts.enabled = contact and not survey
	sun.shadow_contact_shadows_allow = contact and survey
	sun.shadow_contact_shadows_blur = .42 if data.shadow < 4 else .6
	if forward:
		# Godot 4.8 requests the full normal/roughness prepass when this
		# switch is set, even if no light participates. Keep Low out of it.
		# This is a live, in-memory renderer setting. Never save it to disk.
		if ProjectSettings.get_setting(CONTACTS,false)!=sun.shadow_contact_shadows_allow:
			ProjectSettings.set_setting(CONTACTS, sun.shadow_contact_shadows_allow)
	env.glow_enabled = data.bloom
	env.ssao_enabled = data.ao > 0 and (forward or weather.compatibility)
	env.ssil_enabled = data.indirect > 0 and forward
	env.ssr_enabled = data.reflection > 0 and forward
	env.ssr_max_steps = [12,20,36,56,84][data.reflection]
	weather.set_exposure(data.exposure*.01)


func configure(weather: Node, data: Dictionary, forward: bool) -> void:
	environment(weather, data, forward, true)
	# One bounded, one-shot probe is supported by all three renderers.
	_local = data.cabin_reflections
	_adapt = data.adaptation
	_ridge.configure(data.ridge_light)
	_afterlight.configure(data.afterlight,data.lights)
	_interpolate=forward and data.get("frame_gen",0)==1
	# Refresh the offscreen lens after Apply, even when the user only
	# changed sampling. No secondary presentation in conventional mode.
	if is_instance_valid(_presentation):
		_presentation.get_parent().remove_child(_presentation)
		_presentation.queue_free()
		_presentation=null
	_trace=0
	if forward and data.shadow>0 and data.get("sun_trace",0)>0 and Device.supports_sun(RenderingServer.get_rendering_device()):
		_trace=clampi(data.sun_trace,0,3)
	if is_instance_valid(_solar):
		if _trace:
			_solar.rays=Solar.SAMPLES[_trace]
		else:
			_solar.get_parent().remove_child(_solar)
			_solar.queue_free()
			_solar=null
	var finish:=Vector2i(data.lights,data.detail)
	if not _local or _finish!=finish:_retire()
	_finish=finish


func _retire() -> void:
	if is_instance_valid(_probe):
		_probe.hide()
		_probe.queue_free()
	_probe = null
	_sample = 0.


func presentation_camera(camera: Camera3D) -> Camera3D:
	# Input, physics, targeting and gameplay always use the live camera.
	# Only world-anchored drawing follows a delayed presentation.
	return _presentation.presentation_camera() if is_instance_valid(_presentation) else camera


func presentation_rover(rover: Node3D) -> Transform3D:
	return _presentation.presentation_rover(rover) if is_instance_valid(_presentation) else rover.global_transform


func light_hands(world: Node, dt: float) -> void:
	world.hands.set_illumination(dt, _cover, world.lamp.visible)


func tick(world: Node, dt: float) -> void:
	if _interpolate and not Device.motion_failed and not is_instance_valid(_presentation):
		_presentation=Presentation.new()
		_presentation.start(world.camera,func() -> bool:
			return not world.live or world.port.in_flight() or world.work.mast)
	if is_instance_valid(_presentation):
		_presentation.follow_rover(world.freight.rover if world.freight.driving and world.freight.chase else null)
	if _trace>0 and not Device.rays_failed and not is_instance_valid(_solar):
		_solar=Solar.new()
		_solar.start(world,_trace)
	# The top of a cut column can be metres above the playing floor.
	# Sample at the actual eye. Open pits and exposed ledges stay lit.
	_roof_check -= dt
	if _roof_check <= 0.:
		_roof_check = .09
		var eye: Vector3 = world.camera.position
		_cover = smoothstep(.12, 3., world.geo.height(eye.x, eye.z) - eye.y)
	_ridge.tick(world,dt,_cover)
	world.lighting.shelter(dt,_cover)
	_afterlight.follow(world.geo,world.camera.position)
	var inside: bool = world.actor.comfortable and not world.work.mast and not world.freight.riding and not world.port.in_flight()
	world.lighting.adapt(dt, inside and _adapt)
	if not inside or not _local:
		if _probe != null:_retire()
		return
	_sample -= dt
	if _sample > 0.:return
	_sample = .15
	var feet: Vector3 = world.actor.position
	var view: Node3D = world.hab_view
	# Consult the presentation of nearby modules. Never ask the pressure
	# simulation to rebuild a zone, advance power or move a door for a probe.
	for p: Dictionary in world.hab.near(feet, 9.):
		if p.kind not in ROOMS or not view.animate.has(p.id):continue
		var room: Dictionary = view.animate[p.id]
		var base: Node3D = room.base
		var point := base.to_local(feet)
		var size: Vector3 = Vector3(6,3,10) if p.kind == "hearth" else world.hab.catalog[p.kind].size
		if not room.powered or not base.visible or absf(point.x) > size.x*.5 or absf(point.z) > size.z*.5:continue
		if point.y < -.12 or point.y > size.y-.05:continue
		var setting: int = room.get("lighting", 0)
		if is_instance_valid(_probe) and _probe.get_parent() == base and _revision == world.hab.revision and setting == _setting:
			return
		_retire()
		_setting = setting
		_revision = world.hab.revision
		_probe = ReflectionProbe.new()
		_probe.name = "CabinReflection"
		_probe.update_mode = ReflectionProbe.UPDATE_ONCE
		_probe.cull_mask = view.Hearth.REFLECTION_SOURCE
		_probe.reflection_mask = view.Hearth.LIGHT_MASK
		_probe.interior = true
		_probe.box_projection = true
		_probe.size = size
		_probe.position = Vector3.UP*size.y*.5
		_probe.blend_distance = .46
		_probe.intensity = .82
		_probe.mesh_lod_threshold = 3.
		_probe.max_distance = size.length()*.62
		base.add_child(_probe)
		return
	if _probe != null:_retire()
