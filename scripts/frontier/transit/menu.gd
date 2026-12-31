extends RefCounted
## Context is carried in the field book's navigation history. Opening a
## different stop while an order is unfinished never overwrites a live line.
var d
const Power:=preload("res://scripts/frontier/ui/load_control.gd")
const FreightGoal:=preload("res://scripts/frontier/ui/freight_goal.gd")
const Waybill:=preload("res://scripts/frontier/transit/waybill_panel.gd")
const Schedule:=preload("res://scripts/frontier/transit/schedule.gd")
const INFO:=Color("edc38e")
const LIVE:=Color("7fdbe2")
const DULL:=Color("b8c0c0")

static func _count(n:int,noun:String)->String:
	return "%d %s"%[n,noun if n==1 else noun+"s"]


func _open(panel,fields:Dictionary)->void:
	panel.open("dispatch",fields,true)


func _manifest(a:int,b:int,item:String)->Dictionary:
	var window:Dictionary=d.cargo_window(a,b,item)
	if window.is_empty():return {"label":"Passenger service","detail":"No cargo store required.","ready":true}
	var label:="%s   ·   %d / %d ready"%[d.w.item(item),window.ready,window.capacity]
	var detail:="%d available at origin    /    %d free at destination"%[window.available,window.free]
	var source:int=0 if window.available else d.offline_store(a,item,true)
	var receiver:int=d.offline_store(b,item,false) if window.destinations.is_empty() else 0
	if source:
		var units:int=d.w.net.machines[source].stock.get(item,0)
		detail+="\nPickup    /    %s offline"%Schedule._label(d,source)
		if units:detail+="   ·   %d stored"%units
		if not receiver:detail+="\nCheck power at the pickup store."
	elif not window.available:
		detail+="\nBring cargo to powered storage at "+d.label(a)+"."
	if receiver:
		detail+="\nDelivery    /    %s offline"%Schedule._label(d,receiver)
		detail+="\nCheck power at both stores." if source else "\nCheck power at the receiving store."
	elif window.destinations.is_empty():
		var kind:="reservoir" if d.w.net.items[item].fluid else "depot"
		detail+="\nSupply a powered "+kind+" within 22 m of "+d.label(b)+"."
	elif not window.free:
		var holds:=PackedStringArray()
		for site in window.destinations:holds.append("%03d"%site.id)
		detail+="\nCheck outlet space and intake limits at "+", ".join(holds)+"."
	if not window.booked.is_empty():
		detail+="\nAlready reserved    /    "+d.w.goods(window.booked)
	var issue:=""
	if not window.ready:
		issue="No space" if not window.free else "No stock"
		if source or receiver:
			issue="Pickup offline" if source else "Delivery offline"
			if source and receiver:issue="Stores offline"
		label=d.w.item(item)+"   ·   "+issue
	return {"label":label,"detail":detail,"ready":window.ready>0,
		"sheet":{"cargo":item,"from_id":a,"to_id":b,"available":window.available,
			"free":window.free,"ready":window.ready,"capacity":window.capacity,"issue":issue,
			"note":detail.substr(detail.find("\n")+1) if "\n" in detail else ""}}


func _signal(id:int)->String:
	var owner:int=d.signal_owner(id)
	var detail:="A chevron means clear. A bar protects a train or an approach it has reserved."
	if owner:
		var v:Dictionary=d.fleet[owner]
		detail="Reserved by train %03d   /   Line %03d\n%s   ·   %.1f m/s\n\n"%[owner,v.line,v.status,v.speed]+detail
	detail+="\n\nBlock separates trains until the tail clears. Path reserves the route through this signal before entering the approach block."
	return detail


func _feed(panel,id:int)->void:
	var stop:Dictionary=d.stops[id]
	var rate:float=d.motor.rating(stop)
	var live:bool=d.w.works.power(id)
	var demand:float=d.w.net.machines[id].get("charger_kw",0.)
	var now:=demand if live else 0.
	var cap:float=d.cards.station.kw
	var text:="Station   %.1f kW   ·   Traction now   %.1f kW\nPeak demand here   %.1f kW\n\n"%[cap,now,cap+rate]
	if not live:text+="Offline   ·   %.1f kW requested\nLower the limit or check the power forecast.\n\n"%(cap+demand)
	text+="Both stops feed the train. All services here share this limit. Lower it if either grid sheds loads. More power helps heavy trains accelerate and climb."
	panel.row("feed/%d"%id,"Traction at %s"%d.label(id),"%.1f kW traction limit"%rate,text,"Raise","Lower","%.1f kW total"%(cap+now) if live else "Offline",LIVE if live else INFO)


func _fuel(line:Dictionary,n:int)->String:
	var h:int=d.stock(line.a,"hydrogen_liquid")
	var o:int=d.stock(line.a,"oxygen_liquid")
	return "Liquid hydrogen   %d / %d    ·    Liquid oxygen   %d / %d"%[h,n,o,n]


