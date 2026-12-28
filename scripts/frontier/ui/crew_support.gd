extends RefCounted
## Match a service request to the actual room and its supply circuit.
## A plan and a mark work at any distance. Operating the reserve still
## requires standing at the console or inside the source module.
const Recovery:=preload("res://scripts/frontier/hab/reclamation.gd")

static func tank(w:Node,source:int)->int:
	for m:Dictionary in w.net.machines.values():
		if m.kind=="tank" and m.stock.get("air",0)>0 and m.pos.distance_to(w.works.sites[source].pos)<22.:
			return m.id
	return 0

static func _here(w:Node,source:int)->bool:
	if w.freight.riding or w.work.tool!="":return false
	if w._target==source or w.hab.zone_at(w.actor.position)==source:return true
	return w.hab.pieces[source].kind=="hearth" and w.commission.at_ramp(source)

static func condition(w:Node,key:String)->Dictionary:
	var house=w.career.housing
	var candidates:Array=house.FITTED.get(key,[key])
	for service in candidates:
		var site:int=house.blocked_at.get(service,0)
		if not site or site not in w.hab.pieces:continue
		if key in house.FITTED and w.hab.pieces[site].kind!=key:continue
		var room:Dictionary=w.hab.inspect(site)
		var source:int=w.hab._source(site)
		if not source or source not in w.works.sites or room.commissioned or room.leak!=null:continue
		if not room.powered or room.pressure>=.92 or source in w.commission.pending:continue
		if Recovery.selected(w.hab,w.hab._circuit(site)):continue
		var supply:Dictionary=w.hab.pieces[source]
		var name:String=w.works.site_name(source)
		var access:=_here(w,source)
		var count:int=w.pilot.cargo.get("cartridge",0)
		var pump:=tank(w,source)
		var units:int=w.net.machines[pump].stock.air if pump else 0
		var needed:=ceili(maxf(0.,room.fill_gap-units*w.hab.AIR_PACK.air-.001)/w.hab.AIR_PACK.cartridge)
		var verb:="Air reserve" if access else ("Mark Hearth" if supply.kind=="hearth" else "Mark air plant")
		var owner:int=w.hab.owners.get(site,0)
		var text:="Air reserve at %s %03d"%[name,source]
		if owner>0 and owner!=site:
			text="%s %03d   /   Air at %s %03d"%[w.works.site_name(owner),owner,name,source]
		if room.cartridges==0:
			text+="\nEnough air in storage. Keep circulation powered."
		else:
			if units:text+="\nPump air from tank %03d first. It holds %d units."%[pump,roundi(units*w.hab.AIR_PACK.air)]
			if needed:
				var qty:="one Gas cartridge" if needed==1 else "%d Gas cartridges"%needed
				if count>=needed:text+="\nUse "+qty+" from your pack."
				elif not count:text+="\nMake "+qty+" in the field fabricator."
				else:text+="\nUse %s. You carry %d and need %d more."%[qty,count,needed-count]
		var plan:=count<needed
		return {"supply":source,"site":site,"needed":needed,"count":count,"pump":pump,
			"pressure":room.pressure,"gap":room.fill_gap,"filling":room.cartridges==0,
			"name":name,"text":text,"plan":plan,"local":access,
			"verb":"Plan gas" if plan else verb,"aux":verb if plan else ""}
	return {}

static func row(b,key:String,title:String,note:String)->bool:
	var service:=condition(b.w,key)
	if service.is_empty():return false
	var state:="Filling" if service.filling else "Air needed"
	b.row("design/"+key,title,note,service.text,service.verb,service.aux,state,b.TEXT if service.filling else b.WARN,service)
	return true

static func visit(b,id:String,aux:bool)->void:
	var w:Node=b.w
	var shown:Dictionary=b.current().details
	var service:=condition(w,id.trim_prefix("design/"))
	if service.is_empty() or shown.supply!=service.supply or shown.verb!=service.verb or shown.aux!=service.aux:
		b.rebuild()
		b.tip("Room conditions changed")
		return
	if service.plan and not aux:
		# The plan accounts for carried cartridges itself.
		b.child("plan",{"item":"cartridge","n":service.needed,"portable":true})
		return
	var source:int=service.supply
	if service.local:
		b.child("station",{"id":source})
		for i in b.rows.size():
			if b.rows[i].id=="air":
				b.choose(i)
				b._reveal()
				break
	else:
		var pos:Vector3=w.works.sites[source].pos
		if w.hab.pieces[source].kind=="hearth":pos=w.hab.entry(source)
		w.pilot.pin={"name":service.name+" · Air reserve","pos":pos,"site":source}
		b.close()
