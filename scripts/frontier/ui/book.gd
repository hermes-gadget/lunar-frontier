extends "res://scripts/frontier/ui/ledger.gd"
## Pages are projections of world state. They hold identifiers only so that a
## dismantled building or a depleted container cannot keep a stale inventory.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Links:=preload("res://scripts/frontier/ui/inspection_links.gd")
const Makers:=preload("res://scripts/frontier/ui/plant_pages.gd")
const Projects:=preload("res://scripts/frontier/ui/design_pages.gd")
const Blueprint:=preload("res://scripts/frontier/ui/blueprint.gd")
const SupplyPages:=preload("res://scripts/frontier/ui/stores.gd")
const Packing:=preload("res://scripts/frontier/ui/packing.gd")
const Locator:=preload("res://scripts/frontier/ui/locator.gd")
const Career:=preload("res://scripts/frontier/sim/career.gd")
var haul:=preload("res://scripts/frontier/ui/haul.gd").new()
const DESK:={
	# Keep the two columns in navigation order. A tracked list goes first.
	"orders":["Programme","Orders and milestones","See the present bottleneck, outstanding programme stock and the next technologies. Earlier achievements count automatically."],
	"inventory":["Inventory","Pack and equipment","Transfer, split and cache cargo. Check your suit cells, gas cartridges and flight pack."],
	"craft":["Field fabricator","Make parts by hand","The portable fabricator works while you walk. It draws from your pack and returns finished parts to you."],
	"locator":["Stock finder","Find stored materials","Search stored cargo by material. Mark a machine, field case, depot or parked vehicle. Collect what you need on site."],
	"packing":["Packing list","Prepare an expedition","Combine buildings and supplies. Check the weight, plan shared ingredients, then load your pack or a parked rover."],
	"atlas":["Polar atlas","Terrain and scanner results","View recent scanner returns and leave a pin on your visor."],
	"research":["Research","Upgrades and discoveries","Use the field bench inside Hearth and fit a lab to your home to unlock alternate processing methods."],
	"shift":["Shift clock","Wait for the next event","Stop time compression at a forecast hazard or low reserve. When you are inside a powered room, your suit recharges."],
	"reference":["Field manual","Controls and field notes","Read the field notes at any time. Guidance intensity is adjustable in Settings."],
	"build":["Construction","Structures and machines","Choose a design and aim at the terrain. Turn the projection, then lock it for precise adjustment. All materials stay local."],
	"earth":["Excavation","Grade, cut and fill","Select a tool here or hold Field kit and choose Excavate. Adjust the width and slope in Tool options. The suit cutter consumes battery charge."],
	"blueprints":["Design library","Save and reuse layouts","Select installed pieces to save an arrangement of machines, structures and internal connections. Place another copy with local supplies."],
	"links":["Networks","Power, belts and pipes","Connect the output terminal first. Add route points over rough terrain. A link carries only what its destination accepts."],
	"catalog":["Process index","Recipes and production rates","Inspect rates, power and the machines required for each process. The planner suggests a bill using local stock."],
	"grid":["Power forecast","Loads and reserves","Review each electrical island, stored energy, the next solar event and predicted generation."],
	"sites":["Settlements","Outposts and relays","Visit a powered mast before using it from home. Remote construction requires research and a stocked local depot."],
	"dispatch":["Freight","Terns, trains and hoppers","Drive a route with Kestrel and record the trail. Assign a Tern service or lay an electrified line between bulk stations."],
	"port":["Spaceport","Tankers and departures","Bring a permanent launch apron online. Replenish the local tanks and dispatch repeated service flights."],
}
const HELP:=[
	["First breath","The wreck has no supplies. Hold the scanner key to choose a mineral. Pulse again to refresh. Approach an outcrop and hold Interact. For your first home collect 10 ore, 4 basalt and 2 silica. Craft four frames, two batches of plate, two batches of tile and two batches of seals. A full raw load exceeds your pack capacity. Craft while you walk."],
	["Building Hearth","Allow 14 metres for the ramp. At its console, install the liner and regulator, then test the seal. The first regulator carries 3 kWh. Later homes need power or a cell. Open the outer hatch, step into the lock and cycle again. The suit stows inside."],
	["Crew housing","Join Crew quarters C02 to Hearth’s rear collar, or attach a Living module or Control room and fit a Berth and Galley table. Keep a path clear to both. At Hearth → Air reserve, use X to add a gas cartridge (300 units). Maintain power. Check Programme → Crew for missing equipment and parts plans."],
	["Machine ports","Place a miner on an ore seam. Point its right side toward a press, leaving space between them. Feed a depot from the press. Connect a Sundial to both machines and the depot with wire. One miner delivers 6.67 ore per minute. A press uses two every 18 s. A split line needs more input."],
	["Workshop orders","Use Repeat for continuous production. Batch requests an exact number of runs. Track a design or delivery, then visit a suitable machine. On Tracked, select the steps you want this machine to perform. Connect lines or feed its inputs by hand. Check Queue for missing parts or cancel a pending order."],
	["Factory passages","Close the build tool and hold Precision to crouch beneath a high pipe. Your suit needs 1.25 m crouched and 1.9 m standing. Move clear to stand. Set waypoints on longer runs to keep the walking route free."],
	["Packing list","Combine buildings and loose supplies. Edit quantities or adapt an example to your site. Plan parts checks shared ingredients once. Stand near your parked rover to load the deck. Cases on the same patch share a visor marker. Inventory → Nearby lists each one."],
	["Construction supply","Your backpack, parked rover and depots within 22 m of the build anchor supply materials in order. Save a selection as a design. Copying excludes physical cargo, charge, air and upgrades. Before removing a powered installation check its connected loads."],
	["Inside and outside","An ordinary factory stays in vacuum. Use rated decks, walls and ceilings with an air plant and a sealed access port. The reserve gauge includes an extra quarter-volume for emergencies. Bring air from the chemical plant. Costs grow with room volume."],
	["Geology","Hand samples run out. Permanent seams support miners and slow hand collection of basic minerals. Hold Field kit and select Excavate to cut a tunnel. Set its width, height, length and slope in tool options. Use spoil to fill low spots. Search lava tubes for instruments and natural inclusions."],
	["Traffic","Build two powered Tern exchanges with depots within 22 m. Make a Tern drive kit in a Precision cell. Record the drive in Kestrel, starting and ending within 40 m of the stops. Drive either way. Commission at the cargo origin with the kit. Rail carries bulk loads. Hoppers trade propellant for time."],
	["Grid protection","Wire separate grids or use pylons for long distances. Priority 0 is served first. Check the Sun forecast and stores before adding a new load. A solar event reduces generation temporarily. Banks and thermal storage bridge outages. Install radiators before running hot machinery."],
	["Breakdowns","See Inventory → Equipment for a direct walking estimate or to fit a gas cartridge. Emergency recovery takes five minutes and leaves ordinary cargo in a marked cache. Your tools and survival kit stay with you. Replacement pressure parts are in Craft."],
	["Survey relays","Connect a mast to power. Switch view within 36 m to inspect from above. Movement pans the camera. Sprint and precision adjust height. Once you have robotics, you can use a visited mast from home to place saved designs with local materials."],
	["Flight","Unlock orbital engineering at a powered analysis bench. Fill the flight pack at a local hydrogen tank. Engage thrust from the tool wheel. Jump climbs and Precision descends. Release the controls for braking. Leave a landing reserve. A full industrial pack is too heavy to fly."]
]
var maker:=Makers.new()
var projects:=Projects.new()
var science:=preload("res://scripts/frontier/ui/science.gd").new()
var stores:=SupplyPages.new()
var power:=preload("res://scripts/frontier/ui/power_chart.gd").new()
const Showroom:=preload("res://scripts/frontier/ui/showroom.gd")
var showroom:Showroom
var _angle:=0.
var _selected_design:=""
var _settled:=0.

