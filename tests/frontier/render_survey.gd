extends "res://tests/frontier/first_light.gd"
## Fixed-tick visual regression route. Use tools/replay.sh, LF_FRAMES and a fresh
## profile. --route=surface|horizon|caves|drive|works|service|home|crew|launch selects a single load.
## --shots=opening,ore limits readbacks, never the simulated ticks or the inputs.
## --shots=press --measure=64 adds a separate timed interval at that pose.
## Use a single stationary shot for measurement, away from scripted inputs.
## --profile-route=64 appends a live production or driving sample, keeping
## the time and camera of every preceding readback the same for all tiers.
## All views use the expedition itself and its real settings. Inspection poses
## move the player, the rover is driven with keys and the tanker is paid for.
const Route = preload("res://scripts/profiling/expansion.gd")
const Record = preload("res://scripts/profiling/flight_recorder.gd")
const Cavern = preload("res://scripts/frontier/geo/cavern.gd")
const SEED := 115810
const MIB := 1048576.
var w: Node
var route := "surface"
var shots := PackedStringArray()
var samples: FileAccess
var count := 0
var warm := 4
var measure := 0
var tail_frames := 0
var first_tick := 0

func capture(_label:String):
	pass

func _selected(label:String) -> bool:
	return shots.is_empty() or label in shots

func _pipelines() -> Dictionary:
	return {"canvas":Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS),
		"mesh":Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH),
		"surface":Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE),
		"draw":Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),
		"specialization":Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)}

func _readback(label:String) -> void:
	var camera:Camera3D = root.get_camera_3d()
	var viewport:Viewport = root
	var environment:Environment = camera.environment if camera.environment else w.lighting.env
	var sun:Vector3=w.lighting.direction
	var source:="surface"
	if w.port.in_flight() and w.port._film._insert and w.port._film.views.mode in [0,3]:
		var orbit=w.port._film.orbit
		camera=orbit.eye
		viewport=orbit
		environment=orbit._env
		sun=orbit._sun.global_basis.z
		source="orbital"
	var stats := {"shot":label, "seed":w.world_seed, "route":route, "time":w.elapsed,
		"tick":Engine.get_physics_frames()-first_tick,
		"preset":shell.options.data.preset, "scale":viewport.scaling_3d_scale,
		"source":source, "viewport":str(root.size if viewport==root else (viewport as SubViewport).size),
		"method":RenderingServer.get_current_rendering_method(), "taa":viewport.use_taa,
		"msaa":viewport.msaa_3d, "filter":viewport.scaling_3d_mode,
		"pose":var_to_str(camera.global_transform), "fov":camera.fov,
		"sun":var_to_str(sun), "exposure":environment.tonemap_exposure,
		"lamp":w.lamp.visible, "glove":w.hands._bounce.light_energy if is_instance_valid(w.hands._bounce) else 0.,
		"ssao":environment.ssao_enabled,"ssil":environment.ssil_enabled,"ssr":environment.ssr_enabled,
		"glow":environment.glow_enabled,"contact":w.lighting.sun.shadow_contact_shadows_allow,
		"cast":w.lighting.sun.shadow_enabled,"light_diameter":w.lighting.sun.light_angular_distance,
		"mipmap_bias":viewport.texture_mipmap_bias,
		"pressurised":w.actor.comfortable, "sites":w.works.sites.size(),
		"steps":w.traces.footsteps, "tracks":w.traces.segments, "drops":w.traces.dust.generated,
		"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"triangles":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"video_mib":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/MIB,
		"textures_mib":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/MIB,
		"buffers_mib":Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)/MIB,
		"pipelines":_pipelines(),
		"heap_mib":OS.get_static_memory_usage()/MIB}
	if route=="caves" or label in ["dark","gallery","portal","throat"]:
		stats.lenses=w.geo.material.get_shader_parameter("cavern_count")
		stats.sources=0
		for light:OmniLight3D in w.geo.find_children("Afterlight*","OmniLight3D",false,false):
			if light.visible:stats.sources+=1
	if route=="horizon":
		# Compare the visible edge to the expedition's real terrain rays.
		# From the opening pose these points span the foreground centre.
		stats.sunlit=[]
		for z:float in [-26.34,-22.76,-19.94,-14.41,-7.54,-5.77]:
			stats.sunlit.append(w.geo.sun_visible(_ground(.02,z),sun))
	if route=="service":
		stats.cycle=w.net.machines[4].progress
		stats.running=w.net.machines[4].running
		stats.melt=w.net.machines[18].progress
		stats.assembly=w.net.machines[26].progress
		if label.begins_with("release"):
			stats.platen=w.net_view.stations[4].rig.hinge["Platen"].position.y
		if label.begins_with("parcel") and not w.net_view.runs[34].cars.is_empty():
			stats.parcel=var_to_str(w.net_view.runs[34].cars[0].global_transform)
	if w.freight.driving:
		stats.speed = w.freight.rover.speed_mps
		stats.hubs = w.freight.rover.grounded_wheels
		stats.rocks = var_to_str(w.geo._geology._last)
		stats.rock_eye = var_to_str(w.geo._geology._old_eye)
	var ridge:=w.lighting.get_node_or_null("RidgeReturn") as DirectionalLight3D
	if ridge:
		stats.return_energy=ridge.light_energy
		stats.return_direction=var_to_str(ridge.global_basis.z)
	if w.port.in_flight():stats.flight = w.port._film._elapsed
	if route=="home":
		stats.probes=w.hab_view.find_children("*","ReflectionProbe",true,false).size()
		var home:int=w.works.nearest("hearth",w.actor.position)
		if home:
			stats.inner=w.hab.state[home].inner
			stats.outer=w.hab.state[home].outer
	if images:
		var frame := root.get_texture().get_image()
		if not verify(frame.get_size()==root.size,"Native window readback"):return
		if not verify(frame.save_png(frames.path_join(label+".png"))==OK,"Save "+label):return
		stats.size = str(frame.get_size())
	print("SURVEY ",JSON.stringify(stats))
	if samples:
		samples.store_line(JSON.stringify(stats))
		samples.flush()
	count += 1

