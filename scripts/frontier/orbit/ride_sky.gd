extends Node3D
## One metre-scale flight stage on a private visual layer. The camera
## sees this scene OR the player's terrain in the normal game viewport.
## The lunar chart can pass directly to the playable habitat on arrival.
const Orbit:=preload("res://scripts/world/orbit.gd")
const Lighting:=preload("res://scripts/world/lighting.gd")
const Optics:=preload("res://scripts/world/field_optics.gd")
const LAYER:=1<<14
const ALTITUDE:=98000.
const RANGE:=112000.
const RATE:=1634.
const TURN:=Basis(Vector3.UP,PI*.25)
const TRACK:=Vector2(.70710678,.70710678)
var limb:Orbit
var environment:Environment
var day:=Vector3.UP
var home:=Lighting.HOME
var _world:Node
var _tier:=0
var _origin:=Vector2.ZERO
var _reader:Thread
var _prepared:=false
var _available:=false
var _key:=DirectionalLight3D.new()
var _sky:=ShaderMaterial.new()
var _phase:=Vector3.INF


func mount(world:Node,quality:int,launch:Vector3,previous:Orbit=null)->void:
	_world=world
	_tier=quality
	_origin=Vector2(launch.x,launch.z)
	if is_instance_valid(previous):
		limb=previous
		_prepared=true
		_available=true
		limb.set_detail(quality)
	else:
		# The atlas is purely CPU data until the render thread receives
		# it. Load during the surface leg rather than at the horizon cut.
		limb=Orbit.new()
		_reader=Thread.new()
		if _reader.start(Orbit.read_charts)!=OK:_reader=null
	add_child(limb)
	limb.basis=TURN
	isolate(limb)
	_prepare_lens(world.lighting)
	_key.name="OrbitalDaylight"
	_key.layers=LAYER
	_key.light_cull_mask=LAYER
	_key.shadow_caster_mask=LAYER
	_key.light_color=Lighting.SUN_COLOR
	_key.light_energy=Lighting.SUN_ENERGY
	_key.light_specular=Lighting.SUN_SPECULAR
	_key.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_key.directional_shadow_blend_splits=true
	_key.shadow_contact_shadows_allow=false
	add_child(_key)
	refresh(quality)


func _prepare_lens(weather:Lighting)->void:
	environment=weather.env.duplicate()
	if _world.orbit.sky:
		environment.sky=_world.orbit.sky
		_sky=environment.sky.sky_material
	else:
		_sky.shader=Lighting.SKY_SHADER
		_sky.set_shader_parameter("earth_map",Lighting.EARTH_MAP)
		_sky.set_shader_parameter("earth_vector",Lighting.HOME)
		environment.sky=Sky.new()
		environment.sky.sky_material=_sky
		environment.sky.radiance_size=Sky.RADIANCE_SIZE_64
		environment.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
		_world.orbit.sky=environment.sky
	# Regolith reflected into the lower hemisphere supplies soft fill.
	# A permanently black sky and one hard sun keep the outlines clear.
	environment.ambient_light_color=Color("879ab2")
	environment.ambient_light_energy=.96
	environment.ambient_light_sky_contribution=.31


func refresh(quality:int)->void:
	_tier=quality
	if _available:limb.set_detail(quality)
	var weather:Lighting=_world.lighting
	var sun:=weather.sun
	_key.shadow_enabled=sun.shadow_enabled
	_key.light_angular_distance=sun.light_angular_distance
	_key.shadow_normal_bias=sun.shadow_normal_bias
	_key.shadow_bias=sun.shadow_bias
	_key.shadow_blur=sun.shadow_blur
	_key.directional_shadow_max_distance=clampf(sun.directional_shadow_max_distance,96.,225.)
	_key.directional_shadow_mode=sun.directional_shadow_mode
	Optics.copy_lens(weather.env,environment)
	_phase=Vector3.INF


func isolate(branch:Node,mask:=LAYER)->void:
	if branch is GeometryInstance3D:
		branch.layers=mask
	elif branch is Light3D:
		branch.layers=mask
		branch.light_cull_mask=mask
		branch.shadow_caster_mask=mask
	for child in branch.get_children():isolate(child,mask)


func prepare(wait:=false)->bool:
	if _prepared:return _available
	if not wait and (not _reader or _reader.is_alive()):return false
	var charts:Dictionary=_reader.wait_to_finish() if _reader else Orbit.read_charts()
	_reader=null
	_prepared=true
	if not charts.is_empty():_available=limb.setup(_tier,_world.geo,charts)
	limb.visible=_available
	return _available


func stage(height:float=ALTITUDE,distance:float=RANGE)->void:
	var weather:Lighting=_world.lighting
	var source:=weather.direction
	if _phase!=source:
		_phase=source
		_sky.set_shader_parameter("sun_vector",source)
		Lighting.copy_sky(weather.sky_surface,_sky)
	# Chart metres travel east of the pole. Rotate the entire astronomical
	# frame through the same angle as the local tangent and the horizon.
	var frame:=Orbit._advance(_origin,_origin.length())*Orbit._advance(TRACK,distance)
	var local:=TURN*frame.transposed()
	day=local*source
	home=local*Lighting.HOME
	if prepare(true):limb.stage(height,distance,TRACK,frame.transposed()*source,_origin)
	_key.basis=Basis.looking_at(-day,Vector3.FORWARD if absf(day.y)>.996 else Vector3.UP)
	environment.sky_rotation=(global_basis.orthonormalized()*local).get_euler()
	environment.tonemap_exposure=weather.env.tonemap_exposure


func detach_limb()->Orbit:
	if not is_instance_valid(limb) or not prepare(true):return null
	var current:=limb
	remove_child(current)
	limb=null
	_available=false
	return current


func _exit_tree()->void:
	if _reader and _reader.is_started():_reader.wait_to_finish()
	_reader=null
