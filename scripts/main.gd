extends Node
## Front end and expedition lifetime. The loading view is independent of the
## live field, and the menu clock continues while the expedition is paused.
const Inputs := preload("res://scripts/input/bindings.gd")
const Audio := preload("res://scripts/audio/mix.gd")
const Region := preload("res://scripts/world/region.gd")
const Options := preload("res://scripts/core/options.gd")
const Front := preload("res://scripts/ui/frontend.gd")
const Settings := preload("res://scripts/ui/settings.gd")
const Archive := preload("res://scripts/storage/archive.gd")
const BENCHMARK_GAME := "res://scripts/session/expedition.gd"
const GAME := "res://scripts/frontier/expedition.gd"

const MATERIALS := [
	"res://assets/terrain/clasts.glb",
	"res://assets/terrain/fines.png",
	"res://assets/terrain/ejecta.png",
	"res://assets/terrain/breccia.png",
	"res://assets/terrain/home.png",
	"res://assets/nadir/nadir.glb",
	"res://assets/hands/echo.glb",
	"res://assets/hands/boots.glb",
	"res://assets/crew/traverse.glb",
	"res://assets/rover/kestrel_s6.glb"
]

var controls := Inputs.new()
var audio := Audio.new()
var terrain := Region.new()
var options := Options.new()
var archive := Archive.new()
var menu := Front.new()
var settings := Settings.new()
var overlay := CanvasLayer.new()
var world: Node
var _paused_field:CanvasLayer
var shutting_down := false
var loading := false
var _load_thread: Thread
var _terrain_loaded := false
var _game_script: Script
var _since_save := 0.
var _milestone := false
var _counter := Label.new()
var photo := preload("res://scripts/world/photo_mode.gd").new()
var _confirm_quick := 0.
var _quick_in_flight := false
var _focus_guard := 0
var _landing_notified := false
var benchmark:Node


func _fixed_region() -> bool:
	return benchmark!=null and benchmark.legacy


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	Input.joy_connection_changed.connect(controls.pad_connection)
	add_child(audio)
	add_child(photo)
	var requested:=""
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--benchmark="):requested=arg.trim_prefix("--benchmark=").to_lower()
	if not requested.is_empty():
		var level:=Options.NAMES.find(requested.capitalize())
		if level not in Options.PRESETS:
			printerr("Choose --benchmark=low, medium, high, ultra or cinematic.")
			get_tree().quit(2)
			return
		benchmark=load("res://scripts/profiling/traverse.gd").new()
		benchmark.legacy="--benchmark-legacy" in OS.get_cmdline_user_args()
		options.load_player(true)
		options.set_preset(level)
		options.data.v_sync=0
		options.data.cap=0
		options.data.autosave=0
		options.data.rumble=0
		options.data.tips=false
	else:options.load_player()
	options.apply_input(controls)
	options.apply_mix(audio)
	options.display(get_window())
	options.render(get_viewport())
	overlay.layer=80
	add_child(overlay)
	overlay.add_child(menu)
	overlay.add_child(settings)
	settings.hide()
	menu.setup(controls,audio,archive)
	menu.command.connect(_front_command)
	settings.closed.connect(_close_settings)
	settings.applied.connect(_preferences)
	overlay.add_child(_counter)
	_counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter.add_theme_font_size_override("font_size",19)
	_counter.add_theme_constant_override("outline_size",7)
	_counter.add_theme_color_override("font_outline_color",Color.BLACK)
	_counter.position = Vector2(14.,6.)
	_preferences()
	if benchmark:
		# Do not consult the player's colony list or accept gameplay input.
		for action:StringName in InputMap.get_actions():
			if str(action).begins_with("lf_"):InputMap.action_erase_events(action)
		add_child(benchmark)
		benchmark.begin.call_deferred()
	else:
		var archived:=0 if _fixed_region() else archive.activate_frontier()
		_title()
		if archive.protected_slots:menu.tip("Earlier saves need a backup. Their slots are protected.",12.)
		elif archived:menu.tip("Earlier colonies archived in colonies/legacy-1. Settings retained.",12.)


func _preferences() -> void:
	menu.interface_scale = options.data.ui_scale*.01
	menu.reduction = options.data.motion<10
	_counter.visible = options.data.counter
	if is_instance_valid(world): options.world_effects(world)