func _process(dt:float)->void:
	super._process(dt)
	if DisplayServer.get_name()=="headless":return
	var design:String=current().get("id","") if page=="build" and visible else ""
	if visible and page=="tools" and tab==0 and current().get("id","")=="paint" and w.work.tool=="place":
		design=w.work.kind
	if not w.works.cards.has(design):design=""
	if design!=_selected_design:
		_selected_design=design
		_settled=0.
		_angle=0.
	if design=="":
		if showroom and showroom.design!="":showroom.present(w,"",0)
		return
	_settled+=dt
	if _settled<.055:return
	if not showroom:
		showroom=Showroom.new()
		add_child(showroom)
	showroom.present(w,design,w.work.paint)

func thumbnail(key:String)->Texture2D:
	if not showroom or showroom.design!=key or not showroom.display:return null
	return showroom.get_texture()

func rotate_model(direction:int)->void:
	if not showroom:return
	_angle+=direction*PI*.25
	showroom.view(_angle)

func projection_plan()->bool:
	return page=="tools" and tab==0 and w.work.tool in ["place","stamp"]

func design_plan()->void:
	var key:String=current().get("id","")
	if page=="build" and key in w.works.cards:child("plan",{"design":key,"n":1})
	elif page=="blueprints" and key.is_valid_int():child("plan",{"template":int(key),"n":1})
	elif projection_plan():
		var kit=w.work
		if kit.tool=="stamp":child("plan",{"template":kit.plan_index,"n":1})
		else:child("plan",{"design":kit.kind,"n":maxi(1,kit._active.size()) if not kit.anchor.is_empty() else 1})

