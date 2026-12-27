extends RefCounted
## Context is carried in the field book's navigation history. Opening a
## different stop while an order is unfinished never overwrites a live line.
var d
const INFO:=Color("edc38e")
const LIVE:=Color("7fdbe2")
const DULL:=Color("b8c0c0")


func _open(panel,fields:Dictionary)->void:
	panel.open("dispatch",fields,true)


func _stop(panel,s:Dictionary)->void:
	var power:bool=s.kind=="signal" or d.w.works.power(s.id)
	var label:String=d.label(s.id)
	var distance:float=d.w.actor.position.distance_to(s.pos)
	var description:String=d.cards[s.kind].description
	var note:="%.0f m · %s"%[distance,"Connected" if power else "Needs power"]
	if s.kind=="signal":
		var reserved:int=d.signal_owner(s.id)
		power=reserved==0
		note=("Path" if s.path else "Block")+(" · Clear" if power else " · Train %d"%reserved)
		description="The horizontal bar means reserved. The chevron means clear. "+description
	panel.row("stop/%d"%s.id,label,note,description,"Inspect","Pin","%.0f E   %.0f S"%[s.pos.x,s.pos.z],LIVE if power else INFO)


func _line(panel,line:Dictionary)->void:
	var count:=0
	var moving:=0
	var waiting:=""
	for v in d.vehicles(line.id):
		count+=1
		if v.mode in ["out","return"]:moving+=1
		elif waiting=="":waiting=v.status
	var cargo:String=d.w.item(line.item) if line.item!="" else "Passenger service"
	var report:="%s to %s   ·   %.0f m\n%d of %d en route   ·   %d %s"%[
		d.label(line.a),d.label(line.b),line.length,moving,count,line.arrivals,"delivery" if line.arrivals==1 else "deliveries"]
	var note:String="Running" if moving else waiting
	if not line.enabled:note="Paused"
	var average:float=line.delivered*60./maxf(1.,d.time-line.created)
	if line.delivered>0:
		var ago:=maxi(0,floori(d.time-line.last))
		report+="\nLast delivery   %d:%02d ago   ·   %.1f/min since opening"%[ago/60,ago%60,average]
		if moving and line.enabled:note="%.1f/min   Active"%average
	if line.kind=="terminal":
		var cost:Dictionary=d.running_cost(line,line.item)
		report+="\n\n%.1f units/min per Tern at full load with a dedicated charger."%cost.rate
	panel.row("line/%d"%line.id,"Line %d   %s"%[line.id,cargo],note,
			report,"Control","Recall","%d units total"%line.delivered,LIVE if moving else DULL)


func _supplies(a:int,cost:Dictionary)->String:
	if d.w.unlimited:return "Unlimited materials"
	var quote:Dictionary=d.preparation(a,cost)
	var lines:PackedStringArray=[]
	if quote.ready:lines.append("Ready at %s    /    %s"%[d.label(a),d.w.goods(cost)])
	else:
		lines.append("Cost    /    "+d.w.goods(cost))
		lines.append("Still needed    /    "+d.w.goods(quote.ticket.missing))
	if not quote.near:lines.append("Return to %s · %.0f m away. Commission within 22 m."%[d.label(a),quote.distance])
	elif quote.ready:
		var stores:PackedStringArray=[]
		for row in quote.ticket.lines:stores.append(d.w.works.source_names[row.id])
		lines.append("From    /    "+" + ".join(stores))
	return "\n".join(lines)

