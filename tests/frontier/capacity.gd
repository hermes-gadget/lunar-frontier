extends SceneTree
## tools/capacity.py runs one fresh process for each machine count. The
## ordinary Frontier scene and archive remain responsible for the world.
const Fixture=preload("res://tests/frontier/capacity_fixture.gd")
const Options=preload("res://scripts/core/options.gd")

# Passive timers. Install before the first tick on freshly constructed
# models only. Keep the production algorithms and caches in the base classes.
class GridTimer extends "res://scripts/frontier/industry/grid.gd":
	var cpu_us:=0
	var entered:=0
	var exited:=0
	func evaluate(net:RefCounted,dt:float,solar:Variant)->void:
		entered=Time.get_ticks_usec()
		super.evaluate(net,dt,solar)
		exited=Time.get_ticks_usec()
		cpu_us+=exited-entered

class NetworkTimer extends "res://scripts/frontier/industry/network.gd":
	var move_started:=0
	func _move()->void:
		move_started=Time.get_ticks_usec()
		super._move()

class SunTimer extends "res://scripts/frontier/industry/daylight.gd":
	var watch_us:=0
	var shade_us:=0
	func watch(world:Node)->void:
		var start:=Time.get_ticks_usec()
		super.watch(world)
		watch_us+=Time.get_ticks_usec()-start
	func shade_rigs(world:Node)->void:
		var start:=Time.get_ticks_usec()
		super.shade_rigs(world)
		shade_us+=Time.get_ticks_usec()-start

var yard:=Fixture.new()
var shell:Node
var w:Node
var profile:=OS.get_environment("LF_PROFILE")
var report:={}
var sample_count:=120
var warm:=12
var frames:=180
var size:=100
var render:=false
var pictures:=false
var grid_timer:GridTimer
var sun_timer:SunTimer

func _attach_timers()->bool:
	if not w.net.grid.networks.is_empty() or not w.daylight._rays.is_empty():return false
	grid_timer=GridTimer.new()
	sun_timer=SunTimer.new()
	w.net.grid=grid_timer
	w.daylight=sun_timer
	return true

func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--cap-size="):size=int(arg.get_slice("=",1))
		if arg.begins_with("--cap-sim="):sample_count=int(arg.get_slice("=",1))
		if arg.begins_with("--cap-warm="):warm=int(arg.get_slice("=",1))
		if arg.begins_with("--cap-frames="):frames=int(arg.get_slice("=",1))
		if arg=="--cap-stills":pictures=true
	render=DisplayServer.get_name()!="headless"
	RenderingServer.render_loop_enabled=false
	if not profile.begins_with("/tmp/lf-") or profile!=profile.simplify_path() or not OS.get_user_data_dir().begins_with(profile+"/"):
		printerr("Capacity runs need a fresh LF_PROFILE under /tmp/lf-")
		quit(2)
		return
	if size not in [100,500,2000] or sample_count<10 or frames<3 or warm<1:
		printerr("Invalid benchmark size or sample count")
		quit(2)
		return
	_run.call_deferred()

func _finish(reason:="")->void:
	RenderingServer.render_loop_enabled=false
	report.ok=reason.is_empty()
	report.error=reason
	var output:=FileAccess.open(profile.path_join("capacity.json"),FileAccess.WRITE)
	if output:
		output.store_string(JSON.stringify(report,"  ",true,true))
		output.close()
	if reason!="":printerr("CAPACITY FAILED   ",reason)
	else:print("CAPACITY OK   ",size," machines   ",report.after)
	if shell:shell.shutdown(int(not report.ok))
	else:quit(1)