func accept(id:="",point:=Vector2.ZERO)->void:
	if page=="port" and context.get("checklist",false) and id.begins_with("inspection/"):
		for i in rows.size():
			if rows[i].id==id.trim_prefix("inspection/"):
				choose(i)
				_reveal()
				break
		return
	if page=="orders" and id.begins_with("era/") and not w.sandbox:
		var era:=int(id.get_slice("/",1))
		if era>=0 and era<Career.ERAS.size():
			change_tab(2-tab)
			choose(era)
			_reveal()
		return
	if id.begins_with("tool/"):
		if _drawn_id==current().get("id",""):projects.option(self,id)
		else:tip("Choose the control again.")
		return
	if id=="review_path":
		if _drawn_id==current().get("id",""):Links.go(self)
		else:tip("Selection changed. Check the item first.")
		return
	if id=="design_plan":
		design_plan()
		return
	if id=="turn_left" or id=="turn_right":
		rotate_model(1 if id=="turn_right" else -1)
		return
	super.accept(id,point)

func _card(rect:Rect2,entry:Dictionary)->void:
	if page=="blueprints" and entry.id.is_valid_int():Blueprint.card(self,rect,entry)
	elif page=="grid":power.draw(self,rect,entry)
	else:super._card(rect,entry)


func quantity()->int:return context.get("n",1)
func child(id:String,args:Dictionary={})->void:open(id,args,true)

func _cancel_analysis()->void:
	if page!="research" or not context.has("analyse"):return
	context.erase("analyse")
	context.erase("sample")
	message=""
	rebuild()

func choose(i:int)->void:
	if selected!=i:_cancel_analysis()
	var reset_list:=page=="packing" and selected!=i and (quantity()!=1 or context.has("clear_list"))
	if reset_list:
		context.n=1
		context.erase("clear_list")
	super.choose(i)
	if reset_list:rebuild()

func change_tab(direction:int)->void:
	_cancel_analysis()
	if page=="packing":
		context.n=1
		context.erase("clear_list")
		query=""
	super.change_tab(direction)

func subject()->int:return context.get("id",0)
func finish(message_text:String)->void:
	close()
	w.report("Field kit",message_text)

