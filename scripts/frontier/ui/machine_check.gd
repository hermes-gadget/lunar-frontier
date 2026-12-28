extends RefCounted
## Read-only help. Each action opens an existing instrument and leaves the
## decision to change a setting or move stock with the engineer.
const Faults:=preload("res://scripts/frontier/industry/faults.gd")
const Trace:=preload("res://scripts/frontier/industry/input_trace.gd")
const ControlPanel:=preload("res://scripts/frontier/ui/load_control.gd")

static func offered(w:Node,m:Dictionary)->bool:
	return w.visor.guidance>0 and w.net.faults.failed(m)>=2

static func caption(w:Node,m:Dictionary)->String:
	if Faults.symptom(m)=="":return ""
	return "Guide me" if offered(w,m) else "Diagnose"

static func open(b)->bool:
	var id:int=b.subject()
	if Faults.symptom(b.w.net.machines.get(id,{}))=="":return false
	b.child("station",{"id":id,"guide":offered(b.w,b.w.net.machines[id])})
	b.change_tab(1)
	_select(b,"fault")
	return true

static func _select(b,key:String)->void:
	for i in b.rows.size():
		if b.rows[i].id==key:
			b.choose(i)
			b._reveal()
			return

static func _power(w:Node,m:Dictionary)->Dictionary:
	var n=w.net
	var f:Dictionary=n.forecast(m.id,180.,w.sunlight)
	if not f:return {"cause":"Checking circuit","body":"Waiting for the new connections to settle.","step":""}
	var bus:Dictionary=n.grid.networks[m.bus]
	var supply:=Faults.supply(n,bus)
	var d:Dictionary=n.grid.recovery(n,bus,w.pilot.cargo.get("cell",0))
	var body:="Grid %03d   ·   P%d   ·   %.2f kW requested here\n%.2f kW generated   /   %.2f kW demand\n%.2f kW rated   ·   %.2f kWh stored"%[m.bus,m.priority,m.kw,bus.generation,bus.request,supply.peak,bus.charge]
	var step:="Reduce another load or add generation here."
	match supply.reason:
		"No supply connected":step="Connect this machine to a generator with a power line."
		"Installed power short":step="Even in full sun, add %.2f kW plus losses or slow a drive."%(bus.request-supply.peak)
		"Ridge shadow":
			var window:Dictionary=w.daylight.forecast(w,m.id)
			if window.get("stable",-1.)>=0.:
				step="Sustained sunlight in "+w.daylight.time_text(window.stable)+". Check the forecast before adding arrays."
			else:step="No sustained sun in this cycle. Wire a sunlit array or charged bank."
		"Particle storm":step="Solar output falls to 18%% for %d s. Check reserves."%int(n.Grid.EVENT_DURATION)
		"Between orbital passes":step="Check the next relay pass or add local generation."
		"Panel angle loss":step="Check the array facing and the forecast before adding generation."
		"Check fuel cells":step="Check hydrogen, oxygen and room for water."
		"Cable limit or loss":step="Inspect the feed to %03d. Shorten it or connect local power."%m.id
	if supply.stopped and supply.peak==0.:step="Check Service at %03d, then check generation again."%supply.stopped
	if d.cause in ["charge","offline","cell"]:step=d.action+". "+d.note
	if d.cause=="cable" and bus.shed.front()==m.id:step=d.action+". "+d.note
	return {"cause":supply.reason,"body":body,"step":step}

static func _feed(w:Node,m:Dictionary)->Dictionary:
	var cycle:=Trace.cycle(w.net,m)
	if cycle.gap.is_empty():
		return {"cause":"In transit" if cycle.pending else "Feed ready","body":"Incoming parts already count towards this run.","step":"Watch the next delivery."}
	var key:String=cycle.gap.keys().front()
	var path:=Trace.find(w.net,m.id,key)
	var why:String=path.why
	var body:String="Short by "+w.goods(cycle.gap)
	var step:String="Trace "+w.item(key)+" and inspect the marked supplier."
	if path.focus:
		body+="\n%03d   ·   "%path.focus+w.works.site_name(path.focus)
		var source:Dictionary=w.net.machines[path.source]
		if why=="Waiting for cargo" and source.recipe!="" and key not in w.net.recipes[source.recipe].outputs:
			why="Incompatible recipe"
		if why in ["Filter excludes input","Incompatible recipe","Different fluid in pipe"]:
			step="Check the recipe and filter on line %03d. It must carry "%path.path.front()+w.item(key)+"."
		elif why=="Source offline":step="Check power at %03d before changing this machine."%path.focus
	else:
		step="Connect a "+("pipe" if w.net.items[key].fluid else "belt")+" from a supplier or transfer stock by hand."
	return {"cause":why,"body":body,"step":step}

static func row(b,m:Dictionary)->void:
	if m.recipe=="":return
	var w:Node=b.w
	var kind:=Faults.symptom(m)
	var action:=""
	var verb:=""
	var report:={"cause":"No active fault","body":m.status,"step":""}
	match kind:
		"power":
			report=_power(w,m)
			action="forecast"
			verb="Inspect power"
		"breaker":
			report={"cause":"Breaker open","body":"The drive is isolated.","step":"Close the breaker under Service to reconnect."}
			action="toggle"
			verb="Inspect breaker"
		"heat":
			report={"cause":"Thermal trip","body":"%.1f °C   ·   Automatic restart below 45 °C"%m.heat,"step":"Compare drive speeds. Choose a setting below 90 °C or add cooling."}
			action="pace"
			verb="Compare speeds"
		"hold":
			report={"cause":"Automatic pause","body":ControlPanel.Rules.status(m),"step":"Inspect Automatic loads before changing the reserve or heat guard."}
			action="rules"
			verb="Inspect rules"
		"output":
			var body:="Buffer   %d / %d"%[w.net.total(m.stock),m.capacity]
			for line in w.net._senders.get(m.id,[]):
				body+="\nLine %03d   ·   "%line.id+line.status
				break
			report={"cause":"Output full","body":body,"step":"Transfer finished parts out, then check the receiving depot."}
			action="cargo"
			verb="Review stock"
		"feed":
			report=_feed(w,m)
			action="trace"
			verb="Trace supply"
	var guided:bool=b.context.get("guide",false) and offered(w,m)
	var body:String=report.body
	if guided:body+="\n\n"+report.step
	b.row("fault",report.cause,"Guided check" if guided else "Fault check",body,verb,"","",b.WARN if kind else b.OKAY,{"fault":kind,"route":action})

static func invoke(b,m:Dictionary)->void:
	var details:Dictionary=b.current().get("details",{})
	if details.get("fault")!=Faults.symptom(m):
		b.rebuild()
		return
	match details.get("route",""):
		"forecast":ControlPanel.forecast(b,m.id)
		"toggle","pace":
			b.child("station",{"id":m.id})
			b.change_tab(2)
			_select(b,details.route)
		"trace","rules":b.child(details.route,{"id":m.id})
		"cargo":b.child("transfer",{"id":m.id})
