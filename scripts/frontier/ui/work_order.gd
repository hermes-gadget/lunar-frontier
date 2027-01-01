extends RefCounted
## Tab is a live job sheet. The Field kit remains accessible from its tool rail.
const Plate:=preload("res://scripts/frontier/ui/mission_plate.gd")
const Job:=preload("res://scripts/frontier/sim/field_job.gd")
const FirstLine:=preload("res://scripts/frontier/sim/first_line.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Mark:=preload("res://scripts/frontier/ui/marks.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const PLATES:={
	"oxy_station":preload("res://assets/plates/oxy_station.png"),
	"hearth":preload("res://assets/plates/hearth.png"),
	"digger":preload("res://assets/plates/digger.png"),
	"press":preload("res://assets/plates/press.png"),
	"depot":preload("res://assets/plates/depot.png"),
	"solar":preload("res://assets/plates/solar.png"),
	"battery":preload("res://assets/plates/battery.png")
}
const TOOLS:={"craft":"Craft","build":"Build","inventory":"Pack","atlas":"Map","orders":"Programme","instruments":"Tools"}
const BUTTONS:={"craft":"craft","build":"build","inventory":"inventory","atlas":"atlas","orders":"orders","instruments":"tools"}
const DESK:=Color("172429")
const PAPER:=Color("edece3")
const INK:=Color("17252a")
const STEEL:=Color("4c6063")
const SIGNAL:=Color("ff8843")
const COPPER:=Color("bd8358")
const RULE:=Color("c7cdc4")
const GREEN:=Color("206453")
const MINT:=Color("89dfc9")
const PRESSURE_KIT:=["liner","regulator","cartridge"]

static func active(b)->bool:
	return b.page=="desk" and not b.context.get("directory",false)

static func _item(b,item:String,count:int,have:int)->void:
	var w:Node=b.w
	var enough:=have>=count
	var note:="Pressure kit replacement"
	if item not in PRESSURE_KIT:
		var ingredients:PackedStringArray=[]
		var recipe:Dictionary=w.net.recipes[Job.recipe(w,item)]
		for key in recipe.inputs:ingredients.append(w.item(key))
		note=" + ".join(ingredients)
	b.row("part/"+item,w.item(item),note,"","Inspect" if enough else "Recipe","","%d / %d"%[have,count],b.OKAY if enough else b.WARN,{"part":item,"done":enough})

static func _line_state(w:Node,key:String,path:Dictionary)->Dictionary:
	# If two factories share a district, describe the press circuit on
	# the drawing even when an unrelated machine is running elsewhere.
	var preferred:int=path.get(key,0)
	var machines:int=0
	var running:int=0
	var status:=""
	var target:int=0
	for m in w.net.machines.values():
		if m.kind!=key or (key=="digger" and m.recipe!="ore"):continue
		machines+=1
		if key=="press" and m.recipe!="press":continue
		if preferred and m.id!=preferred:continue
		if key=="solar" and path.get("press",0):
			var bus:int=w.net.machines[path.press].bus
			if bus and m.bus==bus and preferred==0:
				target=0
				running=0
				preferred=m.id
		if target==0:target=m.id;status=m.status
		if FirstLine.active(m):
			running+=1
			target=m.id
			status=m.status
	if machines and not target:status="Select structural frame"
	if machines>1 and target:status="%03d   /   %s"%[target,status]
	return {"count":machines,"running":running,"status":status,"id":target}

# Keep the optional second array available without implying the first failed.
# Only count output from collectors on the current Hearth circuit.
static func _array_report(w:Node,grid:Dictionary)->Dictionary:
	var advice:="Choose Power leads to connect the array, station and reserve bank to Hearth. Add array builds another collector."
	var isolated:={"note":"Unlinked   ·   Connect to Hearth","advice":advice}
	if not grid.id:
		for line:Dictionary in w.net.links.values():
			if line.kind=="power":return {"note":"Reading grid","advice":advice}
		return isolated
	var sources:Array=w.net.grid.networks[grid.id].sources
	var connected:=0
	var generation:=0.
	for id:int in sources:
		var panel:Dictionary=w.net.machines[id]
		if panel.kind!="solar":continue
		connected+=1
		generation+=panel.generation
	if not connected:return isolated
	var state:="Grid %03d"%grid.id
	if grid.reason=="Ridge shadow" and generation<=0.:
		state="Ridge shadow"
		advice="Check Forecast for returning sunlight. A second collector on high ground may stay lit longer."
	else:
		advice="This reading includes the Sundial arrays on Hearth’s grid. Add another for extra output or a different horizon."
	return {"note":"%.2f kW   ·   %s"%[generation,state],"advice":advice}

