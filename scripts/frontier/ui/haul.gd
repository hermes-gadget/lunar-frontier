extends RefCounted
## Price separate orders from fresh batches. An optional find, local queue
## or nearby stock must not silently change another site's travel estimate.
const Network:=preload("res://scripts/frontier/industry/network.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Locator:=preload("res://scripts/frontier/ui/locator.gd")
const Career:=preload("res://scripts/frontier/sim/career.gd")
const Cargo:=preload("res://scripts/frontier/ui/orbital_bill.gd")
var _standard:Network
var _cache:={}

func _price(stage:int,goals:Dictionary)->Dictionary:
	if goals.is_empty():return {}
	var prev:Dictionary=_cache.get(stage,{})
	if prev.get("goals")==goals:return prev.raw
	if not _standard:_standard=Network.new()
	var bill:=_standard.plan_bundle(goals,stage)
	_cache[stage]={"goals":goals.duplicate(),"raw":bill.missing}
	return bill.missing

func _port_parts(w:Node,pad:int)->Dictionary:
	var result:={}
	for kind in w.port.AIRSIDE:
		var installed:=false
		for station in w.port.stations.values():
			if station.kind!=kind:continue
			if not pad or station.pos.distance_to(w.port.stations[pad].pos)<=w.port.RANGE:
				installed=true
				break
		if not installed:Supply.add(result,w.port.AIRSIDE[kind].cost)
	return result

func extraction(w:Node,key:String,stage:=-1)->Dictionary:
	if stage<0:stage=w.career.era
	if w.sandbox or stage<w.career.era:return {}
	var target:int=Career.EXTRACTION.get(stage,{}).get(key,0)
	if not target:return {}
	var made:int=w.net.produced.get(key,0)
	return {"stage":stage,"target":target,"made":made,"left":maxi(0,target-made)}

func _remaining(goal:Dictionary)->String:
	return "%d to extract"%goal.left if goal.left else "Target met"

func _orders(count:int)->String:
	return "Orders ×%d"%count if count else "No order"

func quote(w:Node,first:int,last:int)->Dictionary:
	var lines:=[]
	var total:={}
	var mass:=0.
	var pad:int=w.port._pad() if last>=7 else 0
	var loaded:Dictionary=w.port.manifests[pad].stock if pad else {}
	for stage in range(first,last+1):
		var goals:={}
		if stage<7:
			goals=w.career.outstanding() if stage==w.career.era else Career.SHIPMENTS[stage]
		else:
			# The qualification flight and two service flights are separate
			# orders. Count material already on the selected pad only once.
			if stage==7:goals=_port_parts(w,pad)
			for number in ([1] if stage==7 else [2,3]):
				if number<=w.port.flights:continue
				var parts:Dictionary=w.port.PARTS
				if number==w.port.flights+1:parts=Supply.shortfall(parts,loaded)
				Supply.add(goals,parts)
		var raw:=_price(stage,goals)
		lines.append({"stage":stage,"raw":raw})
		Supply.add(total,raw)
	for key in total:mass+=total[key]*w.net.items[key].kg
	# Extraction is progress, never another bill. Show the active target
	# beside the same material when pricing a later era on its own.
	var targets:={}
	for stage in Career.EXTRACTION:
		for key in Career.EXTRACTION[stage]:
			if (stage<first or stage>last) and not (stage==w.career.era and key in total):continue
			var goal:=extraction(w,key,stage)
			if goal:targets[key]=goal
	return {"total":total,"lines":lines,"mass":mass,"pad":pad,"extraction":targets}

func link(b,ore:="")->void:
	var w:Node=b.w
	if w.sandbox or w.career.era>=9:return
	var note:="Orders and mining targets" if w.era()<5 else "Surface orders and orbital cargo"
	var details:="Review surface orders and tanker flights. Station and ship construction have a separate cargo list from Beneath the Surface."
	if ore!="":
		var from:int=w.career.era
		var report:=quote(w,from,mini(8,from+1))
		var count:int=report.total.get(ore,0)
		note="%s    ×%d    /    %s"%[w.item(ore),count,"two eras" if from<8 else "Mars"]
		if report.extraction.has(ore):
			var goal:Dictionary=report.extraction[ore]
			note="Two eras · "+_orders(count)+" · "+_remaining(goal)
			details="%s   /   Era %02d\n%d extracted   ·   Target %d\nUse that output for orders too.\n\n"%[w.item(ore),goal.stage+1,goal.made,goal.target]+details
	b.row("haul","Haul estimate",note,details,"Compare")
	if b.page=="orders" and not b.rows.is_empty() and b.rows.back().id=="haul":
		b.rows.back().details["tool"]=true

func open(b,ore:="",stage:=-1)->void:
	b.child("haul",{"stage":stage})
	if ore=="" or b.rows.is_empty():return
	for i in b.rows.size():
		if b.rows[i].id==ore:
			b.choose(i)
			b._reveal()
			return

func populate(b)->void:
	var w:Node=b.w
	var stage:int=b.context.get("stage",-1)
	var start:int=stage if stage>=0 else mini(w.career.era,8)
	var choices:Array=[] if stage>=0 or start==8 else ["Two eras","Surface total","This era"]
	if w.get("orbit") and w.era()>=5 and (stage<0 or stage>=6):
		if choices.is_empty():choices.append("Surface orders")
		choices.append("Orbital cargo")
		if b.tab==choices.size()-1:
			b.heading("Haul estimate","Orbital construction",choices,false)
			Cargo.populate(b)
			return
	var last:int=start if stage>=0 or b.tab==2 else 8 if b.tab==1 else mini(8,start+1)
	var report:=quote(w,start,last)
	var title:String=Career.ERAS[start] if last==start else "Eras %02d – %02d"%[start+1,last+1]
	b.heading("Haul estimate","Planning tool   /   Not counted in objectives   /   %s   /   %.0f kg raw"%[title,report.mass],
			choices,false)
	var stored:=Locator.summary(w)
	var local:Dictionary=w.works.available(w.actor.position)
	var keys:Array=report.total.keys()
	for key in report.extraction:
		if key not in keys:keys.append(key)
	keys.sort_custom(func(a,c):
		var rank:Dictionary=w.net.book.RAW
		return rank.get(a,0)>rank.get(c,0) if rank.get(a,0)!=rank.get(c,0) else w.item(a)<w.item(c))
	for key in keys:
		var qty:int=report.total.get(key,0)
		var goal:Dictionary=report.extraction.get(key,{})
		var each:float=w.net.items[key].kg
		var access:int=local.get(key,0)
		var packed:int=w.pilot.cargo.get(key,0)
		var other:int=stored.get(key,{}).get("qty",0)
		var stages:=PackedStringArray()
		for line in report.lines:
			if line.raw.has(key):stages.append("%02d   %s     ×%d"%[line.stage+1,Career.ERAS[line.stage],line.raw[key]])
		if stages.is_empty():stages.append("No order inputs due for this material.")
		var parcels:="1 parcel" if qty==1 else "%d parcels"%qty
		var details:="Order inputs    /    %.1f kg    /    %s\n\n"%[each*qty,parcels]+"\n".join(stages)
		details+="\n\nIn pack    %d      Nearby supply    %d\nStored on the Moon    %d"%[packed,maxi(0,access-packed),other]
		var unlock:int=w.net.book.PULSE_ERA.get(key,99)
		var can_scan:bool=w.era()>=unlock
		if not can_scan and unlock<9:details+="\n\nScan from "+Career.ERAS[unlock]+"."
		var action:="Find stock" if other else "Scan seams" if can_scan else ""
		var extra:="Mining kit" if action else ""
		if not action:action="Mining kit"
		var brief:={"qty":qty,"mass":each*qty,"packed":packed,"near":maxi(0,access-packed),"stored":other,
			"stages":"\n".join(stages),"unit":w.net.extraction(key),"extraction":goal,"parcels":parcels}
		var note:String=b.Seam.method(w,key)+"    /    %.1f kg"%(each*qty)
		var amount:="×%d"%qty
		if goal:
			# Even hand-mineable iron needs powered output for its goal.
			note=brief.unit.name
			var target:=_remaining(goal)
			if w.era()<brief.unit.era:
				note+=" · Era %02d"%(brief.unit.era+1)
				if goal.left:target="Extract %d"%goal.left
			note+=" · "+target
			amount=_orders(qty)
			details="Era %02d   /   %d extracted   ·   Target %d   ·   "%[goal.stage+1,goal.made,goal.target]+_remaining(goal)+"\n\n"+details
		b.row(key,w.item(key),note,details,action,extra,amount,b.OKAY if access>=qty else b.TEXT,{"haul":brief})
	if keys.is_empty():
		b.row("clear","No raw materials due","Check operating milestones","No order inputs remain for this horizon. Check the programme objectives for the remaining requirement.","")
	var terms:="Order inputs cover undelivered goods at standard recipes, with a fresh batch per era. These quantities ignore stock, active jobs and spare parts.\n\nExtraction counts machine output, even after you move or process it. The same parcels can supply orders. Do not add the two figures.\n\nNearby supply includes parked rovers and depots within 22 m. Stored totals include those holds and machine buffers."
	if last>=7:
		terms+="\n\nIncludes Harrier structures and tanker loads. Price station modules and ship sections under Orbital cargo. Shuttles, the core, utilities and transport links are separate."
		if report.pad:terms+=" Using pad %03d."%report.pad
	b.row("terms","What counts","Standard recipe costs",terms,"")

func invoke(b,key:String,aux:bool)->void:
	if key.begins_with("cargo/"):
		Cargo.invoke(b,key,aux)
		return
	var w:Node=b.w
	if not w.net.book.RAW.has(key):return
	if aux or b.current().verb=="Mining kit":
		b.child("seam",{"item":key})
	elif b.current().verb=="Find stock":
		b.child("sources",{"item":key})
	elif w.era()>=w.net.book.PULSE_ERA[key]:
		b.close()
		w.pilot.preferred=key
		w.wheel.seam=true
		w.scan()
