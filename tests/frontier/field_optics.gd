extends "res://tests/frontier/first_light.gd"
## Exercise the loaded, powered habitat from a disposable benchmark save.
## No screenshots or display changes. Apply each set between physics ticks
## so a comparison of complete expedition records can detect any side effect.
const Route := preload("res://scripts/profiling/expansion.gd")
const Lighting := preload("res://scripts/world/lighting.gd")
const Hearth := preload("res://scripts/structures/hearth.gd")
const Finishes := preload("res://scripts/frontier/hab/finishes.gd")
const LAB := 75
const HOME := 2
var w: Node


func capture(_label:String):
	pass


func _visit(at:Vector3) -> void:
	w.actor.warp(at,.59,-.15)
	w.camera.transform=w.actor.eye_transform()
	w.camera.reset_physics_interpolation()
	w.geo.follow(at,w.camera.position)
	await wait(100)


func _check_room(id:int) -> bool:
	return verify(w.actor.comfortable and w.hab.breathable(w.actor.position)
		and w.hab_view.animate.has(id) and w.hab_view.animate[id].powered,
		"Occupied powered room %d"%id)


func _check_coatings(high:bool) -> void:
	var coated:=0
	var conflicts:=0
	var glass:=0
	var lit:=0
	for id in [LAB,HOME]:
		var model:Node3D=w.hab_view.models[id]
		for part:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			if not part.mesh:continue
			for index in part.mesh.get_surface_count():
				var material:=part.get_active_material(index)
				if material is ShaderMaterial and material.shader==Finishes.LINER:
					coated+=1
					var original:=part.mesh.surface_get_material(index) as StandardMaterial3D
					if original and (original.emission_enabled or original.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED):
						conflicts+=1
				elif material is StandardMaterial3D:
					if material.emission_enabled:lit+=1
					if material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:glass+=1
	verify((coated>0)==high,"Restore original habitat materials on lower presets")
	verify(conflicts==0,"Keep live optics independent of opaque finishes")
	verify(lit>0 and glass>0,"Retain powered strips and glazing")


func _check_probe(id:int) -> void:
	var probe:ReflectionProbe=w._optics._probe
	var active:=0
	for node:ReflectionProbe in w.hab_view.find_children("*","ReflectionProbe",true,false):
		if node.is_queued_for_deletion():
			verify(not node.visible,"Retired captures are hidden immediately")
		elif node.visible:active+=1
	verify(active==int(id>0),"Only one occupied room can have a capture")
	if not id:
		verify(not is_instance_valid(probe),"Release the current probe")
		return
	if not verify(is_instance_valid(probe),"Live room capture"):return
	verify(probe.get_parent()==w.hab_view.models[id],"Attach to the occupied module")
	verify(probe.cull_mask==Hearth.REFLECTION_SOURCE and probe.reflection_mask==Hearth.LIGHT_MASK,
		"Only fixed geometry contributes to the one-shot cabin reflection")
	var fixtures:=0
	for part:MeshInstance3D in probe.get_parent().find_children("*","MeshInstance3D",true,false):
		if not (part.layers & probe.cull_mask):continue
		fixtures+=1
		verify((part.layers & Hearth.LIGHT_MASK)!=0 and not String(part.name).ends_with("Shell"),
			"Capture the inner wall and furniture, excluding the outer hull")
	verify(fixtures>0,"Occupied room has actual reflection geometry")
	for group:Node in [w.hands,w.crew]:
		var lit:=0
		for piece:MeshInstance3D in group.find_children("*","MeshInstance3D",true,false):
			if not (piece.layers & Hearth.LIGHT_MASK):continue
			lit+=1
			verify((piece.layers & probe.cull_mask)==0,"No captured moving geometry "+String(piece.name))
		if group==w.hands:verify(lit>0,"The unsuited pilot still receives warm cabin lighting")
	verify(probe.interior and probe.box_projection and probe.update_mode==ReflectionProbe.UPDATE_ONCE,
		"Room-local reflections without continuous updates")
	var point:=probe.to_local(w.actor.position+Vector3.UP)
	verify(AABB(-probe.size*.5,probe.size).has_point(point),"Occupied volume inside the capture")
	w._optics.tick(w,.25)
	verify(w._optics._probe==probe,"Keep the capture across ordinary sampling ticks")


