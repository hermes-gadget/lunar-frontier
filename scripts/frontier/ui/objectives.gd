extends RefCounted
## The order book points to the same tools as the field desk. Choosing an
## objective can inspect a recipe or a route, never commit the next action.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Cores:=preload("res://scripts/frontier/sim/cores.gd")

# Career assigns a topic independently of the displayed language.
static func _open(verb:String,page:String,key:="",args:={})->Dictionary:
	return {"verb":verb,"page":page,"key":key,"args":args}

static func _guide(verb:String,topic:String,step:=0)->Dictionary:
	return _open(verb,"reference",topic,{"step":step})

static func _plan(design:String,verb:="Plan parts")->Dictionary:
	return _open(verb,"plan","",{"design":design,"n":1})

static func _row(b,goal:Dictionary,id:String,plate:String,subject:String,note:String,brief:String,primary:Dictionary,secondary:={})->void:
	var state:="DONE" if goal.done else "OPTIONAL" if b.w.career.era==9 else "OPEN"
	# A previous handover cannot complete the next customer's order.
	if id=="surface":state="OPTIONAL" if b.w.career.deliveries.is_empty() else "PARTIAL"
	b.row(id,goal.title,note,brief,primary.verb,secondary.get("verb",""),state,
		b.OKAY if state=="DONE" else b.TEXT if state=="OPTIONAL" else b.WARN,
		{"objective":plate,"subject":subject,"primary":primary,"secondary":secondary,"era":b.w.career.era})

static func _field_recipe(w:Node)->String:
	var active:String=w.ops.forge.get("key","")
	if active:return active
	var selected:String=w.Job.recipe(w,w.Job.next_part(w))
	if selected!="":return selected
	for key in ["field_frame","field_plate","field_tiles","field_seal","field_glass"]:
		if Supply.shortfall(w.net.recipes[key].inputs,w.pilot.cargo).is_empty():return key
	return "field_frame"

# A player may switch devices while reading. Resolve the active profile on
# each draw, independently of the half-second refresh of colony readings.
static func instructions(b,e:Dictionary)->String:
	var brief:String=e.description
	if not brief.contains("{use}"):return brief
	var drive:String="RT and LT" if b.inputs.pad else "%s and %s"%[b.inputs.hint("north"),b.inputs.hint("south")]
	return brief.format({"use":b.inputs.hint("use"),"survey":b.inputs.hint("survey"),"drive":drive})

static func mining_advice(w:Node,mineral:String,machine:String)->String:
	if mineral not in Cores.Assays.ASSAYS:
		return "Survey industrial seams for %s. Place the %s on an open seam and connect power. Only machine output counts."%[w.item(mineral).to_lower(),machine.to_lower()]
	var method:Array=Cores.Assays.ASSAYS[mineral]
	var plant:String=w.net.cards[method[1]].name
	var text:String="Power a %s on a %s seam."%[machine,w.item(mineral)]
	if mineral=="ice":text+=" Shallow ice supplies the oxygen station."
	if w.net.learned.has("assay_"+mineral):
		return text+"\nLocal option    /    Run %s at %s. Clear the tailings. Both methods count."%[method[0],plant]
	var next:="At a seam, open Mining kits and cut a 3.5 kg core. "
	if w.pilot.cargo.has("core_"+mineral):next="Core packed. "
	return text+"\nLocal option    /    "+next+"At a %s choose Research → Finds. Run %s at %s. Allow extra feed, power and tailings space."%[Cores.bench(mineral),method[0],plant]

