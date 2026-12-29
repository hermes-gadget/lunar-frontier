class_name PolarLighting
extends Node3D
## Scaled polar daylight. Phase only advances through the simulation.
const SKY_SHADER := preload("res://shaders/firmament.gdshader")
const EARTH_MAP := preload("res://assets/terrain/home.png")
const HOME := Vector3(0.0,.128,-.991774)
const ARRIVAL_AZIMUTH := 107.5
const SUN_COLOR := Color(1.,.982,.956)
const SUN_ENERGY := 3.25
const SUN_SPECULAR := .68
const BASE_EXPOSURE := 1.19
const CABIN_GAIN := 1.16

const Contacts:=preload("res://scripts/world/near_contacts.gd")
var contacts:=Contacts.new()
var rim:=preload("res://scripts/world/rim_light.gd").new()
var sun := DirectionalLight3D.new()
var env := Environment.new()
var sky_surface := ShaderMaterial.new()
var surface: ShaderMaterial
var stone:ShaderMaterial
var direction := Vector3.UP
var compatibility := false
var _forward := false
var _exposure := 1.
var _adaptation := 0.
var _shelter := 0.
var _surveyed := false


func setup(ground_material: ShaderMaterial, quality := 2, rock_material:ShaderMaterial=null) -> void:
	stone=rock_material
	name = "PolarLight"
	var renderer := RenderingServer.get_current_rendering_method()
	compatibility = renderer == "gl_compatibility"
	_forward = renderer == "forward_plus"
	surface = ground_material
	var world := WorldEnvironment.new()
	add_child(world)
	sky_surface.shader = SKY_SHADER
	sky_surface.set_shader_parameter("earth_map", EARTH_MAP)
	sky_surface.set_shader_parameter("earth_vector", HOME)
	var dome := Sky.new()
	dome.sky_material = sky_surface
	# The specular map sees the local horizon. The background pass
	# draws the astronomical sky directly at the viewport resolution.
	dome.radiance_size = Sky.RADIANCE_SIZE_128 if _forward else Sky.RADIANCE_SIZE_64
	dome.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = dome
	# Retain a cool shadow floor for unlit equipment, then let the soil
	# contribute more to down-facing surfaces than to the exposed deck.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = .63
	set_horizon(PackedFloat32Array())
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_contrast = 1.285
	env.tonemap_agx_white = 15.2
	set_exposure(1.)
	# Keep the lens response tight around ports, lamps and hot exhaust.
	# Mobile and Compatibility have less range for thresholding highlights.
	env.glow_intensity = .158 if _forward else .098
	env.glow_bloom = 0.
	env.glow_hdr_threshold = 2.32 if _forward else .96
	env.glow_hdr_scale = 1.24
	env.glow_hdr_luminance_cap = 7.
	if not compatibility:
		env.set_glow_level(0,.24)
		env.set_glow_level(1,.72)
		env.set_glow_level(2,.49)
		env.set_glow_level(3,.16)
		env.set_glow_level(4,0.)
	# Work at the scale of a wheel, table leg or an equipment foot.
	# Broad ambient occlusion on top of SSIL buries recessed gauges.
	env.ssao_radius = .59
	env.ssao_intensity = 1.03 if compatibility else 1.68
	env.ssao_power = 1.45
	env.ssao_detail = .69
	env.ssao_light_affect = .075
	env.ssil_radius = 1.62
	env.ssil_intensity = .63
	env.ssr_max_steps = 48
	env.ssr_depth_tolerance = .15
	world.environment = env
	if _forward:
		var passes:=Compositor.new()
		passes.compositor_effects=[contacts]
		world.compositor=passes
	sun.name = "Sun"
	sun.light_cull_mask = rim.DIRECT
	sun.light_color = SUN_COLOR
	sun.light_energy = SUN_ENERGY
	sun.light_specular = SUN_SPECULAR
	sun.shadow_contact_shadows_allow=false
	sun.directional_shadow_fade_start = .78
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	set_quality(quality)
	set_phase(0)


func _ambient() -> void:
	# Under a roof the sky convolution goes nearly black. Hold a subdued
	# floor in the visor, with the surface normal and cavities still visible.
	# Direct light, the torch and luminous equipment keep their own exposure.
	var level:=Color(.413,.438,.489) if _surveyed else Color(.455,.491,.552)
	env.ambient_light_color=level.lerp(Color(.46,.491,.562),_shelter)
	env.ambient_light_sky_contribution=lerpf(.374 if _surveyed else .27,.12,_shelter)