func _memory()->Dictionary:
	var sample:={"godot_bytes":OS.get_static_memory_usage(),"godot_peak_bytes":OS.get_static_memory_peak_usage()}
	var status:=FileAccess.open("/proc/self/status",FileAccess.READ)
	if status:
		# procfs reports a zero file length. Read until the actual EOF.
		while not status.eof_reached():
			var s:=status.get_line()
			var name:=s.get_slice(":",0)
			if name in ["VmRSS","VmHWM","VmSwap"]:
				sample[name+"_bytes"]=int(s.get_slice(":",1).strip_edges().get_slice(" ",0))*1024
		status.close()
	if render:
		var video:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
		if video>0:sample.renderer_bytes=video
	return sample

func _millis(start:int)->float:
	return (Time.get_ticks_usec()-start)/1000.

func _stats(raw:Array)->Dictionary:
	if raw.is_empty():return {}
	var times:=raw.duplicate()
	times.sort()
	var result:={"n":times.size(),"max_ms":times[-1]/1000.,"samples_us":raw}
	var span:=0.
	for delay:int in raw:span+=delay
	result.mean_ms=span/raw.size()/1000.
	for percentile:int in [50,95,99]:
		result["p%d_ms"%percentile]=times[ceili(times.size()*.01*percentile)-1]/1000.
	for threshold:int in [16667,33333,50000,100000]:
		var total:=0
		for t in times:
			if t>threshold:total+=1
		result["over_%dus"%threshold]=total
	return result

func _simulate()->Dictionary:
	var grid:=[]
	var grid_cpu:=[]
	var watch:=[]
	var ordinary:=[]
	var all:=[]
	for i in sample_count:
		var tick:float=w.net.clock
		var grid_before:=grid_timer.cpu_us
		var sun_before:=sun_timer.watch_us
		var start:=Time.get_ticks_usec()
		w._simulate(.1)
		var us:=Time.get_ticks_usec()-start
		if w.net.clock>tick:
			grid.append(us)
			grid_cpu.append(grid_timer.cpu_us-grid_before)
		else:ordinary.append(us)
		watch.append(sun_timer.watch_us-sun_before)
		all.append(us)
	return {"tenth_second":_stats(all),"with_grid":_stats(grid),"without_grid":_stats(ordinary),
		"power_evaluate":_stats(grid_cpu),"forecast_watch":_stats(watch)}

func _isolate_network()->Dictionary:
	# Only after all live timings and memory readings. A copy of the
	# final industry model steps at fixed sunlight, with no visuals.
	var net:=NetworkTimer.new()
	if not net.restore(w.net.snapshot(),w.works.sites):return {}
	var meter:=GridTimer.new()
	net.grid=meter
	net.sun_direction=w.net.sun_direction
	net.solar_position=w.net.solar_position
	meter.backup_need=w.net.grid.backup_need.duplicate()
	net.step(net.TICK,w.sunlight) # populate derived routing caches
	var phases:={"prepare":[],"power":[],"operate":[],"move":[]}
	for i in 12:
		var start:=Time.get_ticks_usec()
		net.step(net.TICK,w.sunlight)
		var end:=Time.get_ticks_usec()
		if meter.entered<start or net.move_started<meter.exited:return {}
		phases.prepare.append(meter.entered-start)
		phases.power.append(meter.exited-meter.entered)
		phases.operate.append(net.move_started-meter.exited)
		phases.move.append(end-net.move_started)
	for phase in phases:phases[phase]=_stats(phases[phase])
	return phases

func _continuity()->Dictionary:
	# Check actual buffers, unfinished work and packet progress, not just
	# object counts. Record only the field names in the published report.
	var machines:={}
	var lines:={}
	var homes:={}
	for m:Dictionary in w.net.machines.values():
		machines[m.id]=[m.kind,m.recipe,m.stock,m.batch,m.progress,m.reserved,m.charge,m.heat,m.completed,m.jobs]
	for line:Dictionary in w.net.links.values():
		lines[line.id]=[line.kind,line.a,line.b,line.packets,line.delivered,line.credit]
	for id in yard.homes:
		var zone:Dictionary=w.hab.zones[id]
		homes[id]=[zone.air,zone.oxygen,zone.co2,zone.temperature,w.hab.state[id].charge]
	return {"machines":machines,"routes":lines,"production":w.net.produced,"trains":w.freight.transit.snapshot(),
		"terrain":w.geo.bed.edits,"habitats":homes,"clock":[w.elapsed,w.net.clock,w.net._pending,w.next_id]}