static func row(b,goal:Dictionary)->void:
	var w:Node=b.w
	if goal.topic.begins_with("mine/"):
		var mineral:String=goal.topic.get_slice("/",1)
		var unit:Dictionary=w.net.extraction(mineral)
		var scan:=_open("Seam survey","seam","pulse",{"item":mineral}) if unit.scan<=w.era() else _guide("Seam guide","scan",1)
		var progress:String="First parcel" if mineral=="ore" else goal.note
		var guidance:=mining_advice(w,mineral,unit.name)
		_row(b,goal,"mine/"+mineral,"mine",mineral,progress+"   ·   "+unit.name,guidance,
			_open("Mining kits","seam","",{"item":mineral}),scan)
		return
	if goal.topic.begins_with("make/"):
		var key:String=goal.topic.get_slice("/",1)
		var recipe:Dictionary=w.net.recipes[key]
		var product:String=recipe.outputs.keys()[0]
		var labels:Dictionary={"press":"Plan press","smelter":"Plan furnace","cold":"Plan plant"}
		var brief:="Pipe gas into a powered cryogenic plant and select the liquid process. Each batch counts as soon as it finishes. For storage, pipe the liquid to a cryogenic reservoir."
		if key=="press":brief="Feed iron breccia into a powered sintering press. Choose Structural frame and clear the output. This order counts machine production."
		if key=="smelter":brief="Feed iron breccia into a powered vacuum furnace. Clear both iron and aluminium from the output to keep batches moving."
		_row(b,goal,"make/"+key,"process",key,goal.note+"   ·   "+w.item(product),brief,
			_open("View process","catalog",key,{"output":product}),_plan(recipe.maker,labels[recipe.maker]))
		return
	if goal.topic.begins_with("voyage/"):
		var key:String=goal.topic.get_slice("/",1)
		var pad:int=w.port._pad(w.orbit.origin)
		var review:=_open("Review check","orbit","check/"+key,{"mode":"voyage","id":pad})
		var yard:=_open("Shipyard","orbit","overview",{"mode":"voyage","id":pad})
		var brief:="Fit the five sections at Cairn. Return to the Moon for Harrier deliveries. Use Departure to choose a view and send Halcyon."
		_row(b,goal,goal.topic,"voyage","",goal.note,brief,review,yard)
		return
	if goal.topic.begins_with("cairn/"):
		var task:=preload("res://scripts/frontier/orbit/programme.gd").find(goal.topic.get_slice("/",1))
		var next:=_open("Review","orbit",task[3],{"mode":task[2],"id":b.w.orbit.origin})
		_row(b,goal,goal.topic,"project","pad",goal.note,task[4],next,_open("Shuttle service","orbit"))
		return
	if goal.topic.begins_with("spaceway/"):
		var action:String=goal.topic.get_slice("/",1)
		var detail:String={
			"core":"Build the launch complex. Make Oriole at a spacecraft hall, belt it to the pad and fit it. Then send the folded core. Budget 20 of each cryogen for the core and at least 18 more for freight and your first seat.",
			"cargo":"In Route, select the outward parts and return order. Start regular service with real goods in the hold. This checks a full departure, delivery and return.",
			"seat":"On foot, stand 6–38 m from your pad with up to 45 kg. Pick Travel to Cairn on a parked ship or Ride next departure on a regular service. A return capsule is always available in orbit."
		}.get(action,goal.note)
		_row(b,goal,goal.topic,"project","pad",goal.note,detail,_open("Shuttle service","orbit"),_open("Spacecraft hall","build","shipworks"))
		return
	if goal.topic.begins_with("flight/") or goal.topic=="orbital":
		_flight(b,goal,goal.topic.trim_prefix("flight/"))
		return
	match goal.topic:
		"start","kit":
			var design:String=w.Job.project(w)
			var label:String=w.Job.PROJECT_NAMES[design]
			_row(b,goal,"goal/"+goal.topic,"project",design,label+"   ·   Parts list",
				"Choose an oxygen station for early refills or Hearth for shelter. Open a part in Orders to see its recipe and material scans.",
				_open("Orders","desk"),_plan(design))
		"station":
			_row(b,goal,"design/oxy_station","project","oxy_station","Permanent shallow ice",
				"Scan shallow ice from Orders. Place the probe over a patch. Connect your suit at the valve and crank for up to 20 seconds.",
				_plan("oxy_station"),_open("Station design","build","oxy_station"))
		"hose":
			_row(b,goal,"goal/hose","services","hose","One insulated harness per 24 m",
				"Start a water hose at the station outlet and finish at the Hearth inlet. Keep the route within 12 m above the outlet.",
				_open("Water hose","links","pipe"),_open("Craft harness","craft","field_cable"))
		"solar","bank":
			var kind:="solar" if goal.topic=="solar" else "battery"
			_row(b,goal,"design/"+kind,"project",kind,w.works.cards[kind].name,
				"Connect the array, storage, station and Hearth with power leads. Face the array toward open sunlight. The bank charges on surplus power.",
				_open("Build","build",kind),_open("Power lead","links","power"))
		"proof":
			_row(b,goal,"goal/proof","services","proof",w.survival.home_status(),
				"Prove one minute of oxygen production on the grid and one minute on stored power. This runs automatically. The interior panel shows the current test.",
				_open("Orders","desk"),_guide("First air","seal",2))
		"sample":
			_row(b,goal,"goal/sample","sample","","Collect one exposed mineral",
				"Hold {survey} to choose a mineral on foot, then release to scan. Follow the bearing to exposed rock. Aim at the deposit and hold {use} to collect.",
				_guide("Scanner guide","scan"),_guide("Material list","breath"))
		"craft":
			var key:=_field_recipe(w)
			var r:Dictionary=w.net.recipes[key]
			var running:bool=not w.ops.forge.is_empty()
			var brief:="Run one batch in the portable fabricator. It takes materials from your pack. You can keep walking while the batch finishes."
			if running:brief="Your fabricator is running. Let a part finish and check your pack for the output."
			_row(b,goal,"goal/craft","process",key,"Field fabricator   ·   "+w.item(r.outputs.keys()[0]),brief,
				_open("View batch" if running else "Fabricator","craft","batch" if running else key),_guide("Parts guide","breath",1))
		"hearth","seal":
			var home:int=w.career.safe_home
			if home not in w.hab.pieces:home=w.works.nearest("hearth",w.actor.position)
			var step:int=w.hab.seal_stage(home) if home else 0
			var ramp:=_guide("Ramp guide","seal",mini(step,2))
			var note:="Build the shell"
			var brief:="Build on a gentle slope and leave the striped ramp clear. The shell includes the liner, regulator and gas cartridge for the pressure test."
			if home and step==4:
				note=w.hab.inspect(home).status
				brief="The seal test is complete. Keep the cabin powered and breathable. If the airlock stays closed, inspect the ramp console for the cause."
				ramp=_guide("Airlock guide","lock") if goal.done else _guide("Hatch faults","interlock",1)
			elif home:
				note=w.commission.hint(home).message
				brief="At the striped ramp, press {use} to operate the console. Fit the liner, seat the regulator and admit air. Keep the cabin powered until the test passes."
			_row(b,goal,"goal/seal" if goal.topic=="seal" else "design/hearth","hearth",str(step),note,brief,ramp if home else _plan("hearth"),_plan("hearth") if home else ramp)
		"lock":
			_row(b,goal,"goal/lock","lock","","Cycle the airlock twice",
				"Press {use} at the ramp. Enter the chamber and press it again. Wait for the inner door to open, then walk into the cabin.",
				_guide("Airlock guide","lock"),_guide("Hatch faults","interlock"))
		"belt":
			_row(b,goal,"goal/belt","belt","","Press to construction depot",
				"Start a belt at the press output and finish at a depot input. Power both machines. The first frame received by belt completes this order.",
				_open("Belt tool","links","belt"),_guide("Port guide","ports",2))
		"kestrel":
			_row(b,goal,"design/kestrel","rover","","Assemble the six-wheel rover",
				"Gather the parts at one work site. Set the rover down on clear ground with room to drive away. Inspect it on foot to reach the driver seat.",
				_plan("kestrel"),_open("Rover design","build","kestrel"))
		"drive":
			var vehicle:int=w.freight.vehicle
			var action:=_open("Locate rover","sites",str(vehicle)) if vehicle else _plan("kestrel","Plan rover")
			_row(b,goal,"goal/drive","drive","",goal.note+"   ·   Travel by Kestrel",
				"Inspect the parked rover with {use} and board from Driver seat. Use {drive} to drive. Distance accumulates across trips.",
				action,_open("Rover design","build","kestrel"))
		"shipment","surface":
			var contract:bool=goal.topic=="surface"
			var due:Dictionary=w.career.outstanding()
			var note:String=goal.note if contract else "%d parcels due"%w.net.total(due) if due else "Shipment complete"
			var plan:=_open("Plan cargo","plan","",{"shipment":w.career.era,"n":1}) if due else {}
			var advice:="Stand within 13 m of Hearth or a construction depot. Open Shipment to deliver from your pack and local stores. Partial deliveries count."
			if contract:
				advice=w.career.SURFACE[w.career.surface_slot].brief+"\n\nDeliver at Hearth or a depot within 13 m. Partial deliveries count."
				if w.career.contract<w.career.YARD_DELIVERIES:advice+=" Six deliveries unlock the Freight yard print."
			_row(b,goal,"surface" if contract else "goal/delivery","shipment","",note,
				advice,
				_open("View shipment","shipment"),plan)
		_:
			_row(b,goal,"goal/work","work","",goal.note,goal.note,_guide("Finding work","work"))

