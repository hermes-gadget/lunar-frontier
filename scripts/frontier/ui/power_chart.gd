extends RefCounted
## Actual generation and storage now, and a steady-load planning projection.
const Outlook:=preload("res://scripts/frontier/industry/outlook.gd")
const GREEN:=Color("79e2ca")
const BLUE:=Color("88bdfa")
const GOLD:=Color("ffb575")
const RED:=Color("ff8576")
var _key:=[]
var _series:={}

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
		var on_backup:bool=local.get("charge",0.)>.001
		var note:="%s   /   %.0f m"%["Cabin backup" if on_backup else m.status,distance]
		var detail:="Priority %d   ·   %.1f °C\n\n"%[m.priority,m.heat]
		if bank:
			var spec:Array=w.net.Grid.STORAGE[m.kind]
			detail+="Storage   %.2f / %.2f kWh\nDraw   %.2f kW   ·   %.2f kW rated\n"%[m.charge,spec[0],w.net.grid.bank_draw(uid),spec[2]]
			if m.kind=="battery" and not m.tripped and m.enabled and m.commissioned and m.charge+spec[3]<=spec[0]+.00001:
				detail+="\nRecharge from generation or fit a cell beside this bank.\nOperation → Emergency input   ·   +%.2f kWh\n%d portable cells carried"%[spec[3],w.pilot.cargo.get("cell",0)]
		if source:detail+="Generating   %.2f kW\n"%m.generation
		if not bank and not source:detail+="Requested   %.2f kW\nSupplied   %.2f kW\n"%[m.kw,m.kw if m.powered else 0.]
		if on_backup:detail="Cabin backup in use\nStored    %.2f kWh\nLoad    %.2f kW\n\nWire a generator to recharge the reserve."%[local.charge,m.kw]
		elif uid in bus.shed:detail+="\nLoad shed. Priority 0 stays on longest. Check available output and cable limits. Change priority at the station's Service tab."
		if not m.enabled:detail+="\nBreaker is open. Close it at the station to reconnect."
		b.row(str(uid),name,note,detail,"Mark","Inspect" if distance<=10. else "",display,BLUE if on_backup else RED if uid in bus.shed else GREEN if m.powered else b.SUB)

func _plot(b,box:Rect2,s:Dictionary)->void:
	var peak:=maxf(2.,ceilf(s.peak*1.12))
	var edge:float=box.end.y
	var origin:Vector2=box.position
	var n:int=s.generation.size()-1
	var dx:float=box.size.x/n
	var dy:float=box.size.y/peak
	b.draw_rect(box,Color("07131d"))
	var line:=PackedVector2Array()
	var storage:=PackedVector2Array()
	for i in n+1:
		var x:=origin.x+i*dx
		var y:float=edge-s.generation[i]*dy
		var top_left:=Vector2(x,origin.y)
		if i<n:
			if s.storm[i]:b.draw_rect(Rect2(top_left,Vector2(dx+.2,box.size.y)),Color("eb995e32"))
			if s.deficit[i]:b.draw_rect(Rect2(top_left,Vector2(dx+.2,box.size.y)),Color("e15d5444"))
			b.draw_rect(Rect2(x,y,dx,edge-y),Color("60c8b526"))
		if i>0:line.append(Vector2(x,line[-1].y))
		line.append(Vector2(x,y))
		if s.capacity>0.:storage.append(Vector2(x,edge-s.reserve[i]/s.capacity*box.size.y))
	for i in 5:
		var x:=origin.x+box.size.x*.25*i
		b.line(Vector2(x,origin.y),Vector2(x,edge),Color("40606d88"),1.)
		var sec:int=s.span*i/4
		var caption:="NOW" if i==0 else "+%d:%02d"%[sec/60,sec%60]
		b.copy(Vector2(x,edge+23),caption,17,b.SUB,b.SMALL,0. if i==0 else 1. if i==4 else .5)
	for i in 3:
		var p:=Vector2(origin.x,edge-box.size.y*.5*i)
		b.line(p,p+Vector2(box.size.x,0),Color("4b697c87"),1.)
		b.copy(p-Vector2(12,0),"%.1f"%(peak*.5*i),16,b.SUB,b.SMALL,1.)
	b.draw_polyline(line,GREEN,2.6,true)
	if storage.size()>1:b.draw_polyline(storage,BLUE,2.5,true)
	var pos:=Vector2(origin.x,edge-s.kw*dy)
	b.line(pos,pos+Vector2(box.size.x,0),GOLD,2.5)

