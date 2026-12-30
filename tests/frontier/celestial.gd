extends SceneTree
## Exercise the rendering rig only, without a save, camera or simulation.
const Lighting := preload("res://scripts/world/lighting.gd")
const SkyClock := preload("res://scripts/world/celestial.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok:bool,why:String) -> void:
	checks+=1
	if not ok:
		push_error(why)
		failures+=1


func _geometry() -> void:
	var home := Lighting.HOME.normalized()
	var separation := PI
	for i in 4096:
		var solar := Lighting.solar_direction(i/4096.)
		separation=minf(separation,home.angle_to(solar))
	var margin := separation-asin(SkyClock.EARTH_RADIUS)-.00464
	check(absf(rad_to_deg(margin)-3.198)<.002,"Solar disc always clears Earth on this path")
	check(absf(rad_to_deg(asin(SkyClock.EARTH_RADIUS))*2.-1.899)<.002,"Mean Earth angular diameter")
	var ratio := SkyClock.reflected_ratio(1.)
	check(ratio>.000118 and ratio<.000120,"Full Earth reflected visual power")
	check(absf(SkyClock.reflected_ratio(0.)/ratio-1./PI)<1e-7,"Lambert quadrature")
	check(SkyClock.reflected_ratio(-1.)<1e-15,"No sunlit face at conjunction")
	check(absf(SkyClock.visibility(home.y,home.y/-home.z)-.5)<.0001,"Ridge bisects the disc")
	var base := SkyClock.equator(home,0.)
	var sidereal := SkyClock.equator(home,SkyClock.SIDEREAL_DAYS/SkyClock.SYNODIC_DAYS)
	check(base.is_equal_approx(sidereal),"Stellar frame returns after one sidereal month")
	check(not base.is_equal_approx(SkyClock.equator(home,1.)),"Stars do not reset at illumination wrap")
	var south := home.cross(Vector3.LEFT).normalized()
	check(absf(rad_to_deg(base.z.angle_to(-south))-23.44)<.001,"Terrestrial obliquity")
	var offset := SkyClock.longitude_offset(SkyClock.EARTH_DAY_HOURS/24./SkyClock.SYNODIC_DAYS)
	check(is_equal_approx(offset,SkyClock.longitude_offset(0.)),"Sidereal rotation relative to stars")
	check(SkyClock.PEAKS.size()==512 and SkyClock.CITIES.size()>60,"Stellar and city sources available")


func _rig() -> void:
	var ground := ShaderMaterial.new()
	ground.shader=preload("res://shaders/frontier_geo.gdshader")
	var light := Lighting.new()
	root.add_child(light)
	light.setup(ground,0)
	var earth := light.earthshine
	check(earth.global_basis.z.is_equal_approx(Lighting.HOME.normalized()),"Earthshine follows visible disc")
	check(earth.light_specular==0. and not earth.shadow_enabled,"No solar occlusion trace or extra atlas")
	check(earth.light_cull_mask==(light.rim.DIRECT | light.rim.INDIRECT),"Exterior receivers only")
	light.set_phase(.29842)
	var dark := earth.light_energy
	light.set_phase(.7969)
	var bright := earth.light_energy
	check(dark<bright*.001 and bright>.00035 and bright<.00039,"Earthshine follows solar phase")
	var heights := PackedFloat32Array()
	heights.resize(12)
	heights[0]=.3
	light.set_horizon(heights)
	check(earth.light_energy==0. and not earth.visible,"Northern ridge hides Earth")
	heights[0]=0.
	light.set_horizon(heights,true)
	check(earth.light_energy==0.,"Sheltered horizon disables Earthshine")
	light.set_horizon(PackedFloat32Array())
	light.shelter(1.,1.)
	check(earth.light_energy==0.,"Low without survey respects roof cover")
	light.shelter(1.,0.)
	check(is_equal_approx(earth.light_energy,bright),"Recover on leaving shelter")
	var sky := light.sky_surface
	light.set_exposure(.65)
	check(sky.get_shader_parameter("star_gain")==0.,"Bright visor threshold")
	light.set_exposure(1.)
	var nominal:float=sky.get_shader_parameter("star_gain")
	light.set_exposure(1.5)
	check(nominal>0. and sky.get_shader_parameter("star_gain")>nominal,"Dim visor reveals stellar flux")
	light.set_phase(.0,1.)
	check(light.direction==Lighting.solar_direction(0.),"Original solar clock")
	check(is_equal_approx(sky.get_shader_parameter("earth_spin"),SkyClock.longitude_offset(1.)),"Unwrapped Earth rotation")
	var ascent := ShaderMaterial.new()
	ascent.shader=Lighting.SKY_SHADER
	Lighting.copy_sky(sky,ascent)
	for key:String in ["earth_spin","equator","night_map","stellar_atlas","star_gain"]:
		check(ascent.get_shader_parameter(key)==sky.get_shader_parameter(key),"Ascent copies "+key)
	light.free()


func _run() -> void:
	_geometry()
	_rig()
	print("Celestial rig · ",checks," checks · ",failures," errors")
	quit(int(failures>0))
