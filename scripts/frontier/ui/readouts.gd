extends RefCounted
## Summary rows are snapshots. The map can be open while production, the
## rover and freight continue to move. Keep pins independent of these rows.
const Cavern:=preload("res://scripts/frontier/geo/cavern.gd")
const Sounding:=preload("res://scripts/frontier/geo/sounding.gd")
const HEADINGS:=["SURVEY","CAVE SURVEY","POWER GRIDS","DELIVERIES","ATMOSPHERES","INSTALLATIONS","INDUSTRIAL SURVEY"]
const EMPTY:=[
	"Pulse the material scanner to bring three nearby readings onto the map.",
	"Approach a cave entrance to chart it. The slice control reveals terrain at the selected height.",
	"Build a generator and connect the first machine to see grid loads and available power.",
	"Connect machines or start a freight service to see deliveries over the last minute.",
	"Build a room or seal a factory hall to see its air supply.",
	"Place your first structure to add it to the site register.",
	"No regional survey available."
]

static func _row(p:Vector3,name:String,detail:String,alarm:=false)->Dictionary:
	return {"pos":p,"name":name,"detail":detail,"alarm":alarm}

static func case_number(box:Dictionary)->String:
	var number:int=absi(box.id)%10000 if box.get("rescue_cache",false) else box.id
	return "%03d"%number

static func source_number(w:Node,id:int)->String:
	return case_number(w.caches[id]) if id<0 and id in w.caches else "%03d"%id

static func case_title(box:Dictionary,fallback:="Field case")->String:
	return "Emergency rations" if box.get("rescue_cache",false) else "Lost pack" if box.get("rescue",false) else fallback

static func case_pin(box:Dictionary)->Dictionary:
	return {"id":box.id,"name":case_title(box,"Cargo")+"   "+case_number(box),"pos":box.pos}

static func pack_contents(w:Node,box:Dictionary)->String:
	var stock:Dictionary=box.stock
	var lead:=""
	for key:String in stock:
		if stock[key]>stock.get(lead,0) or (stock[key]==stock.get(lead,0) and key<lead):lead=key
	if lead.is_empty():return "Recover your equipment on foot"
	var name:String=w.net.items.get(lead,{}).get("name",lead.capitalize())
	var summary:="%d × %s"%[stock[lead],name]
	if stock.size()>1:summary+="   +%d more"%(stock.size()-1)
	return summary