static func _valid_pad(w:Node,id:int)->bool:
	return id>0 and id in w.port.manifests and id in w.net.machines and w.port.stations.get(id,{}).get("kind")=="pad" and w.works.sites.get(id,{}).get("kind")=="pad"

static func _flight(b,goal:Dictionary,kind:String)->void:
	var w:Node=b.w
	var pad:int=w.port.flight_status().pad
	var primary:=_plan("pad","Plan apron")
	var secondary:=_open("Pad design","build","pad")
	var note:="Build a launch pad"
	var brief:="Grade a clear site for the launch pad. Place the integration hall, mission control, depot and cryogenic reservoirs within 110 m."
	if _valid_pad(w,pad):
		var watch:=_open("Service watch","port","",{"id":pad,"turnaround":true})
		var checks:=_open("Flight checks","port","",{"id":pad,"checklist":true})
		var launch:=_open("Review flight 02" if w.port.flights==1 else "Review launch","port","launch",{"id":pad})
		note=goal.note
		primary=checks
		secondary=watch
		match kind:
			"field":
				var site:int=w.port.commissioned_pad(pad) if goal.done else 0
				note="Pad %03d commissioned"%site if site else "Verify pad %03d"%pad
				brief="The launch pad, integration hall and mission control need local power. Check cooling, storage and distance to the pad in Flight checks."
				if site and site!=pad:brief="Pad %03d is selected. %s. Flight checks apply to this pad."%[pad,w.port._block(pad)]
			"load":
				var stocked:int=w.port.stocked_pad(pad) if goal.done else 0
				note="Loaded on pad %03d"%stocked if stocked else "Check cargo at pad %03d"%pad
				primary=watch
				secondary=checks
				brief="Stock the local depot with a tanker. Pipe each cryogen to its own reservoir. Start ground service and let the pad load all three."
				if stocked and stocked!=pad:
					brief="Pad %03d is selected. Its cargo and launch checks are separate. Select pad %03d to use the loaded tanker."%[pad,stocked]
				elif goal.done and not stocked and not w.port.history.is_empty():
					note="Flight 01 from pad %03d"%w.port.history[0].pad
					brief="The tanker has already delivered this flight set. Service watch shows the next load on pad %03d."%pad
			"turn":
				primary=watch
				secondary=_open("Turnaround","port","auto",{"id":pad})
				brief="Enable automatic turnaround and supply another flight set. Wait for the pad to reload, then launch the second flight yourself."
				if goal.done:
					note="Second flight complete"
					brief="Flight 02 proved automatic service. Keep the depot and both reservoirs supplied for the next launch. Each flight still needs your command."
					if w.port.history.any(func(entry):return entry.flight==2):
						secondary=_open("Flight log","port","replay_2",{"id":pad})
				elif w.port.manifests[pad].reloaded:
					note="Review the second launch"
					primary=launch if w.port._launch_hold(pad).is_empty() else checks
					secondary=watch
			"trial","mars","orbital":
				var held:bool=not w.port._launch_hold(pad).is_empty()
				primary=checks if held else launch
				secondary=launch if held else watch
				brief="Check the flight set and launch holds. Launch Harrier and complete its first docking to qualify the tanker."
				if kind=="mars" and w.port.flights<2:
					note="Second flight required"
					brief="Dock the second tanker after an automatic reload. Flight 03 needs a continuous five-minute crew watch before it can supply Halcyon."
					primary=watch
					secondary=checks if held else launch
				elif kind=="mars":brief="Keep all three specialists supplied through a five-minute watch. Clear the launch holds and send the third tanker to Halcyon."
				if kind=="orbital":brief="Supply another tanker and keep the crew safe. Open Service trials at the spaceport to earn cabin prints for fast deliveries."
	else:
		pad=0
		match kind:
			"load":brief="Build the launch pad. Supply a tanker from a nearby depot and feed two reservoirs through separate cryogen lines."
			"turn":brief="Build a launch pad within 110 m of the supply depot and reservoirs. Enable automatic turnaround before attempting the second launch."
			"trial","mars","orbital":brief="Establish a powered launch pad, then load one tanker and both cryogens. Return here to inspect launch holds for the flight."
	# The tanker can dock while a district goes into refuge. Keep the
	# receipt even if its pad is removed while the watch is being restored.
	if kind=="mars" and goal.done:
		note="Flight 03 delivered"
		brief="Halcyon received the tanker. Restore the crew watch for five continuous minutes to enter free play."
		primary=_open("Crew watch","watch")
		secondary={}
		if pad and w.port.history.size()>=3:secondary=_open("Flight log","port","replay_3",{"id":pad})
	_row(b,goal,"orbital" if kind=="orbital" else "flight/"+kind,"flight",str(pad),note,brief,primary,secondary)