func populate()->void:
	match page:
		"desk":
			heading("Field desk","Operations   /   "+w.sector(),[])
			if not w.pilot.checklist.is_empty():
				row("pinned",w.works.target_name(w.pilot.checklist),"Tracked parts list","Recalculate from stock available here. Planning never spends materials.","Open list","Stop tracking","PINNED",OKAY)
			for key in DESK:
				var d:Array=DESK[key]
				row(key,d[0],d[1],d[2],"Open","","›",OKAY)
		"reference":
			heading("Field manual","Reference",[])
			for r in HELP:row(r[0],r[0],"Engineering notes",r[1],"")
		"orders":_orders()
		"haul":haul.populate(self)
		"packing":Packing.populate(self)
		"research":_research()
		"shift":
			var faults:String=w.shift_warnings()
			heading("Shift clock","Operations" if faults.is_empty() else "Recent power loss   /   "+faults,[],false)
			if not w.works.target_items(w.pilot.checklist).is_empty():
				row("ready","Until tracked order is ready",w.works.target_name(w.pilot.checklist),"Wait for finished parts to reach your pack, parked rover or depot within 22 m. Stops on a warning, loss of power or 35 seconds without progress. Maximum wait 30 minutes.","Watch order")
			var panel:int=w.daylight.nearby(w)
			var span:Dictionary=w.daylight.forecast(w,panel)
			if not span.is_empty() and span.lit*2<span.panels and span.stable>0.:
				row("sunrise","Until steady sunlight",w.daylight.time_text(span.stable)+"   /   nearest solar grid",w.daylight.explain(w,panel)+"\n\nStops for a solar warning, power interruption or low oxygen. Return to a breathable room for a long wait.","Start shift")
			for m in [1,5,15,30,60]:
				row(str(m),"%d minute%s"%[m,"" if m==1 else "s"],"Advance at up to 60×","Stay still during a shift. Power, production, air and transport continue. Interact to stop. Solar event in %d s."%w.net.event_in(),"Start shift")
			if not faults.is_empty():
				for entry in rows:entry.description+="\n\nRemote power loss   /   "+faults+"\nRepeat alerts resume after 2 min of steady supply."
				row("alerts","Remote power alerts",faults,"The first power loss stops your shift. Further cuts at these sites are grouped until supply is steady for two minutes or you return within 120 m.\n\nChoose Alert again to catch the next cut at any of these sites.","Alert again")
		"port":w.port.populate(self)
		"dispatch":w.freight.transit.populate(self)
		"locator","sources","inputs","trace":Locator.populate(self)
		"build","links","tools","selection","earth","blueprints","template","hotbar","filter","first_recipe":projects.populate(self)
		"inventory","transfer","drain","craft","equipment","vehicle":stores.populate(self)
		_:maker.populate(self)