func _settle_tiles() -> void:
	var stream = w.geo._surface
	var deadline := Time.get_ticks_msec()+45000
	while not stream._tasks.is_empty() and Time.get_ticks_msec()<deadline:
		stream._drain()
		if not stream._tasks.is_empty():OS.delay_msec(4)
	verify(stream._tasks.is_empty(),"Finish edited tiles before the camera moves")

func _measure(label:String, length:int) -> void:
	var log:=Record.new()
	if not verify(log.begin(root,shell.options,true,[label]),log.error):return
	log.report.route="survey_"+route
	# A full presentation interval between samples. Keep readback, shader
	# warmup and PNG compression outside the measured frame boundaries.
	for i in 12:await physics_frame
	var start:float=w.elapsed
	var before:=_pipelines()
	var road: Array[Dictionary]=[]
	log.open_scene(label)
	for i in length:
		await physics_frame
		log.frame()
		if w.freight.driving:
			var geology=w.geo._geology
			road.append({"frame":i+1,"at":w.actor.position,"camera":w.camera.position,
				"anchor":geology._last,"eye":geology._old_eye,"speed":w.freight.rover.speed_mps,
				"contacts":w.freight.rover.grounded_wheels,"tracks":w.traces.segments})
	verify(log.close_scene({"seed":w.world_seed,"start":start,"end":w.elapsed,"sites":w.works.sites.size(),
		"pipelines_before":before,"pipelines_after":_pipelines(),"road":road}),log.error)
	verify(log.finish(true),log.error)

