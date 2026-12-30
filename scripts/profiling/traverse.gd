extends Node
## Explicit command-line route for packaged hardware comparisons.
## All scene changes, image readback and CSV writes are outside the timings.
const Record:=preload("res://scripts/profiling/flight_recorder.gd")
const Scenario:=preload("res://scripts/profiling/scenarios.gd")
const Expedition:=preload("res://scripts/profiling/expansion.gd")
const Indicator:=preload("res://scripts/profiling/indicator.gd")
const SMOKE_WARM:=4
const SMOKE_FRAMES:=8
var recorder:=Record.new()
var trial:=preload("res://scripts/profiling/renderer_trial.gd").new()
var panel:=Indicator.new()
var app:Node
var cases:Array=[]
var stage:RefCounted
var legacy:=false
var catalogue:Dictionary
var index:=-1
var running:=false
var sampling:=false
var smoke:=false
var capture:=false
var stopped:=false
var elapsed:=0.
var ticks:=0
var samples:=0
var started_at:=0.


func begin() -> void:
	if stopped:return
	app=get_parent()
	process_physics_priority=-60
	var args:=OS.get_cmdline_user_args()
	smoke="--benchmark-smoke" in args
	capture="--benchmark-captures" in args
	catalogue=Scenario.CASES if legacy else Expedition.CASES
	cases=catalogue.keys()
	for arg:String in args:
		if arg.begins_with("--benchmark-only="):
			cases=[]
			for key:String in arg.trim_prefix("--benchmark-only=").split(",",false):
				if not catalogue.has(key):
					fail("Unknown scene "+key)
					return
				if not key in cases:cases.append(key)
	if cases.is_empty():
		fail("No benchmark scenes selected")
		return
	var issue:=trial.parse(args,cases)
	if capture and (DisplayServer.get_name()=="headless" or not RenderingServer.render_loop_enabled):
		issue="Benchmark images require a rendered window"
	if issue.is_empty() and not trial.labels.is_empty():
		issue="Renderer trials require the expedition route" if legacy else trial.configure(app.options,get_window())
	if not recorder.begin(get_window(),app.options,smoke,cases):
		fail(recorder.error)
		return
	recorder.report.requested_features=trial.labels
	var device=app.options.device
	recorder.report.capabilities={"solar_pipeline":device.rays,"secondary_pipeline":device.secondary,
		"motion":device.motion,"dlss":device.dlss_mode>=0,"dlss_g_with_reflex":device.frames}
	if not issue.is_empty():
		fail(issue)
		return
	recorder.report.route="rook_v1" if legacy else "south_pole_v2"
	app.overlay.add_child(panel)
	panel.hide()
	_next()


func _next() -> void:
	if stopped:return
	index+=1
	if index>=cases.size():
		if not recorder.finish(true):
			fail(recorder.error)
			return
		stopped=true
		print("LF_COMPLETE ",ProjectSettings.globalize_path(recorder.folder.path_join("results.json")))
		app.shutdown()
		return
	stage=Scenario.new() if legacy else Expedition.new()
	var state:Dictionary=stage.state(cases[index],smoke)
	if state.is_empty():
		fail(stage.error)
		return
	print("LF_PREPARE ",stage.id)
	await app._start("restore",state)
	if stopped:return
	if not app.world or not stage.prepare(app.world):
		fail(stage.error)
		return
	elapsed=0.
	ticks=0
	samples=0
	sampling=false
	panel.stage="%02d/%02d"%[index+1,cases.size()]
	panel.label=catalogue[stage.id][0]
	panel.mode=stage.id
	panel.visor=app.world.visor
	panel.current="Warmup"
	panel.fraction=0.
	panel.show()
	running=true


func _physics_process(dt:float) -> void:
	if not running:return
	var t:=elapsed-Scenario.WARM
	if smoke:t=elapsed if sampling else -1.
	stage.simulate(t)
	if not stage.error.is_empty():
		fail(stage.error)
		return
	elapsed+=dt


func _process(_dt:float) -> void:
	if not running:return
	ticks+=1
	if not sampling:
		var warming:bool=(ticks<SMOKE_WARM or elapsed<.001) if smoke else elapsed<Scenario.WARM
		if warming:return
		sampling=true
		started_at=elapsed
		trial.open(app.world)
		recorder.open_scene(stage.id)
		return
	recorder.frame()
	samples+=1
	var ratio:float=float(samples)/SMOKE_FRAMES if smoke else (elapsed-Scenario.WARM)/stage.duration
	panel.current="Test" if smoke else "%d%%   /   %s"%[floori(ratio*100.),recorder.report.preset]
	panel.fraction=clampf(ratio,0.,1.)
	panel.queue_redraw()
	if ratio<1. or (smoke and elapsed-started_at<.033):return
	running=false
	_complete_scene()


func _complete_scene() -> void:
	var data:Dictionary=stage.result()
	data.elapsed=elapsed
	var issue:=trial.close(app.world,app.options,get_window(),data)
	if not issue.is_empty():
		fail(issue)
		return
	if not recorder.close_scene(data):
		fail(recorder.error)
		return
	if not stage.error.is_empty():
		fail(stage.error)
		return
	if capture and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		if stopped:return
		var image:=get_viewport().get_texture().get_image()
		if not image or image.save_png(recorder.folder.path_join(stage.id+".png"))!=OK:
			fail("Could not save benchmark capture")
			return
	if stopped:return
	stage.release()
	panel.hide()
	_next.call_deferred()


func cancel() -> void:
	_end(false,"Stopped by operator")


func fail(detail:String) -> void:
	_end(true,detail)


func _end(problem:bool,detail:String) -> void:
	if stopped:return
	stopped=true
	running=false
	if stage:stage.release()
	if not recorder.folder.is_empty():recorder.finish(false,detail)
	printerr("LF_INCOMPLETE ",detail)
	get_parent().shutdown(1 if problem else 2)