func _save_reload()->String:
	var first:=Time.get_ticks_usec()
	if not shell._save("quick",true):return "First save failed · "+shell.archive.error
	report.first_save_ms=_millis(first)
	var replace:=Time.get_ticks_usec()
	if not shell._save("quick",true):return "Replacement save failed · "+shell.archive.error
	report.replace_save_ms=_millis(replace)
	var f:=FileAccess.open(shell.archive.path_for("quick"),FileAccess.READ)
	if not f:return "Missing archive"
	report.save_bytes=f.get_length()
	f.close()
	report.memory.saved=_memory()
	var prior:=_continuity()
	var old:=w.get_instance_id()
	print("CAPACITY saved   ",report.save_bytes," bytes")
	var start:=Time.get_ticks_usec()
	await shell._load("quick")
	report.reload_ms=_millis(start)
	w=shell.world
	yard.w=w
	if not is_instance_valid(w) or w.get_instance_id()==old or not w.live or shell.archive.used_backup:return "Failed to load the current save"
	report.memory.loaded=_memory()
	var current:=_continuity()
	report.continuity=[]
	for key in prior:
		if prior[key]!=current[key]:
			if prior[key] is Dictionary:
				for id in prior[key]:
					if prior[key][id]!=current[key].get(id):
						print("Different ",key," ",id,"   ",str(prior[key][id]).left(200)," / ",str(current[key].get(id)).left(200))
						break
			return "Continuity mismatch · "+key
		report.continuity.append(key)
	return ""

func _view(view:Dictionary)->Dictionary:
	# Separate an intentional long-distance streaming transition from the
	# warmed traversal. Both include actual game physics and game UI work.
	var settled:=[]
	var switching:=[]
	var calls:=[]
	var triangles:=[]
	var spikes:=[]
	var grid_before:=grid_timer.cpu_us
	var watch_before:=sun_timer.watch_us
	var shade_before:=sun_timer.shade_us
	var rays:=sun_timer._rays.size()
	var start:=Time.get_ticks_usec()
	yard.pose(view)
	var heading:float=w.actor.yaw
	var began:=Engine.get_physics_frames()
	for i in warm+frames:
		var fraction:=clampf(float(i-warm)/float(frames-1),0.,1.)
		w.actor.yaw=heading+.36*sin(fraction*TAU)
		await process_frame
		var end:=Time.get_ticks_usec()
		var duration:=end-start
		if duration>=50000:
			spikes.append({"index":i-warm,"us":duration,"entry":i<warm,"clock_s":w.net.clock,
				"power_us":grid_timer.cpu_us-grid_before,"forecast_us":sun_timer.watch_us-watch_before,
				"shade_us":sun_timer.shade_us-shade_before,"new_rays":sun_timer._rays.size()-rays})
		grid_before=grid_timer.cpu_us
		watch_before=sun_timer.watch_us
		shade_before=sun_timer.shade_us
		rays=sun_timer._rays.size()
		if i<warm:switching.append(end-start)
		else:
			settled.append(end-start)
			if render:
				calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
				triangles.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		start=end
	var physics:=Engine.get_physics_frames()-began
	var result:={"frames":_stats(settled),"entry":_stats(switching),"hitches":spikes,"physics_ticks":physics,"resident_machines":w.net_view.stations.size(),
		"resident_links":w.net_view.runs.size(),"zone":w.hab.zone_at(w.actor.position),"comfortable":w.actor.comfortable,"memory":_memory()}
	if render:
		calls.sort()
		triangles.sort()
		result.median_draw_calls=calls[frames/2]
		result.median_primitives=triangles[frames/2]
		if pictures:
			await RenderingServer.frame_post_draw
			var image:=root.get_texture().get_image()
			result.picture_ok=image.save_png(profile.path_join(view.name+".png"))==OK
	# The capture is outside all timing windows. Advance one frame in
	# every mode, so optional readback cannot shift later grid ticks.
	await process_frame
	print("CAPACITY ",view.name,"   ",snappedf(result.frames.p95_ms,.001)," ms p95   ",physics," ticks")
	return result

