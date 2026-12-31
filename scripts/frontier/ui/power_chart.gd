extends RefCounted
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")
## Actual generation and storage now, and a steady-load planning projection.
const Outlook:=preload("res://scripts/frontier/industry/outlook.gd")
const GREEN:=Color("79e2ca")
const BLUE:=Color("88bdfa")
const GOLD:=Color("ffb575")
const RED:=Color("ff8576")
const FOREST:=Color("096450")
const OCHRE:=Color("924119")
const COBALT:=Color("265c89")
var _key:=[]
var _series:={}

func invalidate()->void:
	_key=[]

func _local(w:Node,id:int,bus:Dictionary)->Dictionary:
	if bus.members.size()!=1 or not w.hab.state.has(id) or w.works.sites[id].kind not in ["hearth","air_plant"]:return {}
	return {"charge":w.hab.state[id].charge/3600.,"capacity":w.hab.CHARGE_MAX/3600.}

func rows(b)->void:
	var w:Node=b.w
	b.heading("Power forecast","Operations   /   "+w.sector(),["Next 6 minutes","Full cycle   ·   36 min"])
	var grids:=[]
	for bus in w.net.grid.networks.values():
		if not bus.has("generation"):continue
		var closest:=INF
		var site:=0
		for uid in bus.members:
			if not uid in w.works.sites:continue
			var dist:float=w.actor.position.distance_to(w.works.sites[uid].pos)
			if dist<closest:
				site=uid
				closest=dist
		if site!=0:grids.append({"id":site,"near":closest,"bus":bus})
	grids.sort_custom(func(a,c):return a.near<c.near)
	for g in grids:
		var bus:Dictionary=g.bus
		var label:="Grid %03d    /    %s"%[bus.id,w.works.cards[w.works.sites[g.id].kind].name]
		var desc:="%.2f kW supply   ·   %.2f kW load   ·   %.0f m"%[bus.generation,bus.request,g.near]
		var status:="ONLINE"
		var ink:=GREEN
		var local:=_local(w,g.id,bus)
		if local.get("charge",0.)>.001:
			status="CABIN"
			ink=BLUE
			desc="%.2f kWh backup   ·   %.2f kW load   ·   %.0f m"%[local.charge,bus.request,g.near]
		elif not bus.shed.is_empty():
			status="SHED" if bus.served>.001 else "OUTAGE"
			ink=RED
		elif not bus.standby.is_empty():
			status="%d HELD"%bus.standby.size()
			ink=BLUE
		elif bus.request+bus.loss>bus.generation+.001:
			status="RESERVE"
			ink=GOLD
		elif bus.generation<=0. and bus.request<=0.:
			status="IDLE"
			ink=b.SUB
		b.row(str(g.id),label,desc,"","Equipment","Mark nearest",status,ink)

