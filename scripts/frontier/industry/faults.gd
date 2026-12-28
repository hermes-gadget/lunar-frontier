extends RefCounted
## Operator assistance, separate from the saved simulation. Only a changed
## control or a real connection can arm a retry. Dispatch judges it once.
const Trace:=preload("res://scripts/frontier/industry/input_trace.gd")
var _checks:={}

static func symptom(m:Dictionary)->String:
	if not m.get("recipe","") or not m.commissioned or (m.limited and m.jobs.is_empty()):return ""
	if not m.enabled:return "breaker"
	if m.tripped:return "heat"
	if m.get("hold_reason","")!="":return "hold"
	if not m.powered:
		# A brand-new install has no reading until the first dispatch.
		return "power" if m.status.begins_with("Power deficit") else ""
	if m.running:return ""
	if m.status=="Output blocked":return "output"
	if m.status.begins_with("Needs "):return "feed"
	return ""

static func _matches(check:Dictionary,m:Dictionary)->bool:
	return check.recipe==m.recipe and check.job==(0 if m.jobs.is_empty() else m.jobs.front().id) \
		and check.kind==symptom(m) and (check.kind!="feed" or check.status==m.status)

func failed(m:Dictionary)->int:
	var check:Dictionary=_checks.get(m.id,{})
	return check.failed if check and _matches(check,m) else 0

func forget(id:int)->void:
	_checks.erase(id)

func _arm(m:Dictionary,kind:String)->Dictionary:
	if m.id not in _checks or not _matches(_checks[m.id],m):
		_checks[m.id]={"recipe":m.recipe,"job":0 if m.jobs.is_empty() else m.jobs.front().id,
			"kind":kind,"status":m.status,"failed":0,"pending":{}}
	return _checks[m.id].pending

func lower_drive(net,m:Dictionary)->void:
	var kind:=symptom(m)
	if kind=="heat" or (kind=="power" and is_equal_approx(m.kw,net.process_kw(m))):
		var pending:=_arm(m,kind)
		if not pending.has("pace"):pending.pace=m.pace

func priority(net,m:Dictionary)->void:
	if symptom(m)!="power":return
	var bus:Dictionary=net.grid.networks.get(m.bus,{})
	if bus.get("served",0.)<=0.:return
	var pending:=_arm(m,"power")
	if not pending.has("priority"):pending.priority=m.priority

func connection(net,line:Dictionary)->void:
	# Ignore links to another line, closed routes and incompatible media.
	if not line.enabled:return
	if line.kind=="power":
		for id in [line.a,line.b]:
			var load:Dictionary=net.machines[id]
			if symptom(load)=="power":_arm(load,"power").line=line.id
		return
	var sink:Dictionary=net.machines[line.b]
	var source:Dictionary=net.machines[line.a]
	if symptom(sink)=="feed":
		for key in Trace.cycle(net,sink).gap:
			if (line.kind=="pipe")==net.items[key].fluid and line.filter in ["",key]:
				_arm(sink,"feed").line=line.id
	if symptom(source)=="output":
		for key in net.recipes[source.recipe].outputs:
			if net.accepts(sink,key) and line.filter in ["",key]:_arm(source,"output").line=line.id

func dispatched(net,m:Dictionary)->void:
	if m.id not in _checks:return
	var check:Dictionary=_checks[m.id]
	if not _matches(check,m):
		forget(m.id)
		return
	var pending:Dictionary=check.pending
	if pending.is_empty():return
	# Two rapid clicks before a dispatch are one experiment. Undoing the
	# change before dispatch or clearing the fault never earns a retry.
	var changed:bool=m.pace<pending.get("pace",m.pace) or m.priority<pending.get("priority",m.priority)
	if pending.has("line") and net.links.get(pending.line,{}).get("enabled",false):
		changed=true
	if changed:check.failed=mini(2,check.failed+1)
	pending.clear()

## Installed generation is an upper bound, independent of today's shadow.
## A drained store is a reserve, never another source of generation.
static func supply(net,bus:Dictionary)->Dictionary:
	var peak:=0.
	var shadow:=false
	var pass_due:=false
	var stopped:=0
	var panels:=0
	for id in bus.sources:
		var source:Dictionary=net.machines[id]
		if not source.enabled or source.tripped or not source.commissioned:
			stopped=id
			continue
		peak+=net.Grid.RATED[source.kind]
		if source.kind=="receiver":pass_due=source.generation<=0.
		if source.kind in ["iris","tracking","solar"]:
			panels+=1
			if source.generation<=0.:shadow=true
	for id in bus.cells:
		var cell:Dictionary=net.machines[id]
		if cell.enabled and cell.commissioned and not cell.tripped:
			peak+=net.Grid.RATED.fuel_cell
	var reason:=""
	if peak==0.:
		if stopped:reason="Source %03d offline"%stopped
		elif bus.stores:reason="Storage only"
		else:reason="No supply connected"
	elif peak+.00001<bus.request:reason="Installed power short"
	elif (panels or pass_due) and net.event_in()==0.:reason="Particle storm"
	elif shadow:reason="Ridge shadow"
	elif pass_due:reason="Between orbital passes"
	elif bus.generation+.00001<bus.request:
		reason="Check fuel cells" if bus.cells else "Panel angle loss"
	else:reason="Cable limit or loss"
	return {"peak":peak,"reason":reason,"shadow":shadow,"stopped":stopped}