func _builder(panel,c:Dictionary)->void:
	var a:int=c.id
	var origin:Dictionary=d.stops[a]
	var via:Array=c.get("via",[])
	if c.stage=="goods":
		panel.heading("Manifest","FROM  "+d.label(a).to_upper(),["At stop","All solids","Fluids"])
		if origin.kind=="station" and panel.tab==0:
			panel.row("goods/","Passenger service","Seat only","Depart when boarded, even without a manifest.","Select")
		var count:=0
		for key:String in d.w.net.items:
			var cap:int=d.capacity(origin.kind,key)
			if cap==0:continue
			var fluid:bool=d.w.net.items[key].fluid
			if panel.tab==1 and fluid or panel.tab==2 and not fluid:continue
			var amount:int=d.stock(a,key)
			if panel.tab==0 and amount==0:continue
			count+=1
			panel.row("goods/"+key,d.w.item(key),"%d available"%amount,
					"Capacity %d units. Use powered %s within 22 m of each stop."%[cap,"reservoirs" if fluid else "depots"],"Select")
		if count==0:
			panel.row("show","Browse solid cargo","No local stock","Choose All solids to schedule before loading a depot. Fluids require Switchback tank cars.","All solids")
		return
	if c.stage=="stops":
		panel.heading("Destination","FROM  "+d.label(a).to_upper(),["Stops","Signals"] if origin.kind=="station" else ["Stops"])
		if panel.tab==1:
			panel.row("reset","Clear waypoints","%d selected"%via.size(),"Add signals in running order. Return to Stops to select the destination.","Reset")
			for pt:Dictionary in d.stops.values():
				if pt.kind!="signal":continue
				var index:=via.find(pt.id)
				panel.row("via/%d"%pt.id,d.label(pt.id),"Via %02d"%(index+1) if index>=0 else "Available",
						"%.0f E · %.0f S. Route the line through the selected signals in order."%[pt.pos.x,pt.pos.z],"Remove" if index>=0 else "Append","Pin")
		else:
			for pt:Dictionary in d.stops.values():
				if pt.id==a or pt.kind!=origin.kind:continue
				var free:int=d.room(pt.id,c.item)
				panel.row("target/%d"%pt.id,d.label(pt.id),"%.0f m"%origin.pos.distance_to(pt.pos),
					"%d free cargo spaces at destination. %d signal waypoints. Check materials and alignment on the next page."%[free,via.size()],"Review","Pin")
			if panel.rows.is_empty():panel.row("back","No matching stop","Build a second stop","Both stops require grid power and storage within 22 m.","Back")
		return
	panel.heading("Commission","FREIGHT CONTROL",["Review"],false)
	var proposal:Dictionary=c.proposal
	if proposal.error!="":
		panel.row("back","Cannot dispatch","","%s"%proposal.error,"Back")
		return
	var fuel:="\n\nUses %d units each of liquid oxygen and hydrogen per round trip."%d.propellant(proposal) if origin.kind=="hopper" else ""
	if origin.kind=="terminal":
		var cost:Dictionary=d.running_cost(proposal,c.item)
		fuel="\n\nFull load   %.3f kWh per round trip · ~%.1f/min\nCharger at origin   +%.1f kW. Allow extra charge on first departure for a loaded return."%[
			cost.energy/3600.,cost.rate,d.charger_kw(a)]
	var msg:=_supplies(a,proposal.cost)+fuel
	panel.row("confirm","Start service","%.0f m · ~%ds"%[proposal.length,roundi(proposal.duration)],msg,"Commission","Pin origin","%s to %s"%[d.label(a),d.label(c.b)],LIVE)
	panel.row("back","Change destination","%d signals"%via.size(),"Add waypoints from the Signals tab to route tracks over a ridge or into an excavated tunnel.","Back")