static func _first_project(b)->void:
	var w:Node=b.w
	var selected:=Job.project(w)
	var home:int=w.works.nearest("hearth",w.actor.position)
	var station:int=w.works.nearest("oxy_station",w.actor.position)
	var path:Dictionary=b.LifePanel.feed(w,home) if home else {}
	if path:station=path.station
	for kind in Job.PROJECTS:
		var note:="Suggested   ·   Refill on ice" if kind=="oxy_station" else "Shelter and respawn"
		if w.works.count(kind):note="Installed"
		b.row("project/"+kind,Job.PROJECT_NAMES[kind],note,"","Select","","",b.TEXT,{"project":kind})
	if Job.preparing(w):
		var bill:=Job.project_bill(w)
		var stock:=Job.stock(w)
		var order:Array=Job.SHELL if selected=="hearth" else ["frame","filter","oxy_housing"]
		for k in order:
			if k in PRESSURE_KIT and stock.get(k,0)>=bill[k]:continue
			_item(b,k,bill[k],stock.get(k,0))
		if Job.ready(w):
			b.row("install",Job.PROJECT_NAMES[selected],"Kit complete","","Place","","",b.OKAY,{"machine":selected})
		if selected=="hearth":
			b.row("mark","Landing site","Optional site mark" if w.home_site.is_empty() else "Site marked","","Free preview" if w.home_site.is_empty() else "Move site")
		else:
			b.row("frost","Shallow ice","Choose a site for the ice probe","","Scan ice")
		b.row("materials","Materials","All missing parts and minerals","","Bill")
		return
	if not home or not station:
		var other:="hearth" if not home else "oxy_station"
		b.row("next/"+other,Job.PROJECT_NAMES[other],"Shelter and a respawn point" if not home else "Water and suit oxygen","","Parts","","",b.TEXT,{"machine":other})
	if station and (selected=="oxy_station" or not home):
		var online:bool=b.LifePanel.valve_available(w,station)
		var message:String="Use the station valve to connect" if online else w.survival.valve_approach(station)
		b.row("valve","Refill your suit" if online else "Oxygen station",message,"","Mark valve" if online else "Mark station","","",b.TEXT,{"site":station,"online":online})
	var pending:bool=home!=0 and w.hab.seal_stage(home)<4
	if home:
		var cabin:bool=not pending and w.hab.zone_at(w.actor.position)==home
		var lock:bool=not pending and not cabin and w.hab.chamber_at(w.actor.position)==home
		var approach:="Fit the pressure kit" if pending else "Cycle the lock to enter"
		if cabin:approach="Inside the cabin"
		elif lock:approach="In the airlock"
		b.row("ramp",w.districts.name(home),approach,"","Mark ramp","","",b.TEXT,{"site":home,"pending":pending,"cabin":cabin,"lock":lock})
		if pending and selected=="hearth":b.row("seal_guide","First air","Liner, regulator and pressure test","","Guide")
	if not (home and station):return
	var step:Dictionary=w.survival.home_step(home)
	var test:String=["Waiting for service","Testing generation","Testing battery","Respawn available"][step.stage]
	var progress:="Passed" if step.proven else "Pending"
	if pending:
		test="Respawn test"
		progress="After seal"
	elif step.stage==1:
		progress="%d / 60 s"%step.test_seconds
	elif step.stage==2:
		if step.bank_paused:test="Bank test paused"
		progress="Bank %d / 60 s"%step.test_seconds
	var grid:Dictionary=b.LifePanel.circuit(w,home)
	var proof:String=step.note if step.proven else b.LifePanel.proof_note(step,grid)
	var fix:Dictionary=b.LifePanel.remedy(w,home,step,grid,path)
	if fix.key=="line" and not w.ops.within_reach(fix.site):fix.short="Mark %03d"%fix.site
	b.row("proof",test,proof,fix.advice,fix.short,"",progress,b.OKAY if step.proven else b.WARN,{"site":home,"done":step.proven,"pending":pending,"fix":fix,"path":path})
	if step.proven:return
	for key in ["solar","battery"]:
		var installed:int=w.works.count(key)
		if not installed:
			var note:="4.6 kW peak" if key=="solar" else "Store power for the shade test"
			b.row("line/"+key,w.works.cards[key].name,note,"","Build","","",b.TEXT,{"machine":key})
		elif key=="solar":
			var array:=_array_report(w,grid)
			b.row("line/solar",w.works.cards[key].name,array.note,array.advice,"Add array","","%d built"%installed,b.TEXT,{"machine":key})
	var estimate:Dictionary=w.works.service_cost(home,station)
	var hose:Dictionary=w.net.links.get(path.get("hose",0),{})
	if hose:
		var state:String=b.LifePanel.hose_state(w,hose)
		var advice:="Station %03d to Hearth %03d. %s."%[station,home,state]
		if not hose.enabled:advice+=" Enable the line at the terminal."
		elif hose.get("water_share",-1)==0:advice+=" Open the valve at the station."
		elif hose.head<0.:advice+=" Keep the rise under 12 m."
		else:advice+=" Powered ice melts every 30 s."
		if fix.key=="station":advice=fix.advice
		b.row("hose","Water hose",state,advice,fix.short if fix.key=="station" else "Inspect","","Linked" if hose.enabled else "Off",b.TEXT,{"quote":estimate.cable,"site":station,"hose":hose.id,"done":hose.enabled,"path":path,"fix":fix})
	else:
		b.row("hose","Water hose","Station to Hearth   ·   1 harness / 24 m","","Connect","","",b.TEXT,{"quote":estimate.cable})
	# Check the actual circuit. The closest array in the cost estimate
	# might be a new, unconnected one at a different site.
	var linked:bool=grid.source and grid.bank and grid.id==w.net.machines.get(station,{}).get("bus",0)
	if linked:
		b.row("power","Power leads",grid.label,grid.note,"Forecast","","Linked",b.TEXT,{"quote":0,"site":home,"grid":grid.id,"done":true,"path":path})
	elif fix.key=="station" and grid.source:
		b.row("power","Power leads",fix.verb,fix.advice,fix.short,"","",b.WARN,{"quote":estimate.wire,"path":path,"fix":fix})
	else:
		b.row("power","Power leads","Join both buildings, array and bank","","Connect","","",b.TEXT,{"quote":estimate.wire,"path":path})
	for part in ["cable","wire"]:
		var have:int=w.pilot.cargo.get(part,0)
		var need:int=0 if linked and part=="wire" else estimate[part]
		var display:="%d / ~%d"%[have,need] if need>0 else "%d held"%have
		b.row("part/"+part,w.item(part),"Check the projection for final cost","","Recipe","",display,b.OKAY if need>0 and have>=need else b.TEXT,{"part":part,"quote":need})

# Quote the actual handover desk. A depot can receive twelve frames
# while the order still has zero shipments, and both counts are useful.
static func foundations_stock(w:Node)->Dictionary:
	var q:Dictionary=w.career.handover(w)
	var due:int=q.due.get("tiles",0)
	var local:int=mini(due,q.available.get("tiles",0))
	var ready:bool=q.near and not q.due.is_empty() and q.missing.is_empty()
	var status:="Ready" if ready else "Partial" if not q.giving.is_empty() else ""
	var stock:="Shipped" if due==0 else "%d / %d %s"%[local,due,"here" if q.near else "held"]
	return {"tiles":stock,"done":local==due,"ready":ready,"status":status,"verb":"Mark" if q.id and not q.near else "Review","desk":Plate.desk_label(w,q),"advice":Plate.shipment_advice(w,q),"ramp":Plate.climbing(w,q,w.actor.position)}

