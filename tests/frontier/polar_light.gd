extends SceneTree
## No expedition, save or display changes. Exercise the real sky, solar
## rig and H01 light sockets, including repeated live preset changes.
const Lighting := preload("res://scripts/world/lighting.gd")
const Hearth := preload("res://scripts/structures/hearth.gd")
const Ridge := preload("res://scripts/world/ridge_light.gd")
var checks := 0
var failures := 0


class Valley extends RefCounted:
	var queries := 0

	func base(x:float,_z:float) -> float:
		queries += 1
		return maxf(0.,absf(x)-48.)*.28


class Observer extends Node:
	var actor := {"position":Vector3.ZERO}
	var geo := {"bed":Valley.new()}
	var lighting:Lighting


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(why)


func _exposure(light: Lighting) -> void:
	for gain: float in [.65,1.,1.5]:
		var base := gain*Lighting.BASE_EXPOSURE
		light.set_exposure(gain)
		check(is_equal_approx(light.env.tonemap_exposure,base),"Visor exposure")
		for i in 30:light.adapt(1./60.,true)
		var partial := light.env.tonemap_exposure
		check(partial>base and partial<base*Lighting.CABIN_GAIN,"Gradual entry")
		light.adapt(5.,false)
		for i in 10:light.adapt(1./20.,true)
		check(is_equal_approx(partial,light.env.tonemap_exposure),"Independent of frame subdivision")
		light.adapt(5.,true)
		check(is_equal_approx(light.env.tonemap_exposure,base*Lighting.CABIN_GAIN),"Bounded cabin adjustment")
		light.adapt(5.,false)
		check(is_equal_approx(light.env.tonemap_exposure,base),"Return to selected exposure")
		for i in 15:light.adapt(1./60.,false,true)
		var valley:=light.env.tonemap_exposure
		check(valley>base and valley<base*Lighting.SHADE_GAIN,"Ease into terrain shade")
		light.adapt(5.,false)
		light.adapt(.25,false,true)
		check(is_equal_approx(valley,light.env.tonemap_exposure),"Shadow response independent of time step")
		light.adapt(5.,false,true)
		check(is_equal_approx(light.env.tonemap_exposure,base*Lighting.SHADE_GAIN),"Bounded terrain adjustment")
		light.adapt(5.,true,true)
		check(is_equal_approx(light.env.tonemap_exposure,base*Lighting.CABIN_GAIN),"No double exposure in shaded cabins")
		light.adapt(5.,false)
		check(is_equal_approx(light.env.tonemap_agx_contrast,Lighting.DAY_CONTRAST),"Original grading in daylight")


func _day(light: Lighting) -> void:
	var renderer := RenderingServer.get_current_rendering_method()
	for phase: float in [.0,.27,.61,.84,.999,.0]:
		light.set_phase(phase)
		var sun := Lighting.solar_direction(phase)
		check(light.sun.global_basis.z.is_equal_approx(sun),"Directional light follows clock")
		check(light.sky_surface.get_shader_parameter("sun_vector")==sun,"Disc follows clock")
		check(light.surface.get_shader_parameter("sun_vector")==sun,"Terrain follows clock")
	for level: int in [0,1,2,3,0]:
		light.set_quality(level)
		var sun := light.sun
		var forward := renderer=="forward_plus"
		check(sun.shadow_enabled and sun.directional_shadow_blend_splits,"Directional shadows and split blending")
		check((sun.light_angular_distance>0.)==(level==3 and forward),"PCSS only on Forward+ Ultra")
		var depth := 4096. if level==3 and forward else 128.
		if renderer=="gl_compatibility":depth=1536.
		check(sun.directional_shadow_pancake_size==depth,"Preserve ridge casters across preset changes")
		check(light.env.ssil_enabled==(level==3 and forward),"SSIL fallback")
		check(light.env.ssr_enabled==(level==3 and forward),"SSR fallback")
		check(light.surface.get_shader_parameter("cascade_range")==sun.directional_shadow_max_distance,"Terrain hand-off")
	light.set_quality(3,false)
	check(not light.sun.shadow_enabled and not light.contacts.enabled,"Shadowless preset")
	check(light.surface.get_shader_parameter("cascade_range")==0.,"Shadowless terrain hand-off")