func _orders()->void:
	heading(w.career.name_for(),"Programme  /  Era %02d"%mini(9,w.career.era+1),["Objectives","Shipment","Unlocks","History","Crew"],false)
	if tab==4:
		_crew()
		return
	if w.sandbox:
		row("sandbox","Sandbox","No mandatory orders","All technologies are available. You can build a functioning spaceport and launch from this settlement.","")
		return
	match tab:
		0:
			var index:=0
			for goal in w.career.checks(w):
				if goal.topic in ["orbital","surface"]:
					var flight:bool=goal.topic=="orbital"
					var message:="Keep Harrier in service. Load a flight set and both cryogens for each new flight. The three crew members still need powered, breathable rooms."
					if not flight:message="Supply a contract at Hearth or a construction depot. Partial deliveries count. The next order is available as soon as you finish this one."
					row(goal.topic,goal.title,goal.note,message,"Spaceport" if flight else "View shipment","","DONE" if goal.done else "OPTIONAL",OKAY if goal.done else TEXT)
					continue
				if goal.topic=="industrial":
					var plant:Dictionary=w.career.industrial
					var details:="Feed hydrogen or oxygen by pipe."
					if not plant.is_empty():details="Grid %03d   /   Cryogenic plant %03d"%[plant.grid,plant.id]
					details+="\n\nStart chilling gas on a grid generating at least 75 kW. Keep that plant online and all loads supplied for 60 continuous seconds. A drop below 75 kW resets the test.\n\nUse tracking arrays or a cooled reactor to carry the load. Battery discharge and separate grids add no generation."
					row("industry",goal.title,goal.note,details,"Plan plant" if plant.is_empty() else "Power forecast","","DONE" if goal.done else "OPEN",OKAY if goal.done else WARN)
					index+=1
					continue
				if goal.topic=="relay":
					row("design/mast",goal.title,goal.note,"Power two survey masts at least 120 m apart on the map. One at the factory and another at the ice works make a useful pair. They may share a grid.","Plan relay","","DONE" if goal.done else "OPEN",OKAY if goal.done else WARN)
					index+=1
					continue
				if goal.topic in ["crew","watch"]:
					var advice:="Hearth is your private cabin. Attach Crew quarters C02 to the rear collar or furnish a Living module with a Berth and Galley table. Leave a clear path to both."
					if goal.topic=="watch":advice="Maintain power and breathing air at Hearth and in the crew rooms. Check Crew if the watch resets."
					if w.career.era==4:advice="Attach Research wing W03 or fit a Cultivation rack and Analysis bench in a breathable room. Leave an aisle to Hearth and the crew quarters."
					if w.career.era==5:advice="Connect the Recovery cot to the same Hearth as the other crew rooms. Power two survey masts at least 120 m apart."
					if w.career.era>5:advice="Connect the crew spaces to one Hearth. Keep their air, power and routes through the collars available."
					row("crew/"+str(index),goal.title,goal.note,goal.note+"\n\n"+advice,"Crew rooms","", "DONE" if goal.done else "OPEN",OKAY if goal.done else WARN)
					index+=1
					continue
				var build:="kestrel" if goal.title=="Build a Kestrel" else "hearth" if goal.title=="Commission Hearth" else ""
				var verb:="View shipment" if goal.title=="Deliver programme stock" else "Plan parts" if build!="" else ""
				row("design/"+build if build!="" else "task"+str(index),goal.title,goal.note,goal.note+"\n\n"+Career.FOCUS[w.career.era],verb,"", "DONE" if goal.done else "OPEN",OKAY if goal.done else WARN)
				index+=1
			haul.link(self)
		1:
			_shipment()
			haul.link(self)
		2:
			for i in Career.ERAS.size():
				var names:PackedStringArray=[]
				for card in w.works.cards.values():
					if card.era==i:names.append(card.name)
				var label:="%d designs"%names.size() if names else "Repeat contracts" if i==9 else "Crew and flight qualification"
				row(str(i),Career.ERAS[i],label,Career.FOCUS[i]+"\n\n"+"  ·  ".join(names),"Price era" if i>=w.career.era and i<9 else "","","OPEN" if i<=w.career.era else "LOCKED")
		3:
			for r in w.career.receipts:
				var t:=roundi(r.time)
				row(str(r.era),Career.ERAS[r.era],"%02d:%02d:%02d"%[t/3600,t/60%60,t%60],"Delivered\n"+w.goods(r.delivered),"","","",TEXT,{"delivered":r.delivered})
			for note in w.ops.history:row(note,note,"Field log","Recovered during this expedition.","")

func _shipment()->void:
	var demand:Dictionary=w.career.demand()
	if demand.is_empty():
		row("none","No cargo due","Infrastructure qualification",Career.FOCUS[w.career.era],"")
		return
	var quote:Dictionary=w.career.handover(w)
	var desk:String=w.works.site_name(quote.id) if quote.id else "Hearth or a construction depot"
	if quote.id:desk+="  %03d   ·   %.0f m"%[quote.id,quote.distance]
	if quote.due.is_empty():
		row("done","Shipment complete","Check remaining objectives","All requested goods have been delivered. Check the programme objectives for the other requirements.","Objectives","","SENT",OKAY)
	else:
		var status:="TRAVEL"
		var action:="Pin handover" if quote.id else ""
		var info:String="Bring cargo within 13 m of Hearth or a construction depot.\n\nOutstanding\n"+w.goods(quote.due)
		if quote.near:
			action="Deliver here" if not quote.giving.is_empty() else ""
			info="Ready to hand over\n"+(w.goods(quote.giving) if action!="" else "No requested goods here.")
			if not quote.missing.is_empty():info+="\n\nStill needed\n"+w.goods(quote.missing)
			info+="\n\nUses your pack first, then parked rovers and depots within 22 m of this desk. Partial deliveries count."
			status="READY" if quote.missing.is_empty() else "PARTIAL" if action!="" else "NEEDED"
		elif quote.missing.is_empty():info+="\n\nYour pack holds the complete order."
		row("deliver","Hand over goods",desk,info,action,"",status,OKAY if status=="READY" else WARN,{"quote":quote})
		row("shipment","Plan complete shipment","Combine common ingredients","Trace every remaining delivery together, including common parts and by-products.","Plan parts","","",TEXT,{"quote":quote})
	for key in demand:
		var sent:int=w.career.deliveries.get(key,0)
		var stock:int=quote.available.get(key,0)
		var pack:int=w.pilot.cargo.get(key,0)
		var text:="Carried   %d"%pack
		if quote.near:text+="    /    In nearby storage   %d"%(stock-pack)
		var ready:bool=not quote.missing.has(key)
		var note:="Delivered   %d / %d\nCarried   %d"%[sent,demand[key],pack]
		if quote.near:note+="\nNearby storage   %d"%(stock-pack)
		if sent>=demand[key]:note+="\n\nThis line is complete."
		elif ready:note+="\n\nReady for handover." if quote.near else "\n\nTake these goods to a handover desk."
		else:note+="\n\nShort by %d. Open the planner to trace the inputs."%quote.missing[key]
		row("plan/"+key,w.item(key),text,note,"Plan parts" if sent<demand[key] else "","","%d / %d sent"%[sent,demand[key]],OKAY if ready else TEXT,{"quote":quote})