static func populate(b)->void:
	var w:Node=b.w
	b.heading("Orders",w.career.name_for(),[],false)
	b.capacity=20
	if Job.opening(w):_first_project(b)
	elif not w.sandbox and w.career.era==1:
		var path:=FirstLine.trace(w.net)
		var fault:=FirstLine.outage(w.net,path)
		# Refresh the diagram and the actionable rows together. A power
		# dispatch can change the first outage between ledger refreshes.
		var reading:={"path":path,"outage":fault,"lamps":{}}
		if fault:
			var caption:String="Shift clock" if fault.panel else fault.name+"   /   No power"
			b.row("supply",caption,fault.label,"","Forecast" if fault.panel else "Wire" if fault.cable else "Inspect","","",b.WARN,reading)
		else:b.row("iron","Iron seam","Survey an industrial deposit","","Scan","","",b.TEXT,reading)
		for key in Job.LINE:
			var state:=_line_state(w,key,path)
			var live:=FirstLine.active(w.net.machines.get(path.get(key,0),{}))
			reading.lamps[key]=GREEN if live else COPPER if state.count else Color("a5aba6")
			var names:={"digger":"1 iron / 4 s","press":"1 frame / 8 s","depot":"Receive frames by belt","solar":"4.6 kW peak"}
			b.row("line/"+key,w.works.cards[key].name,names[key] if not state.count else state.status,"","Build","","",b.OKAY,{"machine":key,"state":state})
		var routes:=FirstLine.material_routes(path)
		var feed:bool=path.get("digger",0)!=0
		var output:bool=path.get("depot",0)!=0
		b.row("links",routes.name,routes.note,"",routes.verb,"","",b.TEXT,{"routed":feed or output,"missing_leg":feed!=output})
		var stock:=foundations_stock(w)
		b.row("basalt","Sintered tiles","Suit uses basalt. Press takes basalt or iron.","","Suit recipe","",stock.tiles,b.TEXT,{"done":stock.done})
		b.row("handover","Foundations shipment",stock.desk,stock.advice,stock.verb,"",stock.status,b.TEXT,{"done":stock.ready,"ramp":stock.ramp})
		if not fault or not fault.panel:
			b.row("shift","Shift clock","View sunlight and advance time","","Forecast")
	else:
		if not w.sandbox:
			var note:String=w.career.advice(w)
			var topic:String=w.career.current_topic
			if topic=="shipment":
				note="%d / %d shipped   ·   Hearth or depot"%[w.net.total(w.career.deliveries),w.net.total(w.career.demand())]
			var details:={"topic":topic}
			var target:Dictionary={}
			if topic=="shipment" or w.career.era==9:
				target=w.career.handover_target(w)
				details.desk_advice=Plate.shipment_advice(w,target)
			if topic=="kestrel":details.brief=Plate.compact_bill(w,w.works.cards.kestrel.cost)
			if topic in ["mine/ice","mine/nickel","mine/zircon"]:details.deposit=topic.get_slice("/",1)
			b.row("current",w.career.objective(w),note,"","Mining kits" if details.has("deposit") else "Details","","",b.TEXT,details)
			if w.port.needs_watch_after_flight():
				b.row("flight_receipt","Flight 03 delivered","No further launch required","","Crew watch")
			elif w.career.era==7 and w.get("orbit") and w.orbit.get("voyage"):
				b.row("gateway","Orbital programme","Cairn   ·   Station commissioning","","Review")
			elif w.career.era==8 and w.get("orbit") and w.orbit.get("voyage"):
				var v=w.orbit.voyage
				var status:="%d / 5 sections   ·   %d / 3 tankers"%[v.sections,v.fills()]
				b.row("voyage","Mars programme",status,"","Shipyard")
			elif w.career.era in [7,8]:
				var flight:Dictionary=w.port.flight_status()
				b.row("flight","Flight %02d   /   %s"%[flight.number,flight.title],"Ready to review" if flight.ready else flight.hold,"","Checklist","","",b.OKAY if flight.ready else b.WARN,{"pad":flight.pad})
			elif not w.career.outstanding().is_empty():
				var due:Dictionary=w.career.outstanding()
				b.row("plan_due","Parts plan",w.goods(due),"","Trace","","",b.TEXT,{"brief":Plate.compact_bill(w,due)})
				if target.is_empty():target=w.career.handover_target(w)
				var verb:="Mark" if target.id and not target.near else "Review"
				b.row("handover","Shipment",Plate.desk_label(w,target),"",verb,"","",b.TEXT,{"desk_advice":Plate.shipment_advice(w,target)})
		for key in ["grid","dispatch","research","expedition","orbit","port"]:
			if key=="port" and not w.sandbox and w.career.era in [7,8]:
				if not (w.get("orbit") and w.orbit.get("voyage")):continue
			if w.era()>=int({"grid":1,"dispatch":2,"research":2,"expedition":2,"orbit":6,"port":6}[key]):
				b.row(key,b.DESK[key][0],b.DESK[key][1],"","Open")
		if w.legacy.unlocked():b.row("legacy",b.DESK.legacy[0],b.DESK.legacy[1],"","Open")
		b.row("journal","Journal","Radio, logs and leads","","Read")
	if not w.pilot.packing.is_empty():
		b.row("packing","Packing list","Prepare an expedition","","Open")
	if not w.pilot.checklist.is_empty():b.row("pinned",w.works.target_name(w.pilot.checklist),"Tracked parts","","View","Unpin")
	for key in TOOLS:b.row(key,TOOLS[key],"","","Open")

static func focus_job(b)->void:
	var w:Node=b.w
	var want:=""
	if Job.preparing(w):
		var part:=Job.next_part(w)
		if part=="":part=_batch_part(w)
		want="install" if Job.ready(w) else "part/"+part
	elif Job.opening(w):
		if not w.works.count("hearth"):want="valve"
		elif not w.career.counts.get("cabin_entered",0) or w.hab.seal_stage(w.works.nearest("hearth",w.actor.position))<4:want="ramp"
		elif not w.works.count("oxy_station"):want="next/oxy_station"
		elif not Job.has_hose(w):want="hose"
		elif not w.works.count("solar"):want="line/solar"
		elif not w.works.count("battery"):want="line/battery"
		else:want="proof"
	elif not w.sandbox and w.career.era==1:
		if w.job_design in Job.LINE:want="line/"+w.job_design
		elif w.career.counts.get("stored",0)>0 and b.rows.any(func(e):return e.id=="handover" and e.details.get("done",false)):want="handover"
		elif not b.rows.is_empty() and b.rows[0].id=="supply":want="supply"
		elif w.career.outstanding().is_empty():want="orders"
		elif w.career.counts.get("stored",0)>0:
			want="handover" if b.rows.any(func(e):return e.id=="basalt" and e.details.get("done",false)) else "basalt"
		elif b.rows.any(func(e):return e.id=="links" and e.details.get("routed",false)):
			want="links"
	elif not w.sandbox:want="current"
	for i in b.rows.size():
		if b.rows[i].id==want:b.choose(i);break

