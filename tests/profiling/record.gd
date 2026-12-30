extends SceneTree
## A cheap guard for the workload and reported metrics. Run the real
## packaged route separately to exercise presentation, device and file I/O.
const Indicator:=preload("res://scripts/profiling/indicator.gd")
const Record:=preload("res://scripts/profiling/flight_recorder.gd")
const Scenario:=preload("res://scripts/profiling/scenarios.gd")
const Archive:=preload("res://scripts/storage/archive.gd")
const Line:=preload("res://scripts/sim/production.gd")
var errors:=0
var checks:=0


func check(ok:bool,task:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(task)


func _initialize() -> void:
	var comparison:=preload("res://scripts/profiling/renderer_trial.gd").new()
	check(comparison.parse(PackedStringArray(["--benchmark=high"])).is_empty() and comparison.overrides.is_empty(),
		"Preserve the standard benchmark")
	check(comparison.parse(PackedStringArray(["--benchmark-feature=returns","--benchmark-feature=dlss-g"])).is_empty()
		and comparison.overrides=={"dlss":1,"frame_gen":2,"sun_trace":2,"trace_bounce":true,"trace_reflection":true},
		"A requested comparison can combine a solar and an image option")
	for invalid in [["mirror","sun4"],["fsr2","dlss"],["dlss","dlss-g"],["motion","motion"],["extra"]]:
		var args:=PackedStringArray()
		for label:String in invalid:args.append("--benchmark-feature="+label)
		check(not comparison.parse(args).is_empty(),"Reject unknown or conflicting features "+str(invalid))
	for mode:String in ["motion","dlss","dlaa","dlss-g","sun1","sun4","sun12","mirror","returns","bounce","fsr2"]:
		var single:=PackedStringArray(["--benchmark-feature="+mode])
		check(comparison.parse(single,["crossing","ignition"]).is_empty()==(mode=="fsr2"),
			"Reject partial coverage on orbital insert · "+mode)
		check(comparison.parse(single,["factory"]).is_empty(),"Allow surface comparison · "+mode)
	if DisplayServer.get_name()=="headless":
		var prefs:=preload("res://scripts/core/options.gd").new()
		prefs.set_preset(2)
		var before:=prefs.data.duplicate()
		comparison.parse(PackedStringArray(["--benchmark-feature=dlss-g"]))
		check(not comparison.configure(prefs,root).is_empty() and prefs.data==before,
			"An unavailable mode must never be reported as a successful comparison")
	var indicator:=Indicator.new()
	var card:=Rect2(29.,35.,545.,134.)
	var right:=Rect2(1412.,43.,464.,98.)
	check(indicator.anchor([card,right]).y>card.end.y,"Put benchmark below the order instead of covering it")
	check(indicator.anchor([right]).y==indicator.margin,"Right-hand radio notice leaves room on the left")
	indicator.mode="ignition"
	check(indicator.anchor([]).y==89.,"Leave the launch time and call sign clear")
	indicator.mode="habitat"
	var tracked:=Rect2(35.,163.,365.,100.)
	check(indicator.polar_anchor([card,tracked,right]).y>tracked.end.y,"Keep the tracked tanker order readable")
	check(indicator.polar_anchor([right]).y==172.,"Leave the compass in its usual position")
	indicator.mode="construction"
	var wrapped:=Rect2(34.,30.,420.,144.)
	for scale in [1.,1.25]:
		var test_units:=minf(.50*scale,540./920.)
		var visor_units:=minf(.6665*scale,540./648.)
		var pos:Vector2=indicator.polar_anchor([wrapped],visor_units/test_units)
		check(pos.y*test_units>=wrapped.end.y*visor_units+5.,"The Low test badge must clear a wrapped construction order at "+str(scale))
	indicator.mode="crossing"
	indicator.span=Vector2(1635.,920.)
	check(indicator.polar_anchor([]).x+229.==indicator.span.x*.5,"Keep both cab displays clear")
	indicator.free()
	var values:=PackedFloat64Array()
	check(Record.distribution(values).is_empty(),"No GPU samples is not a zero duration")
	values.append(12.25)
	var one:=Record.distribution(values)
	check(one.mean==one.p50 and one.p99==one.worst,"Single sample")
	values.clear()
	for i in 200:values.append(200-i)
	var metric:=Record.distribution(values)
	check(metric.mean==100.5 and metric.samples==200,"Mean of unsorted intervals")
	check(metric.p50==100. and metric.p95==190. and metric.p99==198.,"Nearest rank")
	check(metric.worst==200. and metric.slowest_one_percent_mean==199.5,"Mean of worst 1%")
	check(values[0]==200.,"CSV sample order stays intact")
	var original:Dictionary=Scenario.FIXTURE.get_meta("state")
	check(Archive._valid(original),"Campaign fixture integrity")
	for id:String in Scenario.CASES:
		var trial:=Scenario.new()
		var state:=trial.state(id,false)
		check(not state.is_empty() and Archive._valid(state),"Valid staging in "+id)
		if state.is_empty():continue
		check(state.yard.units.size()==45 and state.yard.phase==5,"Expected installations")
		check(state.yard.leads.size()==42 and state.yard.lines.size()==11,"Expected networks")
		check(state.orders.crew==3 and state.yard.fleet.size()==1,"Crew and freight")
		if id=="crossing":check(Line.mass(state.yard.truck)==state.pilot.load,"Real rover payload")
		if id=="construction":
			check(not state.unlimited and state.yard.frames>=2*Scenario.BUILDINGS,"Use real materials")
			check(state.yard.frames+state.yard.units[22].stock.frame==26,"Frames come from the actual depot")
		if id=="ignition":
			check(state.yard.units[100].conditioning and not state.orders.underway,"Launch ready")
		state.yard.units.clear()
		check(original.yard.units.size()==45 and original.yard.units[22].stock.frame==9,"Independent fixtures")
	print("Performance report and test colony. Checks ",checks,"  Errors ",errors)
	quit(int(errors>0))