func shelter(dt:float, cover:float) -> void:
	var next:=move_toward(_shelter,cover,dt*2.6)
	if next==_shelter:return
	_shelter=next
	_ambient()


func set_horizon(heights:PackedFloat32Array, sheltered:=false) -> void:
	_surveyed=heights.size()==12
	_ambient()
	if not _surveyed or sheltered:
		# Negative values distinguish the unsurveyed and roofed cases.
		sky_surface.set_shader_parameter("ridge_0",Vector4.ONE*(-2. if sheltered else -1.))
		return
	for i in 3:
		var j := i*4
		var group := Vector4(heights[j],heights[j+1],heights[j+2],heights[j+3])
		sky_surface.set_shader_parameter("ridge_%d"%i,group)


func set_quality(level: int, cast_sun:=true) -> void:
	level = clampi(level,0,3)
	contacts.enabled = _forward and level>=2 and cast_sun
	sun.directional_shadow_max_distance = [80.,133.,220.,300.][level]
	sun.shadow_enabled=cast_sun
	rim.set_range(sun.directional_shadow_max_distance if cast_sun else 0.)
	var reach:=sun.directional_shadow_max_distance if cast_sun else 0.
	surface.set_shader_parameter("cascade_range",reach)
	if stone:stone.set_shader_parameter("cascade_range",reach)
	# Ground and equipment share the same receiver. Keep the terrain's
	# depth adjustment local to its own caster so contact at a tyre or
	# support foot survives a low-resolution directional atlas.
	surface.set_shader_parameter("terrain_bias",[.0058,.004,.0014,.0014][level])
	# Keep the first split near the engineer even as the outer split
	# moves out to 300 m. Blend through the second split across the yard.
	sun.shadow_bias = [.055,.055,.046,.047][level]
	sun.shadow_normal_bias = [.78,.78,.71,.69][level]
	sun.directional_shadow_split_1 = [.135,.104,.05,.044][level]
	sun.directional_shadow_split_2 = .16
	sun.directional_shadow_split_3 = .425
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if level >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	var penumbra := _forward and level>=3 and cast_sun
	# PCSS needs the original depths of mountain blockers. Flattening
	# them at the 128 m plane can leave a sunlit patch inside a crater.
	# GLES clips casters beyond the near plane. Keep the distant ridge
	# over the landing site in the light volume even on the Low atlas.
	sun.directional_shadow_pancake_size = 1536. if compatibility else (4096. if penumbra else 128.)
	sun.light_angular_distance = .53 if penumbra else .0
	# The PCSS kernel takes a radius. Keep the disk diameter on the
	# light and halve the search width for the 0.265 degree solar limb.
	sun.shadow_blur = .5 if penumbra else 1.
	env.glow_enabled = level >= 1
	env.ssao_enabled = level >= 1 and (_forward or compatibility)
	env.ssil_enabled = level >= 3 and _forward
	env.ssr_enabled = level >= 3 and _forward


func set_exposure(multiplier: float) -> void:
	_exposure = multiplier
	env.tonemap_exposure = BASE_EXPOSURE * _exposure * lerpf(1.,CABIN_GAIN,_adaptation)


func adapt(dt: float, in_cabin: bool) -> void:
	# Just over a fifth of a stop under the cabin lights. React to removal of
	# the visor, never to the screen average. The Moon stays black when
	# looking away from a lamp and camera cuts cannot pump the exposure.
	var goal := 1. if in_cabin else 0.
	if _adaptation == goal:return
	var rate := 2.45 if in_cabin else 5.8
	_adaptation = lerpf(_adaptation,goal,1.-exp(-rate*dt))
	if absf(_adaptation-goal)<.001:_adaptation=goal
	set_exposure(_exposure)


static func solar_direction(phase: float) -> Vector3:
	var azimuth := deg_to_rad(ARRIVAL_AZIMUTH)-TAU*phase
	var elevation := deg_to_rad(8.4 + 2.9 * sin(TAU*phase) - 1.05 * sin(2.0*TAU*phase))
	return Vector3(sin(azimuth)*cos(elevation),sin(elevation),-cos(azimuth)*cos(elevation))


func set_phase(phase: float) -> void:
	direction = solar_direction(phase)
	sun.look_at(-direction,Vector3.UP)
	sky_surface.set_shader_parameter("sun_vector",direction)
	sky_surface.set_shader_parameter("earth_spin", .034 + phase)
	surface.set_shader_parameter("sun_vector",direction)
	if stone:stone.set_shader_parameter("sun_vector",direction)