func _hopper(v:Dictionary,line:Dictionary)->String:
	var text:="%s to %s\n%d aboard   ·   %s   ·   %.1f kg"%[d.label(line.a),d.label(line.b),v.load,d.w.item(line.item),v.load*d.w.net.items[line.item].kg]
	if v.mode=="home":
		var quote:Dictionary=d.air.cost(line,line.item,v.load if v.load else -1)
		text+="\n\n"+("Round trip" if v.load else "Full load")+"   ·   available / needed\n"+_fuel(line,quote.pairs)
		text+="\nPad battery    %.0f / %.0f kJ"%[v.get("pad_kj",0.),quote.kj]
		if v.blocked:text+="\n\nWaiting for flight %d to clear both pads."%v.blocked
		elif v.get("abort","")!="":text+="\n\nLast flight   ·   "+v.abort
		elif not d.w.works.power(line.a):text+="\n\nCheck the grid or lower the launch feed in Schedule."
		else:text+="\n\nKeep two powered reservoirs at the origin and a depot at each pad, all within 22 m."
	else:
		var flight:int=v.get("reserve",0)
		var height:float=d.pose(v.id).origin.y-d.stops[line.a].pos.y
		text+="\n\n%.0f m above origin   ·   %.1f m/s"%[height,v.speed]
		text+="\nReturn prepaid"+("   ·   %d of each liquid"%flight if flight else "")
		text+="\nBoth pads reserved until landing."
		if v.recall:text+="\nReturning any undelivered cargo."
		elif v.mode=="away":text+="\nFull or unpowered depots trigger a loaded return."
	text+="\n\nLaunches used   %.1f Wh   ·   %d fuel pairs"%[v.get("grid_kj",0.)/3.6,v.get("paid_pairs",0)]
	return text


func _train(v:Dictionary,line:Dictionary)->String:
	var back:bool=v.mode in ["return","away"]
	var stop:int=line.a if back else line.b
	var at:float=line.length-v.s if not back else v.s
	var text:="To %s   ·   %.0f m remaining"%[d.label(stop),at]
	if v.mode in ["home","away"]:text="At "+d.label(line.b if back else line.a)
	if line.has("mixed"):
		if v.has("manifest"):
			var sheet:Dictionary=v.manifest
			text+="\n"+("Box %03d    /    "%sheet.box if sheet.box else "")+"%.1f kg"%d.Mixed.Bill.weight(d.w.net.items,sheet)+"\n"+d.w.goods(sheet.stock)
		else:text+="\nCar empty"
	elif line.item!="":text+="\n%d aboard   ·   %s"%[v.load,d.w.item(d.Returns.item(line,v))] if v.load else "\nEmpty car"
	text+="\nBlock %02d / %02d    ·    %d junctions"%[d._block(line,v.s)+1,line.blocks.size()-1,d.rail.zones[line.id].size()]
	if v.blocked:
		var wait:=maxi(0,int(d.time-v.get("waiting",d.time)))
		var peer:Dictionary=d.fleet.get(v.blocked,{})
		var vehicle:String=d.CLASS[d.lines[peer.line].kind] if peer else "Vehicle"
		text+="\n\nHeld %d:%02d   ·   %s %03d"%[wait/60,wait%60,vehicle,v.blocked]
		if peer:text+=" on line %03d\n%s"%[peer.line,peer.status]
		if peer.get("alight",false):text+="\nDismount to clear the platform."
		elif wait>30:text+="\nCheck power at both ends of the blocking service. Older requests take priority."
	elif v.get("alight",false):text+="\n\nThe train waits here. Dismount or ride back."
	elif not d._traction_live(line,v):text+="\n\nUse Schedule to lower traction demand. Recall can return on a single powered feed."
	elif line.has("mixed"):text+="\n\nMixed freight can carry one passenger."
	elif line.item=="":text+="\n\nBoard at either end. Call an empty train from the destination if needed."
	text+="\n\nGrid energy   %.3f kWh    ·    Recovered   %.3f kWh"%[v.get("grid_kj",0.)/3600.,v.get("recovered_kj",0.)/3600.]
	var drive:float=v.get("wheel_kw",0.) if v.mode in ["out","return"] else 0.
	var reading:="0.0 kW" if absf(drive)<.05 else "%+.1f kW"%drive
	text+="\nDrive   %s    ·    Buffer   %.0f%%"%[reading,v.get("cap_kj",0.)*100./d.motor.CAP_KJ]
	return text


func _stop(panel,s:Dictionary)->void:
	var power:bool=s.kind=="signal" or d.w.works.power(s.id)
	var label:String=d.label(s.id)
	var distance:float=d.w.actor.position.distance_to(s.pos)
	var description:String=d.cards[s.kind].description
	var note:="%.0f m · %s"%[distance,"Connected" if power else "Needs power"]
	if s.kind=="hopper" and d.air.pads.has(s.id):
		note="Flight %d · reserved"%d.air.pads[s.id]
		description+="\n\n"+d.fleet[d.air.pads[s.id]].status
	if s.kind=="signal":
		var reserved:int=d.signal_owner(s.id)
		power=reserved==0
		note=("Path" if s.path else "Block")+(" · Clear" if power else " · Train %d"%reserved)
		description=_signal(s.id)
	panel.row("stop/%d"%s.id,label,note,description,"Inspect","Pin","%.0f E   %.0f S"%[s.pos.x,s.pos.z],LIVE if power else INFO)


