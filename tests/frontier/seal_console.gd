extends SceneTree
## Real H01 lock and ramp at Landing Bench. With LF_FRAMES set, record the
## approach, each installation step and the analogue/digital readout.
const Console=preload("res://scripts/frontier/hab/seal_console.gd")
const Hearth=preload("res://scripts/structures/hearth.gd")
const View=preload("res://scripts/frontier/hab/view.gd")
const Habitat=preload("res://scripts/frontier/hab/habitat.gd")
const Geo=preload("res://scripts/frontier/geo/region.gd")
const Lighting=preload("res://scripts/world/lighting.gd")
const Options=preload("res://scripts/core/options.gd")
var camera:=Camera3D.new()
var base:=Node3D.new()
var panel:=Console.new()
var checks:=0
var failures:=0
var frames:=""
var quality:=0


func _initialize()->void:
	RenderingServer.render_loop_enabled=false
	_run.call_deferred()


func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)


func shoot(label:String,eye:Vector3,look:Vector3)->void:
	camera.position=base.to_global(eye)
	camera.look_at(base.to_global(look))
	if frames.is_empty():return
	if "--short" in OS.get_cmdline_user_args() and label not in ["01-approach","02-liner","05-test"]:return
	RenderingServer.render_loop_enabled=true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(frames.path_join(label+".png"))==OK,label)
	RenderingServer.render_loop_enabled=false


func clearance()->void:
	var inverse:=base.global_transform.affine_inverse()
	var okay:=true
	var anchors:={}
	for part:MeshInstance3D in panel._pieces.values():
		var local:=inverse*part.global_transform
		for vertex in part.mesh.get_faces():
			var p:=local*vertex
			if p.x> -1.34 and p.z< -12.24 and p.y< -.57:anchors[part.name]=true
			if p.x> -1.05 or p.x< -4. or p.z< -13. or p.z>5. or p.y>3.7:
				printerr("Projection ",part.name," ",p)
				okay=false
				break
	check(okay,"all fitted components outside walking surface and inside H01")
	check(anchors.has(&"Chassis") and anchors.has(&"Distance"),"cantilever reaches the ramp stringer at both LODs")