func loads(b)->void:
	var w:Node=b.w
	var root:int=b.subject()
	if not w.net.machines.has(root):return
	var bus:Dictionary=w.net.grid.networks.get(w.net.machines[root].bus,{})
	if bus.is_empty():return
	b.heading("Grid %03d"%bus.id,"Electrical equipment",["All","Loads","Sources","Banks"])
	var nodes:Array=bus.members.duplicate()
	nodes.sort_custom(func(a,c):
		var u:Dictionary=w.net.machines[a]
		var v:Dictionary=w.net.machines[c]
		if u.powered!=v.powered:return not u.powered
		return u.kw>v.kw if u.priority==v.priority else u.priority<v.priority)
	for uid in nodes:
		if not uid in w.works.sites:continue
		var m:Dictionary=w.net.machines[uid]
		var source:bool=uid in bus.sources or uid in bus.cells
		var bank:bool=uid in bus.stores
		if b.tab==1 and (source or bank) or b.tab==2 and not source or b.tab==3 and not bank:continue
		var name:="%03d    %s"%[uid,w.works.cards[w.works.sites[uid].kind].name]
		var distance:float=w.actor.position.distance_to(m.pos)
		var display:="%.2f kW"%(m.generation if source else m.kw)
		if bank:display="%.2f kWh"%m.charge
		var local:=_local(w,uid,bus)
		var backup:float=w.works.backup_kwh(uid)
		if backup>0.:local={"charge":backup,"capacity":w.hab.CHARGE_MAX/3600.}
		var on_backup:bool=backup>0.
		var note:="%s   /   %.0f m"%["Cabin backup" if on_backup else m.status,distance]
		var guidance:=""
		var detail:="Priority %d   ·   %.1f °C\n\n"%[m.priority,m.heat]
		if bank:
			var spec:Array=w.net.Grid.STORAGE[m.kind]
			detail+="Storage   %.2f / %.2f kWh\nDraw   %.2f kW   ·   %.2f kW rated\n"%[m.charge,spec[0],w.net.grid.bank_draw(uid),spec[2]]
			if m.kind=="battery" and not m.tripped and m.enabled and m.commissioned and m.charge+spec[3]<=spec[0]+.00001:
				var cells:int=w.pilot.cargo.get("cell",0)
				guidance+="\nRecharge from generation or fit a cell beside this bank.\nOperation → Emergency input   ·   +%.2f kWh\n%d portable cell%s carried"%[spec[3],cells,"" if cells==1 else "s"]
		if source:detail+="Generating   %.2f kW\n"%m.generation
		if not bank and not source:detail+="Requested   %.2f kW\nSupplied   %.2f kW\n"%[m.kw,m.kw if m.powered else 0.]
		if on_backup:
			detail="Cabin backup in use\nStored    %.2f kWh\nLoad    %.2f kW\n"%[local.charge,m.kw]
			guidance="\nWire a generator to recharge the reserve."
		elif uid in bus.shed:guidance+="\nLoad shed. Priority 0 stays on longest. Check available output and cable limits. Change priority at the station's Service tab."
		elif uid in bus.standby:guidance="Automatic pause. The drive will restart when conditions allow. Adjust at Service → Automatic loads."
		if not m.enabled:guidance+="\nBreaker is open. Close it at the station to reconnect."
		b.row(str(uid),name,note,detail+guidance,"Mark","Inspect" if distance<=10. else "",display,
			BLUE if on_backup else RED if uid in bus.shed else GREEN if m.powered else b.SUB,
			{"local":local,"source":source,"bank":bank,"guidance":guidance.strip_edges()})

func _plot(b,box:Rect2,s:Dictionary)->void:
	var peak:=maxf(2.,ceilf(s.peak*1.12))
	var edge:float=box.end.y
	var origin:Vector2=box.position
	var n:int=s.generation.size()-1
	var dx:float=box.size.x/n
	var dy:float=box.size.y/peak
	b.draw_rect(box,S.DEEP)
	var line:=PackedVector2Array()
	var storage:=PackedVector2Array()
	var load_line:=PackedVector2Array()
	for i in n+1:
		var x:=origin.x+i*dx
		var y:float=edge-s.generation[i]*dy
		var top_left:=Vector2(x,origin.y)
		if i<n:
			if s.storm[i]:b.draw_rect(Rect2(top_left,Vector2(dx+.2,box.size.y)),Color("eb995e32"))
			if s.deficit[i]:b.draw_rect(Rect2(top_left,Vector2(dx+.2,box.size.y)),Color("e15d5444"))
			elif s.deferred[i]>.0001:b.draw_rect(Rect2(top_left,Vector2(dx+.2,6.)),BLUE)
			b.draw_rect(Rect2(x,y,dx,edge-y),Color("60c8b526"))
		if i>0:line.append(Vector2(x,line[-1].y))
		line.append(Vector2(x,y))
		if i>0:load_line.append(Vector2(x,load_line[-1].y))
		load_line.append(Vector2(x,edge-s.demand[i]*dy))
		if s.capacity>0.:storage.append(Vector2(x,edge-s.reserve[i]/s.capacity*box.size.y))
	for i in 5:
		var x:=origin.x+box.size.x*.25*i
		b.line(Vector2(x,origin.y),Vector2(x,edge),Color("40606d88"),1.)
		var sec:int=s.span*i/4
		var caption:="NOW" if i==0 else "+%d:%02d"%[sec/60,sec%60]
		b.copy(Vector2(x,edge+23),caption,18,S.SECOND,b.SMALL,0. if i==0 else 1. if i==4 else .5)
	for i in 3:
		var p:=Vector2(origin.x,edge-box.size.y*.5*i)
		b.line(p,p+Vector2(box.size.x,0),Color("4b697c87"),1.)
		S.fit(b,p-Vector2(11.,0.),"%.1f"%(peak*.5*i),18,61.,S.SECOND,b.SMALL,1.,16)
		if s.capacity>0.:b.copy(p+Vector2(box.size.x+11.,0),"%d%%"%(i*50),17,BLUE,b.SMALL)
	b.draw_polyline(line,GREEN,2.6,true)
	if storage.size()>1:b.draw_polyline(storage,BLUE,2.5,true)
	b.draw_polyline(load_line,GOLD,2.5,true)