func _line(panel,line:Dictionary)->void:
	var count:=0
	var moving:=0
	var waiting:=""
	var holds:=0
	for v in d.vehicles(line.id):
		count+=1
		if v.has("road_hold") or (line.kind in ["station","hopper"] and v.blocked):
			holds+=1
			waiting=v.status
		elif v.mode in ["out","return"]:moving+=1
		elif waiting=="":waiting=v.status
	var cargo:String=d.w.item(line.item) if line.item!="" else "Passenger service"
	if line.has("mixed"):cargo="Container exchange" if line.mixed.box else "Mixed freight"
	var home:int=d.w.net.total(line.get("returned",{}))
	var runs:int=line.arrivals+line.get("return_runs",0)
	var report:="%s to %s   ·   %.0f m\n%d of %d en route   ·   %d %s"%[
		d.label(line.a),d.label(line.b),line.length,moving,count,runs,"delivery" if runs==1 else "deliveries"]
	var note:String="Running" if moving else waiting
	if not line.enabled:note="Paused"
	var average:float=(line.delivered+home)*60./maxf(1.,d.time-line.created)
	if line.has("return_item"):report+="\nReturn cargo   /   "+d.w.item(line.return_item)
	if d.Returns.supported(line):
		var meter:Dictionary=d.metering(line.id)
		report+="\nLast %.1f s   ·   %d delivered"%[meter.seconds,meter.units]
		if meter.slots:report+="   ·   %.1f%% departure fill"%meter.fill
	if home:report+="\nBrought home   /   "+d.w.goods(line.returned)
	if line.delivered+home>0:
		var ago:=maxi(0,floori(d.time-line.last))
		report+="\nLast delivery   %d:%02d ago   ·   %.1f/min since opening"%[ago/60,ago%60,average]
		if moving and line.enabled:note="%.1f/min   Active"%average
	if line.kind=="terminal":
		var cost:Dictionary=d.running_cost(line,line.item)
		if holds:
			note=waiting
			report+="\n\n"+waiting+". Open Fleet to pin the rover. The route stays recorded."
		report+="\n\n%.1f units/min per Tern at full load with a dedicated charger."%(cost.rate+cost.return_rate)
	var tally:="%d units total"%line.delivered if not home else "%d out   /   %d home"%[line.delivered,home]
	if line.kind=="hopper":
		var estimate:Dictionary=d.air.cost(line,line.item)
		report+="\n\n%.0f s each way   ·   %d of each liquid at full load\n"%[line.duration,estimate.pairs]
		report+=_fuel(line,estimate.pairs)
		if holds:note=waiting
	if line.kind=="station":
		var quote:Dictionary=d.rail_cost(line,line.item)
		if line.has("mixed"):
			tally="%d delivered"%(line.delivered+home)
			report+="\nHolds %03d → %03d"%[line.mixed.a,line.mixed.b]
		elif line.item=="":
			tally="%d rides"%line.get("passengers",0)
			report="%s to %s   ·   %.0f m\n%s   ·   ~%d s one way"%[d.label(line.a),d.label(line.b),line.length,_count(count,"train"),ceili(quote.out)]
		else:report+="\nUp to %.1f/min per full train on a clear line"%(quote.rate+quote.return_rate)
		report+="\n\n%s   ·   %s   ·   %d held"%[_count(line.blocks.size()-1,"block"),_count(d.rail.zones[line.id].size(),"junction"),holds]
		if holds:
			note=waiting
			report+="\n"+waiting
	panel.row("line/%d"%line.id,"Line %d   %s"%[line.id,cargo],note,
			report,"Control","Recall",tally,INFO if holds else LIVE if moving else DULL)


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

func _road_report(road:Dictionary,item:String,back:="")->String:
	var cost:Dictionary=d.running_cost(road,item,back)
	var hazard:Dictionary=d.road_ahead(road,0.,false,road.length)
	var report:="%s → %s   ·   %.0f m"%[d.label(road.a),d.label(road.b),road.length]
	report+="\n"+d.w.item(item)
	if back!="":report+="   /   Return "+d.w.item(back)
	report+="\nGrade clear   ·   "+("%s at %.0f m"%[hazard.name,hazard.at] if hazard else "Road clear")
	report+="\nFull load   %.0f Wh departure reserve   ·   %.1f kW charger"%[cost.reserve/3.6,d.charger_kw(road.a)]
	for id:int in [road.a,road.b]:
		if not d.w.works.power(id):report+="\nPower offline   /   "+d.label(id)
	return report

func _reroute(panel,c:Dictionary,line:Dictionary)->void:
	panel.heading("Replace road","Line %d    /    %s → %s"%[line.id,d.label(line.a),d.label(line.b)],[],false)
	var road:Dictionary=c.proposal
	var hold:String=d.reroute_hold(line.id)
	if road.error!="":
		panel.row("back","Keep current road","%.0f m"%line.length,road.error,"Back")
		if road.has("road_fault"):panel.row("road_fault","Check recording","Drive in Kestrel",road.error,"Mark problem")
		return
	var report:=_road_report(road,line.item,line.get("return_item",""))
	report+="\n\n"+(hold if hold!="" else "The line will stay paused. Resume in Schedule.")
	if hold!="":panel.row("recall","Recall fleet",hold,report,"Recall")
	panel.row("apply_road","Use latest drive","%.0f m → %.0f m"%[line.length,road.length],report,
		"Confirm" if hold=="" else "","","READY" if hold=="" else "ON HOLD",LIVE if hold=="" else INFO)
	panel.row("back","Keep current road","%.0f m"%line.length,"Keep the existing road. A recall stays in effect.","Back")

func _stock_hint(amount:int,stored:Dictionary,unit:String)->String:
	if stored.is_empty():return "%d %s"%[amount,unit]
	if amount:return "%d ready   ·   %d offline"%[amount,stored.total]
	return "%d offline"%stored.total


func _power_hint(stored:Dictionary)->String:
	if stored.is_empty():return ""
	return "\n%d stored at %s. Check power there to release this cargo."%[stored.largest,Schedule._label(d,stored.site)]