func _title() -> void:
	get_tree().paused = false
	_release_world()
	menu.show_home()
	_pointer(true)
	audio.title()


func _release_world() -> void:
	photo.close()
	_paused_field=null
	if is_instance_valid(world):
		if not _fixed_region():world.survival.checkpoint()
		world.process_mode=Node.PROCESS_MODE_DISABLED
		remove_child(world)
		world.queue_free()
		world=null
		if _fixed_region():terrain.restore_terrain()
	audio.mute_field()
	controls.clear()
	_since_save=0.
	_milestone=false
	_confirm_quick=0.


func _pointer(show: bool) -> void:
	if DisplayServer.get_name()=="headless": return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if show else Input.MOUSE_MODE_CAPTURED


func _front_command(command: String, argument: String) -> void:
	match command:
		"resume": _resume()
		"photo":
			if world and menu.allow_photo and menu.page=="pause" and not _fixed_region():
				_cancel_quick()
				photo.open_from_pause(world,audio,_counter,menu)
		"settings":
			menu.visible=false
			settings.open(options,controls,audio)
		"start": _start(argument)
		"load": _load(argument)
		"save":
			if _save(argument): _resume()
			else: menu.tip(archive.error)
		"quit": shutdown()
		"title": _title()
		"rescue":
			world.recover("Manual recovery requested")
			_resume()


func _close_settings() -> void:
	menu.visible=true
	menu.clear_page(menu.selected)


func _load(slot: String) -> void:
	_cancel_quick()
	var record := archive.read(slot)
	if record.is_empty():
		if menu.visible: menu.tip(archive.error)
		elif world: _archive_note("Unable to load",archive.error)
		return
	var fallback := archive.used_backup
	await _start("restore",record.state)
	if fallback and world: _archive_note("Backup restored","The last complete generation of this slot was recovered.")


func _start(mode: String, state: Dictionary = {}) -> void:
	if loading or shutting_down: return
	loading=true
	menu.begin_loading("Restoring settlement" if mode=="restore" else "Reading the polar survey", "" if _fixed_region() else mode, state)
	_release_world()
	audio.fade_music(1.9)
	get_tree().paused=false
	await get_tree().process_frame
	if shutting_down: return
	if _fixed_region() and not _terrain_loaded:
		_load_thread = Thread.new()
		if _load_thread.start(terrain.read)!=OK:
			_terrain_loaded=terrain.read()
			_load_thread=null
	if not _game_script:
		# Load data resources on worker threads. Resolving the script on
		# the main thread avoids lifetime problems in the 4.8 script cache.
		var staged: Array[Resource] = []
		for index in MATERIALS.size():
			var item: String = MATERIALS[index]
			if ResourceLoader.load_threaded_request(item)!=OK: continue
			while not shutting_down:
				var status := []
				var phase := ResourceLoader.load_threaded_get_status(item,status)
				if phase!=ResourceLoader.THREAD_LOAD_IN_PROGRESS: break
				var fraction := float(status[0] if status else .33)
				menu.progress = .06 + .57 * (index+fraction)/MATERIALS.size()
				await get_tree().process_frame
			if shutting_down: return
			if ResourceLoader.load_threaded_get_status(item)==ResourceLoader.THREAD_LOAD_LOADED:
				staged.append(ResourceLoader.load_threaded_get(item))
		_game_script=load(BENCHMARK_GAME if _fixed_region() else GAME)
		staged.clear()
	if shutting_down: return
	menu.progress=.64
	menu.load_label="Synchronising suit and vehicle systems"
	if _load_thread:
		while not shutting_down and _load_thread.is_alive():
			await get_tree().process_frame
		if shutting_down: return
		_terrain_loaded=bool(_load_thread.wait_to_finish())
		_load_thread=null
	if (_fixed_region() and not _terrain_loaded) or not _game_script or not _game_script.can_instantiate():
		loading=false
		if benchmark:
			benchmark.fail("Could not start the benchmark colony")
			return
		_title()
		menu.tip("Unable to read the mission archive. Check the installation.",12.)
		return
	await get_tree().process_frame
	if shutting_down: return
	world = _game_script.new()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(world)
	var sandbox: bool = state.get("sandbox",mode in ["sandbox","unlimited"])
	var unlimited: bool = state.get("unlimited",mode=="unlimited")
	if _fixed_region():world.begin(terrain,controls,audio,options.quality(),sandbox,unlimited)
	else:world.begin(controls,audio,options.quality(),menu.district,menu.world_seed,sandbox,unlimited,state)
	options.world_effects(world,true)
	if mode=="restore" and not _fixed_region():
		world.traces.maps.restore_recent(state.get("visual_pressure"))
	world.screen_requested.connect(_screen)
	world.pointer_requested.connect(_pointer)
	world.milestone.connect(_milestone_event)
	if not _fixed_region():world.incident.connect(_incident)
	if mode=="restore" and _fixed_region():world.restore(state)
	menu.progress=.96
	menu.load_label="Bringing the visor online"
	await get_tree().process_frame
	if shutting_down: return
	menu.progress=1.
	loading=false
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	_resume()
	if not _fixed_region() and world.survival.grace>0.:
		world.visor.notify("Existing colony   ·   Prove Hearth",world.survival.status_hint()+"   ·   Water, solar power and a reserve bank",10.)