func _crew()->void:
	var duty=w.career
	var house=duty.housing
	var facility:Dictionary=house.rooms
	var c02:Dictionary=w.works.cards.crew_wing
	var status:="BUILT" if w.works.count("crew_wing")>0 else "AVAILABLE" if w.era()>=c02.era else "ERA 04"
	row("design/crew_wing","Crew quarters C02",house.note(),"Three berths and a galley in a single furnished wing. Snap its end to the rear of Hearth H01 or to a free corridor. Keep air and power on at Hearth. Inez arrives during Water and Air.","Plan parts","",status)
	row("quarters","Furnish your own quarters","Living module  +  Berth  +  Galley table","Extend the path from Hearth’s rear collar. Fit both pieces inside a Living module or Control room. Leave walking space beside each piece and keep the passage clear. The original cabin is reserved for you.","Plan all three")
	var lab:bool=facility.has("greenhouse") and facility.has("lab")
	var state_lab:="READY" if lab else "OPEN" if w.era()>=4 else "ERA 05"
	row("design/workshop","Research wing W03","Sam   /   Prefabricated laboratory","Analysis bench and Cultivation rack included. Extend the line from Hearth or C02. Leave room for both collars. Supply the new volume with air and power.","Plan parts","",state_lab,OKAY if lab else TEXT)
	row("biosystems","Furnish a laboratory","Living module  +  Analysis bench  +  Cultivation rack","Sam works here. Connect the new room to Inez’s quarters and Hearth. Leave an aisle from the collar to each station. To reuse an existing room, plan only the missing pieces below.","Plan all three","",state_lab,OKAY if lab else TEXT)
	row("infirmary","Furnish a recovery room","Living module  +  Recovery cot","Noor needs a reachable Recovery cot and two powered survey masts. This plan covers the room and cot. Price a mast below. If you already have space indoors, plan the cot alone.","Plan both","","READY" if facility.has("clinic") else "OPEN" if w.era()>=5 else "ERA 06",OKAY if facility.has("clinic") else TEXT)
	for key in ["bunk","mess","greenhouse","lab","clinic"]:
		var ready:bool=key in facility
		var job:String={"bunk":"Inez   /   Engineering","mess":"Inez   /   Engineering","greenhouse":"Sam   /   Biosystems","lab":"Sam   /   Biosystems","clinic":"Noor   /   Flight"}[key]
		var action:String={"bunk":"Include a separate berth for the first specialist. Crew quarters C02 has one for each arrival.","mess":"Add a Galley table or use the built-in one in C02.","greenhouse":"Install a greenhouse or connect Research wing W03. Maintain light and atmosphere.","lab":"Install an analysis bench or connect Research wing W03. Sam joins after Inez in Connected Settlements.","clinic":"Add a clinic and power two survey masts. Noor joins in Beneath the Surface."}[key]
		var state:String=w.works.site_name(facility[key]) if ready else house.blocked.get(key,"Not fitted")
		row("design/"+key,w.works.cards[key].name,job,state+"\n\n"+action,"Plan parts","","READY" if ready else state,OKAY if ready else WARN)
	var live:bool=duty.powered_sites>=2
	row("design/mast","Survey masts","Noor   /   Flight","Supply two survey masts at least 120 m apart on the map with continuous power. Both can be on the same grid.","Plan parts","","%d / 2"%duty.powered_sites,OKAY if live else WARN)