func _take(label:String, length:=1, stride:=1) -> void:
	# Enter at a physics boundary. Advance the same number of frames even
	# during a readback-free run. No variable wall time affects the clock.
	await physics_frame
	_settle_tiles()
	var render := images and _selected(label)
	var span := warm+(length-1)*stride
	if render:RenderingServer.render_loop_enabled=true
	for i in span:
		if render:await RenderingServer.frame_post_draw
		var offset := i+1-warm
		if _selected(label) and offset>=0 and offset%stride==0:
			_readback(label if length==1 else "%s-%02d"%[label,offset/stride])
		await physics_frame
	if render and measure>0:await _measure(label,measure)
	RenderingServer.render_loop_enabled=false

func _profile_end(label:String) -> void:
	await physics_frame
	_settle_tiles()
	RenderingServer.render_loop_enabled=true
	await _measure(label,tail_frames)
	RenderingServer.render_loop_enabled=false

func _place(at:Vector3, target:Vector3, settle_ticks:=18) -> void:
	var ray := target-at-Vector3.UP*1.65
	w.actor.warp(at,atan2(-ray.x,-ray.z),atan2(ray.y,Vector2(ray.x,ray.z).length()))
	w.camera.transform=w.actor.eye_transform()
	w.camera.reset_physics_interpolation()
	w.geo.follow(at,w.camera.position)
	_settle_tiles()
	await wait(settle_ticks)

func _ground(x:float,z:float) -> Vector3:
	return w.geo.ground(Vector2(x,z))+Vector3.UP*.08

func _horizon() -> void:
	# A distant ridge shades the landing bench for a few seconds.
	# Do not warp, rotate the sky, or accelerate the player's clock.
	w.visor.hide()
	var begin:=Engine.get_physics_frames()
	for seconds:int in [0,2,4,6,7,8,9,11]:
		var left:=60*seconds-(Engine.get_physics_frames()-begin)
		if left>0:await wait(left)
		await _take("ridge-%02d"%seconds)

func _surface() -> void:
	await _take("opening")
	w.visor.hide()
	await _take("vista")
	key(KEY_W,true)
	await wait(165)
	key(KEY_W,false)
	await wait(34)
	verify(w.traces.footsteps>2,"Boot impressions recorded by the expedition")
	w.actor.yaw=PI
	w.actor.pitch=-.62
	await wait(10)
	await _take("boots")
	w.actor.yaw=atan2(-w.lighting.direction.x,-w.lighting.direction.z)+.44
	w.actor.pitch=.005
	await wait(5)
	await _take("sun")
	for item:String in ["ore","crystal"]:
		var selected:Dictionary={}
		for d:Dictionary in w.geo.deposits:
			if d.item!=item or d.kind!=("sample" if item=="ore" else "rare") or d.depth>1.:continue
			if w.geo.sun_visible(d.pos+Vector3.UP*.36,w.lighting.direction):
				selected=d
				break
		if not verify(not selected.is_empty(),"Sunlit "+item):return
		var point:Vector3=selected.pos
		var axis:Vector3=w.lighting.direction.slide(Vector3.UP).normalized().rotated(Vector3.UP,.79)
		var place:=point+axis*(1.2 if item=="ore" else 1.72)
		await _place(_ground(place.x,place.z),point+Vector3.UP*(.26 if item=="ore" else .5))
		await _take(item)
	await _place(_ground(-311,-59),_ground(-311,-157)+Vector3.UP*12.)
	await _take("crater")
	var cave:Dictionary=w.geo.caves[3]
	var entrance:Vector2=Vector2(cave.pos.x,cave.pos.z)
	var outside:Vector2=entrance-cave.axis*13.
	var inside:Vector2=entrance+cave.axis*12.
	var origin:=Vector3(outside.x,w.geo.bed.column(outside.x,outside.y)[0]+.08,outside.y)
	var target:=Vector3(inside.x,w.geo.bed.column(inside.x,inside.y)[0]+1.45,inside.y)
	await _place(origin,target)
	await _take("portal")
	var passage:Dictionary=cave.passages[0]
	var floor_point:=Cavern.axis_point(passage,.39)
	var bend:=Cavern.axis_point(passage,.5)
	origin=Vector3(floor_point.x,w.geo.bed.column(floor_point.x,floor_point.y)[0]+.08,floor_point.y)
	target=Vector3(bend.x,w.geo.bed.column(bend.x,bend.y)[0]+1.42,bend.y)
	await _place(origin,target,36)
	await _take("dark")
	w.pilot.lamp=true
	await wait(22)
	verify(w.lamp.visible,"EVA lamp in the natural gallery")
	await _take("gallery")
	if not (_selected("throat") or _selected("basin") or _selected("disc")):return
	w.pilot.lamp=false
	# The mapped entrance marks the start of the open descent. Locate
	# the first intact roof on its axis to inspect the actual light break.
	var cover:=-1.
	for step in range(1,60):
		var p:Vector2=entrance+cave.axis*float(step)
		var stack:Array[float]=w.geo.bed.column(p.x,p.y)
		if stack.size()>1 and stack[1]-stack[0]>1.75:
			cover=float(step)
			break
	if not verify(cover>0.,"First overhead rock in Frost Columns"):return
	outside=entrance+cave.axis*(cover-6.)
	inside=entrance+cave.axis*(cover+11.)
	origin=Vector3(outside.x,w.geo.bed.column(outside.x,outside.y)[0]+.08,outside.y)
	target=Vector3(inside.x,w.geo.bed.column(inside.x,inside.y)[0]+1.45,inside.y)
	await _place(origin,target,35)
	await _take("throat")
	await _place(_ground(-40,-56),_ground(-44,-80)+Vector3.UP*.65)
	await _take("basin")
	var crest:=_ground(-280.,-160.)
	var line:Vector3=w.lighting.direction.rotated(Vector3.UP,.32)
	await _place(crest,crest+Vector3.UP*1.65+line*40.,32)
	await _take("disc")