func _apply(tier:int, enabled:=true) -> void:
	var before:Dictionary=w.snapshot().duplicate(true)
	var daylight:Vector3=w.lighting.direction
	var prefs=shell.options
	prefs.set_preset(tier)
	prefs.data.exposure=85
	if not enabled:
		prefs.data.preset=4
		prefs.data.adaptation=false
		prefs.data.cabin_reflections=false
		prefs.data.ridge_light=false
		prefs.data.shadow=0
	if prefs.native and w.actor.comfortable:
		w.lighting.contacts.update_camera(w.camera,w.lighting.direction,.53)
	prefs.world_effects(w)
	if w.actor.comfortable and w.lighting.contacts.enabled:
		verify(w.lighting.contacts._solar.w==0.,"Applying High indoors clears an earlier outdoor contact before physics")
	w._optics.tick(w,5.)
	var gain:=Lighting.CABIN_GAIN if prefs.data.adaptation and w.actor.comfortable else 1.
	verify(is_equal_approx(w.lighting.env.tonemap_exposure,Lighting.BASE_EXPOSURE*.85*gain),
		"Preserve manual exposure across graphics changes")
	verify(w.lighting.contacts.enabled==(prefs.native and prefs.data.contact and prefs.data.shadow>0),
		"Only a shadow-casting Forward+ Sun can enable near contacts")
	verify(not w.lighting.sun.shadow_contact_shadows_allow,"No full-range shadow bands on the polar slopes")
	if prefs.native:
		verify(w.camera.compositor and w.camera.compositor.compositor_effects.count(w.lighting.contacts)==1,
			"One bounded contact pass on the pilot lens")
	var ridge:DirectionalLight3D=w._optics._ridge._light
	if verify(is_instance_valid(ridge),"Outdoor diffuse return"):
		verify(ridge.visible==prefs.data.ridge_light and (ridge.light_energy>0.)==ridge.visible,
			"Toggle the terrain return independently")
		verify(not ridge.shadow_enabled and not ridge.shadow_contact_shadows_allow and ridge.light_specular==0.,
			"The sampled slopes cannot cast another shadow or add a second glint")
		verify(not (ridge.light_cull_mask&Hearth.LIGHT_MASK) and ridge.sky_mode==DirectionalLight3D.SKY_MODE_LIGHT_ONLY,
			"Keep the return out of the pressure-room layer and out of the sky")
		verify(ridge.light_energy<=w.lighting.sun.light_energy*.1021,"Limit reflected energy at the foot of a slope")
		var horizon:Vector4=w.lighting.sky_surface.get_shader_parameter("ridge_0")
		if prefs.data.ridge_light:
			var heights:PackedFloat32Array=w._optics._ridge._profile
			verify(heights.size()==12 and horizon.x>=0.,"Surveyed surface reflections")
			for i in 3:
				var row:Vector4=w.lighting.sky_surface.get_shader_parameter("ridge_%d"%i)
				for j in 4:
					verify(is_equal_approx(row[j],heights[4*i+j]),"Match the local terrain at each bearing")
		else:
			verify(horizon.x<0.,"Restore unsurveyed reflections with terrain return off")
	_check_coatings(tier>=2)
	_check_probe(LAB if prefs.data.cabin_reflections else 0)
	verify(w.lighting.direction==daylight and w.snapshot()==before,
		"Applying preferences preserves the clock, resources, physics and complete save")


