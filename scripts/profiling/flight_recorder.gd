extends RefCounted
## Frame starts include the game, renderer and presentation wait. Timers for
## the main viewport are separate and may lag. Never sum CPU and GPU times.
const HEADER:="scene,frame,wall_ms,frame_ms,viewport_cpu_ms,viewport_gpu_ms,draw_calls,primitives,objects,video_mib,textures_mib,buffers_mib,engine_heap_mib,physics_ms"
const RESULTS:="user://benchmarks/"
const MB:=1048576.
var report:Dictionary
var folder:=""
var error:=""
var _viewport:RID
var _zero:=0
var _last:=0
var _active:=""
var _frames:=PackedFloat64Array()
var _cpu:=PackedFloat64Array()
var _gpu:=PackedFloat64Array()
var _samples:Array[PackedFloat64Array]=[]
var _pipelines:={}


static func compilations()->Dictionary:
	# Godot accumulates these over the run. Take deltas around the
	# measured interval only, excluding scene creation and warm-up.
	if not RenderingServer.get_rendering_device():return {}
	return {"canvas":Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS),
		"mesh":Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH),
		"surface":Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE),
		"draw":Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),
		"specialization":Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)}


static func distribution(values:PackedFloat64Array) -> Dictionary:
	# Nearest rank. Worst 1% is a tail mean, not 1000 / p99.
	if values.is_empty():return {}
	var ordered:=values.duplicate()
	ordered.sort()
	var n:=ordered.size()
	var tail:=maxi(1,ceili(n*.01))
	var sum:=0.
	var slow:=0.
	for i in n:
		sum+=ordered[i]
		if i>=n-tail:slow+=ordered[i]
	return {"samples":n,"mean":sum/n,"p50":ordered[ceili(n*.5)-1],"p95":ordered[ceili(n*.95)-1],
		"p99":ordered[ceili(n*.99)-1],"worst":ordered[-1],"slowest_one_percent_mean":slow/tail}


static func hardware() -> Dictionary:
	var screen:=DisplayServer.get_name()
	var system:={"system":OS.get_name(),"os":OS.get_distribution_name(),"version":OS.get_version(),
		"processor":OS.get_processor_name(),"threads":OS.get_processor_count(),
		"ram_mib":OS.get_memory_info().get("physical",0)/MB,"display_driver":screen,
		"godot":Engine.get_version_info().string,"release":OS.has_feature("release"),
		"method":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name()}
	if screen!="headless":
		system.gpu=RenderingServer.get_video_adapter_name()
		system.vendor=RenderingServer.get_video_adapter_vendor()
		system.api=RenderingServer.get_video_adapter_api_version()
		var hz:=DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
		system.refresh_hz=hz if is_finite(hz) and hz>0. else null
	return system


func begin(win:Window,options,smoke:bool,keys:Array) -> bool:
	var stamp:=Time.get_datetime_string_from_system(true).replace(":","")
	var level:String=options.NAMES[options.data.preset]
	folder=RESULTS+stamp+"Z-"+level.to_lower()+"-"+str(OS.get_process_id())
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		error="Cannot create "+folder
		return false
	_viewport=win.get_viewport_rid()
	if DisplayServer.get_name()!="headless":
		RenderingServer.viewport_set_measure_render_time(_viewport,true)
	var quality:={}
	for key:String in options.QUALITY_KEYS:quality[key]=options.data[key]
	var device:=hardware()
	var adapter:String=str(device.get("gpu","")).to_lower()
	var software:bool="llvmpipe" in adapter or "lavapipe" in adapter or "swiftshader" in adapter
	var fixed:bool="--fixed-fps" in OS.get_cmdline_args()
	_zero=Time.get_ticks_usec()
	report={"format":1,"start_utc":stamp,"start_unix":Time.get_unix_time_from_system(),
		"process":OS.get_process_id(),"preset":level,"smoke":smoke,"system":device,
		"validation_only":smoke or software or fixed or not options.native or DisplayServer.get_name()=="headless"
			or not RenderingServer.render_loop_enabled,
		"display":{"width":win.size.x,"height":win.size.y,"vsync":options.actual_sync,"cap":Engine.max_fps,
			"window":win.mode,"hdr_output":options.actual_hdr(),"cap_effective":Engine.max_fps,
			"dlss_active":options.dlss_active(),"generator_requested":options.generator(),
			"scale_3d":win.scaling_3d_scale,"taa":win.use_taa,"msaa":win.msaa_3d},
		"quality":quality,"order":keys,"results":{},"complete":false}
	print("LF_REPORT ",ProjectSettings.globalize_path(folder))
	return _save()