func _passage(op:Dictionary,s:float,offset:float) -> Vector3:
	var p:=Cavern.axis_point(op,s)
	return Vector3(p.x,w.geo.bed.column(p.x,p.y)[0]+offset,p.y)

func _caves() -> void:
	# Revisit precisely the same fluted arch with the torch off and on.
	w.visor.hide()
	var branch:Dictionary=w.geo.caves[3].passages[0]
	var at:=_passage(branch,.39,.08)
	var look:=_passage(branch,.50,1.42)
	await _place(at,look,48)
	verify(not w.lamp.visible,"Natural passage with the torch off")
	await _take("flutes")
	w.pilot.lamp=true
	await wait(32)
	verify(w.lamp.visible,"Torch illuminates the same passage")
	await _take("torch")
	w.pilot.lamp=false
	await wait(32)
	var start:Vector3=w.actor.position
	key(KEY_W,true)
	await wait(20)
	await _take("walk",6,5)
	key(KEY_W,false)
	await wait(28)
	verify(w.actor.position.distance_to(start)>.5,"Travel along the natural tunnel")
	for index:int in [0,1,2,3]:
		branch=w.geo.caves[index].passages[0]
		await _place(_passage(branch,.44,.08),_passage(branch,.54,2.26),48)
		await _take(["window","weir","vault","columns"][index])
	var site:Dictionary=w.geo.caves[3]
	var along:=Vector3(site.axis.x,0.,site.axis.y)
	var point:Vector3=site.center-along*6.
	await _place(Vector3(point.x,w.geo.bed.column(point.x,point.z)[0]+.08,point.z),
			site.center+along*9.+Vector3.UP*3.,42)
	await _take("chamber")

