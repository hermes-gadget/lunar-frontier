extends RefCounted
## The first freight objective can already be complete on entry to Era 05.
## Follow the dispatcher's ledger even if the player later scraps that line.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Manual:=preload("res://scripts/frontier/ui/manual/field_manual.gd")
const Packing:=preload("res://scripts/frontier/ui/packing.gd")
const Exposure:=preload("res://scripts/frontier/ui/exposure_strip.gd")
const Proof:=preload("res://scripts/frontier/sim/service_proof.gd")
const Figure:=preload("res://scripts/frontier/ui/manual/figures.gd")
const GUIDES:={"terminal":"tern","station":"rail","hopper":"hopper"}

static func _service(d)->Dictionary:
	# Prefer a vehicle which is actually carrying freight. An empty
	# passenger service has no manifests, even if it has many arrivals.
	var chosen:Dictionary={}
	var priority:=-1
	for v:Dictionary in d.fleet.values():
		var line:Dictionary=d.lines[v.line]
		if line.item.is_empty() and not line.has("mixed"):continue
		var rank:=int(line.enabled)+2*int(v.load>0)+4*int(v.load>0 and v.mode=="away")
		if rank>priority:
			chosen=v
			priority=rank
	return chosen

static func report(w:Node)->Dictionary:
	var d=w.freight.transit
	var vehicle:=_service(d)
	var sets:={"terminal":0,"station":0,"hopper":0}
	var live:={"terminal":0,"station":0,"hopper":0}
	var offline:={}
	for stop:Dictionary in d.stops.values():
		if stop.kind not in sets:continue
		sets[stop.kind]+=1
		if w.works.power(stop.id):live[stop.kind]+=1
		else:offline[stop.kind]=stop.id
	var kind:="terminal"
	for mode in sets:
		if sets[mode]>sets[kind]:kind=mode
	var line:Dictionary=d.lines[vehicle.line] if vehicle else {}
	if line:kind=line.kind
	var entry:={"kind":kind,"line":line.get("id",0),"sets":sets,"live":live,"trips":d.trips,
		"count":sets[kind],"carried":int(vehicle.get("load",0))}
	var road:bool=kind=="terminal"
	var rail:bool=kind=="station"
	var powered:String="%d of %d powered"%[live[kind],sets[kind]]
	var message:=""
	var title:="No cargo stops"
	if line:
		var cargo:String=d.Returns.item(line,vehicle)
		if line.has("mixed"):cargo=""
		var receiver:int=d.Returns.receiver(line,vehicle)
		var recalled:bool=vehicle.load>0 and receiver==line.a and not vehicle.has("return_item")
		title="Line %02d   /   %s"%[line.id,w.item(cargo) if cargo else "Mixed freight"]
		var homeward:bool=receiver==line.a if vehicle.load else vehicle.mode=="return"
		entry.origin=d.label(line.b if homeward else line.a)
		entry.target=d.label(line.a if homeward else line.b)
		entry.status=vehicle.status
		if not line.enabled and not vehicle.load and vehicle.mode=="home":entry.status="Paused"
		if recalled:
			message="Recalled · %d aboard. Free powered storage within 22 m of %s. Returning this load earns no delivery."%[vehicle.load,entry.target]
		elif line.has("mixed"):message="Keep the selected holds powered and clear their incoming belts. Service   /   "+vehicle.status
		elif vehicle.load>0:
			message="Unload the entire manifest. %d aboard. Keep room in powered storage within 22 m of the receiving stop."%vehicle.load
		else:
			# Show the vehicle's heading above. Availability still belongs
			# to the upcoming pickup, also while returning empty.
			var window:Dictionary=d.cargo_window(line.a,line.b,cargo,line.get("to_store",0))
			message="Stock at %s   %d    /    Room at %s   %d\n"%[d.label(line.a),window.available,d.label(line.b),window.free]
			message+="Keep both stops and their storage powered through unloading."
	elif entry.count:
		title=d.cards[kind].name+"   /   "+powered
		if entry.count<2:message="Build a second %s at least 48 m away. "%d.cards[kind].name
		elif entry.count==2 and live[kind]==1 and d.trips==0:
			# With exactly one possible pair we can identify the missing
			# connection. Never pick an arbitrary route for a larger yard.
			entry.focus_stop=offline[kind]
			message="Power %s. "%d.label(entry.focus_stop)
		elif live[kind]<2:message="Power both stops. "
		else:message="Open the cargo origin and select New service. "
		if road:
			if w.freight.recording:message+="Stop recording within 40 m of the other exchange. "
			elif w.freight.has_recording():message+="Match both ends of your recording within 40 m. "
			else:message+="Record the drive between them in Kestrel. "
			message+="Stock powered depots within 22 m. Unload one full manifest."
		elif rail:message+="Choose freight and unload a complete run. Use powered depots for solids or tanks for fluids within 22 m. Passenger runs do not count."
		else:message+="Fuel the origin and use powered depots within 22 m of each pad. Unload a complete manifest."
	else:
		message="Power two matching stops at least 48 m apart. Keep powered storage within 22 m of each. A tracked factory supply line can also serve Hearth."
	# A paid run is a permanent record, even if this vehicle is stuck now.
	if line or entry.count:entry.service=message
	if d.trips>0:
		title="%d completed %s"%[d.trips,"delivery" if d.trips==1 else "deliveries"]
		message="Outbound and return loads both count. Retiring a line preserves your delivery record."
	entry.title=title
	entry.message=message
	return entry