func _run()->void:
	if not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Set an isolated LF_PROFILE under /tmp/lf-")
		quit(2)
		return
	var options:=Options.new()
	options.load_player()
	quality=options.quality()
	if DisplayServer.get_name()!="headless":
		frames=OS.get_environment("LF_FRAMES")
		if not frames.is_empty():DirAccess.make_dir_recursive_absolute(frames)
		options.render(root)
	var field:=Geo.new()
	field.configure(48211,0)
	field.set_quality(options.data.relief)
	root.add_child(field)
	field.follow(field.spawn)
	var lighting:=Lighting.new()
	root.add_child(lighting)
	lighting.setup(field.material,quality,field.rock_material)
	lighting.set_quality(maxi(0,options.data.shadow-1),options.data.shadow>0)
	lighting.set_phase(.137)
	field.illuminate(lighting.direction)
	root.add_child(base)
	base.position=field.spawn+Vector3.UP*.90
	var room:=Hearth.new()
	base.add_child(room)
	room.position.y=-.9
	room.make()
	room.fit_physics()
	root.add_child(camera)
	camera.near=.04
	camera.far=19500.
	camera.fov=62.
	camera.position=base.to_global(Vector3(0,.79,-17.))
	camera.current=true
	panel.mount(base,18,quality)
	panel.set_process(false)
	panel.update_console(0,1.,0.,0.,false)
	panel._process(.8)
	print("H01 panel quality ",quality," viewport ",root.size," aim ",Console.AIM)
	await physics_frame
	await physics_frame
	var space:=base.get_world_3d().direct_space_state
	check(panel.aim_point().is_equal_approx(base.to_global(Console.AIM)),"base-relative aim point")
	check(Console.AIM.x< -1.3,"operator's right approaching from -Z")
	var eye:=base.to_global(Vector3(-1.48,.79,-14.17))
	var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(eye,panel.aim_point(),1))
	check(hit.get("collider")==panel._case and panel._case.get_meta(&"piece_id")==18,"pickable from apron")
	check(panel._screen.global_basis.z.dot(panel.aim_point().direction_to(eye))>.95,"glass faces the operator")
	var capsule:=CapsuleShape3D.new()
	capsule.height=1.88
	capsule.radius=.35
	var probe:=PhysicsShapeQueryParameters3D.new()
	probe.shape=capsule
	var open:=true
	for x:float in [-.64,0.,.64]:
		for i in range(-2,18):
			var p:=Vector3(x,.067+maxi(i,0)*.05625,-12.6+i*.25)
			probe.transform=Transform3D(Basis.IDENTITY,base.to_global(p))
			for contact in space.intersect_shape(probe):
				if contact.collider==panel._case:open=false
	check(open,"ramp walkable across width")
	check(not panel._pieces.Liner.visible and not panel._pieces.Regulator.visible,"unfitted sockets")
	clearance()
	var stance:=Vector3(-1.34,.79,-13.948)
	var centre:=Vector3(-1.894,.119,-12.224)
	await shoot("01-approach",Vector3(0,.79,-17.),Vector3(-.32,.68,-10.4))
	await shoot("02-liner",stance,centre)
	panel.update_console(1,.46,0.,0.,false)
	panel._process(.35)
	check(panel._pieces.WitnessCover.rotation.x< -1.,"witness cover swings open")
	check(panel._controls[0].albedo_color==Console.Readout.WAIT,"first stage in progress")
	clearance()
	panel.update_console(1,1.,0.,0.,false)
	panel._process(.5)
	check(panel._pieces.Liner.visible and not panel._pieces.Regulator.visible,"liner installed")
	check(panel._controls[0].albedo_color==Console.Readout.READY,"first stage complete")
	await shoot("03-regulator",stance,centre)
	panel.update_console(2,1.,0.,3.,false)
	panel._process(.55)
	check(panel._pieces.Regulator.visible and panel._pieces.Regulator.position==panel._dock,"regulator docked")
	await shoot("04-gas",stance,centre)
	var zero:=panel._pieces.Needle.basis
	panel.update_console(3,0.,.586,2.517,false)
	panel._process(.55)
	check(panel._surface.state==Vector4i(3,0,59,252),"quantised live readings")
	check(not panel._pieces.Needle.basis.is_equal_approx(zero) and panel._handle==1.,"gauge and valve")
	await shoot("05-fill",stance,centre)
	panel.update_console(3,.632,1.,2.49,false)
	check(panel._surface.state.y==63,"pressure hold timed separately from fill")
	await shoot("05-test",Vector3(-1.584,.79,-13.28),Console.AIM+Vector3.DOWN*.083)
	panel.update_console(4,1.,1.,2.49,true)
	panel._process(.4)
	room.set_doors(1.,1.)
	await physics_frame
	var start:=base.to_global(Vector3(0,.77,-14.2))
	var end:=base.to_global(Vector3(0,.77,-3.))
	check(space.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,1)).is_empty(),"clear sight through open hatch")
	check(panel._controls[2].albedo_color==Console.Readout.READY,"completed indicators")
	clearance()
	await shoot("06-live",Vector3(-2.59,.79,-13.92),centre)
	await shoot("07-open",Vector3(0,.79,-15.35),Vector3(-.24,.681,-10.6))
	# A raised H01 extends its telescoping lip. The console hangs from the
	# stringer in both configurations. Check from ground level and the rear.
	base.position.y+=.78
	var hab:=Habitat.new()
	hab.floor_at=field.floor_at
	var view:=View.new()
	root.add_child(view)
	view.setup(hab)
	# The ramp sits under base and uses the view's deck materials. Keep
	# the view alive through the final rotation and ramp teardown.
	view._lip(base,{"id":1,"kind":"hearth","yaw":0,"pos":base.position})
	var deck:=base.get_node("AccessDeck") as StaticBody3D
	check(deck.visible and deck.collision_layer==1,"Raised console has a solid approach")
	check(deck.get_meta("foot").z < -12.6,"Tread reaches beyond the Hearth threshold")
	await physics_frame
	clearance()
	await shoot("08-raised",Vector3(0,.01,-17.),Vector3(-.19,.38,-10.5))
	await shoot("09-side",Vector3(-4.5,.01,-12.32),Vector3(-1.894,.051,-11.59))
	await shoot("10-rear",Vector3(-3.24,.01,-10.35),Vector3(-1.798,-.04,-12.014))
	await shoot("11-cradle",Vector3(-2.35,-.29,-13.49),Vector3(-1.51,-.54,-12.18))
	panel._light.visible=false
	panel.update_distance(64.)
	panel.update_console(4,1.,.64,.55,false)
	check(panel._pieces.Distance.visible and not panel._screen.visible,"low detail at distance")
	check(panel._surface.state.z==100,"do not redraw distant readout")
	panel.set_quality(3)
	panel.update_distance(4.)
	check(not panel._pieces.Distance.visible and panel._pieces.Regulator.visible,"near assembly returns")
	check(not panel._light.visible,"local lighting preference survives distance change")
	check(panel._surface.state.z==64 and not panel._surface.powered,"latest reading on approach")
	for i in 4:
		base.rotation.y=PI*i*.5
		check(panel.aim_point().is_equal_approx(base.to_global(Console.AIM)),"rotated aim %d"%i)
	base.free()
	view.free()
	camera.free()
	field.free()
	lighting.free()
	await process_frame
	print("%d proof panel checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