func _builder(panel,c:Dictionary)->void:
	var a:int=c.id
	var origin:Dictionary=d.stops[a]
	var via:Array=c.get("via",[])
	if c.stage=="goods":
		panel.heading("Manifest","FROM  "+d.label(a).to_upper(),["At stop","All solids","Fluids"])
		var inventory:Dictionary=d.inventory(a)
		var offline:Dictionary=d.stranded_cargo(a)
		if origin.kind=="station" and panel.tab==0:
			panel.row("mixed_new","Mixed freight","Cargo bays or cradles","Select two stations and commission the track. The first departure waits for you to confirm both holds and the manifest.","Select")
			panel.row("goods/","Passenger service","Seat only","Board from either end. The train waits for you to dismount. Call an empty train from the other platform.","Select")
		var count:=0
		for key:String in d.w.net.items:
			var cap:int=d.capacity(origin.kind,key)
			if cap==0:continue
			var fluid:bool=d.w.net.items[key].fluid
			if panel.tab==1 and fluid or panel.tab==2 and not fluid:continue
			var amount:int=inventory.get(key,0)
			var stored:Dictionary=offline.get(key,{})
			if panel.tab==0 and amount==0 and stored.is_empty():continue
			count+=1
			var hint:="Capacity %d units. Use powered %s within 22 m of each stop."%[cap,"reservoirs" if fluid else "depots"]
			panel.row("goods/"+key,d.w.item(key),_stock_hint(amount,stored,"available"),
					hint+_power_hint(stored),"Select","","",LIVE if amount else INFO,
					{"cargo":key,"from_id":a,"available":amount,"capacity":cap,"offline":stored.get("total",0)})
		if count==0:
			panel.row("show","Browse solid cargo","No local stock","Choose All solids to schedule before loading a depot. Fluids require Switchback tank cars.","All solids")
		return
	if c.stage=="stops":
		panel.heading("Destination","FROM  "+d.label(a).to_upper(),["Stops","Signals & calls"] if origin.kind=="station" else ["Stops"])
		if panel.tab==1:
			panel.row("reset","Clear waypoints","%d selected"%via.size(),"Append signal bends and intermediate stations in running order. Return to Stops to choose the terminus.","Reset")
			for pt:Dictionary in d.stops.values():
				if pt.kind not in ["signal","station"] or pt.id==a:continue
				var index:=via.find(pt.id)
				panel.row("via/%d"%pt.id,d.label(pt.id),"Via %02d"%(index+1) if index>=0 else "Available",
						"%.0f E · %.0f S. "%[pt.pos.x,pt.pos.z]+("Set dwell and delivery limits in Schedule after commissioning." if pt.kind=="station" else "Bend the track at this signal."),"Remove" if index>=0 else "Append","Pin")
				if pt.kind=="signal" and index>=0:
					var lane:int=c.get("siding",{}).get(pt.id,0)
					panel.row("siding/%d"%pt.id,"Passing track","Main line" if not lane else ("Right siding" if lane>0 else "Left siding"),"Split off at this post, then rejoin the approach. The service can pass a train on the main track. Leave 81 m of straight track on each side. The extra pair of points costs one rail set and two cables.","Next","Previous")
				elif pt.kind=="station" and index>=0:
					var near:Array=d.Calls.platforms(d,pt.id,via+[a])
					if near:
						panel.row("berth/%d"%pt.id,"Assign another platform",d.label(near[0]),"Choose a separate station within 40 m. Build and power each platform. Signals guard each track separately. Check the approach and receiving stores before dispatch.","Use platform","Pin")
		else:
			for pt:Dictionary in d.stops.values():
				if pt.id==a or pt.id in via or pt.kind!=origin.kind:continue
				var check:=_manifest(a,pt.id,c.item)
				if c.get("mixed_job",false):
					check={"label":"Mixed freight","detail":"Select stores and quantities after commissioning. A hold must be within 22 m of each platform.","ready":true}
				var desc:String=check.label+"\n"+check.detail
				var path:="Review fuel and pad clearance next."
				if origin.kind=="station":
					path=_count(via.size(),"waypoint")+". Review materials and alignment next."
				elif origin.kind=="terminal":
					path="Review the recorded drive and kit next." if d.w.freight.has_recording() else "Record the drive in Kestrel before dispatch."
				var sheet:Dictionary=check.get("sheet",{})
				if sheet:sheet.path=path
				panel.row("target/%d"%pt.id,d.label(pt.id),"%.0f m"%origin.pos.distance_to(pt.pos),
					desc+"\n\n"+path,"Review","Pin","" if check.ready else "Waiting",LIVE if check.ready else INFO,sheet)
			if panel.rows.is_empty():panel.row("back","No matching stop","Build a second stop","Power both stations. No cargo storage required." if c.item=="" else "Both stops require grid power and storage within 22 m.","Back")
		return
	panel.heading("Commission","FREIGHT CONTROL",["Review"],false)
	var proposal:Dictionary=c.proposal
	if proposal.has("bed") and not c.has("survey"):
		c.survey=d.Profile.elevations(proposal)
	if proposal.error!="":
		if proposal.has("obstruction"):
			panel.row("obstacle",proposal.fault,"%.0f m from %s"%[c.survey.fault_metres,d.label(a)],proposal.error,
				"Pin obstruction","Change route","",INFO)
			panel.row("back","Change destination",_count(via.size(),"waypoint"),"Choose another destination or add signal waypoints to bypass the marked section.","Back")
			return
		if proposal.has("road_fault"):
			panel.row("road_fault","Check recording","Drive in Kestrel",proposal.error,"Mark problem")
		panel.row("back","Cannot dispatch","","%s"%proposal.error,"Back")
		return
	var fuel:=""
	var seconds:float=proposal.duration
	if origin.kind=="hopper":
		var quote:Dictionary=d.air.cost(proposal,c.item)
		var rate:float=origin.get("feed_kw",d.air.Flight.FEED_KW)
		seconds+=d.air.ARM+quote.grid_kj/rate
		fuel="\n\n%d parcels   ·   %.1f kg   ·   %.0f m peak above origin\n"%[d.capacity("hopper",c.item),quote.payload,proposal.ballistic.peak-origin.pos.y]
		fuel+="%.0f s flight   ·   %.1f Wh prep   ·   %.1f kW peak\n\n"%[proposal.duration,quote.grid_kj/3.6,rate+d.cards.hopper.kw]
		fuel+="Origin tanks   ·   available / needed\n"+_fuel(proposal,quote.pairs)+"\n\nUse powered reservoirs within 22 m. Fuel covers a loaded return. Both pads stay reserved until landing."
	elif origin.kind=="terminal":
		var cost:Dictionary=d.running_cost(proposal,c.item)
		fuel="\n\nFull load   %.3f kWh per round trip · ~%.1f/min\nCharger at origin   +%.1f kW. Allow extra charge on first departure for a loaded return."%[
			cost.energy/3600.,cost.rate,d.charger_kw(a)]
	elif origin.kind=="station":
		var quote:Dictionary=d.rail_cost(proposal,c.item)
		seconds=quote.out
		fuel="~%.3f kWh round trip   ·   %.1f / %.1f kW peak at stations"%[quote.energy,d.cards.station.kw+d.motor.rating(origin),d.cards.station.kw+d.motor.rating(d.stops[c.b])]
		if c.has("survey"):
			c.survey.seconds=seconds
			c.survey.draw=fuel
		fuel="\n\n"+fuel+"\nClear route estimate with dedicated feeds. Change traction limits in Schedule."
	var receipt:=_manifest(a,c.b,c.item)
	if c.get("mixed_job",false):receipt={"label":"Mixed freight","detail":"Commission the track, then link a hold at each end. Energy estimate is for an empty train.","ready":true}
	var msg:String=receipt.label+"\n"+receipt.detail+"\n\n"+_supplies(a,proposal.cost)+fuel
	if proposal.has("siding"):
		var branches:=PackedStringArray()
		for id in proposal.siding:branches.append(d.label(id)+(" right" if proposal.siding[id]>0 else " left"))
		msg="Passing tracks    /    "+", ".join(branches)+"\n"+msg
	if proposal.has("calls"):
		var labels:=PackedStringArray()
		for stop in proposal.calls:labels.append(d.label(stop.id))
		msg="Calls at "+", ".join(labels)+". Set dwell and delivery limits in Schedule.\n\n"+msg
	if c.item!="" and origin.kind!="hopper":msg+="\nAfter commissioning, choose Return cargo in Schedule to collect a second product."
	var duration:="%.0f m · ~%ds"%[proposal.length,roundi(seconds)]
	if origin.kind=="terminal":
		msg=_road_report(proposal,c.item)+"\n\n"+msg
	var hazard:Dictionary=d.road_ahead(proposal)
	if hazard:
		duration="%s on the road"%hazard.name
		msg="Move %s clear of the recorded road. The route stays saved.\n\n"%hazard.name+msg
	panel.row("confirm","Start service",duration if receipt.ready else receipt.label,msg,"Commission","Pin origin",
		"%03d → %03d"%[a,c.b],LIVE if receipt.ready else INFO,{"receipt":receipt})
	if origin.kind=="terminal":
		panel.row("back","Change destination",d.label(c.b),"Choose a different Tern exchange.","Back")
		return
	panel.row("back","Change destination",_count(via.size(),"waypoint"),"Add waypoints from the Signals tab to route tracks over a ridge or into an excavated tunnel.","Back")