static func inspect_design(b,key:String)->void:
	if b.w.job_design!=key:
		b.w.job_part=""
		b.w.resume_recipe=""
		b.w._recipe_path.clear()
	b.w.job_design=key if key not in Job.PROJECTS else ""
	b.child("build",{"design":key})
	b.query=""
	b.tab=0
	b.rebuild(false)
	for i in b.rows.size():
		if b.rows[i].id==key:
			b.choose(i)
			b._reveal()
			return

static func invoke(b,id:String)->bool:
	var w:Node=b.w
	if id.begins_with("project/") or id.begins_with("next/"):
		var kind:=id.get_slice("/",1)
		if not Job.opening(w) or kind not in Job.PROJECTS:return true
		w.survival.select_project(kind)
		b.rebuild(false)
		focus_job(b)
	elif id=="materials":
		b.child("plan",{"design":Job.project(w),"n":1,"portable":true})
	elif id=="frost":
		b.close()
		w.pilot.preferred="frost"
		w.wheel.seam=false
		w.focus={}
		w.scan()
	elif id in ["hose","power"]:
		var detail:Dictionary=b.current().details
		if detail.get("fix",{}).get("key","")=="station":
			if b.LifePanel.feed(w,detail.path.home)!=detail.path:
				b.tip("Hose changed   ·   Check the connection")
			else:b.LifePanel.follow(b,detail.fix,detail.path,true)
			return true
		if detail.has("grid"):
			b.LifePanel.forecast(b,detail.site,detail.grid)
			return true
		if detail.has("hose"):
			var line:Dictionary=w.net.links.get(detail.hose,{})
			if line.get("a",0)!=detail.site:
				b.tip("Hose changed   ·   Check the connection")
				return true
			b.child("life",{"id":detail.site})
			var target:String="valve/"+str(line.id) if line.get("water_share",-1)==0 else "water"
			for i in b.rows.size():
				if b.rows[i].id==target:b.choose(i);break
			return true
		b.close()
		w.work.select("link","pipe" if id=="hose" else "power")
	elif id=="valve":
		var site:int=b.current().details.site
		var online:bool=b.LifePanel.valve_available(w,site)
		if site not in w.works.sites or online!=b.current().details.online:
			b.rebuild()
			b.tip("Valve changed   ·   Review the station")
			return true
		var pin:Dictionary=w.works.site_pin(site)
		if online:
			var point:Vector3=w.net_view.valve_at(site)
			if not point.is_finite():
				b.tip("No valve position   ·   Check the station")
				return true
			pin.pos=point
			pin.name="Oxygen station   ·   Valve"
		w.pilot.pin=pin
		b.close()
	elif id=="proof":
		var detail:Dictionary=b.current().details
		if detail.site not in w.works.sites:return true
		if detail.fix.key=="":b.child("life",{"id":detail.site})
		elif b.LifePanel.feed(w,detail.site)!=detail.path:b.tip("Hose changed   ·   Check the connection")
		else:b.LifePanel.follow(b,detail.fix,detail.path,true)
	elif id=="links" and b.current().details.get("missing_leg",false):
		b.child("links")
		for i in b.rows.size():
			if b.rows[i].id=="belt":
				b.choose(i)
				b._reveal()
				break
	elif id=="supply":
		var hint:Dictionary=b.current().details.get("outage",{})
		if not hint or hint!=FirstLine.outage(w.net):
			b.rebuild()
			b.tip("The power reading changed")
		elif hint.panel:
			b.child("shift",{"array":hint.panel})
			for i in b.rows.size():
				if b.rows[i].id=="sunrise":b.choose(i);break
		elif hint.cable:
			b.close()
			w.work.select("link","power")
			var point:Vector3=w.net.port(hint.id,"power",true)
			if point.distance_to(w.camera.position)<26.:w.work.start=hint.id
		else:b.child("loads",{"id":hint.id})
	elif id.begins_with("part/"):
		var item:=id.trim_prefix("part/")
		w.job_part=item
		w.resume_recipe=""
		w.open_recipe(Job.recipe(w,item),true)
	elif id.begins_with("line/"):inspect_design(b,id.trim_prefix("line/"))
	elif id=="mark":
		b.close()
		w.work.select("place","hearth")
		w.marking_home=true
	elif id=="install":
		if not Job.ready(w) or b.current().details.get("machine","")!=Job.project(w):
			b.tip("Parts changed. Review the project.")
			return true
		b.close()
		w.work.select("place",Job.project(w))
		if Job.project(w)=="hearth" and not w.home_site.is_empty() and w.actor.position.distance_to(w.home_site.pos)<=26.:
			w.work.fixed=w.home_site.pos
			w.work.yaw=w.home_site.yaw
			w.work.locked=true
	elif id=="ramp":
		var site:int=b.current().details.site
		w.pilot.pin={"id":site,"name":"Hearth · airlock","pos":w.works.site_pin(site).pos}
		b.close()
	elif id=="seal_guide":b.Manual.article(b,"seal")
	elif id=="iron":
		b.close()
		w.pilot.preferred="ore"
		w.wheel.seam=true
		w.focus={}
		w.scan()
	elif id=="basalt":
		w.job_design=""
		w.job_part="tiles"
		w.resume_recipe=""
		w.open_recipe("field_tiles",true)
	elif id=="current":
		var details:Dictionary=b.current().details
		if details.has("deposit"):b.child("seam",{"item":details.deposit})
		else:b.child("orders")
	elif id=="flight_receipt":
		b.child("orders")
		b.Objectives.focus_watch(b)
	elif id=="plan_due":b.child("plan",{"shipment":w.career.era,"n":1})
	elif id=="gateway":b.child("orbit",{"mode":"programme","id":w.port._pad(w.orbit.origin)})
	elif id=="voyage":b.child("orbit",{"mode":"voyage","id":w.port._pad()})
	elif id=="flight":w.port.open_checklist(b,b.current().details.pad)
	elif id=="orbit":b.child("orbit")
	elif id=="expedition":b.child("expedition")
	elif id=="legacy":b.child("legacy")
	elif id=="journal":
		b.close()
		w.map.open_journal()
	elif id=="handover":b.review_delivery()
	elif id=="instruments":b.child("desk",{"directory":true})
	elif id=="build" and Job.preparing(w):inspect_design(b,Job.project(w))
	elif id=="craft":w.open_recipe("",true)
	else:return false
	return true

