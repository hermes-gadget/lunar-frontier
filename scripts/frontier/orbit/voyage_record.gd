extends RefCounted
## Hulls are assembled in order. Their identity remains local to Cairn,
## independent of the flight counter or how many views were played.
const Parts:=preload("res://scripts/frontier/orbit/voyage_parts.gd")
const S:=Parts.SECTIONS
const M:=preload("res://scripts/frontier/orbit/manifest.gd")
const Trials:=preload("res://scripts/frontier/port/service_trials.gd")
const YARDS:=[
	{"code":"berth","name":"Second assembly berth","note":"Install a second truss and expand the dry racks by 32 slots and 2,400 kg for construction freight.","stock":{"keel":8,"truss":12,"docking_port":2,"vacuum_spindle":2},"bulk":{}},
	{"code":"crane","name":"Cryogenic service boom","note":"Fit the moving cryogenic arm. Add storage for two 80-unit cells and shorten shuttle turnaround.","stock":{"flight_tank":6,"pump":8,"tube":16,"servo":6,"drift_meter":2},"bulk":{"helium":4}}
]

static func refund(record:Dictionary,bulk:=false)->Dictionary:
	if not record.get("job",{}):return {}
	var level:int=record.sections
	return S[level].bulk.duplicate() if bulk else S[level].stock.duplicate()

static func valid(state:Dictionary)->bool:
	if not state.get("orbit",{}) is Dictionary or not state.get("port",{}) is Dictionary:return false
	var orbital:Dictionary=state.get("orbit",{})
	var data:Variant=orbital.get("voyage",{})
	if not data is Dictionary:return false
	if not data:return true
	if not state.get("seconds") is float or not is_finite(state.seconds):return false
	if data.get("version")!=1 or data.get("source")!="cairn" or data.get("target")!="mars":return false
	var stages:Variant=data.get("sections")
	var yard:Variant=data.get("yard")
	if not stages is int or stages<0 or stages>S.size():return false
	if not yard is int or yard<0 or yard>YARDS.size():return false
	if not data.get("departed") is bool or not data.get("job") is Dictionary:return false
	if not data.get("auto") is bool or not data.get("tickets") is Array:return false
	if not data.get("anchor") is int:return false
	var gantry:int=data.anchor
	if not orbital.get("station",{}) is Dictionary:return false
	var station:Dictionary=orbital.get("station",{})
	if not station.get("modules",{}) is Dictionary:return false
	if station.get("project",{}) and data.job:return false
	var modules:Dictionary=station.get("modules",{})
	if stages or data.job:
		if not modules.get(gantry) is Dictionary or gantry<1 or modules[gantry].get("kind")!="gantry":return false
	elif gantry!=0:return false
	if data.job:
		if stages>=S.size() or data.job.get("section")!=stages:return false
		var t:Variant=data.job.get("elapsed")
		if not t is float or not is_finite(t) or t<0. or t>=S[stages].seconds:return false
	if data.tickets.size()>3 or (data.tickets and stages!=S.size()):return false
	var history:Variant=state.get("port",{}).get("history",[])
	if not history is Array:return false
	var previous:=0
	var received:=-1.
	var first:=-1.
	var turn:=false
	for n:Variant in data.tickets:
		if not n is int or n<=previous or n>history.size():return false
		var r:Variant=history[n-1]
		if not r is Dictionary or r.get("flight")!=n or r.get("spent")!=Trials.PARTS:return false
		if not r.get("auto") is bool or not r.get("elapsed") is float:return false
		if not is_finite(r.elapsed) or r.elapsed<received or r.elapsed>state.seconds+.0001:return false
		if not previous:first=r.elapsed
		if previous and not turn and not r.auto:return false
		if previous and r.auto:turn=true
		received=r.elapsed
		previous=n
	if data.auto!=turn:return false
	if data.departed and (not turn or data.tickets.size()!=3):return false
	if yard and not data.departed:return false
	for key in ["installed","launch"]:
		var when:Variant=data.get(key)
		if not when is float or not is_finite(when) or when<0. or when>float(state.seconds)+.0001:return false
	if (data.departed and data.launch<data.installed) or (not data.departed and data.launch!=0.):return false
	if stages==0 and data.installed!=0.:return false
	if data.tickets and first+.001<data.installed:return false
	if data.departed and data.launch+.001<received:return false
	if data.has("burn"):
		if not data.departed or not data.burn is Dictionary:return false
		if orbital.get("where") not in ["moon","orbit"] or state.port.get("voyage"):return false
		if data.burn.get("view") not in ["station","mission","surface"]:return false
		var clock:Variant=data.burn.get("seconds")
		var steps:Variant=data.burn.get("steps")
		if not clock is float or not is_finite(clock) or clock<0. or clock>=32.:return false
		if not steps is int or steps!=floori(clock*10.+.000001):return false
		if absf(data.launch+.1*steps-state.seconds)>.001:return false
	return true