func _control(panel,line:Dictionary)->void:
	var id:int=line.id
	panel.heading("Line %d"%id,"%s  /  %s"%[d.label(line.a).to_upper(),d.label(line.b).to_upper()],["Fleet","Schedule","Service"],false)
	if panel.tab==0:
		for v in d.vehicles(id):
			var boarding:bool=line.kind=="station" and v.mode in ["home","away"] and d.platform(v.id).distance_to(d.w.actor.position)<16.
			var note:String=v.status
			var info:="%d aboard · %.0f of %.0f m · %s"%[v.load,v.s,line.length,d.w.item(line.item) if line.item!="" else "Seats"]
			if line.kind=="terminal":
				info+="\n\nBattery   %.0f Wh    ·    Used   %.0f Wh"%[v.get("battery_kj",0.)/3.6,v.get("used_kj",0.)/3.6]
				if v.mode=="home" and v.load:
					var rate:float=v.get("plug_kw",0.) if d.w.works.power(line.a) else 0.
					info+="\nCharger   %.1f kW at %s. Reserve covers a loaded return."%[rate,d.label(line.a)]
			panel.row("car/%d"%v.id,"%s %d"%[d.CLASS[line.kind],v.id],note,info,
				"Board" if boarding else "Pin", "Pin" if boarding else "", "%.1f m/s"%v.speed,INFO if v.blocked else LIVE)
		panel.row("add","Add vehicle",str(d.CLASS[line.kind]),_supplies(line.a,d.VEHICLE[line.kind]),"Build","Pin origin")
	elif panel.tab==1:
		panel.row("enabled","Scheduled departures","Running" if line.enabled else "Paused","Pause after current deliveries. Recall turns cargo around at the next stop.","Pause" if line.enabled else "Resume","Recall")
		panel.row("interval","Departure spacing","%d s"%line.interval,"Set how often vehicles may depart from the origin.","Longer","Shorter")
		if line.kind=="terminal":
			var rate:float=d.charger_kw(line.a)
			var cost:Dictionary=d.running_cost(line,line.item)
			var msg:="Shared by all lines from %s. Allow %.1f kW including the exchange. Reduce the rate if other equipment loses power."%[d.label(line.a),rate+d.cards.terminal.kw]
			msg+="\n\nAt full load   %.3f kWh per trip · ~%.1f/min with one Tern charging."%[cost.energy/3600.,cost.rate]
			panel.row("charger","Shared charger","%.1f kW"%rate,msg,"Raise","Lower")
		if line.item!="":
			panel.row("minimum","Minimum consignment","%d%%"%line.minimum if line.minimum else "Any load",
					"%d units at origin. %d free at destination. Full-load policy waits for enough storage on both ends."%[d.stock(line.a,line.item),d.room(line.b,line.item)],"Raise","Lower")
		for uid in line.via:_stop(panel,d.stops[uid])
	else:
		if line.kind=="terminal":
			panel.row("replace","Use latest drive","Recorded path","Recall first, drive a new alignment between these same stops, then replace the route while parked.","Replace")
		panel.row("recall","Recall all","Return cargo","Stop departure and bring the remaining cargo home on the next return leg.","Recall")
		panel.row("retire","Retire service","Refund materials","Refund rolling stock and track at origin once every vehicle is home.","Review")


func populate(panel)->void:
	var c:Dictionary=panel.context
	var id:int=c.get("id",0)
	if c.has("line") and d.lines.has(c.line):
		if c.get("confirm",false):
			panel.heading("Retire line %d"%c.line,"DISPATCH",["Confirm"],false)
			panel.row("back","Keep service","","No changes.","Back")
			panel.row("remove","Retire and recover","","Track and rolling stock will be removed. Recover construction materials at the origin.","Retire")
		else:_control(panel,d.lines[c.line])
	elif id and id in d.stops:
		var stop:Dictionary=d.stops[id]
		if c.has("stage"):_builder(panel,c)
		else:
			panel.heading(d.label(id),"LOCAL CONTROL",["Dispatch"],false)
			if stop.kind=="signal":
				var owner:int=d.signal_owner(id)
				panel.row("mode","Path interlock" if stop.path else "Block signal","Reserved %d"%owner if owner else "Clear",
						"The bar means reserved and the chevron means clear. A path interlock protects onward blocks through the next block signal.","Toggle")
			else:
				panel.row("new","New service","Origin %d"%id,d.cards[stop.kind].description,"Set cargo")
				if stop.kind=="terminal":
					var ready:bool=d.preparation(id,d.VEHICLE.terminal).ready
					var note:="Ready at origin" if ready else "One per vehicle"
					panel.row("kit","Tern drive kit",note,"Assemble the kit in a Precision cell before leaving. Keep it with the cargo at this origin, or bring it back in Kestrel. You can record in either direction.","Plan drive kit")
			for line:Dictionary in d.lines.values():
				if id in [line.a,line.b] or id in line.via:_line(panel,line)
	else:
		panel.heading("Freight","%d %s    %.2f t"%[d.trips,"RUN" if d.trips==1 else "RUNS",d.tonnes],["Network","Services","Signals"])
		if panel.tab==1:
			for line:Dictionary in d.lines.values():_line(panel,line)
		else:
			for s:Dictionary in d.stops.values():
				if (s.kind=="signal")== (panel.tab==2):_stop(panel,s)
		if panel.rows.is_empty():
			panel.row("back","No entries","", "Build two powered stops of one type. Place storage near each, then inspect the origin to commission a route.","Back")