static func crew_route(w:Node)->Dictionary:
	var watch:=Exposure.watch_alarm(w.districts)
	if watch.is_empty():return {}
	var home:int=watch.home
	var key:String={2:"rack",3:"life",4:"restart"}[watch.level]
	var label:String={"rack":"Crew supply","life":"Air and water","restart":"Crew shelter"}[key]
	return {"id":"district/%d/%s"%[home,key],"label":"%s · H%03d"%[label,home],"home":home,"key":key}

static func visit_crew(b,route:String)->void:
	# A kit can arrive by belt between a draw and a click. Never redirect
	# a stale request to a different home or perform a restart here.
	var entry:Dictionary=b.current()
	var shown:Dictionary=entry.get("details",{}).get("crew_route",{})
	var target:=crew_route(b.w)
	if entry.get("id")!="freight" or route!=shown.get("id") or route!=target.get("id"):
		b.tip("Watch changed   ·   Review the current alert")
		b.rebuild()
		return
	b.detail_focus=-1
	b.child("district",{"id":target.home})
	_select(b,target.key)

# The delivery quota counts complete trips anywhere. The test instead
# watches the occupied home's own receivers, including a paid backhaul.
static func _arrival(w,q:Dictionary)->String:
	if q.parcels:return q.get("local","Leave room in the receiving store.")
	var d=w.freight.transit
	var warning:=""
	for line:Dictionary in d.lines.values():
		var at_end:bool=q.meters.has("to/"+str(line.id))
		var at_start:bool=q.meters.has("back/"+str(line.id))
		if not at_start and not at_end and not line.get("calls",[]):continue
		if not line.get("enabled",true):
			if at_start or at_end:warning="Line %03d is paused. Resume a delivery into town."%line.id
			continue
		if not line.get("item","") and not line.has("mixed"):
			if at_start or at_end:warning="Line %03d carries passengers only. Town needs cargo."%line.id
			continue
		if at_end:return "Unload a full manifest at stop %03d."%line.b
		for call:Dictionary in line.get("calls",[]):
			if call.get("drop",0) and q.meters.has("stop/%d/%d"%[line.id,call.id]):
				return "Unload at intermediate stop %03d."%call.id
		if at_start:
			if line.has("return_item") or line.has("mixed"):
				return "Deliver a return load to stop %03d. An empty return does not count."%line.a
			warning="Line %03d starts near town. Send cargo back to stop %03d, or deliver there on another line."%[line.id,line.a]
	return warning