static func status(w:Node,layer:int)->Array:
	var rows:=[]
	match layer:
		0:
			for d in w.returns:
				if d.amount==0:continue
				var echo:Dictionary=w.readings.get(d.id,{})
				var text:=Sounding.stratum(d,echo)
				var row:=_row(d.pos,d.name,text)
				if d.kind in ["seam","frost"]:row.method=w.book.Seam.method(w,d.item)
				row.echo=echo
				row.number=w.returns.find(d)+1
				row.pin=d.duplicate()
				rows.append(row)
		1:
			for cave in galleries(w):
				var start:int=rows.size()
				rows.append(_row(cave.pos,cave.name,"Entry   /   %.0f m   /   Floor %+.0f m"%[w.actor.position.distance_to(cave.pos),cave.center.y]))
				if w.pilot.visited.has(cave.name):
					var stop:=Cavern.station(cave,w.geo.bed)
					var label:String="Survey post" if cave.major else "Side passage"
					rows.append(_row(stop,cave.formation,"%s   /   %.0f m"%[label,w.actor.position.distance_to(stop)]))
					rows.append(_row(cave.exit,cave.name+"   /   Exit","Second portal   /   %.0f m"%w.actor.position.distance_to(cave.exit)))
				for i in range(start,rows.size()):
					rows[i].center=cave.center
					rows[i].radius=cave.length
		2:
			for grid in w.net.grid.networks.values():
				if not grid.has("generation"):continue
				var id:int=grid.id if grid.shed.is_empty() else grid.shed.front()
				if not w.works.sites.has(id):continue
				var status:="1 terminal" if grid.members.size()==1 else "%d terminals"%grid.members.size()
				if not grid.shed.is_empty():status="Load shed"
				elif not grid.standby.is_empty():status="%d held"%grid.standby.size()
				var title:="Grid %03d   ·   "%grid.id+status
				var detail:="%.2f / %.2f kW    %.1f kWh"%[grid.generation,grid.request,grid.charge]
				var alarm:bool=not grid.shed.is_empty()
				var backup:float=w.works.backup_kwh(id)
				if grid.members.size()==1 and backup>0.:
					title=w.works.site_name(id)+"   ·   Backup cell"
					detail="%.2f kW    /    %.2f kWh left"%[grid.request,backup]
					alarm=backup<.5
				rows.append(_row(w.works.sites[id].pos,title,detail,alarm))
		3:
			if w.freight.has_recording():
				for back:bool in [true,false]:
					var pin:Dictionary=w.freight.trail_pin(back)
					var item:=_row(pin.pos,"Follow to "+pin.name,w.freight.trace.measure()+("   /   Return" if back else "   /   Outbound"))
					item.pin=pin
					rows.append(item)
			for service in w.freight.transit.lines.values():
				var rate:=0
				for sample in service.recent:rate+=int(sample[1])
				var vehicles:Array=w.freight.transit.vehicles(service.id)
				var state:String=vehicles.front().status if vehicles else "No vehicle"
				var alarm:bool=not service.enabled
				if not service.enabled:state="Paused"
				elif service.kind=="station" and vehicles and not w.freight.transit._traction_live(service,vehicles.front()):
					# Both full names are already printed above this line.
					var from:bool=w.works.power(service.a)
					var to:bool=w.works.power(service.b)
					state="Destination offline" if from else "Origin offline" if to else "Both feeds offline"
					alarm=true
				var start:String=w.freight.transit.label(service.a)
				var end:String=w.freight.transit.label(service.b)
				var paired:bool=w.freight.transit.Returns.paired(service,vehicles)
				var row:=_row(w.works.sites[service.a].pos,start+(" ↔ " if paired else " → ")+end,"%d/min   %s"%[rate,state],alarm)
				row.paired=paired
				row.departure=start
				row.destination=end
				row.pin={"pos":row.pos,"site":service.a,"name":start}
				rows.append(row)
			for link in w.net.links.values():
				if link.kind=="power":continue
				var name:String=link.kind.capitalize()+" %03d    %03d → %03d"%[link.id,link.a,link.b]
				var warning:bool=not link.enabled or link.full or link.status.begins_with("No ") or link.status.contains("full") or link.status.contains("head")
				rows.append(_row(w.net.machines[link.b].pos,name,"%.0f/min   %s"%[link.rate,link.status],warning))
		4:
			var seen:={}
			for id in w.hab.owners:
				var zone:int=w.hab.owners[id]
				if seen.has(zone) or not w.hab.zones.has(zone):continue
				seen[zone]=true
				var report:Dictionary=w.hab.inspect(id)
				var state:="Safe" if report.safe else "Suit required"
				var note:="%s   %.0f%%   %.0f m³   %.1f kW"%[state,report.pressure*100.,report.volume,report.kw]
				var name:String=("Hall" if zone<0 else report.name)+"   %03d"%absi(zone)
				var target:Dictionary=w.works.site_pin(id)
				for piece in w.hab.owners:
					if w.hab.owners[piece]==zone and w.hab.pieces[piece].kind in ["hearth","airlock"]:
						target=w.works.site_pin(piece)
						break
				var row:=_row(target.pos,name,note,not report.safe)
				row.pin=target
				rows.append(row)
		5:
			for site in w.works.sites.values():
				var title:String=w.works.site_name(site.id)+"   %03d"%site.id
				var state:String=w.works.site_state(site.id)
				var target:Dictionary=w.works.site_pin(site.id)
				var row:=_row(target.pos,title,state)
				row.design=site.kind
				row.pin=target
				rows.append(row)
			# Supply and recovery cases can be selected by D-pad without
			# displacing installed sites or the three direct sensor returns.
			var cases:=[]
			for box:Dictionary in w.caches.values():
				var supply:bool=box.get("rescue_cache",false)
				if not supply and not box.get("rescue",false):continue
				var pin:=case_pin(box)
				var n:int=box.stock.get("ration",0)
				var text:=("%d ration"%n if n==1 else "%d rations"%n)+"   /   Eat indoors" if supply else pack_contents(w,box)
				var row:=_row(pin.pos,pin.name,text,not supply)
				row.pin=pin
				row.symbol="clinic" if supply else "pack"
				cases.append(row)
			cases.sort_custom(func(a,b):
				if a.alarm!=b.alarm:return a.alarm
				var left:float=w.actor.position.distance_squared_to(a.pos)
				var right:float=w.actor.position.distance_squared_to(b.pos)
				return left<right if left!=right else a.pin.id>b.pin.id)
			rows.append_array(cases)
		6:
			var focus:=preload("res://scripts/frontier/geo/provinces.gd").FOCUS
			var rates:=["Level manufacturing sites","135% silica   /   High sun","165% ice   /   Deep shade","140% iron   /   165% ilmenite","150% sulphur   /   Caves"]
			var samples:=["press","solar_tower","oxy_station","furnace","bore"]
			for i in w.geo.survey.landings.size():
				var p:Vector3=w.geo.survey.landings[i]
				var row:=_row(p,focus[i][0],rates[i] if w.geo.survey.regional else focus[i][1])
				row.design=samples[i]
				row.hint=focus[i][2]
				rows.append(row)
			if w.get("expeditions") and w.expeditions.story.done(1,0):
				for seam:Dictionary in w.geo.deposits:
					if seam.kind!="seam" or seam.item not in ["nickel","zircon"]:continue
					var spot:Vector3=w.geo.ground(Vector2(seam.pos.x,seam.pos.z))
					var name:String=w.item(seam.item)+"   ·   %d%%"%seam.get("grade",100)
					var depth:=maxf(0.,spot.y-seam.pos.y)
					var row:=_row(spot,name,"%.0f m below   /   %s"%[depth,seam.name])
					row.design="bore"
					row.hint="Orrery   /   "+name+"   ·   %.0f m down"%depth
					rows.append(row)
	return rows

static func galleries(w:Node)->Array:
	var known:=[]
	var close:=[]
	for c in w.geo.caves:
		if w.pilot.visited.has(c.name):known.append(c)
		elif minf(c.pos.distance_to(w.actor.position),c.exit.distance_to(w.actor.position))<400.:close.append(c)
	known.sort_custom(func(a,b):return a.center.distance_squared_to(w.actor.position)<b.center.distance_squared_to(w.actor.position))
	return known+close
