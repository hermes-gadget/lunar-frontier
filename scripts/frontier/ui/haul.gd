extends RefCounted
## Price separate orders from fresh batches. An optional find, local queue
## or nearby stock must not silently change another site's travel estimate.
const Network:=preload("res://scripts/frontier/industry/network.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Locator:=preload("res://scripts/frontier/ui/locator.gd")
const Career:=preload("res://scripts/frontier/sim/career.gd")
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
	return {"total":total,"lines":lines,"mass":mass,"pad":pad}

func link(b,ore:="")->void:
	var w:Node=b.w
	if w.sandbox or w.career.era>=9:return
	var note:="Compare this order with later shipments"
	if ore!="":
		var from:int=w.career.era
		var report:=quote(w,from,mini(8,from+1))
		var count:int=report.total.get(ore,0)
		note="%s    ×%d    /    %s"%[w.item(ore),count,"two eras" if from<8 else "Mars"]
	b.row("haul","Haul estimate",note,"See the raw materials for this era and the next before leaving a mine. Check the full run through Mars or price one era alone.\n\nUses standard recipes and separate batches. Your parts list and stock stay unchanged.","Compare")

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
	var last:int=start if stage>=0 or b.tab==2 else 8 if b.tab==1 else mini(8,start+1)
	var report:=quote(w,start,last)
	var title:String=Career.ERAS[start] if last==start else "Eras %02d – %02d"%[start+1,last+1]
	b.heading("Haul estimate","%s   /   %.0f kg raw"%[title,report.mass],
			[] if stage>=0 or start==8 else ["Next two eras","Through Mars","Current era"],false)
	var stored:=Locator.summary(w)
	var local:Dictionary=w.works.available(w.actor.position)
	var keys:Array=report.total.keys()
	keys.sort_custom(func(a,c):
		var rank:Dictionary=w.net.book.RAW
		return rank.get(a,0)>rank.get(c,0) if rank.get(a,0)!=rank.get(c,0) else w.item(a)<w.item(c))
	for key in keys:
		var qty:int=report.total[key]
		var each:float=w.net.items[key].kg
		var access:int=local.get(key,0)
		var packed:int=w.pilot.cargo.get(key,0)
		var other:int=stored.get(key,{}).get("qty",0)
		var stages:=PackedStringArray()
		for line in report.lines:
			if line.raw.has(key):stages.append("%02d   %s     ×%d"%[line.stage+1,Career.ERAS[line.stage],line.raw[key]])
		var details:="%.1f kg    /    %d parcels\n\n"%[each*qty,qty]+"\n".join(stages)
		details+="\n\nIn pack    %d      Nearby supply    %d\nStored on the Moon    %d"%[packed,maxi(0,access-packed),other]
		var unlock:int=w.net.book.PULSE_ERA.get(key,99)
		var can_scan:bool=w.era()>=unlock
		if not can_scan and unlock<9:details+="\n\nScan from "+Career.ERAS[unlock]+"."
		var action:="Find stock" if other else "Scan seams" if can_scan else ""
		var extra:="Mining kit" if action else ""
		if not action:action="Mining kit"
		var brief:={"qty":qty,"mass":each*qty,"packed":packed,"near":maxi(0,access-packed),"stored":other,
			"stages":"\n".join(stages),"unit":w.net.extraction(key)}
		var method:String=b.Seam.method(w,key)
		b.row(key,w.item(key),method+"    /    %.1f kg"%(each*qty),details,action,extra,"×%d"%qty,b.OKAY if access>=qty else b.TEXT,{"haul":brief})
	if keys.is_empty():b.row("clear","No raw materials due","Check operating milestones","No remaining deliveries here. Switch tabs to see later orders.","")
	var terms:="Standard recipes with a fresh batch per era. Quantities cover undelivered orders. They do not subtract stock, active jobs or spare parts.\n\nNearby supply includes parked rovers and depots within 22 m. Stored totals include those holds and machine buffers."
	if last>=7:
		terms+="\n\nIncludes Harrier buildings and flight cargo. Excludes power, tanks, depots and links."
		if report.pad:terms+=" Using pad %03d."%report.pad
	b.row("terms","What counts","Standard recipe costs",terms,"")

func invoke(b,key:String,aux:bool)->void:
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