func _pickups(panel,line:Dictionary)->void:
	var tabs:=["At pickup","All solids"]
	if line.kind=="station":tabs.append("Fluids")
	panel.heading("Return cargo","FROM  "+d.label(line.b).to_upper(),tabs)
	var current:String=line.get("return_item","")
	var stock:Dictionary=d.inventory(line.b)
	var offline:Dictionary=d.stranded_cargo(line.b)
	if panel.tab==0:
		panel.row("pickup/","Return empty","Keep the outward route","No further return pickups. Cargo already aboard still travels home.",
			"Disable" if current!="" else "Keep empty","","" if current else "Current",DULL)
	var count:=0
	var choices:Array=d.w.net.items.keys()
	choices.sort_custom(func(a,b):return d.w.item(a)<d.w.item(b))
	for key:String in choices:
		if not d.Returns.allowed(line,key,d.w.net.items):continue
		var amount:int=stock.get(key,0)
		var stored:Dictionary=offline.get(key,{})
		if panel.tab==0 and not amount and key!=current and stored.is_empty():continue
		if panel.tab and d.w.net.items[key].fluid!=(panel.tab==2):continue
		var cap:int=d.capacity(line.kind,key)
		panel.row("pickup/"+key,d.w.item(key),_stock_hint(amount,stored,"at pickup"),
			"Collect available cargo on the way home."+_power_hint(stored),"Choose" if key!=current else "Keep","",
			"Current" if key==current else "Max %d"%cap,LIVE if amount else DULL)
		count+=1
	if panel.tab==0 and not count:
		panel.row("show","Browse cargo","No other goods at pickup",
			"Plan a return before stocking the far stop. Pick a different product from the outward cargo.","Browse")