func _cancel_quick() -> void:
	if _confirm_quick>0. and world and not _fixed_region():world.visor.cancel_load_warning()
	_confirm_quick=0.


func _archive_note(label:String,detail:String,seconds:=4.) -> void:
	_cancel_quick()
	if _fixed_region():world.report(label,detail)
	else:world.visor.archive_note(label,detail,seconds)


func _save(slot: String, quiet := false) -> bool:
	if benchmark or not is_instance_valid(world) or loading: return false
	if not _fixed_region():
		if world.survival._terminal:return false
		world.survival.checkpoint()
	var state: Dictionary = world.snapshot()
	if not _fixed_region():
		world.traces.sync_ground()
		var marks:PackedFloat32Array=world.traces.maps.recent()
		if not marks.is_empty():state["visual_pressure"]=marks
	var saved:=archive.save(slot,state,world.sector(),world.visor.order)
	if not saved and state.has("visual_pressure") and archive.error=="The colony exceeds the supported save size.":
		# Optional artwork must never cost the player a full colony slot.
		state.erase("visual_pressure")
		saved=archive.save(slot,state,world.sector(),world.visor.order)
	if not saved:
		if not menu.visible: _archive_note("Save failed",archive.error)
		return false
	_since_save=0.
	_milestone=false
	if not quiet:
		var note:String=Archive.NAMES[slot]+"    /    "+world.sector()
		_archive_note("Colony saved",note)
	return true


func _milestone_event(id: String) -> void:
	if benchmark:return
	if id in ["range_clear","departure"] and options.data.autosave>0:
		_save(archive.autoslot(),true)
		return
	_milestone=true


func _in_flight() -> bool:
	# The fixed region owns its departure directly, without a spaceport.
	return world.flight != null if _fixed_region() else (world.port.in_flight() or world.orbit.voyage.film!=null)


func _process(dt: float) -> void:
	if shutting_down: return
	var active:bool=world!=null and not loading and not benchmark and not get_tree().paused
	var flying:bool=active and _in_flight()
	var sampling:bool=active and not flying and not get_window().disable_3d
	if sampling:options.track_rendering(get_window(),dt)
	if _counter.visible:
		var cpu:=options.budget.cpu_ms if sampling else 0.
		var gpu:=options.budget.gpu_ms if sampling else 0.
		var cpu_text:="%.1f ms"%cpu if is_finite(cpu) and cpu>0. else "—"
		var gpu_text:="%.1f ms"%gpu if is_finite(gpu) and gpu>0. else "—"
		_counter.text = "%d fps  ·  Window CPU %s  ·  GPU %s  ·  %d MiB  ·  %d%%" % [
			Engine.get_frames_per_second(),cpu_text,gpu_text,
			roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.),
			roundi(get_window().scaling_3d_scale*100.)]
	if not active: return
	if _confirm_quick>0.:
		if _confirm_quick<=dt or _quick_in_flight!=flying:_cancel_quick()
		else:_confirm_quick-=dt
	if flying:return
	_since_save += dt
	var interval: float = [0.,120.,300.,600.,900.][options.data.autosave]
	if interval>0. and (_since_save>=interval or (_milestone and _since_save>=8.)):
		if not _save(archive.autoslot(),true):
			_since_save=0.
			_milestone=false


