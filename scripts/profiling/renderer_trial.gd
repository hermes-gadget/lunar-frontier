extends RefCounted
## Session-only overrides for the explicit benchmark. A performance result
## labelled with a feature must never silently measure its fallback.
const SUN:={"sun1":{"sun_trace":1},"sun4":{"sun_trace":2},"sun12":{"sun_trace":3},
	"bounce":{"sun_trace":2,"trace_bounce":true},"mirror":{"sun_trace":2,"trace_reflection":true},
	"returns":{"sun_trace":2,"trace_bounce":true,"trace_reflection":true}}
const IMAGE:={"fsr2":{"scale":67,"upscale":2},"dlss":{"dlss":1},"dlaa":{"dlss":4},
	"dlss-g":{"dlss":1,"frame_gen":2},"motion":{"frame_gen":1}}
var labels:=PackedStringArray()
var overrides:={}
var counters:={}


func parse(args:PackedStringArray,scenes:Array=[])->String:
	labels.clear()
	overrides.clear()
	var sun:=false
	var image:=false
	for arg:String in args:
		if not arg.begins_with("--benchmark-feature="):continue
		var id:=arg.trim_prefix("--benchmark-feature=")
		labels.append(id)
		if id in SUN and not sun:
			sun=true
			overrides.merge(SUN[id])
		elif id in IMAGE and not image:
			image=true
			overrides.merge(IMAGE[id])
		else:return "Unknown or conflicting benchmark feature "+id
	# Flight suspends scene interpolation. In orbit the separate lens
	# has no surface rays and uses FSR2 in place of a window's DLSS.
	# Earlier dispatches must not qualify the whole flight as measured.
	if "ignition" in scenes and (sun or overrides.has("frame_gen") or overrides.has("dlss")):
		return "Select habitat, factory, construction or crossing for surface-only renderer trials"
	return ""


func configure(options,win:Window)->String:
	if labels.is_empty():return ""
	if not options.native or DisplayServer.get_name()=="headless" or not RenderingServer.render_loop_enabled:
		return "A rendered Forward+ window is required for the requested comparison"
	# Check the same options used by the live settings screen. Enabling
	# secondary rays and DLSS-G depends on the other entries in this set.
	var original:Dictionary=options.data
	options.data=original.merged(overrides,true)
	for key:String in overrides:
		if not options.allows(key):
			options.data=original
			return "Unavailable benchmark feature "+key
	options.render(win)
	return accepted(options,win)


func accepted(options,win:Window)->String:
	if win.scaling_3d_mode!=options.upscaler() or absf(win.scaling_3d_scale-options.render_scale())>.001:
		return "Viewport rejected the requested reconstruction mode or scale"
	if overrides.has("dlss") and not options.dlss_active():return "DLSS unavailable"
	if overrides.has("frame_gen"):
		if options.generator()!=overrides.frame_gen:return "Frame generation unavailable"
		if overrides.frame_gen==2 and win.call(&"get_frame_generation")!=true:
			return "The NVIDIA viewport did not accept frame generation"
	return ""


func _counts(world:Node)->Dictionary:
	var result:={}
	if overrides.has("sun_trace"):
		var sun=world._optics._solar
		result.sun_passes=sun.dispatches if is_instance_valid(sun) and not sun.failed else 0
		if overrides.has("trace_bounce") or overrides.has("trace_reflection"):
			result.secondary_passes=sun.secondary_dispatches if is_instance_valid(sun) and not sun.secondary_failed else 0
	if overrides.get("frame_gen",0)==1:
		var view=world._optics._presentation
		result.scene_renders=view.scene_draws if is_instance_valid(view) else 0
		result.midpoints=view.generated if is_instance_valid(view) and not view.failed else 0
	return result


func open(world:Node)->void:
	if not labels.is_empty():counters=_counts(world)


func close(world:Node,options,win:Window,data:Dictionary)->String:
	if labels.is_empty():return ""
	var error:=accepted(options,win)
	var after:=_counts(world)
	for key:String in after:
		after[key]-=counters.get(key,0)
		if after[key]<=0:error="No measured "+key+" for the requested renderer"
	# The driver owns final delivery. An accepted switch does not give
	# the number of DLSS-G presents, input latency or Reflex telemetry.
	if overrides.get("frame_gen",0)==2:after.dlss_g_request_accepted=error.is_empty()
	data.rendering=after
	return error