func draw(b,rect:Rect2,entry:Dictionary)->void:
	var w:Node=b.w
	var id:=int(entry.id)
	if not w.net.machines.has(id):return
	var m:Dictionary=w.net.machines[id]
	var bus:Dictionary=w.net.grid.networks.get(m.bus,{})
	if not bus.has("request"):return
	var carried:int=w.pilot.cargo.get("cell",0)
	var signature:=[id,b.tab,m.bus,w.net.revision,w.geo.revision,floori(w.net.clock/2.),bus.request,bus.shed.duplicate(),bus.standby.duplicate(),bus.discharge,carried]
	if signature!=_key:
		_series=Outlook.sample(w.net,id,w.sunlight,360 if b.tab==0 else 2160,_local(w,id,bus))
		if not _series.is_empty():_series.diagnosis=w.net.grid.recovery(w.net,bus,carried)
		_key=signature
	if _series.is_empty():return
	var s:=_series
	var width:=rect.size.x
	var count:="%d stations"%bus.members.size() if bus.members.size()>1 else "Standalone"
	var details:="%.2f / %.2f kW served   ·   %.2f kW loss"%[bus.served,bus.request,bus.loss]
	if s.local:details="Off-grid air system   ·   %.2f kW load"%bus.request
	D.heading(b,rect,details,"Grid %03d"%bus.id,count)
	var names:=["Generation","Demand","Reserve"]
	var amounts:=["%.2f kW"%bus.generation,"%.2f kW"%s.kw,"%.0f%%"%(100.*s.stored/s.capacity) if s.capacity>0. else "None"]
	_meters(b,Rect2(rect.position+Vector2.DOWN*135.,Vector2(width,77.)),names,amounts,[FOREST,OCHRE,COBALT if s.capacity>0. else D.NOTE])
	var h:=clampf(rect.size.y-565.,183.,352.)
	var display:=Rect2(rect.position+Vector2.DOWN*229.,Vector2(width,h))
	b.draw_rect(display,D.DARK)
	var plot:=display.grow_individual(-87.,-28.,-78. if s.capacity>0. else -22.,-50.)
	_plot(b,plot,s)
	var p:=Vector2(display.position.x,display.end.y+37.)
	var d:Dictionary=s.diagnosis
	var reserve:="%.2f / %.2f kWh   ·   draw %.2f / %.2f kW"%[d.stored,d.capacity,d.draw,bus.discharge]
	if s.local:reserve="Cabin backup   %.2f / %.2f kWh"%[s.stored,s.capacity]
	elif s.capacity==0.:reserve="No active banks   ·   store surplus for shade"
	D.fit(b,p,reserve,22,width,COBALT,b.strong)
	var margin:="Headroom   %+.2f kW   ·   %.2f kW bank rating"%[d.margin,d.rating]
	if bus.bank_in+bus.accessory>.001:margin="Headroom   %+.2f kW   ·   %.2f kW charging"%[d.margin,bus.bank_in+bus.accessory]
	if not s.local:D.fit(b,p+Vector2(0,32),margin,20,width,D.INK)
	p.y+=33.
	var title:="Within forecast capacity"
	var hint:="Peak temperature about %.0f °C at current loads."%s.peak_heat
	var next:=""
	var ink:=FOREST
	if s.local:
		ink=COBALT if s.stored>.001 else D.RED
		title="Reserve empty"
		if s.stored>.001:title="Cabin power   ·   "+w.daylight.time_text(s.stored*3600./maxf(.001,s.kw))+" left"
		hint="Connect external power or fit a portable cell."
	elif not bus.shed.is_empty():
		ink=D.RED
		title=d.shed+"   ·   P0 served first"
		hint=d.action
		next=d.note
	elif s.trip>=0. and (s.shortfall<0. or s.trip<=s.shortfall):
		ink=D.RED
		title="Station %03d    /    "%s.trip_id+("Thermal trip" if s.trip==0. else "Trip risk in about "+w.daylight.time_text(s.trip))
		hint="Add cooling or reduce the drive speed."
	elif s.shortfall>=0.:
		ink=OCHRE
		title="Supply gap in "+w.daylight.time_text(s.shortfall)
		hint="Red bands show a deficit at the current load."
	elif not bus.standby.is_empty():
		ink=COBALT
		title="Automatic pause    /    %.2f kW held"%bus.deferred_kw
		hint="Blue marks along the top show when drives wait."
	elif s.hold>=0.:
		ink=COBALT
		title="Automatic pause in about "+w.daylight.time_text(s.hold)
		hint="Blue marks along the top show when drives wait."
	if s.conditional and next.is_empty():next="Fuel cells use only reactants already on site."
	D.rule(b,p+Vector2(0,15),width)
	D.fit(b,p+Vector2(0,44),title,24,width,ink,b.strong)
	D.fit(b,p+Vector2(0,77),hint,20,width,D.INK)
	var sky:String=w.daylight.explain(w,id).split("\n")[0]
	var event:float=w.net.event_in()
	sky+="   ·   "+("Storm now" if event<=0. else "Storm in "+w.daylight.time_text(event))
	if not next.is_empty():D.fit(b,p+Vector2(0,106),next,19,width,D.NOTE)
	D.fit(b,p+Vector2(0,142),sky,20,width,D.NOTE)
	F.actions(b,rect,entry)