func open_scene(key:String) -> void:
	_active=key
	_frames.clear()
	_cpu.clear()
	_gpu.clear()
	_samples.clear()
	_pipelines=compilations()
	print("LF_SAMPLE ",key)
	_last=Time.get_ticks_usec()


func frame() -> void:
	var now:=Time.get_ticks_usec()
	var wall:=(now-_last)*.001
	_last=now
	if wall<=0.:return
	var cpu:=0.
	var gpu:=0.
	if DisplayServer.get_name()!="headless":
		cpu=RenderingServer.viewport_get_measured_render_time_cpu(_viewport)
		gpu=RenderingServer.viewport_get_measured_render_time_gpu(_viewport)
	if cpu>0.:_cpu.append(cpu)
	if gpu>0.:_gpu.append(gpu)
	_frames.append(wall)
	_samples.append(PackedFloat64Array([(now-_zero)*.001,wall,cpu,gpu,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/MB,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/MB,
		Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)/MB,
		OS.get_static_memory_usage()/MB,Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.]))


func _save() -> bool:
	var file:=FileAccess.open(folder.path_join("results.json"),FileAccess.WRITE)
	if not file:
		error="Cannot write benchmark results"
		return false
	file.store_string(JSON.stringify(report,"  ",true,true)+"\n")
	file.flush()
	var ok:=file.get_error()==OK
	file.close()
	if not ok:error="Incomplete benchmark results file"
	return ok


func close_scene(gameplay:Dictionary) -> bool:
	if _frames.is_empty():
		error="No measured frames"
		return false
	var increments:=compilations()
	for key:String in increments:increments[key]-=_pipelines[key]
	var stats:=distribution(_frames)
	var result:={"frame_ms":stats,"fps":1000./stats.mean,"one_percent_low":null,
		"viewport_cpu_ms":distribution(_cpu),"viewport_gpu_ms":distribution(_gpu),
		"first_sample_ms":_samples[0][0],"last_sample_ms":_samples[-1][0],"game":gameplay,
		"peak_draw_calls":0,"peak_primitives":0,"peak_video_mib":0.,"peak_engine_heap_mib":0.,
		"peak_buffers_mib":0.,"peak_textures_mib":0.,"pipeline_compilations":null if increments.is_empty() else increments}
	if stats.samples>=100:result.one_percent_low=1000./stats.slowest_one_percent_mean
	var file:=FileAccess.open(folder.path_join(_active+".csv"),FileAccess.WRITE)
	if not file:
		error="Could not record frames for "+_active
		return false
	file.store_line(HEADER)
	for i in _samples.size():
		var row:=_samples[i]
		result.peak_draw_calls=maxi(result.peak_draw_calls,int(row[4]))
		result.peak_primitives=maxi(result.peak_primitives,int(row[5]))
		result.peak_video_mib=maxf(result.peak_video_mib,row[7])
		result.peak_textures_mib=maxf(result.peak_textures_mib,row[8])
		result.peak_buffers_mib=maxf(result.peak_buffers_mib,row[9])
		result.peak_engine_heap_mib=maxf(result.peak_engine_heap_mib,row[10])
		var parts:=PackedStringArray([_active,str(i+1)])
		for value:float in row:parts.append(String.num(value,5))
		file.store_line(",".join(parts))
	file.flush()
	if file.get_error()!=OK:
		error="Incomplete frame data"
		return false
	file.close()
	# Every measured scene has meshes and textures. Omit a zero reading
	# from a renderer that cannot report this class of allocation.
	if result.peak_buffers_mib<=0.:result.peak_buffers_mib=null
	if result.peak_textures_mib<=0.:result.peak_textures_mib=null
	report.results[_active]=result
	print("LF_RESULT ",_active,"  frames ",stats.samples,"  scenario ",gameplay)
	_active=""
	return _save()


func finish(success:bool,detail:="") -> bool:
	if folder.is_empty():return false
	if DisplayServer.get_name()!="headless":RenderingServer.viewport_set_measure_render_time(_viewport,false)
	report.end_unix=Time.get_unix_time_from_system()
	report.complete=success and report.results.size()==report.order.size()
	if not detail.is_empty():report.message=detail
	return _save()
