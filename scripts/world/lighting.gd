class_name PolarLighting
extends Node3D
## Scaled polar daylight. Phase only advances through the simulation.
const SKY_SHADER := preload("res://shaders/firmament.gdshader")
const EARTH_MAP := preload("res://assets/terrain/home.png")
const HOME := Vector3(0.0,.128,-.991774)
const ARRIVAL_AZIMUTH := 107.5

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


func setup(ground_material: ShaderMaterial, quality := 2, rock_material:ShaderMaterial=null) -> void:
	stone=rock_material
	name = "PolarLight"
	compatibility = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	surface = ground_material
	var world := WorldEnvironment.new()
	add_child(world)
	sky_surface.shader = SKY_SHADER
	sky_surface.set_shader_parameter("earth_map", EARTH_MAP)
	sky_surface.set_shader_parameter("earth_vector", HOME)
	var dome := Sky.new()
	dome.sky_material = sky_surface
	dome.radiance_size = Sky.RADIANCE_SIZE_256
	dome.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = dome
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.42,.46,.55)
	env.ambient_light_energy = .62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.19
	env.glow_intensity = .145
	env.glow_bloom = 0
	env.glow_hdr_threshold = 2.17
	env.ssao_radius = .78
	env.ssao_intensity = 1.48
	env.ssao_power = 1.58
	env.ssil_radius = 2.2
	env.ssil_intensity = .75
	env.ssr_max_steps = 48
	world.environment = env
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		var passes:=Compositor.new()
		passes.compositor_effects=[contacts]
		world.compositor=passes
	sun.name = "Sun"
	sun.light_cull_mask = rim.DIRECT
	sun.light_color = Color(1,.981,.949)
	sun.light_specular = .58
	sun.shadow_enabled = true
	sun.shadow_bias = .055
	sun.shadow_normal_bias = .78
	sun.shadow_contact_shadows_allow=false
	sun.directional_shadow_split_2 = .149
	sun.directional_shadow_split_3 = .405
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	set_quality(quality)
	set_phase(0)


func set_quality(level: int, cast_sun:=true) -> void:
	contacts.enabled = level>=2 and not compatibility
	sun.directional_shadow_max_distance = [80.,133.,220.,300.][clampi(level,0,3)]
	sun.shadow_enabled=cast_sun
	rim.set_range(sun.directional_shadow_max_distance if cast_sun else 0.)
	var reach:=sun.directional_shadow_max_distance if cast_sun else 0.
	surface.set_shader_parameter("cascade_range",reach)
	if stone:stone.set_shader_parameter("cascade_range",reach)
	# Ground and equipment share the same receiver. Keep the terrain's
	# depth adjustment local to its own caster so contact at a tyre or
	# support foot survives a low-resolution directional atlas.
	surface.set_shader_parameter("terrain_bias",[.0058,.004,.0014,.0014][clampi(level,0,3)])
	sun.directional_shadow_split_1 = [.176,.125,.048,.048][clampi(level,0,3)]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if level >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	var penumbra:=level>=3 and not compatibility
	# PCSS needs the original depths of mountain blockers. Flattening
	# them at the 128 m plane can leave a sunlit patch inside a crater.
	sun.directional_shadow_pancake_size=4096. if penumbra else 128.
	sun.light_angular_distance = .53 if penumbra else .0
	# The PCSS kernel takes a radius. Keep the disk diameter on the
	# light and halve the search width for the 0.265 degree solar limb.
	sun.shadow_blur = .5 if penumbra else 1.
	env.glow_enabled = level >= 1
	env.ssao_enabled = level >= 1
	env.ssil_enabled = level >= 3 and not compatibility
	env.ssr_enabled = level >= 3 and not compatibility


static func solar_direction(phase: float) -> Vector3:
	var azimuth := deg_to_rad(ARRIVAL_AZIMUTH)-TAU*phase
	var elevation := deg_to_rad(8.4 + 2.9 * sin(TAU*phase) - 1.05 * sin(2.0*TAU*phase))
	return Vector3(sin(azimuth)*cos(elevation),sin(elevation),-cos(azimuth)*cos(elevation))


func set_phase(phase: float) -> void:
	direction = solar_direction(phase)
	sun.look_at(-direction,Vector3.UP)
	sun.light_energy = 3.25
	sky_surface.set_shader_parameter("sun_vector",direction)
	sky_surface.set_shader_parameter("earth_spin", .034 + phase)
	surface.set_shader_parameter("sun_vector",direction)
	if stone:stone.set_shader_parameter("sun_vector",direction)