static func focus_watch(b)->void:
	if b.tab!=0:b.change_tab(-b.tab)
	for i in b.rows.size():
		if b.rows[i].details.get("watch",false):
			b.choose(i)
			b._reveal()
			return
	b.rebuild()

static func visit(b,id:String,aux:bool)->void:
	var e:Dictionary=b.current()
	var data:Dictionary=e.details
	var action:Dictionary=data.secondary if aux else data.primary
	if action.is_empty():return
	if id!=e.id or b.w.career.era!=data.era or (action.page=="port" and not _valid_pad(b.w,action.args.id)):
		b.rebuild()
		b.tip("The order changed. Choose it again.")
		return
	if action.page=="reference":
		b.Manual.article(b,action.key,action.args.step)
		return
	if action.page=="watch":
		focus_watch(b)
		return
	if action.page=="shipment":
		b.change_tab(1-b.tab)
		return
	if action.page=="port" and action.args.get("checklist",false):
		b.w.port.open_checklist(b,action.args.id)
		return
	if action.page=="craft" and action.key!="batch":
		b.w.open_recipe(action.key,true)
		return
	_open_page(b,action)


# A planner excursion must preserve the tracked order, current part and scan.
static func inspect_machine(b,key:String)->void:
	_open_page(b,_open("Inspect design","build",key))


static func _open_page(b,action:Dictionary)->void:
	b.child(action.page,action.args.duplicate())
	match action.page:
		"build":b.change_tab(b.tabs.find(b.w.works.cards[action.key].category)-b.tab)
		"craft":b.change_tab(3-b.tab)
		"orbit":
			if action.args.get("mode")=="voyage" and action.key.begins_with("check/"):b.change_tab(1-b.tab)
		"port":
			if action.key.begins_with("replay_"):b.change_tab(1-b.tab)
	if action.key:
		for i in b.rows.size():
			if b.rows[i].id==action.key:
				b.choose(i)
				b._reveal()
				break