func _incident(report:Dictionary)->void:
	if benchmark or not is_instance_valid(world):return
	get_tree().paused=true
	if not report.fatal and options.data.autosave>0:_save(archive.autoslot(),true)
	_paused_field=world.visor.get_parent() as CanvasLayer
	if _paused_field:_paused_field.hide()
	controls.clear()
	_pointer(true)
	for layer:AudioStreamPlayer in audio.beds.values():layer.stream_paused=true
	menu.show_incident(report)

func _pause() -> void:
	photo.close()
	if not world or loading or menu.visible or settings.visible: return
	_cancel_quick()
	get_tree().paused=true
	# A controller can pause inside a field menu. Hide its presentation
	# layer and keep the active page, current focus and HUD state intact.
	var field:=world.visor.get_parent() as CanvasLayer
	if field and field.visible:
		_paused_field=field
		field.hide()
	controls.clear()
	_pointer(true)
	menu.readout=world.sector()+"   /   "+Archive.duration(world.elapsed)
	menu.allow_rescue=_fixed_region() or world.survival.can_return()
	menu.allow_photo=not _fixed_region() and photo.can_frame(world)
	menu.show_home(true)
	for layer: AudioStreamPlayer in audio.beds.values(): layer.stream_paused=true


func _resume() -> void:
	if is_instance_valid(_paused_field):
		_paused_field.show()
		_paused_field=null
	get_tree().paused=false
	menu.visible=false
	controls.clear()
	_pointer(world!=null and not world.free_look)
	_focus_guard=2
	for layer: AudioStreamPlayer in audio.beds.values(): layer.stream_paused=false


func _screen(which: String) -> void:
	if world.open_screen(which): return
	if which=="log":
		_pause()



func _input(event: InputEvent) -> void:
	if benchmark:
		if event is InputEventKey and event.keycode==KEY_ESCAPE and event.pressed:benchmark.cancel()
		return
	if shutting_down or loading: return
	if world and photo.feed(event,world,audio,_counter):
		# A trigger can cross either threshold while the viewfinder owns
		# input. Track its edge without feeding steering, look or tools.
		if event is InputEventJoypadMotion and event.axis==JOY_AXIS_TRIGGER_RIGHT:
			controls.observe(event,false)
		_cancel_quick()
		get_viewport().set_input_as_handled()
		return
	controls.observe(event,world!=null and not get_tree().paused and world.free_look)
	if settings.visible:
		settings.feed(event)
		return
	if menu.visible:
		menu.feed(event)
		return
	if world==null: return
	if controls.pressed(event,"pause"):
		if event is InputEventKey and world.cancel_tool(): return
		_pause()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_F5:
			_save("quick")
			return
		if event.physical_keycode==KEY_F9:
			# A skip and another key can arrive before the next process tick.
			var flying := _in_flight()
			if _confirm_quick>0. and _quick_in_flight==flying: _load("quick")
			else:
				_archive_note("Load quick save?","Press F9 again to replace the current session.",3.5)
				_quick_in_flight=flying
				_confirm_quick=3.5
			return
	world.input(event)


func _notification(what: int) -> void:
	if not is_inside_tree(): return
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		if benchmark:benchmark.cancel()
		else:shutdown()
	elif not benchmark and what==NOTIFICATION_APPLICATION_FOCUS_OUT and not loading and not shutting_down:
		_pause()


func shutdown(status := 0) -> void:
	if shutting_down: return
	shutting_down = true
	photo.close()
	if world:
		if not _fixed_region():world.survival.checkpoint()
		world.process_mode=Node.PROCESS_MODE_DISABLED
		world.channel.clear_channel()
		if _fixed_region() and world.flight:world.flight.mix.finish()
	if _load_thread and _load_thread.is_started():
		_load_thread.wait_to_finish()
		_load_thread=null
	audio.stand_down()
	# Allow the last buffers to drain even during an unthrottled replay.
	var finish := Time.get_ticks_msec()+121
	while Time.get_ticks_msec()<finish:
		await get_tree().process_frame
	# Godot 4.8 can stall during worker shutdown with low-priority jobs still
	# queued after a cold render. Let a marker reach the front of that queue
	# before quitting. Keep pumping frames so workers can ask the main thread
	# for resources, then collect the completed task.
	var marker:=WorkerThreadPool.add_task(func(): pass, false, "Finish pending work")
	while not WorkerThreadPool.is_task_completed(marker):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(marker)
	get_tree().quit(status)