func _pin(panel,p:Vector3,label:String)->void:
	d.w.pilot.pin={"pos":p,"name":label}
	panel.close()


func invoke(panel,id:String,aux:bool)->void:
	var c:Dictionary=panel.context
	var action:=id.get_slice("/",0)
	var arg:=id.get_slice("/",1)
	var uid:=int(arg)
	var line:Dictionary=d.lines.get(c.get("line",0),{})
	var message:=""
	if aux and action in ["confirm","add"]:
		var a:int=c.id if action=="confirm" else line.a
		if d.stops.has(a):_pin(panel,d.stops[a].pos,d.label(a))
		return
	match action:
		"kit":panel.child("plan",{"item":"hauler","n":1})
		"stop","via","target":
			if not d.stops.has(uid):return
			if aux:_pin(panel,d.stops[uid].pos,d.label(uid))
			elif action=="via":
				if uid in c.via:c.via.erase(uid)
				else:c.via.append(uid)
			elif action=="target":
				_open(panel,{"id":c.id,"item":c.item,"b":uid,"via":c.via.duplicate(),"stage":"review","proposal":d.proposal(c.id,uid,c.via)})
			else:_open(panel,{"id":uid})
		"mode":
			if d.signal_owner(c.id):message="Wait for this signal to clear"
			else:d.stops[c.id].path=not d.stops[c.id].path
		"line":
			if aux:d.recall(uid)
			else:_open(panel,{"line":uid})
		"new":_open(panel,{"id":c.id,"stage":"goods"})
		"show":panel.tab=1
		"goods":_open(panel,{"id":c.id,"stage":"stops","item":arg,"via":[]})
		"reset":c.via=[]
		"confirm":
			message=d.create(c.id,c.b,c.item,c.via)
			if message=="":panel.open("dispatch",{"line":d.lines.keys().back()})
		"car":
			if uid not in d.fleet:return
			if not aux and line.kind=="station" and d.platform(uid).distance_to(d.w.actor.position)<16.:
				panel.close()
				d.w.freight.board(uid)
			else:_pin(panel,d.pose(uid).origin,"Vehicle %d"%uid)
		"enabled":
			if aux:d.recall(line.id)
			else:line.enabled=not line.enabled
		"interval":line.interval=clampi(line.interval+(-10 if aux else 10),0,600)
		"charger":
			var rates:Array=d.Traction.RATES
			var at:int=rates.find(d.charger_kw(line.a))
			d.stops[line.a].charger_kw=rates[clampi(at+(-1 if aux else 1),0,rates.size()-1)]
		"minimum":line.minimum=clampi(line.minimum+(-25 if aux else 25),0,100)
		"add":message=d.add_vehicle(line.id)
		"recall":d.recall(line.id)
		"replace":message=d.reroute(line.id)
		"retire":_open(panel,{"line":line.id,"confirm":true})
		"remove":
			message=d.retire(line.id)
			if message=="":panel.open("dispatch",{"id":0})
		"back":panel.back()
	if message!="":d.w.report("Dispatch",message)
	if panel.visible:panel.rebuild()
