class_name PolarLighting
extends Node3D
## Scaled polar daylight. Phase only advances through the simulation.
const Celestial := preload("res://scripts/world/celestial.gd")
const SKY_SHADER := preload("res://shaders/firmament.gdshader")
const EARTH_MAP := preload("res://assets/terrain/home.png")
const HOME := Vector3(0.0,.128,-.991774)
const ARRIVAL_AZIMUTH := 107.5
const SUN_COLOR := Color(1.,.982,.956)
const SUN_ENERGY := 3.25
const SUN_SPECULAR := .68
const BASE_EXPOSURE := 1.19
const CABIN_GAIN := 1.16
const SHADE_GAIN := 1.42
const DAY_CONTRAST := 1.285

const Contacts:=preload("res://scripts/world/near_contacts.gd")
var contacts:=Contacts.new()
var rim:=preload("res://scripts/world/rim_light.gd").new()
var earthshine := DirectionalLight3D.new()
var _earth_visible := 1.
var sun := DirectionalLight3D.new()
var env := Environment.new()
var sky_surface := ShaderMaterial.new()
var rendezvous_sky:Sky
var surface: ShaderMaterial
var stone:ShaderMaterial
var direction := Vector3.UP
var compatibility := false
var _forward := false
var _exposure := 1.
var _adaptation := 0.
var _shade := 0.
var _shelter := 0.
var _surveyed := false


func setup(ground_material: ShaderMaterial, quality := 2, rock_material:ShaderMaterial=null,
		pilot:Camera3D=null) -> void:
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
	sky_surface.set_shader_parameter("earth_radius",Celestial.EARTH_RADIUS)
	sky_surface.set_shader_parameter("night_map",Celestial.cities())
	sky_surface.set_shader_parameter("stellar_atlas",Celestial.atlas())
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
	env.tonemap_agx_contrast = DAY_CONTRAST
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
		# The field camera's shutter, Sun rays and interpolation stack
		# retain its effects. Independent lenses must not inherit its
		# clipping planes. Older single-camera scenes use the world.
		if pilot:pilot.compositor=passes
		else:world.compositor=passes
	sun.name = "Sun"
	sun.light_cull_mask = rim.DIRECT
	sun.light_color = SUN_COLOR
	sun.light_energy = SUN_ENERGY
	sun.light_specular = SUN_SPECULAR
	sun.shadow_contact_shadows_allow=false
	sun.directional_shadow_fade_start = .78
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	# Diffuse only, on the same exterior layers as the ridge return.
	# Zero specular keeps this out of solar ray and terrain shadow paths.
	earthshine.name="Earthshine"
	earthshine.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	earthshine.light_cull_mask=rim.DIRECT | rim.INDIRECT
	earthshine.light_bake_mode=Light3D.BAKE_DISABLED
	earthshine.light_indirect_energy=0.
	earthshine.light_specular=0.
	earthshine.light_color=Color(.84,.925,1.)
	earthshine.shadow_enabled=false
	earthshine.shadow_contact_shadows_allow=false
	add_child(earthshine)
	earthshine.look_at(-HOME,Vector3.UP)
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
	_update_earthshine()
	_ambient()


func set_horizon(heights:PackedFloat32Array, sheltered:=false) -> void:
	_surveyed=heights.size()==12
	# HOME sits due north, the first sample of the existing horizon scan.
	_earth_visible=Celestial.visibility(HOME.y,heights[0]) if _surveyed else 1.
	if sheltered:_earth_visible=0.
	_update_earthshine()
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
	var gain := lerpf(1.,SHADE_GAIN,_shade)
	env.tonemap_exposure = BASE_EXPOSURE * _exposure * lerpf(gain,CABIN_GAIN,_adaptation)
	env.tonemap_agx_contrast = DAY_CONTRAST-.075*_shade*(1.-_adaptation)
	set_star_exposure(env.tonemap_exposure/BASE_EXPOSURE)


func set_star_exposure(gain:float) -> void:
	# Retinal threshold for unresolved points in the visor. Avoid raising
	# the sky floor when taking a long exposure.
	sky_surface.set_shader_parameter("star_gain",smoothstep(.75,1.65,gain))


func adapt(dt: float, in_cabin: bool, shaded:=false) -> void:
	# Half a stop in the lee of a ridge. A bright HUD, a flash of foil or a
	# turn toward black sky cannot change the meter. Cabin lighting has its
	# own response, even if Hearth stands in the middle of a shadow.
	var goal := 1. if in_cabin else 0.
	var valley := 1. if shaded and not in_cabin else 0.
	if _adaptation==goal and _shade==valley:return
	_shade=lerpf(_shade,valley,1.-exp(-(1.85 if shaded else 4.5)*dt))
	if absf(_shade-valley)<.001:_shade=valley
	var rate := 2.45 if in_cabin else 5.8
	_adaptation = lerpf(_adaptation,goal,1.-exp(-rate*dt))
	if absf(_adaptation-goal)<.001:_adaptation=goal
	set_exposure(_exposure)


static func solar_direction(phase: float) -> Vector3:
	var azimuth := deg_to_rad(ARRIVAL_AZIMUTH)-TAU*phase
	var elevation := deg_to_rad(8.4 + 2.9 * sin(TAU*phase) - 1.05 * sin(2.0*TAU*phase))
	return Vector3(sin(azimuth)*cos(elevation),sin(elevation),-cos(azimuth)*cos(elevation))


func _update_earthshine() -> void:
	var ratio := Celestial.reflected_ratio(-HOME.normalized().dot(direction))
	earthshine.light_energy=sun.light_energy*ratio*_earth_visible*(1.-_shelter)
	earthshine.visible=earthshine.light_energy>0.


static func copy_sky(source:ShaderMaterial,target:ShaderMaterial) -> void:
	# Match the fixed instant at which a separate ascent camera took over.
	for key:String in ["earth_spin","earth_radius","equator","night_map","stellar_atlas","star_gain"]:
		target.set_shader_parameter(key,source.get_shader_parameter(key))


func set_phase(phase: float, cycles:=NAN) -> void:
	if is_nan(cycles):cycles=phase
	direction = solar_direction(phase)
	sun.look_at(-direction,Vector3.UP)
	sky_surface.set_shader_parameter("sun_vector",direction)
	sky_surface.set_shader_parameter("earth_spin",Celestial.longitude_offset(cycles))
	sky_surface.set_shader_parameter("equator",Celestial.equator(HOME,cycles))
	_update_earthshine()
	surface.set_shader_parameter("sun_vector",direction)
	if stone:stone.set_shader_parameter("sun_vector",direction)