static func step(b,dx:int)->void:
	var start:int=b.rows.size()-TOOLS.size()
	var i:int=b.selected
	if Job.opening(b.w) and ((i==0 and dx>0) or (i==1 and dx<0)):
		b.choose(i+dx)
		return
	if i<start:
		b.context.job_index=i
		b.choose(start if dx>0 else b.rows.size()-1)
	else:
		var to:=i+dx
		b.choose(clampi(b.context.get("job_index",0),0,maxi(0,start-1)) if to<start or to>=b.rows.size() else to)

static func button(b,r:Rect2,id:String,label:String,selected:=false,light:=false)->void:
	var hot:bool=b.hovered==id
	var ink:=INK if selected or light else PAPER
	b.draw_rect(r,SIGNAL if selected else Color("d7e1db") if light else Color("304349"))
	if hot:b.draw_rect(r.grow(-2.),INK if light or selected else PAPER,false,3.)
	b.copy(r.get_center(),label,24,ink,b.strong,.5)
	b.area(r,id)

static func machine(b,key:String,r:Rect2)->void:
	var texture:Texture2D=PLATES.get(key)
	var s:=texture.get_size()
	s*=minf(r.size.x/s.x,r.size.y/s.y)
	b.draw_texture_rect(texture,Rect2(r.get_center()-s*.5,s),false)

static func _batch_part(w:Node)->String:
	if w.ops.forge.is_empty():return ""
	return w.net.recipes[w.ops.forge.key].outputs.keys()[0]

# Recipe quantities describe one run. The bill uses finished stock only.
static func part_brief(w:Node,part:String)->Array:
	var key:=Job.recipe(w,part)
	var bill:=Job.project_bill(w)
	if key=="" or not bill.has(part):return []
	var recipe:Dictionary=w.net.recipes[key]
	var stock:=Job.stock(w)
	var due:int=bill[part]-stock.get(part,0)
	var missing:=Job.Supply.shortfall(recipe.inputs,w.pilot.cargo)
	var step:="Open Recipe to choose a missing ingredient."
	if due<=0:step="This part is ready for "+Job.PROJECT_NAMES[Job.project(w)]+"."
	elif due<=Job.pending(w,part):step="The suit is finishing this part."
	elif missing.is_empty():
		step="Materials in pack. Open Recipe to craft." if w.ops.forge.is_empty() else "Materials in pack for the next run."
	elif part=="frame" and stock.get(part,0)==0 and Job.pending(w,part)==0:
		step="Open Recipe to find iron breccia or scan for it."
	elif missing.size()==1:
		step="Next run needs %s. Open Recipe."%w.goods(missing)
	var inputs:="%s → %d per run"%[w.goods(recipe.inputs),recipe.outputs[part]]
	return [w.item(part),inputs+"\n"+step]

static func _part_stock(w:Node,part:String,stock:Dictionary)->String:
	var carried:int=w.pilot.cargo.get(part,0)
	var nearby:int=stock.get(part,0)-carried
	var pending:=Job.pending(w,part)
	var text:="%d carried"%carried
	if nearby>0:text+="  ·  %d %s"%[nearby,"nearby" if w.home_site.is_empty() or Job.project(w)!="hearth" else "at site"]
	if pending:text+="  ·  %d coming"%pending
	return text

