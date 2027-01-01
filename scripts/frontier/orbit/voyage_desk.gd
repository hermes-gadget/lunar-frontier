extends RefCounted
## A single commissioning book on both sides of the crossing. Every spend,
## refund and departure opens its own review tied to the selected operation.
const Parts:=preload("res://scripts/frontier/orbit/voyage_parts.gd")
const Plate:=preload("res://scripts/frontier/orbit/voyage_print.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const TABS:=["Shipyard","Checks","Departure","Cameras"]
const VIEWS:={"station":"From Cairn","mission":"Mission control","surface":"Lunar settlement"}
const SHOTS:={"build":"Assembly gantry","dock":"Tanker docking","departure":"Mars departure"}
const COMMANDS:={"begin":"Start assembly","cancel":"Refund parts","dispatch":"Send to Mars","enlarge":"Expand yard"}
const TANKS:="Schedule paid Harrier deliveries at the lunar launch pad. Oriole carries construction supplies separately."

static func _title(v)->String:
	if v.departed:return "Bound for Mars"
	if v.sections==Parts.SECTIONS.size():return "Assembly complete"
	return "Fitting section %02d"%(v.sections+1) if v.job else "Next section   /   %02d"%(v.sections+1)

static func _clock(v)->String:
	var total:float=Parts.SECTIONS[v.sections].seconds
	return "%d / %d s"%[mini(floori(v.job.elapsed),int(total)),int(total)]

static func _section(b,i:int)->void:
	var o=b.w.orbit
	var v=o.voyage
	var bill:Dictionary=Parts.SECTIONS[i]
	var verb:="Supply plan"
	var aux:="Shuttle service"
	var note:="After section %02d"%i
	var badge:="%d s"%int(bill.seconds)
	var text:String=bill.note
	var tint:=Plate.SILVER
	var paid:bool=i<v.sections or (i==v.sections and not v.job.is_empty())
	if i<v.sections:
		note="Installed"
		badge="Fitted"
		verb="View ship"
		aux=""
		tint=Plate.MINT
	elif paid:
		var halt:String=v.delay()
		note="Work paused" if halt else "Assembly in progress"
		badge=_clock(v)
		verb="Watch build"
		aux="Review refund"
		tint=Plate.GOLD if halt else Plate.OX
		if halt:text=halt+". Check Utilities. Your paid parts are safe and work will resume automatically."
		else:text="Materials committed. Advance one watch at Cairn for a 120 s shift. A refund resets this section."
	elif i==v.sections:
		var issue:String=v.issue()
		note="Ready to fit" if not issue else "Assembly on hold"
		tint=Plate.MINT if not issue else Plate.GOLD
		if not issue:
			verb="Review build"
			aux="Supply plan"
		else:
			text=issue+"\n"+text
	if bill.bulk and not paid:
		text+="\nUse Supply plan for tank cells. Send each fluid separately."
	var title:="%02d    %s"%[i+1,bill.name]
	b.row("section/"+str(i),title,note,text,verb,aux,badge,tint,{"bill":bill,"paid":paid,"section":i})

static func _yard(b)->void:
	var v=b.w.orbit.voyage
	if v.yard>=v.YARDS.size():
		b.row("expanded","Shipyard expanded","All extensions fitted","The expanded yard remains in service alongside the lunar economy.","Station")
		return
	var part:Dictionary=v.YARDS[v.yard]
	b.row("expand","Expand shipyard",part.name,part.note,"Review expansion","Supply plan",
		"%d / %d"%[v.yard,v.YARDS.size()],Plate.OX,{"bill":part,"yard":v.yard})

static func _assembly(b)->void:
	var o=b.w.orbit
	var v=o.voyage
	var text:="Select the next section for its bill. Build a gantry on a pressure spine. Supply its racks by Oriole and make precision parts in Orbital industry."
	if v.departed:text="Halcyon has left lunar orbit. Continue operating Cairn, extend the shipyard or replay the departure."
	elif v.job:text="Assembly is under way. Watch the gantry or select the active section to review a refund."
	elif v.sections==5:text="All five sections are installed. Check propellant, turnaround and the resident watch before departure."
	var pause:String=v.delay()
	if pause:text=pause+". Restore service. Your progress is saved."
	b.row("overview","Halcyon","Work paused" if pause else _title(v),text,"Utilities" if pause else "Checks","Station",
		"%d / 5"%v.sections,Plate.GOLD if pause else Plate.OX)
	if v.departed:_yard(b)
	for i in Parts.SECTIONS.size():_section(b,i)
	b.row("freight","Shuttle service","Oriole   /   Cargo and tanks",
		"Open Route to set tank contents and both freight orders. Leave the return order clear of parts needed at Cairn.","Open","Stores")
	b.row("industry","Orbital industry","Lab   /   Workshop",
		"Float optical blanks and draw hollow fibre. Use fibre for the free-drift gauge and vacuum spindles.","Open","Stores")

static func _checks(b)->void:
	var o=b.w.orbit
	var v=o.voyage
	var reason:String="" if v.departed else v.hold()
	var text:="Departure recorded." if v.departed else reason if reason else "Select a viewing position in Departure, then review the launch."
	b.row("ready","Flight readiness","Mars transfer",text,"Cameras" if v.departed else "Departure","Station",
		"Complete" if v.departed else "Hold" if reason else "Clear",Plate.GOLD if reason else Plate.MINT)
	var rows:Array=v.checks()
	for i in rows.size():
		var test:Dictionary=rows[i]
		b.row("check/"+str(i),test.title,"Flight check   %02d"%(i+1),test.note,
			["Shipyard","Launch pad" if o.where=="moon" else "Station","Launch pad" if o.where=="moon" else "Station","Utilities","Departure"][i],
			"Station","Pass" if test.done else "Open",Plate.MINT if test.done else Plate.GOLD)
	var lunar:bool=o.where=="moon"
	b.row("fuel","Propellant deliveries","Harrier   /   Transfer tanks",TANKS,
		"Launch pad" if lunar else "Station","", "%d / 3"%v.fills(),Plate.MINT if v.fills()==3 else Plate.GOLD)

static func _depart(b)->void:
	var v=b.w.orbit.voyage
	if v.departed:
		b.row("watch/departure","Halcyon departed","Flight record","Replay the departure. The lunar settlement and Cairn remain available for continued play.","Replay","Shipyard")
		return
	var blocked:String=v.hold()
	for view:String in VIEWS:
		var text:="Follow the departure from this camera. The viewing position does not move your pilot."
		if blocked:text=blocked+"\n"+text
		b.row("launch/"+view,VIEWS[view],"Mars departure   /   Viewing position",text,
			"Checks" if blocked else "Review departure","Shipyard","Hold" if blocked else "Ready",Plate.GOLD if blocked else Plate.MINT)

static func _cameras(b)->void:
	var v=b.w.orbit.voyage
	for shot:String in SHOTS:
		var text:="Inspect the hull under construction."
		if shot=="dock":text="Follow a Harrier transfer at the orbital coupling."
		if shot=="departure":text="Watch Halcyon clear the gantry and light its engines."
		if shot=="departure" and not v.departed:
			b.row("preview",SHOTS[shot],"Awaiting departure","The departure recording becomes available after dispatch.","Departure")
		else:
			b.row("watch/"+shot,SHOTS[shot],"Cairn   /   Camera",text,"View")

static func _block(v,t:Dictionary)->String:
	var changed:="Shipyard changed. Return to the current order."
	match t.op:
		"begin":
			if v.departed or v.sections!=t.index or v.job:return changed
			return v.issue()
		"cancel":
			if v.departed or v.sections!=t.index or not v.job or v.job.elapsed<t.elapsed:return changed
		"dispatch":
			if v.departed or not t.view in VIEWS:return changed
			return v.hold()
		"enlarge":
			if not v.departed or v.yard!=t.index or v.yard>=v.YARDS.size():return changed
		_:return changed
	return ""

static func _review(b,t:Dictionary)->void:
	var v=b.w.orbit.voyage
	var reason:=_block(v,t)
	var title:="Mars departure"
	var note:="Review   /   "+str(VIEWS.get(t.view,""))
	var body:="Release Halcyon for Mars. This dispatch is permanent. The colony continues in free play."
	var d:={}
	if t.op!="dispatch":
		var yard:bool=t.op=="enlarge"
		var bill:Dictionary=v.YARDS[t.index] if yard else Parts.SECTIONS[t.index]
		title=bill.name
		d={"bill":bill,"refund":t.op=="cancel"}
		note="Review   /   Materials from Cairn"
		body="Spend the listed materials to expand the orbital shipyard."
		if t.op=="begin":
			body="Commit these supplies from the station to a %d s assembly job. Only one section can be fitted at a time."%int(bill.seconds)
		elif t.op=="cancel":
			note="Review   /   Return to Cairn"
			body="Stop assembly and return these materials to the station. All progress on this section will be lost."
	if reason:body=reason+"\n"+body
	b.heading("Confirm order","Halcyon   /   "+COMMANDS[t.op],[],false)
	b.row("confirm",title,note,body,COMMANDS[t.op] if not reason else "Back","Keep current" if not reason else "",
		"Hold" if reason else "Review",Plate.GOLD,d)

static func populate(b)->void:
	if b.context.has("ticket"):
		_review(b,b.context.ticket)
		return
	var v=b.w.orbit.voyage
	b.heading("Mars programme","Halcyon   /   "+_title(v),TABS,false)
	match b.tab:
		0:_assembly(b)
		1:_checks(b)
		2:_depart(b)
		3:_cameras(b)

static func _ask(b,op:String,index:int,view:="")->void:
	var job:Dictionary=b.w.orbit.voyage.job
	var t:={"op":op,"index":index,"elapsed":job.get("elapsed",0.),"view":view}
	b.child("orbit",{"mode":"voyage","id":b.subject(),"ticket":t})

static func _commit(b,e:Dictionary)->void:
	var t:Dictionary=b.context.ticket
	var v=b.w.orbit.voyage
	var err:=_block(v,t)
	if not err and e.verb!=COMMANDS[t.op]:err="Review the current order."
	if not err:
		match t.op:
			"begin":err=v.begin()
			"cancel":err=v.cancel()
			"enlarge":err=v.enlarge()
			"dispatch":
				err=v.dispatch(t.view)
				if not err:return
	if err:
		b.rebuild()
		b.tip(err)
	else:
		b.back()
		b.tip({"begin":"Assembly started","cancel":"Materials refunded","enlarge":"Shipyard expanded"}[t.op])

static func invoke(b,id:String,aux:bool)->void:
	var e:Dictionary=b.current()
	if not e or id!=e.id:return
	var action:String=e.aux if aux else e.verb
	var v=b.w.orbit.voyage
	var uid:int=b.subject()
	match action:
		"Back","Keep current":b.back()
		"Station":b.child("orbit",{"mode":"station","id":uid})
		"Utilities":b.child("orbit",{"mode":"utilities","id":uid})
		"Stores":b.child("orbit",{"mode":"stock","id":uid})
		"Launch pad":
			var pad:int=b.w.port._pad(uid)
			if pad:b.child("port",{"id":pad})
			else:b.w.port.open_checklist(b,0)
		"Shipyard":b.change_tab(-b.tab)
		"Checks":b.change_tab(1-b.tab)
		"Departure":b.change_tab(2-b.tab)
		"Cameras":b.change_tab(3-b.tab)
		"Open","Shuttle service":b.child("orbit",{"id":uid,"mode":"exchange" if id=="industry" else "port"})
		"Supply plan":
			if e.details.has("yard"):b.child("orbit",{"mode":"resupply","id":uid,"yard":e.details.yard})
			else:b.child("orbit",{"mode":"resupply","id":uid,"section":e.details.section})
		"Review build":_ask(b,"begin",e.details.section)
		"Review refund":_ask(b,"cancel",e.details.section)
		"Review expansion":_ask(b,"enlarge",e.details.yard)
		"Review departure":_ask(b,"dispatch",v.sections,id.get_slice("/",1))
		"Watch build","View ship","View","Replay":
			var err:String=v.watch(id.get_slice("/",1) if id.begins_with("watch/") else "build")
			if err:b.tip(err)
		_:
			if id=="confirm" and not aux and b.context.has("ticket"):_commit(b,e)

static func _bill(b,r:Rect2,d:Dictionary)->float:
	var bill:Dictionary=d.bill
	var keys:Array=bill.stock.keys()+bill.bulk.keys()
	var height:=minf(46.,(r.size.y-163.)/maxi(1,keys.size()))
	var settled:bool=d.get("paid",false) or d.get("refund",false)
	var width:=r.size.x
	var columns:=[.49,.68,.83,.985]
	var names:=["Component","Source","Bill","Refund" if d.get("refund",false) else "Used" if settled else "Here","Short"]
	var p:=r.position
	b.draw_rect(Rect2(p,Vector2(width,39.)),D.DARK)
	D.fit(b,p+Vector2(12,19),names[0],21,width*.36,D.LIGHT,b.strong)
	for j in 4:
		D.fit(b,p+Vector2(width*columns[j],19),names[j+1],20,width*.143,D.SILVER,b.strong,1.)
	for i in keys.size():
		var key:String=keys[i]
		var fluid:bool=bill.bulk.has(key)
		var need:int=(bill.bulk if fluid else bill.stock)[key]
		var have:int=(b.w.orbit.bulk if fluid else b.w.orbit.dry()).get(key,0)
		var missing:=maxi(0,need-have)
		var pos:=p+Vector2.DOWN*(39.+height*i)
		var side:=minf(38.,height-5.)
		b.draw_rect(Rect2(pos,Vector2(width,height)),D.LIGHT if i%2 else D.PAPER)
		D.Parts.draw(b,key,Rect2(pos+Vector2(3.,(height-side)*.5),Vector2.ONE*side))
		var centre:=pos+Vector2.DOWN*(height*.5)
		D.fit(b,centre+Vector2.RIGHT*(side+10.),b.w.item(key),21,width*.37-side-10.,D.INK,b.strong)
		var store:="Tank" if fluid else "Rack"
		if key in ["apex_glass","drift_meter","hollow_fibre"]:store="Lab"
		elif key=="vacuum_spindle":store="Shop"
		var numbers:=[store,str(need),str(need if settled else have),"—" if settled else str(missing)]
		for j in 4:
			var ink:=D.RED if j==3 and missing and not settled else D.GREEN if j==3 else D.NOTE
			D.fit(b,centre+Vector2.RIGHT*(width*columns[j]),numbers[j],22,width*.14,ink,b.strong,1.)
	return 51.+height*keys.size()

static func draw(b,r:Rect2,e:Dictionary)->void:
	if not e:return
	var v=b.w.orbit.voyage
	var d:Dictionary=e.details
	var status:String=e.readout
	if d.has("section") and d.section==v.sections and v.job:status=_clock(v)
	D.heading(b,r,e.note,e.name,status,D.GREEN if e.tint==Plate.MINT else D.NOTE)
	var a:=r.grow_individual(0.,-132.,0.,0.)
	var text:String=e.description
	if d.has("bill"):
		var count:int=d.bill.stock.size()+d.bill.bulk.size()
		if a.size.y>=163.+count*29.:
			var shift:=_bill(b,a,d)
			a=a.grow_individual(0.,-shift,0.,0.)
		else:
			text="Rack   "+b.w.goods(d.bill.stock)+"\n"+text
			if d.bill.bulk:text="Tank   "+b.w.goods(d.bill.bulk)+"\n"+text
	else:
		var height:=minf(a.size.x*210./580.,a.size.y-145.)
		if height>=158.:
			Plate.draw(b,Rect2(a.position,Vector2(a.size.x,height)),v.sections,v.fills(),b.w.elapsed,not v.departed)
			a=a.grow_individual(0.,-height-12.,0.,0.)
	if v.job and e.id=="overview":
		var ratio:=clampf(v.job.elapsed/Parts.SECTIONS[v.sections].seconds,0.,1.)
		D.rule(b,a.position,a.size.x,Plate.STEEL,7.)
		D.rule(b,a.position,a.size.x*ratio,D.RED if v.delay() else D.GREEN,7.)
		a=a.grow_individual(0.,-16.,0.,0.)
		text=_clock(v)+"   /   "+text
	D.note(b,a,text,23,D.INK)
