extends SceneTree
## Independent fit and power tests against the real Godot meshes.
const Works := preload("res://scripts/structures/field_works.gd")
const Lights := preload("res://scripts/structures/luminaires.gd")
const Hearth := preload("res://scripts/structures/hearth.gd")
var failures := 0
var checks := 0
var units := {}
var rigs := {}
var lights: Lights
var max_gap := 0.


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)


func _attach(kind: String, position: Vector3, yaw: float) -> int:
	var id := units.size()+1
	units[id] = {"id":id, "kind":kind, "enabled":true, "powered":true, "deploy":0.}
	var obj := Works.assembly(kind,"",false)
	obj.transform = Transform3D(Basis(Vector3.UP,yaw),position)
	root.add_child(obj)
	rigs[id] = obj
	return id


func _contact(rig: Node3D, mount: Transform3D) -> float:
	# Probe 24 mm either side of the nominal centre of the rubber gasket.
	var gap := INF
	for mesh: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh:
			continue
		var local := mesh.global_transform.affine_inverse() * mount
		var low := local * Vector3(0.,0.,-.024)
		var high := local * Vector3(0.,0.,.024)
		if mesh.get_aabb().grow(.001).intersects_segment(low,high) == null:
			continue
		var tris := mesh.mesh.get_faces()
		for i in range(0,tris.size(),3):
			var hit = Geometry3D.segment_intersects_triangle(low,high,tris[i],tris[i+1],tris[i+2])
			if hit != null:
				gap = minf(gap,mount.origin.distance_to(mesh.to_global(hit)))
	return gap


func _fit() -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/luminaires/yard.json"))
	for i in Lights.PROFILES.size():
		var batch := lights._batches[i]
		var model := batch.mesh
		_check(model.get_surface_count() == 1,"One surface per fitting")
		_check(batch.use_custom_data,"Live current per fixture")
		var surf := model.surface_get_arrays(0)
		_check(surf[Mesh.ARRAY_COLOR] != null,"Vertex pigment")
		var bands := {}
		for uv: Vector2 in surf[Mesh.ARRAY_TEX_UV2]:
			bands[floori(uv.x*.5)] = true
		for band in [0,1,3]:
			_check(bands.has(band),"Housing, diffuser and amber witness preserved")
		var key: StringName = Lights.PROFILES[i]
		var profile: Dictionary = m.profiles[key]
		var v: Array = profile.socket
		var axis: Array = profile.axis
		if i != Lights.FAR:
			_check(Lights.SOCKET[i].distance_to(Vector3(v[0],v[1],v[2])) < .0001,"Light built at reflector")
			var direction := Vector3.FORWARD.rotated(Vector3.RIGHT,-deg_to_rad(Lights.DOWN[i]))
			_check(direction.distance_to(Vector3(axis[0],axis[1],axis[2])) < .0001,"Beam matches cowl")
	for head: Dictionary in lights._heads:
		var mount: Transform3D = head.mount
		var gap := _contact(rigs[head.unit.id],mount)
		_check(gap < .008,head.unit.kind + " lands on supporting hardware, gap " + str(gap))
		max_gap = maxf(gap,max_gap)
		var beam: Transform3D = head.beam
		_check(beam.basis.z.y > .65,"Beam points down")
		_check(beam.basis.z.dot(mount.basis.z) > .52,"Beam points away from wall")
		_check((mount.affine_inverse()*beam.origin).z < -.205,"Source beyond pressure wall")
	_check_station_layers()


func _check_station_layers() -> void:
	const inside := Hearth.LIGHT_MASK
	const fixed := inside | Hearth.REFLECTION_SOURCE
	const outside := Lights.Rim.DIRECT
	_check(inside == 8 and (fixed & Lights.EXTERIOR_LAYERS) == 0,"Separate cabin and yard lights")
	_check(Hearth.REFLECTION_SOURCE != 0 and (inside & Hearth.REFLECTION_SOURCE) == 0,
		"Reflection capture is independent of the cabin lights")
	# Exercise real meshes rather than deriving the expectations from the
	# production whitelist. A missing or renamed part must also be reported.
	var groups := {
		1: {fixed:["HabInterior","HabFurniture"], inside:["LockInterior","HabSurveyDisplay"],
			outside:["HabShell","LockShell","LockRamp","LockOuterDialOutside"]},
		2: {fixed:["CrewCabin","CrewAccommodations","CrewDayroom"], inside:["CrewStudy","CrewInezCurtain"],
			outside:["CrewShell","CrewRearDialOutside"]},
		3: {fixed:["WorkshopCabin","WorkshopEngineering","WorkshopResearch","WorkshopLifeSupport"],
			inside:["WorkshopRotor"], outside:["WorkshopShell","WorkshopRearDialOutside"]},
	}
	for id: int in groups:
		for mask: int in groups[id]:
			for label: String in groups[id][mask]:
				var part := rigs[id].find_child(label,true,false) as MeshInstance3D
				var actual := part.layers if part else 0
				_check(actual == mask,"%s expected layers %d, found %d" % [label,mask,actual])