func _meters(b,r:Rect2,labels:Array,values:Array,colours:Array)->void:
	var width:=r.size.x/3.
	for i in 3:
		var slot:=Rect2(r.position+Vector2.RIGHT*i*width,Vector2(width-4.,r.size.y))
		if i:b.draw_rect(Rect2(slot.position+Vector2.DOWN*4.,Vector2(1.6,slot.size.y-8.)),D.RULE)
		var mid:=slot.get_center()
		D.fit(b,mid-Vector2(0,17.),labels[i],20,width-22.,D.NOTE,null,.5)
		D.fit(b,mid+Vector2(0,15.),values[i],30,width-22.,colours[i],D.TITLE,.5)

func station_note(w:Node,m:Dictionary)->String:
	var notice:=""
	if not m.enabled:notice="Breaker open. Close it under Service to reconnect."
	elif m.tripped:notice="Waiting for a safe restart below 45 °C."
	elif not m.commissioned:notice="Commissioning in progress."
	elif m.kind in w.daylight.SOLAR:notice=w.daylight.explain(w,m.id)
	elif m.kind=="fuel_cell":
		if m.stock.get("water",0)>=12:notice="Water outlet full. Empty it to use another fuel pair."
		else:notice="Runs on demand. Available fuel pairs    %d"%mini(m.stock.get("hydrogen",0),m.stock.get("oxygen",0))
	elif m.kind=="receiver":
		var phase:=fposmod(w.net.clock,420.)
		if w.net.Grid.event_in(w.net.clock)==0.:notice="Orbital relay offline during solar events."
		elif m.generation>0.:notice="Pass ends in "+w.daylight.time_text(148.-phase)
		else:notice="Next pass in "+w.daylight.time_text(420.-phase)
	elif m.kind=="fission":notice="Keep a radiator online to prevent thermal trips."
	elif m.kind in w.net.Grid.Plant.KINDS:notice=w.net.cards[m.kind].description
	elif m.kind in w.net.Grid.STORAGE:
		var limits:Array=w.net.Grid.STORAGE[m.kind]
		notice="Accepts up to %.1f kW    /    %.0f%% charge efficiency"%[limits[1],limits[3]*100.]
	return notice

func station(b,m:Dictionary)->void:
	var w:Node=b.w
	var source:bool=m.kind in w.net.Grid.RATED
	var bank:bool=m.kind in w.net.Grid.STORAGE
	var notice:=station_note(w,m)
	var output:="%.2f kW"%m.generation if source else "%.2f kWh"%m.charge
	var detail:="Generating    "+output if source else "Stored    "+output
	if notice!="":detail+="\n\n"+notice
	var label:="Power generation" if source else "Energy storage"
	if source and bank:label="Solar and storage"
	b.row("config",label,m.status,detail,"Inspect power","",output,b.OKAY if m.powered else b.WARN,
		{"unit":m.id,"local":{},"source":source,"bank":bank,"guidance":notice})