func _power_row(panel,line:Dictionary)->void:
	var a:bool=d.w.works.power(line.a)
	var b:bool=d.w.works.power(line.b)
	var status:="Both stops powered" if a and b else "Both stops offline" if not a and not b else "Destination offline" if a else "Origin offline"
	var note:="Origin   /   %s\nDestination   /   %s\n\nOpen either forecast to see power, storage and the next shadow."%[d.label(line.a),d.label(line.b)]
	if line.kind=="terminal":note+=" The Tern charges at the origin. Lower Shared charger if it draws too much."
	panel.row("grid","Power forecast",status,note,"Origin","Destination","",LIVE if a and b else INFO)


func _control(panel,line:Dictionary)->void:
	var id:int=line.id
	panel.heading("Line %d"%id,"%s  /  %s"%[d.label(line.a).to_upper(),d.label(line.b).to_upper()],["Fleet","Schedule","Service"],false)
	if panel.tab==0:
		var local:=0
		if line.kind=="station" and line.item=="" and not line.has("mixed"):
			for sid:int in [line.a,line.b]:
				if d.stops[sid].pos.distance_to(d.w.actor.position)<18.:local=sid
		for v in d.vehicles(id):
			var boarding:bool=line.kind=="station" and not d.w.freight.train and d.Calls.boarding(v) and d.platform(v.id).distance_to(d.w.actor.position)<16.
			if boarding:local=0
			var again:bool=d.w.freight.train==v.id and v.get("alight",false)
			var note:String=v.status
			var stopped:bool=v.has("road_hold")
			var feed:=0
			if line.kind=="station" and v.mode in ["home","away"]:
				var occupant:int=d.rail.boarding_hold(v)
				if occupant:note=("Dismount to admit train %d" if again else "In siding · wait for train %d")%occupant
			var cargo:String=d.w.item(d.Returns.item(line,v)) if v.load else "Empty"
			var info:="%d aboard · %.0f of %.0f m · %s"%[v.load,v.s,line.length,cargo]
			if line.kind=="terminal":
				info+="\nBattery   %.0f Wh   ·   Used   %.0f Wh"%[v.get("battery_kj",0.)/3.6,v.get("used_kj",0.)/3.6]
				var needed:float=d._charge_needed(line,v)
				if needed>.002:info+="   ·   Need +%d Wh"%ceili(needed/3.6)
				if not stopped and v.mode in ["home","away"]:
					feed=line.a if v.mode=="home" else line.b
				info+="\n"+("Road blocked   /   "+str(v.road_hold) if stopped else Schedule.receipts(line))
				if stopped:info+=". Park clear to resume with cargo."
				if v.mode=="home" and v.load and not v.has("return_item"):
					var rate:float=v.get("plug_kw",0.) if d.w.works.power(line.a) else 0.
					if needed>.002 and not d.w.works.power(line.a):
						info+="\nCargo secured. Restore power at %s to finish charging."%d.label(line.a)
					else:info+="\nCharger   %.1f kW at %s. Reserve covers a loaded return."%[rate,d.label(line.a)]
			if line.kind=="station":info=_train(v,line)
			if line.kind=="hopper":info=_hopper(v,line)
			if d.Returns.supported(line) and not line.has("return_item") and not v.has("return_item") and not v.blocked and not stopped:
				info+="\n\nChoose Return cargo in Schedule to collect a second product on the way home."
			panel.row("car/%d"%v.id,"%s %d"%[d.CLASS[line.kind],v.id],note,info,
				"Ride back" if again else "Board" if boarding else "Pin vehicle", "Pin rover" if stopped else "Power forecast" if feed else "Pin vehicle" if boarding else "", "%.1f m/s"%v.speed,INFO if v.blocked or stopped else LIVE,{"feed":feed})
		if local:panel.row("call/%d"%local,"Call train",d.label(local),"Bring an empty train to this platform. Follow its approach in Fleet or on the map.","Call train")
		panel.row("add","Add vehicle",str(d.CLASS[line.kind]),_supplies(line.a,d.VEHICLE[line.kind]),"Build","Pin origin")
		if d.Returns.supported(line):Schedule.report(panel,d,line)
	elif panel.tab==1:
		panel.row("enabled","Scheduled departures","Running" if line.enabled else "Paused","Pause after current deliveries. Recall turns cargo around at the next stop.","Pause" if line.enabled else "Resume","Recall")
		panel.row("interval","Departure spacing","%d s"%line.interval,"Set how often vehicles may depart from the origin.","Longer","Shorter")
		if line.kind=="terminal":
			var rate:float=d.charger_kw(line.a)
			var cost:Dictionary=d.running_cost(line,line.item)
			var msg:="Shared by all lines from %s. Allow %.1f kW including the exchange. Reduce the rate if other equipment loses power."%[d.label(line.a),rate+d.cards.terminal.kw]
			msg+="\n\nAt full load   %.3f kWh per trip · ~%.1f/min with one Tern charging."%[cost.energy/3600.,cost.rate+cost.return_rate]
			panel.row("charger","Shared charger","%.1f kW"%rate,msg,"Raise","Lower")
		if line.kind=="station":
			_feed(panel,line.a)
			_feed(panel,line.b)
			d.Calls.rows(d,panel,line)
			Waybill.overview(d,panel,line)
		if line.kind=="hopper":
			var rate:float=d.stops[line.a].get("feed_kw",d.air.Flight.FEED_KW)
			var note:="One feed prepares all flights here. Allow %.1f kW at launch and %.1f kW when idle. Lower this setting if the grid sheds the pad. The return uses the onboard battery."%[rate+d.cards.hopper.kw,d.cards.hopper.kw]
			panel.row("launch_feed","Launch feed","%.1f kW"%rate,note,"Raise","Lower")
		_power_row(panel,line)
		if line.has("mixed"):return
		if line.item!="":
			var units:int=maxi(1,ceili(d.capacity(line.kind,line.item)*float(line.minimum)*.01))
			panel.row("minimum","Minimum consignment","%d%%"%line.minimum if line.minimum else "Any load",
					"Request at least "+_count(units,"unit")+" at the origin and room for that shipment at the receiver. The outward wait limit can release a smaller load.","Raise","Lower")
		if d.Returns.supported(line):
			var key:String=line.get("return_item","")
			panel.row("return","Return cargo",d.w.item(key) if key!="" else "Return empty",
				"Collect a second product on the way home.","Choose cargo","Disable" if key!="" else "","",LIVE if key!="" else DULL)
			Schedule.rows(panel,d,line)
		for uid in line.via:_stop(panel,d.stops[uid])
	else:
		if line.kind=="terminal":
			panel.row("replace","Review latest drive","Current road   %.0f m"%line.length,"Compare the new road between these exchanges. Recall every Tern and unload at home before replacing.","Review")
		panel.row("recall","Recall all","Return cargo","Stop departure and bring the remaining cargo home on the next return leg.","Recall")
		panel.row("retire","Retire service","Refund materials","Refund rolling stock and track at origin once every vehicle is home.","Review")