static func _supply(w,info:Dictionary,q:Dictionary)->String:
	if not q.home:return "Restore an occupied Hearth. Town deliveries are measured from the home of your crew."
	var lines:=PackedStringArray()
	var aim:="Hearth %03d"%q.home
	var arrival:=_arrival(w,q)
	if q.ready:
		if w.career.service.get("status")=="passed":return "Supply and town continuity proven at "+aim+"."
		lines.append("Supply recorded. For continuity, deliver within %d m of %s."%[int(Proof.RADIUS),aim])
	else:
		lines.append("Complete 3 cargo runs, or belt 12 units to a store within %d m of %s."%[int(Proof.RADIUS),aim])
	if arrival:lines.append(arrival)
	if info.has("service"):
		var feedback:String=info.service
		if info.get("status","") and info.status not in feedback:feedback=info.status+"   ·   "+feedback
		lines.append(feedback)
	if not q.parcels and (not q.ready or not arrival):
		if q.has("local"):lines.append(q.local)
		lines.append("Belt route    /    Mine at least %d m from home. Keep the press at least %d m from both mine and store."%[int(Proof.MINE_GAP),int(Proof.FACTORY_GAP)])
	if q.ready:lines.append("Select Prove town continuity to review the backup test.")
	return "\n".join(lines)

static func row(b,goal:Dictionary)->void:
	var info:=report(b.w)
	var guide:String={"terminal":"Tern guide","station":"Rail guide","hopper":"Hopper guide"}[info.kind]
	var action:="Line control" if info.line else "Freight" if info.count else "Route kits"
	info.primary={"verb":action}
	info.secondary={"verb":guide}
	if b.w.career.era==4:
		var q:=Proof.report(b.w,0,true)
		info.title="%d / 3 loads    ·    %d / 12 local units"%[q.trips,q.parcels]
		info.message=_supply(b.w,info,q)
		info.factory=not info.count or q.parcels>0
	if not goal.done:
		var route:=crew_route(b.w)
		if not route.is_empty():info.crew_route=route
	b.row("freight",goal.title,goal.note,info.message,action,guide,"DONE" if goal.done else "OPEN",
		b.OKAY if goal.done else b.WARN,info)

static func _select(b,key:String)->void:
	for i in b.rows.size():
		if b.rows[i].id==key:
			b.choose(i)
			b._reveal()
			break

static func setup_rows(panel)->void:
	for kind in ["terminal","station"]:
		var card:Dictionary=panel.w.freight.transit.cards[kind]
		if card.era>panel.w.era():continue
		var kit:Array=Packing.EXAMPLES[GUIDES[kind]]
		var mass:float=panel.w.pilot.mass(panel.w.works.packing_bill(kit[3]))
		var instructions:="Record the drive in Kestrel. Bring one drive kit to the cargo origin, then open that exchange and select New service."
		if kind=="station":instructions="Use two powered stations. Add signals along the track for bends and crossings. A freight train can also carry a passenger."
		panel.row("kitlist/"+kind,kit[1],"Two stops    /    %.1f kg"%mass,
			instructions+"\n\n"+kit[2],"View kit","Guide")

static func prepare(b,kind:String,guide:bool)->void:
	var key:String=GUIDES[kind]
	if guide:
		Manual.article(b,key)
	else:
		b.child("packing")
		b.change_tab(3-b.tab)
		_select(b,"example/"+key)