func draw(b,rect:Rect2,entry:Dictionary)->void:
	var w:Node=b.w
	var id:=int(entry.id)
	if not w.net.machines.has(id):return
	var m:Dictionary=w.net.machines[id]
	var bus:Dictionary=w.net.grid.networks.get(m.bus,{})
	if not bus.has("request"):return
	var carried:int=w.pilot.cargo.get("cell",0)
	var signature:=[id,b.tab,m.bus,w.net.revision,w.geo.revision,floori(w.net.clock/2.),bus.request,bus.shed.duplicate(),bus.discharge,carried]
	if signature!=_key:
		_series=Outlook.sample(w.net,id,w.sunlight,360 if b.tab==0 else 2160,_local(w,id,bus))
		if not _series.is_empty():_series.recovery=w.net.grid.recovery(w.net,bus,carried)
		_key=signature
	if _series.is_empty():return
	var s:=_series
	var p:=rect.position+Vector2(29,32)
	var width:=rect.size.x-58
	b.clipped(p,"Grid %03d   /   "%bus.id+("%d stations"%bus.members.size() if bus.members.size()>1 else "Standalone"),28,width,b.PAPER,b.strong)
	var details:="%.2f / %.2f kW served   ·   %.2f kW line loss"%[bus.served,bus.request,bus.loss]
	if s.local:details="Off-grid air system   ·   %.2f kW load"%bus.request
	b.clipped(p+Vector2(0,40),details,19,width,b.TEXT)
	for i in 3:
		var x:=p+Vector2(width*[0.,.37,.64][i],86)
		var label:String=["SUPPLY kW","LOAD kW","RESERVE %"][i]
		if i!=2 or s.capacity>0.:b.copy(x,label,18,[GREEN,GOLD,BLUE][i],b.SMALL)
	var h:=clampf(rect.size.y-482.,100.,245.)
	_plot(b,Rect2(p+Vector2(52,116),Vector2(width-52,h)),s)
	p.y+=h+174.
	var d:Dictionary=s.recovery
	var reserve:="%.2f / %.2f kWh   ·   draw %.2f / %.2f kW"%[d.stored,d.capacity,d.draw,bus.discharge]
	if s.local:reserve="Cabin backup   %.2f / %.2f kWh"%[s.stored,s.capacity]
	elif s.capacity==0.:reserve="No active banks   ·   store surplus for shade"
	b.clipped(p,reserve,21,width,BLUE,b.strong)
	var margin:="Headroom   %+.2f kW   ·   %.2f kW bank rating"%[d.margin,d.rating]
	if bus.bank_in+bus.accessory>.001:margin="Headroom   %+.2f kW   ·   %.2f kW charging"%[d.margin,bus.bank_in+bus.accessory]
	if not s.local:b.clipped(p+Vector2(0,32),margin,19,width,b.TEXT)
	p.y+=33.
	var title:="Within forecast capacity"
	var hint:="Projection uses current demand and line loss."
	var next:=""
	var ink:=GREEN
	if s.local:
		ink=BLUE if s.stored>.001 else RED
		title="Reserve empty"
		if s.stored>.001:title="Cabin power   ·   "+w.daylight.time_text(s.stored*3600./maxf(.001,s.kw))+" left"
		hint="Connect external power or fit a portable cell."
	elif not bus.shed.is_empty():
		ink=RED
		title=d.shed+"   ·   P0 served first"
		hint=d.action
		next=d.note
	elif s.shortfall>=0.:
		ink=GOLD
		title="Supply gap in "+w.daylight.time_text(s.shortfall)
		hint="Red bands show a deficit at the current load."
	if s.conditional and next.is_empty():next="Fuel cells use only reactants already on site."
	b.clipped(p+Vector2(0,38),title,23,width,ink,b.strong)
	b.clipped(p+Vector2(0,70),hint,19,width,b.TEXT)
	var sky:String=w.daylight.explain(w,id).split("\n")[0]
	var event:float=w.net.event_in()
	sky+="   ·   "+("Storm now" if event<=0. else "Storm in "+w.daylight.time_text(event))
	if not next.is_empty():b.clipped(p+Vector2(0,99),next,18,width,b.TEXT)
	b.clipped(p+Vector2(0,131),sky,18,width,b.SUB)
	var button:=Vector2(width*.5-6.,56)
	b.action_button(Rect2(Vector2(p.x,rect.end.y-83),button),entry.verb,"apply",true)
	b.action_button(Rect2(Vector2(p.x+button.x+12.,rect.end.y-83),button),entry.aux,"aux")