func _run()->void:
	var mode:="rendered" if render else "headless"
	var start:=Time.get_ticks_usec()
	shell=load("res://scenes/main.tscn").instantiate()
	root.add_child(shell)
	current_scene=shell
	shell.options.data.v_sync=0
	shell.options.data.cap=0
	shell.options.data.autosave=0
	shell.options.data.rumble=0
	shell.options.refresh_sync()
	shell.menu.world_seed=Fixture.SEED
	shell.menu.district=0
	await shell._start("unlimited")
	if not is_instance_valid(shell.world):_finish("Could not start Frontier");return
	w=shell.world
	w.process_mode=Node.PROCESS_MODE_DISABLED
	if not _attach_timers():_finish("Unexpected live model before staging");return
	report={"fixture":1,"count":size,"mode":mode,"preset":Options.TIERS[w.quality],"engine":Engine.get_version_info().string,
		"seed":w.world_seed,"cold_world_ms":_millis(start),"memory":{"empty":_memory()},
		"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"adapter":RenderingServer.get_video_adapter_name() if render else null,"resolution":[root.size.x,root.size.y],
		"scale":root.scaling_3d_scale,"physics_hz":Engine.physics_ticks_per_second,
		"vsync":DisplayServer.window_get_vsync_mode() if render else null,"frame_cap":Engine.max_fps}
	print("CAPACITY staging   ",size,"   ",mode,"   ",report.preset)
	start=Time.get_ticks_usec()
	var problem:=yard.build(w,size)
	if problem!="":_finish(problem);return
	report.fixture_ms=_millis(start)
	# Bring the reactors, all four process chains and two trains online.
	for i in 124:w._simulate(.5)
	report.before=yard.status()
	report.simulation=_simulate()
	report.warmed=yard.status()
	report.memory.warmed=_memory()
	print("CAPACITY live   ",report.warmed)
	if report.warmed.machines!=size or report.warmed.running<size/4 or report.warmed.powered<size*.9:_finish("Insufficient active machines");return
	if report.warmed.transferred<=report.before.transferred or report.warmed.parcels_made<=report.before.parcels_made:_finish("No material throughput");return
	if report.warmed.moving<2 or report.warmed.powered_homes<2:_finish("Train or habitat not active");return
	var fault:=await _save_reload()
	if fault!="":_finish(fault);return
	if not _attach_timers():_finish("Unexpected live model before first restored tick");return
	w.free_look=false
	report.views={}
	start=Time.get_ticks_usec()
	RenderingServer.render_loop_enabled=render
	await process_frame
	report.first_frame_ms=_millis(start)
	for view in yard.views:
		report.views[view.name]=await _view(view)
		if paused or not is_instance_valid(w):_finish("Benchmark was paused");return
	RenderingServer.render_loop_enabled=false
	report.after=yard.status()
	report.memory.end=_memory()
	if report.after.lamps==0 or not report.views.interior.comfortable:_finish("Lit interior was not observed");return
	if is_equal_approx(report.after.train_offset_m,report.warmed.train_offset_m) or w.net.clock<=report.warmed.clock_s:_finish("Restored colony did not advance");return
	if w.net.clock-report.warmed.clock_s>=1.5 and report.after.transferred<=report.warmed.transferred:_finish("Restored deliveries stopped");return
	report.network_probe=_isolate_network()
	if report.network_probe.is_empty():_finish("Network isolation failed");return
	_finish()