func _hearth(light: Lighting) -> void:
	var home := Hearth.new()
	root.add_child(home)
	home.make()
	var shell := home.find_child("HabShell",true,false) as MeshInstance3D
	var inside := home.find_child("HabFurniture",true,false) as MeshInstance3D
	const cabin := Hearth.LIGHT_MASK | Hearth.REFLECTION_SOURCE
	check(shell.layers==light.rim.DIRECT and inside.layers==cabin,"Isolate exterior and fixed cabin furniture")
	light.rim._set_layers(home,true)
	check(shell.layers==light.rim.INDIRECT and inside.layers==cabin,"Ridge keeps cabin lights and reflection source")
	light.rim._set_layers(home,false)
	check(shell.layers==light.rim.DIRECT and inside.layers==cabin,"Restore direct illumination without recapturing furniture")
	home.set_task_lighting(0)
	check(home._tasks.is_empty(),"Low starts without work cones")
	check(not home._strips.is_empty(),"Powered strip surfaces")
	for level: int in [2,3,0,1,3]:
		# The habitat view sets the room-wide range before tuning task lights.
		for lamp in home._tasks:lamp.distance_fade_length=16.
		home.set_task_lighting(level)
		var shadows := 0
		for lamp in home._tasks:
			check(lamp.visible==(level>=2) and lamp.light_cull_mask==Hearth.LIGHT_MASK,"Local work cones")
			check(lamp.distance_fade_length==3. and lamp.distance_fade_begin==(12. if level==3 else 8.),"Restore the short task fade")
			check(lamp.global_basis.z.y>.99,"Task light aims down")
			if lamp.shadow_enabled:shadows+=1
		check(home._tasks.size()==3 and shadows==int(level==3),"One near bench map on Ultra")
		home.set_power(false)
		for lamp in home._tasks:
			check(not lamp.visible and not lamp.shadow_enabled,"Cold bus releases task lights")
		for strip: Array in home._strips:
			check(strip[0].get_active_material(strip[1])==strip[2],"Emergency strip")
		home.set_power(true)
		for strip: Array in home._strips:
			check(strip[0].get_active_material(strip[1])!=strip[2],"Restore strip")
		for lamp in home._tasks:check(lamp.visible==(level>=2),"Restore powered work light")
	home.free()


func _reflection(light:Lighting) -> void:
	var rig := Observer.new()
	rig.lighting = light
	var bed:Valley = rig.geo.bed
	var ridge := Ridge.new()
	var budget := 1+Ridge.SECTORS*Ridge.RANGES.size()
	ridge.tick(rig,.1,0.)
	check(bed.queries==budget,"One shared horizon survey for diffuse and reflected terrain")
	var profile:Vector4 = light.sky_surface.get_shader_parameter("ridge_0")
	check(profile.x==0. and profile.w>.25,"North clear, east wall reflected")
	var west := ridge._return_from(Vector3(1.,.14,0.).normalized())
	var east := ridge._return_from(Vector3(-1.,.14,0.).normalized())
	check(west.x<-.06 and east.x>.06 and west.y>.015,"Lit escarpment changes with solar azimuth")
	check(west.length()<=Ridge.MAX_GAIN+.0001 and east.length()<=Ridge.MAX_GAIN+.0001,"Bound bright slopes")
	rig.actor.position = Vector3(4.,0.,5.)
	light.set_phase(.1)
	ridge.tick(rig,.2,0.)
	check(bed.queries==budget,"Re-light without resampling")
	rig.actor.position = Vector3(18.,0.,5.)
	ridge.tick(rig,.2,0.)
	check(bed.queries==2*budget,"Re-sample after travel")
	ridge.tick(rig,.5,1.)
	var dark:Vector4 = light.sky_surface.get_shader_parameter("ridge_0")
	check(dark.x< -1.5 and ridge._light.light_energy==0.,"No returned light below the surface")
	ridge.tick(rig,.5,.45)
	check(light.sky_surface.get_shader_parameter("ridge_0")==dark,"Portal hysteresis")
	ridge.tick(rig,.5,0.)
	check(ridge._light.light_energy>0. and bed.queries==2*budget,"Reuse surface data when emerging")
	ridge.configure(false)
	check(light.sky_surface.get_shader_parameter("ridge_0")==-Vector4.ONE,"Restore the unsurveyed reflection")
	rig.free()


func _run() -> void:
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://shaders/frontier_geo.gdshader")
	var light := Lighting.new()
	root.add_child(light)
	light.setup(ground,0)
	_exposure(light)
	_day(light)
	_hearth(light)
	_reflection(light)
	light.free()
	print("Polar light · ",checks," checks · ",failures," errors")
	quit(int(failures>0))