func _drive() -> void:
	var start:=_ground(-12.,8.)
	await _place(_ground(-8.65,8.6),start+Vector3(1.545,.72,0.))
	# Register the fixture with the works. The real drivetrain synchronises
	# the current site position on every simulation step.
	var id:int=w.works._install({"kind":"kestrel","pos":start,"yaw":0})
	await wait(105)
	w.visor.hide()
	await _take("axle")
	w.visor.show()
	w.freight.board(id)
	await wait(20)
	verify(w.freight.driving,"Board Kestrel")
	key(KEY_W,true)
	await wait(94)
	await _take("cab")
	await tap(KEY_V)
	w.freight.yaw=.88
	w.freight.pitch=.14
	w.freight._look_time=4.
	await wait(38)
	key(KEY_D,true)
	await wait(22)
	await _take("turn",5,3)
	key(KEY_D,false)
	await wait(28)
	w.freight.yaw=-.58
	w.freight.pitch=-.11
	await _take("tracks")
	verify(w.freight.chase and w.freight.rover.speed_mps>2. and w.traces.segments>30,"Chase, travel and tyre strips")
	# Straddle the gravel population boundary at speed. The anchor in each
	# frame's log shows precisely when the instance lists were refreshed.
	var rocks=w.geo._geology
	for i in 200:
		var pos:Vector3=w.actor.position
		var eye:Vector3=w.camera.position
		var travel:=maxf(rocks._last.distance_to(Vector2(pos.x,pos.z)),rocks._old_eye.distance_to(Vector2(eye.x,eye.z)))
		if travel>8.-clampf(w.freight.rover.speed_mps*(warm+4)/60.,.21,2.2):break
		await physics_frame
	await _take("gravel",8,1)
	if tail_frames:await _profile_end("powered_drive")
	key(KEY_W,false)

func _works() -> void:
	verify(w.works.sites.size()>=70,"Full transfer colony")
	await _place(_ground(154.,56.),Vector3(180.,3.,49.))
	await _take("district")
	w.visor.hide()
	await _place(_ground(161.,64.),Vector3(167.,2.,59.))
	verify(w.net.machines[3].powered,"Powered excavation line")
	await _take("digger")
	await _place(_ground(173.,63.),Vector3(177.,1.65,59.))
	await _take("press")
	w.visor.show()
	await _take("controls")
	w.visor.hide()
	await _place(_ground(172.,39.),Vector3(167.,1.8,43.))
	verify(w.net.machines[18].powered,"Powered furnace")
	await _take("furnace")
	await _place(_ground(173.,46.),Vector3(172.5,1.,43.))
	await _take("belt",3,5)
	await _place(_ground(186.,38.),Vector3(191.,1.8,43.))
	await _take("assembly")
	await _place(_ground(205.,43.),Vector3(208.,3.,36.))
	await _take("reactor")
	# A polar day has no horizon-crossing sunrise. Watch the low Sun
	# clear the equipment using the expedition's own shift clock.
	await _place(_ground(173.,63.),Vector3(177.,1.65,59.),48)
	var initial:Vector3=w.lighting.direction
	for i in 4:
		if i>0:
			w.advance(22)
			await wait(23)
		await _take("light-%02d"%i)
	verify(initial.angle_to(w.lighting.direction)>.08,"Sun moves across the line")
	w.visor.show()
	await _place(_ground(151.,79.),_ground(143.,74.))
	w.work.select("place","solar")
	await wait(18)
	await _take("projection")
	w.work.cancel()
	if tail_frames:
		w.visor.hide()
		await _place(_ground(173.,63.),Vector3(177.,1.65,59.),42)
		await _profile_end("production")