func populate(panel)->void:
	var c:Dictionary=panel.context
	var id:int=c.get("id",0)
	if c.has("line") and d.lines.has(c.line):
		if c.get("stage")=="waybill":Waybill.populate(d,panel,d.lines[c.line])
		elif c.get("stage")=="reroute":_reroute(panel,c,d.lines[c.line])
		elif c.get("stage")=="return" and d.Returns.supported(d.lines[c.line]):_pickups(panel,d.lines[c.line])
		elif c.get("confirm",false):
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
						_signal(id),"Toggle")
			else:
				panel.row("new","New service","Origin %d"%id,d.cards[stop.kind].description,"Set cargo")
				if stop.kind=="terminal":
					var ready:bool=d.preparation(id,d.VEHICLE.terminal).ready
					var note:="Ready at origin" if ready else "One per vehicle"
					panel.row("kit","Tern drive kit",note,"Assemble the kit in a Precision cell before leaving. Keep it with the cargo at this origin, or bring it back in Kestrel. You can record in either direction.","Plan drive kit")
			for line:Dictionary in d.lines.values():
				if id in [line.a,line.b] or id in line.via:_line(panel,line)
			if stop.kind=="station":_feed(panel,id)
			panel.row("rename","Stop name" if stop.kind!="signal" else "Signal name",d.label(id),
				"Use a short name on maps, dispatch lists and the passenger display. Clear it to restore the original call sign.","Rename","","%s %03d"%[d.CLASS[stop.kind],id])
	else:
		panel.heading("Freight","%d %s    %.2f t"%[d.trips,"RUN" if d.trips==1 else "RUNS",d.tonnes],["Network","Services","Signals"])
		if panel.tab==1:
			for line:Dictionary in d.lines.values():_line(panel,line)
		else:
			for s:Dictionary in d.stops.values():
				if (s.kind=="signal")== (panel.tab==2):_stop(panel,s)
		if panel.tab==0 and (not d.trips or panel.rows.is_empty()):FreightGoal.setup_rows(panel)
		if panel.rows.is_empty():
			panel.row("back","No entries","", "Build two powered stops of one type. Place storage near each, then inspect the origin to commission a route.","Back")


func _pin(panel,p:Vector3,label:String,site:=0)->void:
	d.w.pilot.pin={"pos":p,"name":label}
	if site:d.w.pilot.pin.site=site
	panel.close()