static func visit(b,aux:bool)->void:
	var info:Dictionary=b.current().details
	if aux:
		prepare(b,info.kind,true)
	elif info.line and info.line in b.w.freight.transit.lines:
		b.child("dispatch",{"line":info.line})
	else:
		b.child("dispatch")
		if not info.count:_select(b,"kitlist/terminal")
		elif info.has("focus_stop"):
			var id:int=info.focus_stop
			if id in b.w.freight.transit.stops and not b.w.works.power(id):
				_select(b,"stop/%d"%id)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var info:Dictionary=e.details
	var ink:=D.GREEN if info.trips else D.INK
	var top:=r.position
	D.fit(b,top+Vector2.DOWN*21.,info.title,28,r.size.x,ink,b.strong)
	var body:=r.grow_individual(0,-39.,0,0)
	var height:=clampf(body.size.y-140.,0.,146.)
	if height>=82.:
		var size:=minf(128.,height)
		var rect:=Rect2(body.position,Vector2(body.size.x,height))
		if info.line:_line(b,rect,size,info)
		elif info.get("factory",false):
			Figure.sequence(b,rect,[["piece","digger","Miner"],["piece","press","Press"],["piece","store","Store"]])
		else:_options(b,rect,size,info)
		body=body.grow_individual(0,-height-7.,0,0)
		D.rule(b,body.position,body.size.x)
		body=body.grow_individual(0,-16.,0,0)
	elif info.line:
		D.fit(b,body.position+Vector2.DOWN*19.,info.status,23,body.size.x,D.NOTE,b.strong)
		body=body.grow_individual(0,-35.,0,0)
	D.note(b,body,e.description,24,D.INK)

static func _options(b,r:Rect2,size:float,info:Dictionary)->void:
	var gap:=r.size.x*.5
	for i in 2:
		var x:=r.position.x+gap*i
		var kind:="terminal" if not i else "station"
		var y:=r.get_center().y
		var p:=Vector2(x+size+12.,y)
		var width:=gap-size-18.
		D.Prints.draw(b,kind,Rect2(x,y-size*.5,size,size))
		D.fit(b,p-Vector2.DOWN*6.,"Tern exchange" if not i else "Switchback station",26,width,D.INK,b.strong)
		var label:="Record a drive" if not i else "Lay track"
		if info.sets[kind]:label="%d / %d powered"%[info.live[kind],info.sets[kind]]
		D.fit(b,p+Vector2.DOWN*26.,label,23,width,D.NOTE)

static func _line(b,r:Rect2,size:float,info:Dictionary)->void:
	var y:=r.get_center().y
	size=minf(size,r.size.x*.17)
	var p:=Vector2(r.position.x+size+16.,y)
	var span:=r.size.x-2.*(size+16.)
	for x in [r.position.x,r.end.x-size]:
		D.Prints.draw(b,info.kind,Rect2(x,y-size*.5,size,size))
	D.fit(b,p-Vector2.DOWN*17.,info.origin,24,span*.46,D.INK,b.strong)
	D.fit(b,p+Vector2(span,-17.),info.target,24,span*.46,D.INK,b.strong,1.)
	D.rule(b,p,span,D.NOTE,2.)
	var end:=p+Vector2.RIGHT*span
	b.draw_polyline(PackedVector2Array([end-Vector2(13.,8.),end,end-Vector2(13.,-8.)]),D.NOTE,2.5,true)
	D.fit(b,p+Vector2(span*.5,34.),info.status,23,span,D.GREEN if info.trips else D.RED,b.strong,.5)

