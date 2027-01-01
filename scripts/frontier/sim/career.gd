extends RefCounted
## Milestones read actual operating data. No global inventory, automatic
## production or hidden power source is supplied by the programme.
const Proof:=preload("res://scripts/frontier/sim/service_proof.gd")
var service:={}
const Job:=preload("res://scripts/frontier/sim/field_job.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Budget:=preload("res://scripts/frontier/industry/order_budget.gd")
const RELAY_SPAN:=120.
# Lifetime machine output. The same parcels may be processed for shipments.
const EXTRACTION:={1:{"ore":1},3:{"ice":12},5:{"nickel":8,"zircon":6}}
const ERAS:=["First Breath","Foundations","Heavy Industry","Water and Air","Connected Settlements","Beneath the Surface","Industrial Independence","Gateway","Mars","Free play"]
const SHIPMENTS:=[{},{"frame":12,"tiles":8},{"steel":8,"motor":2,"gear":2},
	{"clean_water":6,"oxygen_pack":3},{"controller":4,"shield":2},{"superalloy":6,"bit":2},
	{"flight_rack":2,"guidance":1},{},{},{}]
# Keyed by the completed shipment. Hearth has a separate cabin call.
# The final two eras use the live launch and docking channel.
const SHIPMENT_CALLS:={1:"survey_industry",2:"survey_water",3:"survey_settle",
	4:"survey_gallery",5:"survey_alloy",6:"survey_port"}
# Keep the first three requests in the original order for open 2.0 saves.
const YARD_DELIVERIES:=6
const SURFACE:=[
	{"name":"Ridge convoy","cargo":{"steel":20,"chassis":1},
		"brief":"A freight crew needs a second carrier to run the ridge road through the long shadow."},
	{"name":"Crater shelter","cargo":{"blade":6,"shield":4},
		"brief":"A shelter below the rim needs new compressor blades for its air plant and shielding for the exposed entrance."},
	{"name":"Relay watch","cargo":{"service":1,"guidance":2},
		"brief":"The far-side relay has lost attitude control. Send a service module with a spare guidance set."},
	{"name":"Traverse party","cargo":{"suit_pack":2,"toolkit":3},
		"brief":"Two geologists will survey a skylight on foot. Send long-range EVA packs and field service kits."},
	{"name":"Winter quarters","cargo":{"air_loop":1,"seal_kit":4},
		"brief":"Dust has scored the hatch seals in a remote shelter. Overhaul the airlocks and replace its circulation unit."},
	{"name":"Night freight","cargo":{"hauler":1,"tracking_kit":2},
		"brief":"A second ice route opens at shift change. Supply a Tern drive kit and solar trackers for the two charging stations."},
	{"name":"Isolation ward","cargo":{"ward":2,"filter_bank":2},
		"brief":"The valley clinic is opening a sterile procedure room. Supply two cabinets and matching laminar flow hoods."},
	{"name":"Basement rocks","cargo":{"spectrometer":2,"crawler_hull":1},
		"brief":"A geologist has found a window into the crater floor. Send a pressure hull and two instruments for the descent."},
	{"name":"Wide loads","cargo":{"flatbed":1,"saddle":1},
		"brief":"The northern siding is taking oversized modules. Fit a low container chassis with an ascent payload saddle."},
	{"name":"Shadow laboratory","cargo":{"cold_package":1,"service_spine":1},
		"brief":"An orbital team wants to examine untouched ice. Build their station spine and a cold store before the next sampling window."}]
const FOCUS:=[
	"Choose a project in Orders. Refill on ice or build Hearth first. Prove a home to enable respawning.",
	"Build a miner on an ore seam. Connect its outlet to the press, then route finished frames to storage.",
	"Refine iron and alloy in a furnace. Use a precision cell for moving parts and a rover chassis.",
	"Mine ice and keep Hearth supplied through shade. Set aside one extra sterile water for Inez’s life-support kit.",
	"Deliver three loads or 12 parts from a linked industrial campus. Keep the town supplied on backup power.",
	"Locate deep seams. Check Polar atlas → Caves for a nearby entrance or open Orders → Tools → Excavation to tunnel. Fit a gallery borer on the seam.",
	"Make Oriole and the folded Cairn core. Deploy from the spaceport and run the first cargo service.",
	"Extend Cairn, supply a rotating habitat and commission your orbital shipyard.",
	"Build Halcyon at the gantry. Deliver three tanker loads, sustain crew service and clear departure.",
	"Keep building or take a supply contract."
]
const TECH:={
	"construction":[1,"Construction","workbench",{"frame":4,"bracket":4},"Double blueprint dimensions to 48 × 48 × 32 m."],
	"geology":[2,"Geology","workbench",{"glass":3,"wire":2},"Detect underground discoveries within 350 m and survey portals."],
	"processing":[2,"Processing","workbench",{"gear":2,"plate":3},"Parallel dies halve portable fabrication time."],
	"logistics":[3,"Logistics","workbench",{"motor":1,"steel":2},"Stronger backpack frame raises capacity to 195 kg."],
	"energy":[3,"Energy","workbench",{"battery_cell":1,"cable":3},"Regenerative field charging doubles lamp endurance."],
	"life":[3,"Life support","clinic",{"medical":1,"filter":2},"Regenerative scrubber extends EVA time by a third."],
	"robotics":[4,"Robotics","lab",{"controller":1,"camera":1},"Operate visited survey masts from home and place local blueprints."],
	"orbit":[6,"Orbital engineering","lab",{"flight_rack":1,"motor":2},"Equip a sustained-flight pack. Refuel from hydrogen at a tank."]}

var era:=0
# One adjacent workshop licence. Only completed machine output counts.
# Opening it leaves the order book, specialist arrivals and cargo untouched.
const EARLY:={
	2:{"proof":{"iron":10},"design":"purifier","purpose":"Prepare ice and water while you finish Kestrel."},
	3:{"proof":{"ice":12},"design":"tracking","purpose":"Power a second site while you house the first specialist."},
	4:{"proof":{"controller":1},"design":"bore","purpose":"Start deep mining while you prove freight and backup power."},
	5:{"proof":{"nickel":1,"zircon":1},"design":"cold","purpose":"Chill propellant while you finish the deep metals order."}}
var project:=0

static func proven(stage:int,output:Variant)->bool:
	if not EARLY.has(stage) or not output is Dictionary:return false
	for key:String in EARLY[stage].proof:
		var made:Variant=output.get(key,0)
		if not made is int or made<EARLY[stage].proof[key]:return false
	return true

static func valid_project(state:Dictionary)->bool:
	var next:Variant=state.career.get("project",0)
	if not next is int:return false
	if next==0:return true
	return not state.sandbox and next==state.career.era+1 and proven(state.career.era,state.industry.get("produced"))

func offer(w:Node,target:int)->Dictionary:
	if w.sandbox or target!=era+1 or not EARLY.has(era):return {}
	var plan:Dictionary=EARLY[era]
	var progress:=PackedStringArray()
	for key:String in plan.proof:
		var need:int=plan.proof[key]
		progress.append("%d/%d %s"%[mini(w.net.produced.get(key,0),need),need,w.item(key).to_lower()])
	return {"active":project==target,"ready":proven(era,w.net.produced),"design":plan.design,
		"progress":"   ·   ".join(progress),"purpose":plan.purpose}

func start_project(w:Node,target:int)->bool:
	if w.sandbox or target!=era+1 or project!=0 or not proven(era,w.net.produced):return false
	project=target
	return true

func staffing_era(unlocked:int)->int:
	return era if project else unlocked

var counts:={}
var tech:={}
var deliveries:={}
var receipts:=[]
var milestones:={}
var crew:=0
var rooms:={}
var housing:=preload("res://scripts/frontier/sim/housing.gd").new()
var staff_ok:=false
var stable:=0.
var safe_home:=0
var industrial:={}
var powered_sites:=0
var contract:=0
var surface_slot:=0
var _previous:=[]
var _checks:=[]
var _advice:=""
var _hint:=""
# Recomputed alongside the visible objective, including immediately on restore.
var current_topic:=""
var showing_home_test:=false
var _t:=0.

func snapshot()->Dictionary:
	return {"era":era,"project":project,"counts":counts,"tech":tech,"deliveries":deliveries,"receipts":receipts,
		"milestones":milestones,"service":service.duplicate(true),"crew":crew,"stable":stable,"contract":contract,"surface_slot":surface_slot}

func restore(data:Dictionary)->void:
	project=0
	for k in snapshot():
		if data.has(k):set(k,data[k])
	# An older settlement may already have paid for part of request 4 or
	# later. Its current bill still belongs to the three-request rotation.
	if not data.has("surface_slot"):surface_slot=posmod(contract,3)

func record(key:String,n:=1)->void:counts[key]=counts.get(key,0)+n
func has(key:String)->bool:return tech.has(key)
func name_for()->String:return ERAS[era]

func research_terms(w:Node,key:String,local:Dictionary)->Dictionary:
	var t:Array=TECH[key]
	var hold:String=w.districts.research_hold() if w.get("districts") else ""
	var here:bool=hold=="" and (w.sandbox or room_here(w,t[2]) or (w.get("districts") and w.districts.town.at_research_desk(t[2])))
	var available:bool=w.era()>=t[0]
	var missing:Dictionary={} if w.unlimited else Supply.shortfall(t[3],local)
	return {"here":here,"available":available,"missing":missing,"hold":hold,
		"ready":here and available and missing.is_empty() and not has(key)}

func research(w:Node,key:String)->String:
	if has(key):return "Already installed"
	var t:Array=TECH[key]
	var terms:=research_terms(w,key,w.works.available(w.actor.position))
	if terms.hold!="":return terms.hold
	if not terms.available:return "Available in "+ERAS[t[0]]
	if not terms.here:return "Work inside a breathable room with a "+w.works.cards[t[2]].name
	if not terms.missing.is_empty():return "Need "+w.goods(terms.missing)
	if not w.works.spend(w.actor.position,t[3]):return "Need "+w.goods(t[3])
	tech[key]=true
	if w.pilot.checklist.get("tech")==key:w.pilot.checklist.clear()
	if key=="logistics":w.pilot.load_limit=195.
	return "Installed · "+t[1]

func room_here(w:Node,kind:String)->bool:
	if w.get("districts") and w.districts.research_hold()!="":return false
	if kind=="observatory" and w.get("districts") and w.districts.town.enabled(7):
		var survey:Dictionary=w.districts.town.groups[7]
		if survey.work in w.hab.stations_at(w.actor.position,"lab"):return true
	return not w.hab.stations_at(w.actor.position,kind).is_empty()

func measure_sites(net:RefCounted)->void:
	# Two antennas on one roof cannot stand in for two field sites. A
	# shared power line between genuinely distinct sites is fine.
	var towers:Array[Vector2]=[]
	powered_sites=0
	industrial={}
	for m in net.machines.values():
		if m.kind=="mast" and m.powered and powered_sites<2:
			var here:=Vector2(m.pos.x,m.pos.z)
			powered_sites=1
			for other in towers:
				if here.distance_squared_to(other)>=RELAY_SPAN*RELAY_SPAN:
					powered_sites=2
					break
			towers.append(here)
		if m.kind=="cold":
			var reading:Dictionary=net.cold_reading(m)
			if industrial.is_empty() or reading.seconds>industrial.seconds or (reading.seconds==industrial.seconds and reading.kw>industrial.kw):
				industrial=reading
			if reading.seconds>=net.INDUSTRIAL_HOLD:milestones.heavy_grid=true

func _rooms(w:Node,admit:=true)->void:
	var active:=[]
	safe_home=0
	for id in w.hab.pieces:
		var p:Dictionary=w.hab.pieces[id]
		if w.hab.shape(p)!="module":continue
		var report:Dictionary=w.hab.inspect(id)
		if not report.commissioned:continue
		if p.kind=="hearth":safe_home=id
		active.append(id)
	housing.survey(w.hab,active)
	rooms=housing.rooms
	measure_sites(w.net)
	staff_ok=safe_home!=0 and rooms.has("bunk") and rooms.has("mess") and (crew<2 or rooms.has("greenhouse"))
	var allowed:=0
	if staff_ok:
		allowed=1
		if rooms.has("greenhouse") and rooms.has("lab"):allowed=2
		if allowed==2 and rooms.has("clinic") and powered_sites>=2:allowed=3
	allowed=mini(allowed,clampi(staffing_era(w.era())-2,0,3))
	var arrive_at:int=housing.home
	if w.get("districts"):
		if crew>0:staff_ok=w.districts.watch_ready()
		allowed=clampi(staffing_era(w.era())-2,0,3)
		if powered_sites<2:allowed=mini(2,allowed)
		if not staff_ok and crew>0:allowed=crew
		if admit and crew<allowed:arrive_at=w.districts.arrival(crew,housing.home)
	if admit and crew<allowed and arrive_at:
		crew+=1
		w.hab.crew_count=crew
		w.crew.arrive(crew,arrive_at)
		if w.get("districts"):
			w.districts.admit(crew-1,arrive_at)
			staff_ok=w.districts.watch_ready()
		w.milestone.emit("crew")

func _line(label:String,done:bool,detail:String,topic:String)->void:
	_checks.append({"title":label,"done":done,"note":detail,"topic":topic})

func _progress(label:String,current:float,goal:float,suffix:String,topic:String)->void:
	_line(label,current>=goal,"%.0f / %.0f%s"%[current,goal,suffix],topic)

func demand()->Dictionary:
	if era==9:return SURFACE[surface_slot].cargo
	return SHIPMENTS[era]

func outstanding()->Dictionary:return Supply.shortfall(demand(),deliveries)

# The same centre and range drive the live order, pin, quote and final
# handover. A ramp marker is a walking aid, not a second supply radius.
func handover_target(w:Node,id:=0)->Dictionary:
	var origin:Vector3=w.actor.position
	if not id:
		id=w.works.nearest("depot",origin)
		var home:int=w.works.nearest("hearth",origin)
		if home and (not id or w.works.sites[id].pos.distance_to(origin)>maxf(13.,w.works.sites[home].pos.distance_to(origin))):
			id=home
	var site:Dictionary=w.works.sites.get(id,{})
	if site.get("kind") not in ["hearth","depot"]:site={}
	var distance:float=origin.distance_to(site.pos) if not site.is_empty() else INF
	return {"id":id if not site.is_empty() else 0,"site":site,"distance":distance,"near":distance<=13.}

func handover(w:Node,id:=0)->Dictionary:
	var target:=handover_target(w,id)
	var near:bool=target.near
	var have:Dictionary=w.works.available(target.site.pos) if near else w.pilot.cargo.duplicate()
	var due:=outstanding()
	var giving:={}
	for k in due:
		var n:=mini(due[k],have.get(k,0))
		if near and n>0:giving[k]=n
	target.merge({"available":have,"giving":giving,"due":due,"missing":Supply.shortfall(due,have)})
	return target

# A review is an offer against one desk, one order and explicit source IDs.
# Arrivals can increase local stock during review. A stale confirmation is
# rejected instead of silently replacing a departed rover with Pack goods.
func shipment(w:Node,id:int,exclude:Array=[],limits:Dictionary={})->Dictionary:
	var q:=handover(w,id)
	var sources:=[]
	var available:={}
	var inventory:=[]
	if q.near:
		for source in w.works.sources(q.site.pos):
			var goods:={}
			for item in q.due:
				if source.stock.get(item,0)>0:goods[item]=source.stock[item]
			if goods.is_empty():continue
			inventory.append({"id":source.id,"name":w.works.source_names[source.id],"stock":goods})
			if source.id in exclude:continue
			sources.append(source)
			Supply.add(available,goods)
	var take:={}
	for item in q.due:
		var maximum:=mini(q.due[item],available.get(item,0))
		var n:=clampi(limits.get(item,maximum),0,maximum)
		if n>0:take[item]=n
	var receipt:=Supply.preview(take,sources)
	return {"id":q.id,"era":era,"contract":contract,"due":q.due,"near":q.near,"all":inventory,
		"available":available,"receipt":receipt,"diversions":Budget.diversions(w.net,receipt.lines),"exclude":exclude.duplicate(),
		"limits":limits.duplicate(),"missing":Supply.shortfall(q.due,take)}

# A production line can add surplus between inspecting and confirming.
# Compare what the player authorised, including every paying source and
# every threatened job. Stock totals on the information rows may change.
func same_shipment(review:Dictionary,live:Dictionary)->bool:
	for key in ["id","era","contract","near","due","receipt","diversions","exclude","limits","missing"]:
		if not review.has(key) or review[key]!=live[key]:return false
	return true

func deliver(w:Node,id:int,review:Dictionary={},allow_diversion:=false)->String:
	if w.sandbox:return "Sandbox has no delivery requirements"
	if id not in w.works.sites or w.works.sites[id].kind not in ["hearth","depot"]:return "Use Hearth or a depot"
	var quote:=handover(w,id)
	if not quote.near:return "Move closer to the handover desk"
	var offer:Dictionary=shipment(w,id,review.get("exclude",[]),review.get("limits",{}))
	if not review.is_empty() and not same_shipment(review,offer):return "Stock changed · Review again"
	if offer.diversions and (not allow_diversion or not review):return "Review the queued parts before diverting them"
	var giving:Dictionary=offer.receipt.paid
	var sources:=[]
	for source in w.works.sources(quote.site.pos):
		if source.id not in offer.exclude:sources.append(source)
	if giving.is_empty() or not Supply.commit(offer.receipt,sources):return "No requested goods here"
	Supply.add(deliveries,giving)
	if era==9 and outstanding().is_empty():
		contract+=1
		surface_slot=(surface_slot+1)%SURFACE.size()
		deliveries.clear()
		# A tracked order belongs to the shipment just delivered. A new
		# contract may share the era without sharing any of its parts.
		if w.pilot.checklist.get("shipment",-1)==9:w.pilot.checklist={}
		if contract==YARD_DELIVERIES:return "Six deliveries   ·   Freight yard print unlocked"
		return "Contract %03d supplied   ·   Next   %s"%[contract,SURFACE[surface_slot].name]
	if outstanding().is_empty():
		var prior:=era
		review(w)
		if prior!=era:return ERAS[prior]+" complete    /    "+name_for()+" unlocked"
	return "Received · "+w.goods(giving)

func _opening(w:Node)->void:
	var log:String=w.controls.hint("log")
	var station:=Job.project(w)=="oxy_station"
	var home:bool=w.works.count("hearth")>0
	var tap:bool=w.works.count("oxy_station")>0
	var placed:=tap if station else home
	var proven:bool=w.survival.proven()
	var ore:int=w.pilot.cargo.get("ore",0)
	var frames:int=w.pilot.cargo.get("frame",0)
	var sel:Dictionary=_selected(w)
	var iron_id:String=str(sel.get("id","")) if sel.get("item","")=="ore" and sel.get("amount",1)!=0 else ""
	var iron_found:bool=_iron_in(w.returns)
	var surveys:int=counts.get("surveys",0)
	var near:bool=iron_id!="" and sel.pos.distance_to(w.actor.position)<6.
	var started:bool=counts.get("samples",0)>0 or ore>0 or frames>0 or placed or bool(counts.get("crafted",0))
	if not placed and not proven:
		if surveys==0 and not started:
			_line("Build an oxygen station" if station else "Build Hearth",false,
				log+"   Choose a project   ·   "+w.controls.hint("survey")+"   Scan iron","start")
		if ore<2 and frames==0 and not Job.ready(w):
			var looking:String=str(w.pilot.preferred)
			var find_done:bool=iron_id!="" or frames>0
			var find_advice:String=w.controls.hint("survey")+"   Scan for iron breccia   ·   Tap to repeat. Hold to choose."
			if not find_done and surveys>0:
				if looking!="ore":find_advice=w.controls.hint("survey")+"   Scan for iron breccia   ·   Hold to change material."
				elif not iron_found:find_advice="No iron in range   ·   "+w.controls.hint("survey")+"   Scan again   ·   Hold to change material."
				else:find_advice=w.controls.hint("survey")+"   Scan again for iron   ·   or "+w.controls.hint("map")+" Track on map"
			_line("Find iron breccia",find_done,find_advice,"sample")
			if iron_id!="":
				_line("Reach the iron breccia",near,_contact_text(w),"sample")
				_line("Mine iron",false,w.controls.hint("use")+"   Hold to mine iron breccia","sample")
		if ore>=2 and frames==0 and not Job.ready(w):_line("You can craft a frame",false,_craft_text(w),"craft")
		_line("Craft a structural frame",frames>0 or Job.ready(w),_craft_text(w),"craft")
		if not Job.ready(w) and (frames>0 or not w.ops.forge.is_empty() or w.job_part!=""):
			_line("Finish the station" if station else "Finish the Hearth kit",false,log+"   Choose next part","kit")
	# Show the selected construction path first. Taking a refill is optional.
	# Once proven, rebuilding a removed station can never revoke the milestone.
	if station and not proven:
		_line("Place on shallow ice",tap,log+"   Scan ice   ·   Place the station on a patch","station")
	_line("Place Hearth",home,"Dock at the valve to refill   ·   "+log+"   Choose Hearth" if tap else "Choose level ground and keep the ramp clear","hearth")
	if home:
		_line("Commission Hearth",safe_home!=0,"Fit the liner and regulator, then test the seal at the ramp","seal")
	_line("Enter home",counts.get("cabin_entered",0)>0,"Cycle the lock and walk through the inner hatch","lock")
	if not station and not proven:
		_line("Build an oxygen station",tap,log+"   Choose Oxygen station   ·   Scan shallow ice","station")
	if home and tap and not proven:
		_line("Run a water hose",Job.has_hose(w),log+"   Water hose   ·   Station outlet to Hearth inlet","hose")
		_line("Power life support",w.works.count("solar")>0,log+"   Build a solar array   ·   Wire it to both buildings","solar")
		_line("Add a reserve bank",w.works.count("battery")>0,log+"   Connect a reserve bank to the same grid","bank")
	_line("Prove your home",proven,w.survival.home_status() if home else "Test oxygen production on generation and reserve power","proof")

func _recruit(w:Node,title:String,needed:int,detail:String)->void:
	if crew<needed and w.get("districts"):
		var offer:Dictionary=w.districts.invitation(housing.home)
		_line(title,false,offer.note,"crew")
		if offer.kits or offer.has("route"):_checks.back().invitation=offer
	else:
		_line(title,crew>=needed,detail,"crew")

func _watch(w:Node,title:String,seconds:int)->void:
	_progress(title,minf(floorf(stable),seconds),seconds," s","watch")
	if crew and w.get("districts") and not _checks.back().done:
		var fault:Dictionary=w.districts.watch_fault()
		if not fault.is_empty():
			_checks.back().note=fault.note
			_checks.back().fault=fault

func checks(w:Node)->Array:
	_checks=[]
	match era:
		0:_opening(w)
		1:
			_line("Power an ore mine",w.net.produced.get("ore",0)>=EXTRACTION[era].ore,"Use a surface miner on an industrial seam","mine/ore")
			_progress("Press structural frames",w.net.produced.get("frame",0),12,"","make/press")
			_line("Route frames into storage",counts.get("stored",0)>0,"Belt from a press into a depot, store or warehouse","belt")
		2:
			_progress("Refine iron",w.net.produced.get("iron",0),10,"","make/smelter")
			_line("Build a Kestrel",w.works.count("kestrel")>0,w.goods(w.works.cards.kestrel.cost),"kestrel")
			_progress("Survey by rover",counts.get("drive",0),350," m","drive")
		3:
			_progress("Extract lunar ice",w.net.produced.get("ice",0),EXTRACTION[era].ice,"","mine/ice")
			var need:String=housing.note()
			if w.get("districts") and crew:need=w.districts.note(w.districts.roster.get(0,housing.home))
			_recruit(w,"House the first specialist",1,need)
			_watch(w,"Sustain crew watch",120)
		4:
			_line("Run two relay stations",powered_sites>=2,"%d / 2 powered   ·   120 m apart"%powered_sites,"relay")
			_recruit(w,"Staff a laboratory",2,"Sam   ·   Analysis bench and Cultivation rack")
			var report:=Proof.report(w)
			_line("Keep deliveries running",report.ready,report.path,"freight")
			_line("Prove town continuity",service.get("status")=="passed",Proof.label(service),"continuity")
		5:
			_progress("Extract nickel",w.net.produced.get("nickel",0),EXTRACTION[era].nickel,"","mine/nickel")
			_progress("Extract zircon",w.net.produced.get("zircon",0),EXTRACTION[era].zircon,"","mine/zircon")
			_recruit(w,"Complete the crew",3,"Recovery cot and two live masts 120 m apart")
		6:
			var passed:bool=milestones.get("heavy_grid",false)
			_line("Hold 75 kW at a cryoplant",passed,"60 s qualified" if passed else industrial.get("note","Build a cryogenic plant"),"industrial")
			_progress("Chill hydrogen",w.net.produced.get("hydrogen_liquid",0),8,"","make/hydrogen_liquid")
			_progress("Chill oxygen",w.net.produced.get("oxygen_liquid",0),8,"","make/oxygen_liquid")
			if w.get("orbit"):
				_line("Deploy the Cairn core",w.orbit.online(),"Shuttle service   ·   Fit Oriole at your pad","spaceway/core")
				_line("Complete a scheduled cargo run",w.orbit.runs>0,"Send and recover a load on Repeat","spaceway/cargo")
				_line("Visit the station",w.orbit.trips>0,"Reserve a seat within 38 m of the pad","spaceway/seat")
		7:
			if w.get("orbit"):_checks.append_array(preload("res://scripts/frontier/orbit/programme.gd").list(w.orbit))
			_line("Commission the spaceport",w.port.ready_site(),"Power services within %d m of pad"%int(w.port.RANGE),"flight/field")
			# Halcyon must exist before it can receive the first tanker.
			if not (w.get("orbit") and w.orbit.get("voyage")):
				_line("Load a flight set",w.port.loaded() or w.port.flights>0,"Deliver a tanker and both cryogens","flight/load")
				_line("Qualify the tanker",w.port.flights>0,"Complete a trial docking","flight/trial")
		8:
			if w.get("orbit") and w.orbit.get("voyage"):
				# The final check is actual departure. A paid docking on
				# its own cannot finish the programme or start free play.
				var stages:Array=w.orbit.voyage.checks()
				for i in stages.size():
					var stage:Dictionary=stages[i]
					_line(stage.title,stage.done,stage.note,"voyage/"+str(i))
			else:
				_watch(w,"Sustain all three crew",300)
				_line("Restore service automatically",w.port.flights>=2,"Enable automatic turnaround","flight/turn")
				_line("Supply the Mars transfer",w.port.flights>=3,"Complete the third flight","flight/mars")
		9:
			var flights:=maxi(0,w.port.flights-3)
			_line("Orbital contracts",flights>0,"Additional tankers delivered    /    %d"%flights,"orbital")
			_line("Surface contracts",contract>0,"%s    /    %d fulfilled"%[SURFACE[surface_slot].name,contract],"surface")
			return _checks
	if not demand().is_empty():_line("Deliver programme stock",outstanding().is_empty(),"Complete" if outstanding().is_empty() else w.goods(outstanding())+" · at Hearth or depot","shipment")
	return _checks

func step(w:Node,dt:float)->void:
	# The housing review can straddle a restart, transfer or brief outage.
	# Credit this step only if the same crew was on duty at both ends.
	var on_duty:=crew if staff_ok else 0
	_t+=dt
	var due:=_t>=1.
	if due:
		_t=0.
		_rooms(w)
	elif crew>0 and w.get("districts"):
		staff_ok=w.districts.watch_ready()
	stable=stable+dt if on_duty>0 and on_duty==crew and staff_ok else 0.
	# A real-time tenth of a second is inexact in binary.
	if absf(stable-roundf(stable))<.00000001:stable=roundf(stable)
	if era==4 and service.get("status")=="active":Proof.step(w)
	if not due:return
	if era==1:
		for m in w.net.machines.values():
			if m.kind in ["depot","store","warehouse"] and m.arrivals.any(func(e):return e[1]=="frame"):counts.stored=1
	review(w)
	if EARLY.has(era) and not project and not w.sandbox and counts.get("offer")!=era and proven(era,w.net.produced):
		if w.get("book") and not w.book.visible and w.visor.duration<=0.:
			counts.offer=era
			w.report("Start "+ERAS[era+1]+" early","Orders   ·   Unlocks     /     Keep your current order")

func review(w:Node)->void:
	# Flight receipts can complete an era between whole-second ticks.
	# Check the existing readings without advancing the clock or crew.
	if not refresh(w):return
	if era<9:
		receipts.append({"era":era,"time":w.elapsed,"delivered":deliveries.duplicate()})
		if w.pilot.checklist.has("shipment"):w.pilot.checklist={}
		era+=1
		project=0
		deliveries.clear()
		stable=0.
		w.visor.order=name_for()
		refresh(w)
		if era==1:
			w.job_part=""
			w.job_design=""
			w.resume_recipe=""
			w._recipe_path.clear()
			w.welcome_delay=4.
			w.visor.duration=0.
		else:
			var reply:String=SHIPMENT_CALLS.get(era-1,"")
			if reply!="" and not (reply=="survey_port" and w.get("orbit") and w.orbit.online()):w.channel.offer(reply)
			w.report(name_for(),FOCUS[era])
		w.milestone.emit("era_"+str(era))

func _proof_clock(w:Node)->void:
	var step:Dictionary=w.survival.home_step()
	showing_home_test=step.stage in [1,2]
	if step.bank_paused:
		_hint="Bank test paused"
		_advice=step.note
	elif step.stage==1:
		_hint="Grid test %d/60 s"%step.test_seconds
		_advice="1 of 2   ·   Keep water and power connected"
	elif step.stage==2:
		_hint="Bank test %d/60 s"%step.test_seconds
		_advice="2 of 2   ·   Leave the battery connected"

func refresh(w:Node,rebuild:=false)->bool:
	# Restore the presentation before the first frame. Loading a save must
	# not advance time, unlock an era or cause a second crew arrival.
	current_topic=""
	showing_home_test=false
	if rebuild:_rooms(w,false)
	# Older era-0 saves credited comfort inside the airlock. Entry home now
	# requires the validated inner-hatch crossing; earned eras are untouched.
	if era==0 and counts.get("cabin_entered",0)==0:counts.erase("inside")
	if w.sandbox:
		_hint="Build without limits" if w.unlimited else "All technologies available"
		_advice="Power and local stock still matter."
		return false
	if era==9:
		_hint="Free play"
		_advice=FOCUS[era]
		return false
	for task in checks(w):
		if not task.done:
			current_topic=task.topic
			_hint=task.title
			_advice=task.note
			if era==0 and not w.survival.proven():
				var guide:=Job.advice(w)
				if not guide.is_empty():
					_hint=guide[0]
					_advice=guide[1]
				elif task.topic=="proof":_proof_clock(w)
			elif era==1:
				var guide:=Job.foundations(w)
				if not guide.is_empty():
					_hint=guide[0]
					_advice=guide[1]
				elif task.topic=="shipment":_advice=w.controls.hint("log")+"   Review shipment at Hearth or a depot"
			return false
	_hint="Free play" if era==9 else "Programme complete"
	_advice=FOCUS[era]
	return true

func observe_entry(w:Node,prev:Vector3)->void:
	# Accepted on-foot movement, not the one-second career poll: the engineer
	# crosses from the airlock chamber through the open inner hatch into the
	# same real Hearth's breathable cabin. Latch once on the legal crossing.
	var feet:Vector3=w.actor.position
	if counts.get("cabin_entered",0)>0 or w.sandbox or prev==feet:return
	for p in w.hab.pieces.values():
		if p.kind!="hearth":continue
		var id:int=p.id
		if w.hab.seal_stage(id)!=4:continue
		var info:Dictionary=w.hab.inspect(id)
		if not info.get("commissioned",false):continue
		if w.hab.chamber_at(prev)!=id:continue
		if w.hab.chamber_at(feet)!=0 or w.hab.zone_at(feet)!=id:continue
		if not w.hab.breathable(feet):continue
		var lock:Dictionary=w.hab.state.get(id,{})
		if float(lock.get("inner",0.))<.95:continue
		var a:Vector3=w.hab._local(p,prev)
		var b:Vector3=w.hab._local(p,feet)
		# The threshold belongs to the cabin. On the next tick the previous
		# point would already be outside the chamber, losing this crossing.
		if b.z< -5.0:continue
		if absf(b.x)>2.8 or b.y<-.12 or b.y>2.95:continue
		if a.z>=-5.0:continue
		var t:float=(-5.0-a.z)/maxf(.0001,b.z-a.z)
		var cross:Vector3=a.lerp(b,clampf(t,0.,1.))
		if absf(cross.x)>1.4 or cross.y<-.2 or cross.y>2.8:continue
		counts.cabin_entered=1
		counts.inside=1
		w.milestone.emit("home")
		return

static func _selected(w:Node)->Dictionary:
	if w.focus.is_empty():return {}
	return w.geo.survey.catalog.get(str(w.focus.get("id","")),{})

static func _iron_in(returns:Array)->bool:
	for d in returns:
		if d.get("item","")=="ore" and d.get("amount",1)!=0:return true
	return false

static func _contact_text(w:Node)->String:
	var d:Dictionary=_selected(w)
	if d.is_empty():return "Return to the surveyed iron breccia"
	var delta:Vector3=d.pos-w.actor.position
	var f:Vector3=-w.camera.global_basis.z
	var az:float=fposmod(rad_to_deg(atan2(f.x,-f.z)),360.)
	var deg:float=fposmod(rad_to_deg(atan2(delta.x,-delta.z)),360.)
	var off:float=wrapf(deg-az,-180.,180.)
	var turn:String=("Turn left %d°" if off<0. else "Turn right %d°")%absi(roundi(off))
	if absf(off)<=12.:turn="Straight ahead"
	return "%s %s · %03d° · %d m · %s"%["←" if off<0. else "→",w.item(d.item),roundi(deg),roundi(delta.length()),turn]

static func _craft_text(w:Node)->String:
	return Job.craft_control(w)+"   Craft a structural frame"

func objective(_w:Node)->String:return _hint if _hint!="" else "Choose a site"
func advice(_w:Node)->String:return _advice if _advice!="" else FOCUS[era]