func invoke(panel,id:String,aux:bool)->void:
	var c:Dictionary=panel.context
	var action:=id.get_slice("/",0)
	var arg:=id.get_slice("/",1)
	var uid:=int(arg)
	var line:Dictionary=d.lines.get(c.get("line",0),{})
	var message:=""
	if c.get("stage")=="waybill" and line:
		Waybill.invoke(d,panel,line,action,arg,aux)
		return
	if aux and action in ["confirm","add"]:
		var a:int=c.id if action=="confirm" else line.a
		if d.stops.has(a):_pin(panel,d.stops[a].pos,d.label(a),a)
		return
	match action:
		"dwell","drop","collect","platform":message=d.Calls.adjust(d,line,uid,action,aux)
		"kitlist":
			FreightGoal.prepare(panel,arg,aux)
			return
		"road_fault":
			_pin(panel,c.proposal.road_fault,"Check Tern road")
			return
		"obstacle":
			if aux:panel.back()
			else:_pin(panel,c.proposal.obstruction,"Track   /   "+c.proposal.fault)
			return
		"kit":panel.child("plan",{"item":"hauler","n":1})
		"siding":
			if uid not in c.via or d.stops.get(uid,{}).get("kind")!="signal":return
			var turns:Dictionary=c.get_or_add("siding",{})
			var side:=posmod(int(turns.get(uid,0))+(0 if aux else 2),3)-1
			if side:turns[uid]=side
			else:turns.erase(uid)
		"berth":
			var nearby:Array=d.Calls.platforms(d,uid,c.via+[c.id])
			if uid not in c.via or not nearby:return
			if aux:_pin(panel,d.stops[nearby[0]].pos,d.label(nearby[0]),nearby[0])
			else:c.via[c.via.find(uid)]=nearby[0]
		"stop","via","target":
			if not d.stops.has(uid):return
			if aux:_pin(panel,d.stops[uid].pos,d.label(uid),uid)
			elif action=="via":
				if uid in c.via:
					c.via.erase(uid)
					c.get("siding",{}).erase(uid)
				else:c.via.append(uid)
			elif action=="target":
				_open(panel,{"id":c.id,"item":c.item,"b":uid,"via":c.via.duplicate(),"stage":"review","mixed_job":c.get("mixed_job",false),"proposal":d.proposal(c.id,uid,c.via,c.get("siding",{}))})
			else:_open(panel,{"id":uid})
		"mode":message=d.toggle_signal(c.id)
		"rename":
			if c.id in d.stops:
				panel.lettering.begin(panel,d.cards[d.stops[c.id].kind].name,d.label(c.id),24,d.w.works.rename.bind(c.id))
			return
		"line":
			if aux:d.recall(uid)
			else:_open(panel,{"line":uid})
		"new":_open(panel,{"id":c.id,"stage":"goods"})
		"show":panel.tab=1
		"mixed_new":_open(panel,{"id":c.id,"stage":"stops","item":"","via":[],"mixed_job":true})
		"waybill":
			if aux:message=d.Mixed.configure(d,line,0,0)
			else:
				Waybill.start(d,panel,line)
				return
		"mixed_wait":
			var choices:Array=d.Policy.WAITS
			line.max_wait=choices[clampi(choices.find(line.get("max_wait",0))+(-1 if aux else 1),0,choices.size()-1)]
		"goods":_open(panel,{"id":c.id,"stage":"stops","item":arg,"via":[]})
		"reset":
			c.via=[]
			c.erase("siding")
		"confirm":
			message=d.create(c.id,c.b,c.item,c.via,c.proposal)
			if message=="":
				if c.get("mixed_job",false):
					var fresh:Dictionary=d.lines.values().back()
					fresh.enabled=false
					Waybill.start(d,panel,fresh,true)
				else:panel.open("dispatch",{"line":d.lines.keys().back()})
		"car":
			if uid not in d.fleet:return
			if aux and line.get("kind")=="terminal":
				# The vehicle may have moved since the button was drawn. Follow
				# the displayed stop, never switch a forecast into a rover pin.
				var row:Dictionary=panel.current()
				if row.get("id")!=id or d.fleet[uid].line!=line.id:return
				var feed:int=row.get("details",{}).get("feed",0)
				if feed in [line.a,line.b]:
					Power.forecast(panel,feed,true)
				elif d.fleet[uid].has("road_hold") and d.w.freight.rover:
					_pin(panel,d.w.freight.rover.position,"Kestrel",d.w.freight.vehicle)
				else:panel.tip("Road clear")
				return
			if not aux and d.w.freight.train==uid and d.fleet[uid].get("alight",false):
				if d.rail.boarding_hold(d.fleet[uid]):
					message="Dismount to let the incoming train clear, then board again"
				elif not line.enabled and not (d.fleet[uid].recall and d.fleet[uid].mode=="away"):
					message="Resume scheduled departures first"
				else:
					d.fleet[uid].alight=false
					panel.close()
			elif not aux and not d.w.freight.train and line.kind=="station" and d.platform(uid).distance_to(d.w.actor.position)<16.:
				panel.close()
				d.w.freight.board(uid)
			else:_pin(panel,d.pose(uid).origin,"Vehicle %d"%uid)
		"call":panel.tip(d.call_train(line.id,uid))
		"feed":
			var levels:Array=d.motor.RATES
			var current:=levels.find(d.motor.rating(d.stops[uid]))
			d.stops[uid].rail_kw=levels[clampi(current+(-1 if aux else 1),0,levels.size()-1)]
		"grid":
			if not line.is_empty():Power.forecast(panel,line.b if aux else line.a,true)
			return
		"launch_feed":
			var stop:Dictionary=d.stops[line.a]
			var levels:Array=d.air.RATES
			var current:=levels.find(stop.get("feed_kw",d.air.Flight.FEED_KW))
			stop.feed_kw=levels[clampi(current+(-1 if aux else 1),0,levels.size()-1)]
		"enabled":
			if aux:d.recall(line.id)
			else:line.enabled=not line.enabled
		"interval":line.interval=clampi(line.interval+(-10 if aux else 10),0,600)
		"charger":
			var rates:Array=d.Traction.RATES
			var at:int=rates.find(d.charger_kw(line.a))
			d.stops[line.a].charger_kw=rates[clampi(at+(-1 if aux else 1),0,rates.size()-1)]
		"minimum":line.minimum=clampi(line.minimum+(-25 if aux else 25),0,100)
		"max_wait","return_wait","priority","to_store","home_store","return_minimum","release":
			message=Schedule.edit(d,line,action,aux)
		"return":
			if line.is_empty() or not d.Returns.supported(line):return
			if aux:message=d.set_return(line.id,"")
			else:_open(panel,{"line":line.id,"stage":"return"})
		"pickup":
			if line.is_empty() or c.get("stage")!="return":return
			message=d.set_return(line.id,arg)
			if message=="":
				panel.searching=false
				panel.query=""
				panel.back()
				return
		"add":message=d.add_vehicle(line.id)
		"recall":d.recall(line.id)
		"replace":_open(panel,{"line":line.id,"stage":"reroute","proposal":d.proposal(line.a,line.b)})
		"apply_road":
			message=d.reroute(line.id,[],c.proposal)
			if message=="":
				panel.back()
				panel.tip("Road replaced · paused")
				return
		"retire":_open(panel,{"line":line.id,"confirm":true})
		"remove":
			message=d.retire(line.id)
			if message=="":panel.open("dispatch",{"id":0})
		"back":panel.back()
	if message!="":d.w.report("Dispatch",message)
	if panel.visible:panel.rebuild()