func equipment(b,r:Rect2,e:Dictionary,notes:Callable)->bool:
	var w:Node=b.w
	if b.page=="station" and not e.details.has("unit"):return false
	var id:int=e.details.unit if b.page=="station" else int(e.id)
	if not w.net.machines.has(id) or not e.details.has("source"):return false
	var m:Dictionary=w.net.machines[id]
	var bus:Dictionary=w.net.grid.networks.get(m.bus,{})
	if not bus.has("request"):return false
	var source:bool=e.details.source
	var bank:bool=e.details.bank
	var local:Dictionary=e.details.local
	var backup:bool=local.get("charge",0.)>.001
	D.heading(b,r,"Grid %03d    /    Station %03d"%[bus.id,id] if b.page=="station" else b.title,e.name,e.readout)
	r=r.grow_individual(0,-140.,0,0)
	var side:=clampf(r.size.y*.394,173.,268.)
	var drawing:=Rect2(r.position,Vector2.ONE*side)

	var design:String=w.works.sites.get(id,{}).get("kind",m.kind)
	if design in S.Prints.ORDER:S.Prints.draw(b,design,drawing.grow(-5.))
	else:S.Marks.draw(b,"power",drawing.grow(-25.),D.INK)
	var p:=Vector2(drawing.end.x+26.,drawing.get_center().y)
	var width:=r.end.x-p.x
	var hue:=D.RED if id in bus.shed or m.tripped else (COBALT if backup else FOREST if m.powered else OCHRE)
	D.fit(b,p-Vector2(0.,53.),w.works.cards.get(design,{}).get("name",e.name),33,width,D.INK,D.TITLE)
	D.fit(b,p-Vector2(0.,3.),e.note,23,width,hue,b.strong)
	var priority:="Priority %d    /    %.1f °C"%[m.priority,m.heat]
	D.fit(b,p+Vector2(0.,44.),priority,22,width,D.NOTE)
	var rail:=Rect2(r.position.x,drawing.end.y+24.,r.size.x,clampf(r.size.y*.155,76.,96.))
	var supplied:float=m.kw if m.powered else 0.
	var labels:=["Requested","Supplied","Grid loss"]
	var values:=["%.2f kW"%m.kw,"%.2f kW"%supplied,"%.2f kW"%bus.loss]
	var colours:=[OCHRE,hue,D.NOTE]
	var meter:=hue
	var percent:float=supplied/maxf(.001,m.kw)
	var caption:="Demand supplied" if m.kw>0. else "No demand"
	var detail:="Grid %03d    /    %.2f kW served of %.2f kW requested"%[bus.id,bus.served,bus.request]
	if backup:
		labels=["Stored","Capacity","Load"]
		values=["%.2f kWh"%local.charge,"%.2f kWh"%local.capacity,"%.2f kW"%m.kw]
		colours=[COBALT,D.INK,OCHRE]
		meter=COBALT
		percent=local.charge/local.capacity
		caption="Cabin backup"
		detail="Cabin reserve feeds life support only"
	elif bank:
		var spec:Array=w.net.Grid.STORAGE[m.kind]
		labels=["Stored","Generation" if source else "Capacity","Discharge"]
		values=["%.2f kWh"%m.charge,"%.2f kW"%m.generation if source else "%.2f kWh"%spec[0],"%.2f kW"%w.net.grid.bank_draw(id)]
		colours=[COBALT,D.INK,OCHRE]
		meter=COBALT
		percent=m.charge/spec[0]
		caption="Charge level"
		detail="%.2f kWh capacity    /    %.2f kW rated discharge"%[spec[0],spec[2]]
	elif source:
		labels=["Generation","Grid output","Demand"]
		values=["%.2f kW"%m.generation,"%.2f kW"%bus.generation,"%.2f kW"%bus.request]
		colours=[FOREST,D.INK,OCHRE]
		meter=FOREST
		if b.page=="station":
			var rated:float=w.net.Grid.RATED[m.kind]
			percent=m.generation/rated
			caption="Output    /    %.2f kW rated"%rated
			if bus.members.size()==1:detail="No outgoing cable. Connect a machine or bank."
		else:
			percent=m.generation/maxf(.001,bus.generation)
			caption="Share of grid output"
	_meters(b,rail,labels,values,colours)
	var pos:=Vector2(r.position.x,rail.end.y+39.)
	b.copy(pos,caption,22,D.INK,b.strong)
	b.copy(pos+Vector2.RIGHT*r.size.x,"%.0f%%"%(percent*100.),22,meter,b.strong,1.)
	F.band(b,Rect2(pos+Vector2.DOWN*25.,Vector2(r.size.x,12.)),percent,meter,24)
	D.fit(b,pos+Vector2.DOWN*74.,detail,22,r.size.x,D.INK)
	var start:=pos.y+109.
	var body:=Rect2(r.position.x,start,r.size.x,r.end.y-start)
	notes.call(b,body,station_note(w,m) if b.page=="station" else e.details.guidance)
	return true