func _ownership() -> void:
	var before:Dictionary=w.snapshot().duplicate(true)
	_check_probe(LAB)
	var lab:Dictionary=w.hab_view.animate[LAB]
	# Only the display copy changes. The pressure circuit stays powered.
	lab.powered=false
	w._optics.tick(w,.25)
	_check_probe(0)
	lab.powered=true
	w._optics.tick(w,.25)
	_check_probe(LAB)
	verify(w.snapshot()==before,"Capture retirement cannot consume air, power or inventory")
	var old:ReflectionProbe=w._optics._probe
	await _visit(w.works.sites[HOME].pos+Vector3.UP*.08)
	if not _check_room(HOME):return
	_check_probe(HOME)
	verify(not is_instance_valid(old),"Free the lab probe after entering Hearth")
	old=w._optics._probe
	await _visit(w.geo.ground(Vector2(10,-21))+Vector3.UP*.08)
	verify(not w.actor.comfortable,"Back in vacuum")
	_check_probe(0)
	verify(not is_instance_valid(old),"Free the Hearth probe after exiting")
	w._optics.tick(w,5.)
	var sunlit:bool=w.geo.sun_visible(w.camera.position,w.lighting.direction)
	var outdoor:=1. if sunlit else Lighting.SHADE_GAIN
	verify(is_equal_approx(w.lighting.env.tonemap_exposure,Lighting.BASE_EXPOSURE*.85*outdoor),
		"Meter the actual ridge at the user's selected exposure after leaving the cabin")


func _check_returns() -> void:
	var optics:=preload("res://scripts/world/field_optics.gd").new()
	var env:=Environment.new()
	for flags in 16:
		optics._screen_bounce=bool(flags&1)
		optics._screen_reflection=bool(flags&2)
		optics._bounce=bool(flags&4)
		optics._mirror=bool(flags&8)
		for active in [false,true,false]:
			optics._returns(env,active)
			verify(env.ssil_enabled==(optics._screen_bounce and not (active and optics._bounce)),
				"Use one diffuse return and restore SSIL on fallback")
			verify(env.ssr_enabled==(optics._screen_reflection and not (active and optics._mirror)),
				"Use one reflection and restore SSR on fallback")


func _chase_poses() -> void:
	var view:=preload("res://scripts/world/frame_interpolation.gd").new()
	var rover:=Node3D.new()
	root.add_child(rover)
	var first:=Transform3D(Basis(Vector3.UP,-.45),Vector3(-2,0,-3))
	var second:=Transform3D(Basis(Vector3.UP,.55),Vector3(3,.4,6))
	rover.global_transform=second
	view.follow_rover(rover)
	verify(view.presentation_rover(rover)==second,"Use the live transform before the first scene draw")
	view._active=true
	view._record_rover(first,false)
	view._first=false
	verify(view.presentation_rover(rover)==first,"Hold the displayed chase silhouette while physics advances")
	view._record_rover(second,true)
	verify(view.presentation_rover(rover).is_equal_approx(first.interpolate_with(second,.5)),
		"Follow position and steering together at the generated midpoint")
	view._record_rover(first,false)
	verify(view.presentation_rover(rover)==first,"A sharp cut bypasses blending")
	view.follow_rover(null)
	verify(view.presentation_rover(rover)==second and not view._cache and not view._seen,
		"Return to the live rover on leaving chase")
	view._active=false
	# This pose check does not start or attach the viewport compositor.
	for node:Node in [view._mirror,view._markers,view._display,view._store,view._current,view._earlier]:
		node.free()
	view.free()
	rover.free()


func exercise():
	_check_returns()
	await cold()
	_chase_poses()
	var fixture:=Route.new()
	var state:=fixture.state("habitat",false)
	if not verify(not state.is_empty(),fixture.error):finish();return
	await shell._start("restore",state)
	w=shell.world
	if not verify(is_instance_valid(w) and w.live,"Restore the habitat"):finish();return
	await _visit(w.works.sites[LAB].pos+Vector3(0,.08,1.2))
	if not _check_room(LAB):finish();return
	for tier in [2,3,0,1,2]:_apply(tier)
	_apply(3,false)
	_apply(2)
	await _ownership()
	finish()