func _service() -> void:
	# In the stock transfer fixture the press awaits a single billet.
	# Deliver it once in this disposable replay, then let the powered
	# network consume it and drive the actual animated machining cycle.
	w.visor.hide()
	verify(w.net.deposit(4,"steel",1)==1,"Feed the existing tube order")
	await _place(_ground(181.,55.),Vector3(177.,1.65,59.),60)
	verify(w.net.machines[4].running,"Press has accepted the billet")
	var start:float=w.net.machines[4].progress
	await _take("stroke",4,14)
	verify(w.net.machines[4].progress>start,"Machining clock advances")
	# Follow an ore parcel past the pipe rack. Both the wheels below
	# the pipe and the loaded tray above it should remain visible.
	await _place(_ground(171.,37.4),Vector3(171.,1.08,40.))
	var cars:Array=w.net_view.runs[34].cars
	if verify(not cars.is_empty() and cars[0].visible,"Loaded belt on route 34"):
		var x0:float=cars[0].global_position.x
		await _take("parcel",5,4)
		verify(cars[0].global_position.x<x0-.25,"Ore continues along the belt")
	await _place(_ground(171.,54.),Vector3(167.,1.8,59.))
	await _take("extract")
	await _place(_ground(162.,39.),Vector3(167.,1.8,43.))
	await _take("melt")
	await _place(_ground(170.,46.),Vector3(167.,1.3,43.))
	await _take("coil")
	await _place(_ground(196.,38.),Vector3(191.,1.8,43.))
	await _take("mill")
	await _place(_ground(213.,31.),Vector3(208.,2.,36.))
	await _take("cooler")
	await _place(_ground(180.,63.),Vector3(177.,1.65,59.))
	await _take("serial")
	if tail_frames:await _profile_end("machining")
	# This earlier benchmark save has the same Hearth in full sun. Keep
	# its own clock and power model unchanged. Use the shaded view's pose.
	await _place(_ground(10.,-21.),Vector3(0,3.,-38.),65)
	verify(w.geo.sun_visible(Vector3(3.,2.,-33.),w.lighting.direction),"Sun above Hearth's local horizon")
	await _take("sunhouse")
	await _place(_ground(7.2,-37.4),Vector3(2.8,2.74,-39.7))
	await _take("seam")
	if _selected("release") and not tail_frames:
		# Watch the working face from the aisle, past the raised feed.
		# The job clock, including its fractional tick, drives the real ram.
		await _place(_ground(176.86,55.32),Vector3(177.,1.56,57.736),26)
		for i in 270:
			if w.net.machines[4].progress>=.625:break
			await physics_frame
		var platen:Node3D=w.net_view.stations[4].rig.hinge["Platen"]
		var bottom:float=platen.position.y
		for i in 7:
			if i:await wait(14)
			await _take("release-%02d"%i)
		verify(platen.position.y-bottom>.42,"Return stroke clears the workpiece")

func _home() -> void:
	await _place(_ground(10.,-21.),Vector3(0,3.,-38.),65)
	verify(not w.actor.comfortable,"Vacuum outside Hearth")
	await _take("hearth")
	w.visor.hide()
	await _place(Vector3(0.,1.58,-53.8),Vector3(-2.25,2.8,-56.75),100)
	verify(w.actor.comfortable and w.hab.breathable(w.actor.position),"Pressurised science wing")
	await _take("cabin")
	await _place(Vector3(0.,1.58,-44.7),Vector3(1.62,2.55,-49.),24)
	await _take("mess")
	await _place(Vector3(.04,1.58,-38.),Vector3(.05,2.75,-31.),26)
	await _take("lock")
	# Operate the actual pressure interlock from the apron, with a view
	# through the moving outer hatch into the lit pressure vessel.
	var id:int=w.works.nearest("hearth",w.actor.position)
	var home:Dictionary=w.hab.pieces[id]
	var step:Vector3=w.hab.turn(Vector3.FORWARD,home.yaw)
	var approach:Vector3=home.pos+step*10.42
	approach.y=home.pos.y-.225*(10.42-8.6)+.08
	await _place(approach,w.hab.lock_center(id)+Vector3.UP*1.31,40)
	await tap(KEY_E)
	for i in 210:
		if w.hab.state[id].outer>.001:break
		await physics_frame
	await _take("hatch",4,11)
	await wait(36)
	verify(w.hab.state[id].outer>.98,"Outer glazing opens on the lock cycle")