static func _intro(b,r:Rect2)->void:
	var w:Node=b.w
	var x:=r.position.x+32.
	var y:=r.position.y+38.
	var usable:=r.size.x-64.
	var selected:Dictionary=b.current()
	var key:String=selected.get("id","")
	var design:String=selected.get("details",{}).get("project",Job.project(w))
	if key in ["ramp","seal_guide","proof"]:design="hearth"
	elif key=="valve":design="oxy_station"
	var preview:String=selected.get("details",{}).get("machine",design)
	var station:=design=="oxy_station"
	var placed:bool=w.works.count(design)>0
	var bill:=Job.project_bill(w,design)
	var stock:=Job.stock(w)
	var ready:=not placed and design==Job.project(w) and Job.ready(w)
	var stage:="LIFE SUPPORT" if placed else ("PLACE ON ICE" if station else "PLACE SHELTER") if ready else "ASSEMBLE KIT"
	var header:="OXYGEN STATION" if station else "HEARTH H01"
	if key=="valve":header="STATION %03d"%selected.details.site
	elif key in ["ramp","proof"]:header="HEARTH %03d"%selected.details.site
	var path:Dictionary=selected.get("details",{}).get("path",{})
	if path:header="RESPAWN TEST" if key=="proof" else "WATER LINE" if key=="hose" else "POWER LEADS"
	D.fit(b,Vector2(x,y),header+"    /    "+stage,23,usable,STEEL,b.SMALL)
	var title:="Ready to place" if ready else "Assemble the kit"
	var advice:="Select a part to see its suit recipe."
	var quantities:=""
	if key.begins_with("project/") or key.begins_with("next/"):
		title=Job.PROJECT_NAMES[preview]
		advice="Build on shallow ice. Connect your suit to the valve and crank by hand to refill. Add power to export water." if preview=="oxy_station" else "Build a breathable cabin. To enable respawning you also need water, power and a charged reserve bank."
	elif not placed:
		var part:String=selected.get("details",{}).get("part","")
		var brief:=part_brief(w,part)
		if ready:
			advice="Aim at the shallow ice patch to seat the probe. Leave the valve within reach." if station else "Use the marked site or choose level ground. Keep the ramp clear."
		if brief:
			title=brief[0]
			advice=brief[1]
			quantities=_part_stock(w,part,stock)
		elif key=="mark":
			title="Choose a site"
			advice="Aim at level ground and keep the ramp clear. Mark or move the site for free."
		elif key=="frost":
			title="Find shallow ice"
			advice="Scan for a frost patch and follow its bearing. Place the probe directly on the ice. No mining required."
		elif key=="materials":
			title="Trace the ingredients"
			advice="Choose Find to collect stored material or Scan to search for a deposit."
	else:
		title=w.career.objective(w)
		advice=w.career.advice(w)
		match key:
			"valve":
				if selected.details.online:
					title="Dock at the valve"
					advice="Use the hand generator to fill a starter tank in 20 seconds. Disconnect early to keep a partial fill."
				else:
					title=selected.note
					advice="This station cannot fill your suit yet. Mark the equipment to inspect it, or check Pack for another supply."
			"ramp","seal_guide":
				preview="hearth"
				if selected.details.get("pending",key=="seal_guide"):
					title="Fit the pressure kit"
					advice="Use the ramp console to fit the liner and regulator. Admit the cartridge, then wait for the seal test."
				else:
					title="Enter your home"
					advice="Line up between the rails at the foot of the ramp. Open the outer hatch, cycle the lock and enter the cabin."
					if selected.details.get("cabin",false):
						title="Inside Hearth"
						advice="The cabin is breathable. Mark the ramp to find your way home after your next trip." if w.actor.comfortable else "Use the ramp marker to find your way home after your next trip."
					elif selected.details.get("lock",false):
						title="In the airlock"
						advice="Use the airlock controls to cycle the doors. Walk through the open hatch once the cycle finishes."
			"line/solar":
				title="Supply power"
				advice=selected.description if selected.description!="" else "Check the terrain horizon at panel height. Run power leads from high ground to both buildings and the bank."
			"line/battery":
				title="Hold through shade"
				advice="Add a reserve bank on the same grid. A home must keep making oxygen for a minute on the bank alone."
			"hose","part/cable":
				title="Connect the water line"
				advice="Start outside at the station outlet. Finish at Hearth’s inlet. One harness per 24 m, up to 12 m rise."
				if w.actor.comfortable:advice="Exit the airlock before selecting Connect. Start at the station outlet, then aim at Hearth’s inlet. One harness per 24 m."
				if selected.details.has("hose"):
					title="Water line   ·   %03d"%selected.details.hose
					advice=selected.description
			"power","part/wire":
				title="Power both buildings"
				advice="Run leads from the array to the station, Hearth and bank. One wire per 60 m. Preview for exact cost."
				if selected.details.has("grid") or selected.details.has("fix"):
					title=selected.note
					advice=selected.description
			"proof":
				preview="hearth"
				title=selected.name
				if selected.details.pending:
					advice="Seal the cabin at the ramp first. The separate respawn test starts once Hearth has water and power."
				elif selected.details.done:
					advice="This home passed both checks. Keep water and power connected for recovery here."
				else:
					advice=selected.note+"\nThe test runs automatically for 60 s on generation, then 60 s on stored power."
					if selected.description!="":
						title=selected.note
						advice=selected.description
	var art_top:=y+28.
	var batch:=_batch_part(w)
	if batch!="":
		D.fit(b,Vector2(x,y+37.),"Suit making   %d × %s"%[Job.pending(w,batch),w.item(batch)],24,usable,GREEN,b.strong)
		art_top+=43.
	# Anchor copy above the kit footer and put remaining space into the drawing.
	var lines:PackedStringArray=b.wrap_text(advice,26,usable-3.)
	var step:=34.
	var advice_offset:=84. if quantities=="" else 118.
	var latest:=r.end.y-(30. if placed else 87.)
	var rule:=minf(latest-(lines.size()-1)*step-advice_offset,r.position.y+r.size.y*.66)
	var picture:=Rect2(x,art_top,usable,rule-art_top-17.)
	if picture.has_area():
		if path:b.LifePanel.diagram(b,picture,path,false)
		else:machine(b,preview,picture)
	b.line(Vector2(x,rule),Vector2(x+usable,rule),RULE,2.)
	D.fit(b,Vector2(x,rule+39.),title,36,usable,INK,b.strong)
	if quantities!="":D.fit(b,Vector2(x,rule+79.),quantities,24,usable,INK,b.strong)
	for i in lines.size():b.copy(Vector2(x,rule+advice_offset+i*step),lines[i],26,STEEL)
	if not placed:
		b.line(Vector2(x,r.end.y-63.),Vector2(x+usable,r.end.y-63.),RULE,2.)
		if station:
			var details:Dictionary=b.rows[0].details
			if not details.has("raw"):details.raw=w.goods(Job.station_plan(w).missing)
			var list:String="From scratch    "+details.raw
			if b.measure(list,19,b.strong)>usable:list="Raw    "+details.raw
			D.fit(b,Vector2(x,r.end.y-40.),list,23,usable,GREEN,b.strong)
		else:
			var stocked:=0
			for part in PRESSURE_KIT:
				if stock.get(part,0)>=bill[part]:stocked+=1
			b.copy(Vector2(x,r.end.y-40.),"Pressure kit    %d / 3 ready"%stocked,23,GREEN if stocked==3 else INK,b.strong)

static func _selectors(b,area:Rect2)->void:
	var task:String=Job.project(b.w) if Job.preparing(b.w) else ""
	var width:=(area.size.x-6.)*.5
	for i in 2:
		var e:Dictionary=b.rows[i]
		var active_project:bool=task==e.details.project
		var rect:=Rect2(area.position+Vector2.RIGHT*i*(width+6.),Vector2(width,area.size.y))
		var id:String="row/"+e.id
		b.area(rect,id,i)
		b.draw_rect(rect,Color("3c5558") if b.hovered==id else Color("32484b") if active_project else Color("24343a"))
		if active_project:b.draw_rect(Rect2(rect.position.x,rect.end.y-5.,width,5.),MINT)
		if b.selected==i:b.draw_rect(rect.grow(-1.),SIGNAL,false,3.)
		# Hover is a fill. Only the focused row gets a selection outline.
		machine(b,e.details.project,Rect2(rect.position+Vector2(8.,6.),Vector2(90.,area.size.y-14.)))
		var p:=Vector2(rect.position.x+104.,rect.get_center().y)
		var space:=width-120.
		D.fit(b,p+Vector2.UP*15.,e.name,25,space,PAPER,b.strong)
		var note:String=e.note
		if b.measure(note,19)>space:note=note.trim_prefix("Suggested   ·   ")
		D.fit(b,p+Vector2.DOWN*15.,note,21,space,MINT if active_project else Color("c3d2d1"))