func _research()->void:
	heading("Research","Settlement science",["Technology","Methods","Finds","Records","Surveys"])
	if tab==0:
		var local:Dictionary=w.works.available(w.actor.position)
		for k in Career.TECH:
			var t:Array=Career.TECH[k]
			var terms:Dictionary=w.career.research_terms(w,k,local)
			var fitted:bool=w.career.has(k)
			var station:String=w.works.cards[t[2]].name
			var missing:Dictionary=terms.missing
			var state:="ERA %02d"%(t[0]+1) if not terms.available else "NEED PARTS" if not missing.is_empty() else "STATION" if not terms.here else "READY"
			var info:String=t[4]
			if fitted:
				info+="\n\nInstalled in this settlement."
			else:
				info+="\n\n"+("Available from "+Career.ERAS[t[0]]+"\n" if not terms.available else "")
				if w.sandbox:info+="Sandbox installation"
				elif terms.here:info+=station+" in range"
				elif t[2]=="workbench":info+="Install inside Hearth or the Research wing."
				else:info+="Install in a powered, breathable room with a "+station+"."
				info+="\n\nRequired    "+w.goods(t[3])
				info+="\n\nMissing here    "+w.goods(missing) if not missing.is_empty() else "\n\nLocal stock complete"
			row("tech/"+k,t[1],Career.ERAS[t[0]]+"  /  "+station,info,"" if fitted else "Install" if terms.ready else "Plan parts","Plan parts" if terms.ready else "","FITTED" if fitted else state,OKAY if fitted or terms.ready else TEXT,
				{"terms":terms,"fitted":fitted,"stock":local})
	elif tab==1:science.methods(self)
	elif tab==2:science.finds(self)
	elif tab==3:science.records(self)
	elif tab==4:science.surveys(self)

func invoke(id:String,aux:bool)->void:
	match page:
		"desk":
			if id=="pinned":
				if aux:
					w.pilot.checklist={}
					tip("Tracking stopped")
				else:child("plan",w.pilot.checklist.duplicate(true))
			elif id=="atlas":
				close()
				w.map.open()
			else:child(id,{"id":0})
		"haul":haul.invoke(self,id,aux)
		"packing":Packing.invoke(self,id,aux)
		"orders":
			if id=="haul":haul.open(self)
			elif id=="orbital":child("port")
			elif id=="surface":change_tab(1)
			elif id=="industry":
				var plant:Dictionary=w.career.industrial
				if plant.is_empty():
					child("plan",{"design":"cold","n":1})
					return
				child("grid")
				for i in rows.size():
					if w.net.machines.get(int(rows[i].id),{}).get("bus")==plant.grid:
						choose(i)
						_reveal()
						break
			elif tab==2 and id.is_valid_int() and int(id)>=w.career.era and int(id)<9:haul.open(self,"",int(id))
			elif id.begins_with("crew/"):
				change_tab(4-tab)
				var target:="design/crew_wing"
				if w.career.era==4:target="design/workshop"
				elif w.career.era==5:target="infirmary" if not w.career.rooms.has("clinic") else "design/mast"
				for i in rows.size():
					if rows[i].id==target:
						choose(i)
						_reveal()
						break
			elif id in w.works.SUITES:child("plan",{"quarters":true,"suite":id,"n":1})
			elif id.begins_with("task"):change_tab(1)
			elif id.begins_with("design/"):child("plan",{"design":id.substr(7),"n":1})
			elif id=="shipment":child("plan",{"shipment":w.career.era,"n":1})
			elif id=="done":change_tab(-1)
			elif id=="deliver":
				var desk:Dictionary=w.career.handover(w)
				if desk.near:
					var before:int=w.career.era
					var result:String=w.career.deliver(w,desk.id)
					if before!=w.career.era:change_tab(-1)
					tip(result)
				elif desk.id:
					w.pilot.pin={"pos":desk.site.pos,"name":w.works.site_name(desk.id),"site":desk.id}
					tip("Pinned   /   "+w.pilot.pin.name)
			elif id.begins_with("plan/"):
				var k:=id.substr(5)
				if w.career.outstanding().has(k):child("plan",{"item":k,"n":w.career.outstanding()[k]})
		"research":
			if id.begins_with("tech/"):
				var key:=id.substr(5)
				var terms:Dictionary=w.career.research_terms(w,key,w.works.available(w.actor.position))
				if not w.career.has(key) and (aux or not terms.ready):
					child("plan",{"tech":key,"n":1})
				else:tip(w.career.research(w,key))
			elif id.begins_with("method/"):science.select_method(self,id.substr(7),aux)
			elif tab==2:science.select_find(self,id)
			elif tab>=3:science.select_record(self,id)
		"shift":
			if id=="alerts":
				w.reset_warnings()
				tip("Repeat alerts restored")
				return
			close()
			if id=="ready":w.advance(1800,true)
			elif id=="sunrise":
				var f:Dictionary=w.daylight.forecast(w,w.daylight.nearby(w))
				if not f.is_empty() and f.stable>0.:w.advance(ceili(f.stable)+1)
			else:w.advance(int(id)*60)
		"port":w.port.invoke(self,id,aux)
		"dispatch":w.freight.transit.invoke(self,id,aux)
		"build","links","tools","selection","earth","blueprints","template","hotbar","filter","first_recipe":projects.invoke(self,id,aux)
		"inventory","transfer","drain","craft","equipment","vehicle":stores.invoke(self,id,aux)
		"locator","sources","inputs","trace":Locator.invoke(self,id,aux)
		_:maker.invoke(self,id,aux)