func _crew() -> void:
	# Same loaded watch. Only the viewer moves. Let the crew keep walking,
	# looking and checking their own instruments on the floor of Lab 075.
	w.visor.hide()
	verify(w.crew.staff.size()==3,"Full science watch")
	await _place(Vector3(-1.32,1.58,-56.28),Vector3(-2.26,2.98,-55.51),112)
	verify(w.actor.comfortable and w.hab.breathable(w.actor.position),"Inside the science wing")
	await _take("watch",3,6)
	await _place(Vector3(-2.43,1.58,-58.25),Vector3(-2.96,2.95,-56.75),57)
	await _take("bench")
	await _place(Vector3(.8,1.58,-56.86),Vector3(2.24,3.05,-56.31),28)
	await _take("garden")

func _launch(stage:RefCounted) -> void:
	if not verify(stage.prepare(w),"Paid tanker ignition · "+stage.error):return
	for cue in [[22.35,"ignition"],[23.57,"plume"],[25.5,"liftoff"],[28.8,"yard"],[32.2,"ascent"],[46.5,"orbit"]]:
		var tick:=roundi((float(cue[0])-w.port._film._elapsed)*60.)
		await wait(maxi(1,tick))
		if not verify(w.port.live_voyage(),"Continuous live launch"):return
		await _take(cue[1],3 if cue[1]=="plume" else 1,3)
	verify(w.port._film._elapsed>stage.Flight.IGNITION,"Passed ignition")
	w.port.cycle_view()
	w.port.cycle_view()
	await wait(9)
	verify(w.port._film.views.mode==2,"Working control room")
	await _take("downlink")
	stage.release()

func exercise() -> void:
	RenderingServer.render_loop_enabled=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--route="):route=arg.get_slice("=",1)
		if arg.begins_with("--shots="):shots=arg.get_slice("=",1).split(",",false)
		if arg.begins_with("--warm="):warm=clampi(int(arg.get_slice("=",1)),1,32)
		if arg.begins_with("--measure="):measure=clampi(int(arg.get_slice("=",1)),0,600)
		if arg.begins_with("--profile-route="):tail_frames=clampi(int(arg.get_slice("=",1)),0,600)
	if tail_frames and not verify(images and measure==0 and route in ["works","drive"],"Select a live works or drive profile"):
		quit(2)
		return
	if measure and not verify(images and shots.size()==1,"Select a single rendered shot for measurement"):
		quit(2)
		return
	if not verify(not images or frames.is_absolute_path(),"Set LF_FRAMES to a fresh absolute path"):
		quit(2)
		return
	if images:
		DirAccess.make_dir_recursive_absolute(frames)
		samples=FileAccess.open(frames.path_join("survey.jsonl"),FileAccess.WRITE)
		print("DEVICE ",JSON.stringify(Record.hardware()))
	await cold()
	if measure or tail_frames:
		shell.options.data.v_sync=DisplayServer.VSYNC_DISABLED
		shell.options.refresh_sync()
	seed(SEED)
	var stage:=Route.new()
	if route in ["surface","horizon","caves","drive"]:
		shell.menu.world_seed=SEED
		shell.menu.district=0
		await shell._start("survival")
		if not verify(is_instance_valid(shell.world),"New expedition"):finish();return
		await wait(3)
		await tap(KEY_E)
		await wait(42)
	elif route in ["home","crew","works","service","launch"]:
		var scenario:String={"home":"habitat","crew":"habitat","works":"factory","service":"factory","launch":"ignition"}[route]
		var save:=stage.state(scenario,false)
		if not verify(not save.is_empty(),stage.error):finish();return
		await shell._start("restore",save)
	else:
		verify(false,"Unknown survey route")
		finish()
		return
	w=shell.world
	if not verify(is_instance_valid(w) and w.live and w.world_seed==SEED and w.descent<=0.,"Live benchmark seed"):finish();return
	first_tick=Engine.get_physics_frames()
	match route:
		"surface":await _surface()
		"horizon":await _horizon()
		"caves":await _caves()
		"drive":await _drive()
		"works":await _works()
		"service":await _service()
		"home":await _home()
		"crew":await _crew()
		"launch":await _launch(stage)
	verify(count>0,"At least one requested frame")
	if samples:samples.close()
	finish()