static func continuity(b,goal:Dictionary)->void:
	var w=b.w
	var s:Dictionary=w.career.service
	var active:bool=s.get("status")=="active"
	var q:=Proof.report(w,s.home if active else 0,true)
	var id:int=s.source if active else q.source
	var name:String=("%s %03d"%[w.works.site_name(id),id]) if w.works.sites.has(id) else "No live source"
	var check:=Proof.reason(w,q)
	var confirm:bool=id==b.context.get("outage") and q.home==b.context.get("test_home")
	var primary:="Review test"
	var secondary:="Grid"
	var destination:="Hearth %03d"%q.home if q.home else "Your occupied Hearth"
	var arrival:=_arrival(w,q)
	var help:="Power %s from a second source or charged banks for 75 s. Receive fresh cargo within 4 min."%destination
	if arrival:help+="\n"+arrival
	if goal.done:
		primary="View power"
		secondary="Supply plan"
		help="The town received fresh cargo and stayed on duty. Your primary supply is available again."
	elif active:
		primary="End test"
		help="Primary isolated. Keep %s online for 75 s."%destination
		if s.received:help+=" Cargo received. The source returns automatically."
		else:
			help+=" Receive a load in the next %d s."%ceili(Proof.CEILING-s.elapsed)
			if arrival:help+="\n"+arrival
	elif check:
		if not q.home or not w.career.staff_ok:
			primary="Crew watch"
			if not q.home and w.works.sites.is_empty():secondary="Grid guide"
			help="Restore crew service at %s before isolating a power source."%destination
		elif not q.ready or not q.meters:
			primary="Supply plan"
			help=check+". Deliver to a stop or store within %d m of %s."%[int(Proof.RADIUS),destination]
			if arrival:help+="\n"+arrival
			elif q.has("local"):help+="\n"+q.local
		else:
			primary="View power"
			secondary="Supply plan"
			help="Connect %s to a working source first. Keep a second source available."%destination
	elif confirm:
		primary="Isolate %03d"%id
		help="Isolate this source now. Keep Hearth powered for 75 s. Receive a load within 4 minutes or end the test here. A lost watch reconnects the source immediately."
	b.row("continuity",goal.title,goal.note,help,primary,secondary,"DONE" if goal.done else "LIVE" if active else "REVIEW",b.OKAY if goal.done else b.WARN,
		{"source":id,"home":q.home,"name":name,"trial":s.duplicate(true),"primary":{"verb":primary},"secondary":{"verb":secondary}})

static func operate(b,aux:bool)->void:
	var row:Dictionary=b.current()
	if row.get("id")!="continuity":return
	var data:Dictionary=row.details
	var action:String=data.secondary.verb if aux else row.verb
	b.context.erase("outage")
	b.context.erase("test_home")
	if action=="Grid guide":
		Manual.article(b,"forecast",2)
		return
	if action in ["View power","Grid"]:
		b.child("grid",{})
		return
	if action=="Supply plan":
		b.detail_focus=-1
		b.context.oc_page=0
		_select(b,"freight")
		return
	if action=="Crew watch":
		b.detail_focus=-1
		b.change_tab(4-b.tab)
		return
	if action=="Review test":
		b.context.outage=data.source
		b.context.test_home=data.home
		b.rebuild()
		return
	b.tip(Proof.toggle(b.w,data.home,data.source))
	b.rebuild()

static func draw_continuity(b,r:Rect2,e:Dictionary)->void:
	var q:Dictionary=e.details
	var s:Dictionary=q.trial
	var col:Color=D.GREEN if s.get("received",false) else D.NOTE
	var top:=r.position
	var time:=minf(Proof.REQUIRED,s.get("elapsed",0.))
	D.fit(b,top+Vector2.DOWN*17.,"Hearth %03d    /    "%q.home+q.name if q.home else "No occupied Hearth",25,r.size.x,D.INK,b.strong)
	var width:=r.size.x
	var bar:=Rect2(top+Vector2.DOWN*51.,Vector2(width,10.))
	b.draw_rect(bar,D.RULE)
	bar.size.x*=time/Proof.REQUIRED
	b.draw_rect(bar,col)
	D.fit(b,top+Vector2.DOWN*87.,"%02d / 75 s    ·    "%int(time)+("Cargo received" if s.get("received",false) else "One new delivery due"),23,width,col,b.strong)
	var space:=r.grow_individual(0,-115.,0,0)
	if space.size.y>354.:
		Figure.sequence(b,Rect2(space.position,Vector2(space.size.x,space.size.y-170.)),[["piece","battery","Standby"],["piece","hearth","Town"],["piece","store","Delivery"]])
		space=Rect2(Vector2(space.position.x,space.end.y-164.),Vector2(space.size.x,164.))
	D.note(b,space,e.description,23,D.INK)
