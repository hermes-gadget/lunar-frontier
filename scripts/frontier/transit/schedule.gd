extends RefCounted
## Scheduling stays on the operating line, beside the default minimum,
## spacing and return controls. No setting starts a shipment on its own.
const Policy:=preload("res://scripts/frontier/transit/policy.gd")
const KEYS:=["max_wait","priority","to_store","home_store","return_minimum","return_wait","release"]


static func _label(d,site:int)->String:
	if not site:return "Any receiving store"
	var card:Dictionary=d.w.works.sites.get(site,{})
	var fallback:="Tank" if card.get("kind")=="tank" else "Depot"
	return "%s   /   %03d"%[card.get("label",fallback if card else "Missing store"),site]


static func _destination(panel,d,line:Dictionary,back:bool)->void:
	var kind:="home_store" if back else "to_store"
	var stop:int=line.a if back else line.b
	var item:String=line.return_item if back else line.item
	var target:int=line.get(kind,0)
	var window:Dictionary=d.cargo_window(line.b if back else line.a,stop,item,target)
	var detail:="Receive %s at %s. %d spaces free after cargo already booked.\n\n"%[d.w.item(item),d.label(stop),window.free]
	if target and window.destinations.is_empty():
		detail+="Power the selected store within 22 m or choose another."
	else:detail+="Choose a single powered depot or tank within 22 m. Any store lets vehicles share available space across the yard."
	detail+="\n\nThis applies to new pickups. Loaded vehicles keep their own destination."
	panel.row(kind,"Home storage" if back else "Receiving storage",_label(d,target),detail,"Next store","Any store" if target else "")


static func _limit(panel,line:Dictionary,back:bool)->void:
	var seconds:=Policy.wait_limit(line,back)
	var note:="%d s"%seconds if seconds else "Collect or leave" if back else "Wait for minimum"
	var body:="Start counting at the powered loading bay once the timetable allows a pickup. "
	if back:
		body+="At the limit, take what fits or go home empty. With no wait, a short load leaves the vehicle empty. Passengers can always leave."
	else:
		body+="At the limit, a partial load can leave as soon as at least one item fits. With no limit, wait for the minimum. Charging and route clearances come after loading."
	panel.row("return_wait" if back else "max_wait","Return wait limit" if back else "Outward wait limit",note,body,"Longer","Shorter" if seconds else "")


static func rows(panel,d,line:Dictionary)->void:
	_limit(panel,line,false)
	panel.row("priority","Dispatch priority",Policy.PRIORITIES[line.get("priority",1)],"Set who gets unassigned cargo and storage when services request them at the same time. Existing bookings, rail signals and riders keep their place.","Raise","Lower")
	_destination(panel,d,line,false)
	if line.has("return_item"):
		var qty:=Policy.required(line,d.capacity(line.kind,line.return_item),true)
		var pct:int=line.get("return_minimum",0)
		var detail:="Request at least %d of %s and matching space at home. If the load is short, the return wait limit applies."%[qty,d.w.item(line.return_item)]
		panel.row("return_minimum","Return minimum","%d%%"%pct if pct else "Any load",detail,"Raise","Lower")
		_limit(panel,line,true)
		_destination(panel,d,line,true)
	var records:=PackedStringArray()
	for v:Dictionary in d.vehicles(line.id):
		if not v.has("dropoff"):continue
		records.append("%03d   /   %d × %s   →   %s"%[v.id,v.load,d.w.item(d.Returns.item(line,v)),_label(d,v.dropoff)])
	if records.size():
		var body:="\n".join(records)+"\n\nKeep each load aboard and let it use any compatible powered store in its receiving yard. Future pickup settings stay in place."
		panel.row("release","Redirect booked loads","%d bound to a store"%records.size(),body,"Use any store")


static func receipts(line:Dictionary)->String:
	# Count accepted units immediately, even if a partial load remains on
	# board. Only completed consignments increment the delivery counters.
	var units:int=line.delivered
	for count:int in line.get("returned",{}).values():units+=count
	var trips:int=line.arrivals+line.get("return_runs",0)
	return "Line total   ·   %d %s   ·   %d %s"%[units,"unit" if units==1 else "units",trips,"delivery" if trips==1 else "deliveries"]


static func report(panel,d,line:Dictionary)->void:
	var gauge:Dictionary=d.metering(line.id)
	var fill:="Last %d s   ·   "%ceili(gauge.seconds)
	fill+="%.1f%% full"%gauge.fill if gauge.slots else "No departures"
	var goods:String=d.w.goods(gauge.received) if gauge.received else "No receipts"
	var detail:="Last %.1f s   ·   %.2f units / min\n\nDelivered   %d units   /   %.1f kg\n%s\n\nDepartures   %d   ·   %d / %d slots filled\nRates count only unloaded cargo. Fill counts actual departures, including booked returns."%[gauge.seconds,gauge.rate,gauge.units,gauge.kg,goods,gauge.departures,gauge.loaded,gauge.slots]
	panel.row("meter","Freight meter",fill,receipts(line)+"\n"+detail,"","","%.1f / min"%gauge.rate)


static func edit(d,line:Dictionary,key:String,aux:bool)->String:
	if line.is_empty() or not d.Returns.supported(line):return "Freight line unavailable"
	var direction:=-1 if aux else 1
	var value:int=line.get(key,1 if key=="priority" else 0)
	match key:
		"max_wait","return_wait":
			var idx:=Policy.WAITS.bsearch(value)
			if idx<Policy.WAITS.size() and Policy.WAITS[idx]!=value and not aux:idx-=1
			value=Policy.WAITS[clampi(idx+direction,0,Policy.WAITS.size()-1)]
		"priority":value=clampi(value-direction,0,2)
		"return_minimum":value=clampi(value+direction*25,0,100)
		"to_store","home_store":
			var back:=key=="home_store"
			if back and not line.has("return_item"):return "Choose return cargo first"
			var sites:=[0]
			sites.append_array(d.stores(line.a if back else line.b,line.return_item if back else line.item))
			if sites.size()==1 and not value:return "Power a compatible store within 22 m"
			value=0 if aux else sites[(sites.find(value)+1)%sites.size()]
		"release":
			for v:Dictionary in d.vehicles(line.id):v.erase("dropoff")
			d.revision+=1
			return ""
	return d.set_policy(line.id,{key:value})