func _count() -> int:
	var total := 0
	for batch in lights._batches:
		total += batch.visible_instance_count
	return total


func _budget(level: int, expected: int) -> void:
	var beams := 0
	var shadows := 0
	for spot in lights._spots:
		if spot.visible:
			beams += 1
			_check(spot.light_cull_mask == Lights.EXTERIOR_LAYERS,"No interior layer")
			_check(spot.light_energy > 0.,"Powered spot")
			_check(spot.spot_range <= 14.,"Bounded range")
		if spot.shadow_enabled:
			shadows += 1
			_check(spot.visible,"Invisible spots do not reserve shadows")
	_check(beams == expected,"Active beams at detail %d expected %d got %d" % [level,expected,beams])
	_check(shadows <= Lights.SHADOWS[level],"Shadow cap")
	_check(lights._spots.size() <= Lights.LIMIT.max(),"Spot pool bounded")


func _run() -> void:
	var unloaded := Works.new()
	_check(unloaded.luminaires.get_parent() == unloaded,"Owned before a save is loaded")
	unloaded.free()
	lights = Lights.new()
	root.add_child(lights)
	lights.setup(0)
	_attach("hearth",Vector3.ZERO,0.)
	_attach("crew_wing",Vector3.BACK*10.,0.)
	_attach("workshop",Vector3.BACK*20.,0.)
	_attach("mast",Vector3(-10.,1.,0.),.41)
	for i in Lights.APRONS.size():
		_attach(Lights.APRONS.keys()[i],Vector3(10.+i*5.,i*.15,-15.),i*.21)
	var chain := {1:2,2:3}
	lights.fit(units,rigs,chain)
	_fit()
	var total := 8 + 6*2 + 2 + 2*Lights.APRONS.size() - 4
	_check(_count() == total,"Hide two pairs of capped lamps inside joined collars")
	for level: int in [0,3,0,1,2,0,3]:
		var detail := lights.detail
		lights.set_light_quality(level)
		_check(lights.detail == detail,"Mesh detail independent of dynamic lighting")
		_budget(level,Lights.LIMIT[level])
		lights.set_detail(3-level)
		_check(lights.quality == level,"Mesh changes leave spot budget untouched")
		_budget(level,Lights.LIMIT[level])
		for u: Dictionary in units.values():
			u.powered = false
		lights.observe(Vector3.ZERO)
		_budget(level,0)
		_check(_count() == total,"Power loss preserves physical fittings")
		var changed := (level+1)%4
		lights.set_light_quality(changed)
		_budget(changed,0)
		for u: Dictionary in units.values():
			u.powered = true
			u.enabled = false
		lights.observe(Vector3.ZERO)
		_budget(changed,0)
		for u: Dictionary in units.values():
			u.enabled = true
		lights.observe(Vector3.ZERO)
		_budget(changed,Lights.LIMIT[changed])
		lights.set_light_quality(level)
		lights.observe(Vector3.ZERO)
		_budget(level,Lights.LIMIT[level])
	units[2].deploy = .5
	lights.observe(Vector3.ZERO)
	_check(_count() == total-2,"Keep first collar exposed until joined and hide deploying wing")
	units[2].deploy = 0.
	lights.observe(Vector3.ZERO)
	_check(_count() == total,"Replace lights after joint closes")
	lights.observe(Vector3(40.,16.,110.))
	_check(lights._batches[Lights.FAR].visible_instance_count == total,"Distant fittings share one batch")
	lights.observe(Vector3(975.,0.,0.))
	_budget(3,0)
	_check(_count() == 0,"No lights or mesh outside visible range")
	lights.observe(Vector3.ZERO)
	_budget(3,Lights.LIMIT[3])
	lights.fit({}, {}, {})
	_check(_count() == 0,"Clear fittings after unloading station")
	_budget(3,0)
	lights.fit(units,rigs,chain)
	_check(_count() == total,"Rebuild after a restore with reused IDs")
	_budget(3,Lights.LIMIT[3])
	for obj: Node3D in rigs.values():
		obj.free()
	lights.free()
	print("Yard optics. Checks ",checks,"  maximum gasket gap ",max_gap*1000.," mm  errors ",failures)
	quit(int(failures>0))