func has_amount()->bool:
	if page=="configure":return tab==1
	if page=="transfer" and current().get("id","") in ["supply","supply_next","make_room","collect"]:return false
	if page=="packing":return current().get("id","").get_slice("/",0) in ["design","item"]
	if page=="plan" and (context.has("shipment") or context.has("tech") or context.has("packing") or context.has("refit")):return false
	return (page=="craft" and tab!=2) or page in ["transfer","plan","intake"] or (page=="inventory" and tab==0)

func page_button(direction:int)->void:
	if page=="build" and inputs.pad:rotate_model(direction)
	else:super.page_button(direction)

func adjust(by:int)->void:
	if has_amount():
		var limit:=100 if page in ["craft","plan"] else 9999
		if page=="packing" and current().id.begins_with("design/"):limit=100
		if page=="intake":limit=w.net.machines[subject()].capacity
		var before:=quantity()
		if before>limit:before=limit if by<0 else 0
		context.n=clampi(before+by,1,limit)
		if context.has("quarters"):
			for key in w.works.suite_order(context).parts:
				if context.has(key):context[key]=mini(context[key],context.n)
		message=""
		rebuild()
	elif page=="tools":projects.adjust(self,by)
	elif page=="dispatch" and w.freight.transit.has_method("adjust"):w.freight.transit.adjust(self,by)
	else:change_tab(by)

func extra_input(e:InputEvent)->bool:
	if page in ["configure","dispatch"] and e.is_pressed() and not e.is_echo():
		if (e is InputEventKey and e.keycode==KEY_P) or (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_RIGHT_STICK):
			return Links.go(self)
	if (page in ["build","blueprints"] or projection_plan()) and e.is_pressed() and ((e is InputEventKey and e.keycode==KEY_P) or (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_RIGHT_STICK)):
		design_plan()
		return true
	if page=="build" and e is InputEventKey and e.pressed and e.keycode in [KEY_Z,KEY_R]:
		rotate_model(1 if e.keycode==KEY_R else -1)
		return true
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_TAB and page=="desk":
			close()
			return true
		if page=="build" and e.keycode>=KEY_0 and e.keycode<=KEY_9 and not current().is_empty():
			set_slot(int(e.keycode)-KEY_0)
			return true
	if e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_BACK:
		close()
		return true
	if page in ["inventory","build"] and close_shortcut(e,page,[KEY_Y] if page=="build" else []):
		close()
		return true
	return false