static func _line(b,r:Rect2)->void:
	var w:Node=b.w
	var x:=r.position.x+24.
	var width:=r.size.x-48.
	var y:=r.position.y+38.
	b.copy(Vector2(x,y),"IRON    /    FIRST LINE",23,STEEL,b.SMALL)
	var slot:=width/3.
	y+=34.
	var reading:Dictionary=b.rows[0].details
	var trace:Dictionary=reading.get("path",{})
	for i in 3:
		var key:String=Job.LINE[i]
		var rr:=Rect2(x+i*slot,y,slot-5.,r.size.y*.25)
		var id:="diagram/"+key
		if b.hovered==id or b.current().id=="line/"+key:b.draw_rect(rr,Color("d8ded5"))
		b.area(rr,id)
		machine(b,key,rr.grow_individual(-3.,-4.,-3.,-54.))
		var lamp:=Vector2(rr.get_center().x,rr.end.y-15.)
		if i<2:
			var connected:bool=trace.get("digger" if i==0 else "depot",0)!=0
			var a:=lamp+Vector2.RIGHT*11.
			var z:=lamp+Vector2.RIGHT*(slot-12.)
			if connected:
				b.line(a,z,GREEN,5.)
				b.chevron(a.lerp(z,.55),Vector2.RIGHT,7.,GREEN,4.)
			else:b.draw_dashed_line(a,z,Color("a5aba6"),2.,8.)
		var tone:Color=reading.get("lamps",{}).get(key,Color("a5aba6"))
		b.draw_circle(lamp,9.,tone)
		if tone==GREEN:b.draw_circle(lamp,4.,PAPER)
		b.copy(lamp-Vector2(0,28),["Miner","Press","Depot"][i],24,INK,b.strong,.5)
	y+=r.size.y*.25+22.
	var made:int=w.net.produced.get("frame",0)
	var delivered:Dictionary=w.career.deliveries
	var counts:=[["Mined iron",mini(1,w.net.produced.get("ore",0)),1],["Pressed frames",mini(made,12),12],["Belt arrival",mini(1,w.career.counts.get("stored",0)),1],["Shipped frames",delivered.get("frame",0),12],["Shipped tiles",delivered.get("tiles",0),8]]
	for entry in counts:
		b.copy(Vector2(x,y),entry[0],24,INK)
		b.copy(Vector2(x+width,y),"%d / %d"%[entry[1],entry[2]],24,GREEN if entry[1]==entry[2] else INK,b.strong,1.)
		y+=24.
		b.draw_rect(Rect2(x,y,width,5.),RULE)
		b.draw_rect(Rect2(x,y,width*entry[1]/entry[2],5.),GREEN)
		y+=minf(r.size.y*.05,(r.size.y*.75-300.)/5.+5.)
	var routes:=FirstLine.material_routes(trace)
	var info:String=routes.info
	var selected:String=b.current().id
	var shipping:bool=selected=="handover" or (made>0 and w.career.counts.get("stored",0)>0 and selected!="basalt")
	if selected=="basalt":info="One basalt makes two tiles in your suit or press. A press can also use iron."
	elif selected=="handover":info=b.current().description
	elif shipping:info="Production fills storage. Review and confirm the shipment at Hearth or a depot."
	var fault:Dictionary=reading.get("outage",{})
	var show_fault:bool=not fault.is_empty() and selected in ["supply","links","line/solar","line/"+fault.machine]
	if show_fault:info=fault.info
	var remaining:=r.end.y-y-17.
	var lines:PackedStringArray=b.wrap_text(info,23,width)
	if lines.size()*28.>remaining:
		var compact:String=routes.short
		if selected=="basalt":compact="Use basalt in either tool, or iron in a press."
		elif selected=="handover":
			compact="Walk up the ramp to review within 13 m." if b.current().details.get("ramp",false) else b.current().note+" · Review within 13 m"
		elif shipping:compact="Confirm the shipment at Hearth or a depot."
		if show_fault:compact="Use a power lead to join the separate grids." if fault.cable else fault.label
		info=compact
	b.paragraph(Vector2(x,y+11.),info,23,width,STEEL,null,1.2)

static func draw(b)->void:
	var w:Node=b.w
	var frame:=Rect2(Vector2.ZERO,Vector2(minf(1700.,b.span.x-60.),minf(980.,b.span.y-56.)))
	frame.position=b.center-frame.size*.5
	var x:=frame.position.x
	var y:=frame.position.y
	var right:=frame.end.x
	var width:=frame.size.x
	var title:String="First Breath" if w.career.era==0 and not w.sandbox else w.career.name_for()
	if w.sandbox:title="Sandbox"
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color(.015,.025,.03,.61))
	b.draw_rect(frame,DESK)
	b.draw_rect(Rect2(x,y,9.,94.),SIGNAL)
	b.copy(Vector2(x+34.,y+48.),"Orders",45,PAPER,b.strong)
	b.copy(Vector2(x+230.,y+51.),title,29,MINT)
	if Job.opening(w):
		var proven:bool=w.survival.proven()
		var status:String="Respawn available" if proven else w.survival.status_hint()
		if status=="":status="Prove a home or death ends the colony"
		var tone:=MINT if proven else Color("ffc88c")
		D.fit(b,Vector2(right-210.,y+51.),status,23,width-680.,tone,b.strong,1.)
	button(b,Rect2(right-168.,y+17.,148.,60.),"back","B    Back" if b.inputs.pad else "Esc   Back")
	var top:=y+100.
	var bottom:=frame.end.y-162.
	var pane:=Rect2(x+width*.585,top,width*.415-20.,bottom-top)
	b.draw_rect(pane,PAPER)
	if not w.sandbox and w.career.era==0:_intro(b,pane)
	elif not w.sandbox and w.career.era==1:_line(b,pane)
	else:Plate.draw(b,pane)
	var start:int=b.rows.size()-TOOLS.size()
	var left:=x+24.
	var span:=pane.position.x-left-26.
	var readout_x:=left+span-177.
	var rows_top:=top
	var first:=0
	if Job.opening(w):
		first=2
		_selectors(b,Rect2(left,top,span,88.))
		rows_top+=100.
		if Job.preparing(w):
			var label:String=Job.PROJECT_NAMES[Job.project(w)]+" parts"
			b.copy(Vector2(left+16.,rows_top+11.),label,21,MINT,b.strong)
			b.copy(Vector2(readout_x,rows_top+11.),"Ready / Need",20,MINT,b.strong,1.)
			rows_top+=30.
	var pitch:=minf(116.,(bottom-rows_top)/maxi(1,start-first))
	for i in range(first,start):
		var e:Dictionary=b.rows[i]
		# Share each rounded boundary. Adding a fractional pitch to the
		# previous origin separately can put one point in two hit targets.
		var y0:=roundf(rows_top+(i-first)*pitch)
		var y1:=roundf(rows_top+(i-first+1)*pitch)
		var line:=Rect2(left,y0,span,y1-y0-4.)
		var point:=Vector2(left,line.get_center().y)
		var chosen:bool=b.selected==i
		var id:String="row/"+e.id
		# Include the seam on each side of a row in its hit target.
		b.area(line.grow_individual(0.,2.,0.,2.),id,i)
		b.draw_rect(line,Color("3c5558") if b.hovered==id else Color("30464b") if chosen else Color("233339"))
		if chosen:
			b.draw_rect(line.grow(-1.),SIGNAL,false,2.)
			b.draw_rect(Rect2(line.position,Vector2(6.,line.size.y)),SIGNAL)
		var size:=minf(94.,line.size.y*.9)
		var pic:=Rect2(point+Vector2(16.,-size*.5),Vector2.ONE*size)
		if e.details.has("part"):Art.specimen(b,e.details.part,pic.get_center(),size)
		elif e.details.has("machine"):machine(b,e.details.machine,pic)
		elif e.id in ["mark","install","ramp"]:machine(b,"hearth",pic)
		elif e.id=="basalt":Art.specimen(b,"tiles",pic.get_center(),size)
		else:Mark.draw(b,{"frost":"scanner","valve":"oxygen","materials":"plan","proof":"pressure","hose":"pipe","supply":"power","iron":"scanner","handover":"deposit","seal_guide":"reference","current":"orders","plan_due":"packing","flight":"port","voyage":"port","gateway":"port","flight_receipt":"port","journal":"reference","expedition":"scanner","pinned":"pin"}.get(e.id,e.id),pic.grow(-size*.22),MINT)
		var name_x:=left+size+29.
		var available:float=span-(name_x-left)-(192.+b.measure(e.readout,25,b.strong) if e.readout!="" else 184.)
		var compact:=line.size.y<62.
		var hide_note:bool=line.size.y<51. or e.note==""
		# When larger text reflows the order into shorter rows, spend
		# the available height on lettering before shrinking it.
		var large:bool=b.interface_scale>1. and compact
		var title_px:=23 if compact else 28
		var note_px:=19 if compact else 22
		var half_gap:=12. if compact else 15.
		if large:
			if hide_note:title_px=28
			elif line.size.y>=57.:
				title_px=27
				note_px=22
				half_gap=13.5
			else:
				title_px=25
				note_px=20
		var name_y:=point.y if hide_note else point.y-half_gap
		var row_title:String=e.name
		if hide_note and Job.opening(w) and not Job.preparing(w):
			# These service rows share the same narrow pitch at maximum scale.
			# Keep the span price and next action visible beside the label.
			match e.id:
				"hose":row_title="Water hose" if e.details.has("hose") else "Water hose   ·   1 harness / 24 m"
				"power":
					row_title="Power   ·   Grid %03d"%e.details.grid if e.details.has("grid") else "Power leads   ·   Link both sites"
					if e.details.has("fix"):row_title=e.note
				"line/solar":row_title="Array   ·   "+e.note if e.readout!="" else "Sundial array   ·   4.6 kW peak"
				"line/battery":row_title="Reserve bank   ·   Charge for test"
				"ramp":
					var label:="Fit pressure kit" if e.details.pending else "Cycle airlock"
					if e.details.get("cabin",false):label="Inside cabin"
					elif e.details.get("lock",false):label="In airlock"
					row_title="Hearth   ·   "+label
				"proof":
					if e.name=="Waiting for service" or e.name=="Bank test paused":
						row_title=e.note if b.measure(e.note,19,b.strong)<=available else e.name
		D.fit(b,Vector2(name_x,name_y),row_title,title_px,available,PAPER,b.strong)
		if not hide_note:
			var note:String=e.note
			if e.details.has("brief"):
				note_px=maxi(note_px,D.key_pixels(b))
				if b.measure(note,note_px)>available:note=e.details.brief
			D.fit(b,Vector2(name_x,point.y+(half_gap if compact else 16.)),note,note_px,available,Color("c3d2d1"))
		var complete:bool=e.details.get("done",false) or e.details.get("state",{}).get("running",0)>0
		b.copy(Vector2(readout_x,point.y),e.readout,25,MINT if complete else PAPER,b.strong,1.)
		var height:=minf(52.,line.size.y-6.)
		var action:=Rect2(line.end.x-162.,point.y-height*.5,148.,height)
		b.draw_rect(action,SIGNAL if chosen else Color("3a5055"))
		if e.id=="mark" and not chosen:b.draw_rect(action.grow(-1.),MINT,false,2.)
		D.fit(b,action.get_center(),e.verb,23,action.size.x-12.,INK if chosen else PAPER,b.strong,.5)
	var stride:=(width-40.)/TOOLS.size()
	for i in TOOLS.size():
		var e:Dictionary=b.rows[start+i]
		var rect:=Rect2(x+20.+i*stride,bottom+19.,stride-8.,74.)
		var id:String="row/"+e.id
		var chosen:bool=b.selected==start+i
		b.area(rect,id,start+i)
		b.draw_rect(rect,SIGNAL if chosen else Color("3c5558") if b.hovered==id else Color("2b3e43"))
		var colour:=INK if chosen else PAPER
		# Keep the label centred in the space left by its icon.
		var side:=32. if rect.size.x<204. else 40.
		var edge:=10. if rect.size.x<204. else 16.
		Mark.draw(b,BUTTONS[e.id],Rect2(rect.position+Vector2(edge,(rect.size.y-side)*.5),Vector2.ONE*side),colour)
		var space:=rect.grow_individual(-edge-side-6.,0,-edge,0)
		D.fit(b,space.get_center(),e.name,25,space.size.x,colour,b.strong,.5)
	var at:=Vector2(left,frame.end.y-33.)
	if b.message!="":
		D.fit(b,at,b.message,24,width-70.,PAPER)
		return
	var selected:Dictionary=b.current()
	var action:String=selected.get("verb","Open")
	if action in ["Open","Select"] and selected.has("name"):action+=" "+selected.name
	var navigation:=[["↑ ↓","Select"],["← →","Tools"]]
	if b.inputs.pad:navigation=[["D-pad","Select"],["B","Back"]]
	for pair in navigation:
		at.x+=S.keycap(b,at,pair[0],false,24)+10.
		b.copy(at,pair[1],27,Color("c4d2d0"),b.strong)
		at.x+=b.measure(pair[1],27,b.strong)+34.
	at.x+=S.keycap(b,at,"A" if b.inputs.pad else "Enter",false,24)+10.
	D.fit(b,at,action,27,right-24.-at.x,SIGNAL,b.strong)
