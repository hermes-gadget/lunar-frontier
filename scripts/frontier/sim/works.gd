extends RefCounted
## One construction ledger across all disciplines. An installed entity has a
## permanent integer ID and a record of what was actually paid to build it.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Pilot:=preload("res://scripts/frontier/sim/pilot_record.gd")
const Relay:=preload("res://scripts/frontier/sim/relay_access.gd")
const MiningKit:=preload("res://scripts/frontier/sim/mining_kit.gd")
const Design:=preload("res://scripts/frontier/sim/design.gd")
const Retrofit:=preload("res://scripts/frontier/hab/retrofit.gd")
const Alignment:=preload("res://scripts/frontier/sim/alignment.gd")
const Approach:=preload("res://scripts/frontier/hab/approach.gd")
const Relocation:=preload("res://scripts/frontier/sim/relocation.gd")
const Staged:=preload("res://scripts/frontier/sim/staged_plans.gd")
const Service:=preload("res://scripts/frontier/sim/section_service.gd")
const Routing:=preload("res://scripts/frontier/sim/routing.gd")
const LINKS:=["belt","lift","pipe","power"]
const COMMISSION:={"fission":16.0,"pad":24.0,"reactor_hall":23.,"reactor_pod":16.,"solar_tower":12.}
const CREW_CLEARANCE:="Hold steady for the crew to move aside"
var w:Node
var cards:={}
var sites:={}
var bills:={}
var timers:={}
var templates:=[]
var _drawings:={}
var _refit_key:=[]
var _refit_cost:={}
var _service_key:=[]
var _service_cost:={}
var history:=[]
var revision:=0
var source_names:={}
var blocked:=""
var _design:=Design.new()
var _moves:=Relocation.new()
var plans:={}
var next_plan:=1
var _staged:=Staged.new()

func setup(owner:Node)->void:
	w=owner
	for group:Dictionary in [w.hab.catalog,w.net.cards,w.freight.cards,w.port.cards]:
		for kind in group:
			assert(not cards.has(kind),"Duplicate building "+str(kind))
			cards[kind]=group[kind]

func snapshot()->Dictionary:
	return {"sites":sites,"bills":bills,"timers":timers,"templates":templates,
		"plans":plans.duplicate(true),"next_plan":next_plan}

func restore(s:Dictionary)->void:
	sites=s.sites
	bills=s.bills
	timers=s.timers
	templates=s.templates
	plans=s.get("plans",{}).duplicate(true)
	for plan in plans.values():_design.recover_fittings(plan)
	next_plan=s.get("next_plan",1)
	_drawings.clear()
	revision+=1

func nearest(kind:String,pos:Vector3,range_m:=INF)->int:
	var best:=0
	var dist:=range_m*range_m
	for p in sites.values():
		if p.kind!=kind:continue
		var d:=pos.distance_squared_to(p.pos)
		if d<dist:
			dist=d
			best=p.id
	return best

func count(kind:String)->int:
	var total:=0
	for p in sites.values():
		if p.kind==kind:total+=1
	return total

func site_name(id:int)->String:
	if not sites.has(id):return ""
	var p:Dictionary=sites[id]
	if p.has("label"):return p.label
	return "FIELD WORKS" if p.kind=="sign" else cards[p.kind].name

# A visitor needs the foot of the ramp, including any paid extension.
# The building origin is still used for construction and supply distance.
func site_pin(id:int)->Dictionary:
	var p:Dictionary=sites[id]
	var pin:={"name":site_name(id),"site":id,"pos":p.pos}
	if p.kind in Approach.FRONT and id in w.hab.pieces:
		var toe:=Approach.end(w.hab,p)
		pin.pos=w.hab.entry(id) if not toe.is_finite() else p.pos+w.hab.turn(toe,p.yaw)+Vector3.UP*.20
		pin.name+=" · Ramp"
	return pin

# The map keeps the walkable landing. Between the rails, aim at the lock
# instead of directing the engineer back down a ramp they just climbed.
func walk_pin(pin:Dictionary,feet:Vector3)->Dictionary:
	var site:Variant=pin.get("site",pin.get("id"))
	if not site is int:return pin
	var p:Dictionary=w.hab.pieces.get(site,{})
	if p.get("kind")!="hearth":return pin
	var local:Vector3=w.hab.turn(feet-p.pos,-p.yaw)
	if local.z>=-8.6:
		if absf(local.x)<=3. and local.z<=5. and (w.hab.chamber_at(feet)==site or w.hab.zone_at(feet)==site):return {}
		return pin
	if absf(local.x)>1.05 or local.y>.8 or feet.y<pin.pos.y-.65:return pin
	var foot:Vector3=w.hab.turn(pin.pos-p.pos,-p.yaw)
	if local.z<foot.z-2.5:return pin
	if w.hab.seal_stage(site)<4:
		# A paid apron can begin several metres outside commissioning
		# reach. Keep the landing on approach, then guide up the rails.
		if local.z<foot.z+.5:return pin
		var console:=Approach.threshold(p)
		if local.z>=console.z-.4:return {}
		return {"site":site,"name":site_name(site)+" · Ramp console",
			"pos":p.pos+w.hab.turn(console+Vector3.UP*.2,p.yaw)}
	var lock:Dictionary=w.hab.state[site]
	if lock.get("entered_from_inside",false) and lock.outer>.001:return {}
	return {"site":site,"hatch":true,"name":site_name(site)+" · Airlock","pos":w.hab.lock_center(site)}

func rename(value:String,id:int)->String:
	if id not in sites:return "Site no longer installed"
	var p:Dictionary=sites[id]
	var label:=value.strip_edges().left(24)
	if label.is_empty():p.erase("label")
	else:p.label=label
	if p.kind=="sign":
		w.hab.pieces[id].label=site_name(id)
		w.hab.revision+=1
	if w.pilot.pin.get("site")==id:w.pilot.pin.name=site_pin(id).name
	revision+=1
	return ""

func paint_site(id:int,change:int)->void:
	if id not in w.hab.pieces or id not in sites:return
	var tone:=posmod(int(sites[id].get("color",0))+change,7)
	sites[id].color=tone
	w.hab.pieces[id].color=tone
	w.hab.revision+=1
	revision+=1

func rename_template(value:String,index:int)->String:
	if index<0 or index>=templates.size():return "Design no longer available"
	var label:=value.strip_edges().left(24)
	if label.is_empty():return "Enter a design name"
	templates[index].name=label
	return ""

func rename_service(value:String,index:int,edge:int)->String:
	if index<0 or index>=templates.size():return "Design no longer available"
	var ports:Array=templates[index].outside
	for i in ports.size():
		if not ports[i].has("name"):ports[i].name=Service.name_for(w,ports[i],i)
	return Service.rename(value,ports,edge)

func discard_template(index:int)->String:
	if index<0 or index>=templates.size():return "Design no longer available"
	if w.work.tool=="stamp":
		if w.work.plan_index==index:w.work.cancel(false)
		elif w.work.plan_index>index:w.work.plan_index-=1
	if w.pilot.checklist.has("template"):
		if w.pilot.checklist.template==index:w.pilot.checklist={}
		elif w.pilot.checklist.template>index:w.pilot.checklist.template-=1
	templates.remove_at(index)
	_drawings.clear()
	return ""

func power(id:int)->bool:
	return w.net.machines.has(id) and w.net.machines[id].powered and not timers.has(id)

func backup_kwh(id:int)->float:
	# The integral cell keeps this source circulating air but cannot power
	# the external grid. Report the source's own charge, not the whole zone.
	if power(id) or sites.get(id,{}).get("kind","") not in ["hearth","air_plant"]:return 0.
	var state:Dictionary=w.hab.state.get(id,{})
	if not state.get("power",false):return 0.
	return float(state.get("charge",0.))/3600.

func site_state(id:int)->String:
	var reserve:=backup_kwh(id)
	if reserve>0.:return "Backup cell   /   %.2f kWh left"%reserve
	var card:Dictionary=cards[sites[id].kind]
	return w.net.machines.get(id,{}).get("status",card.category)

func remote_ok(mast:int)->bool:
	return Relay.link_issue(w,mast)==""

func sources(pos:Vector3,remote:=0)->Array:
	var out:=[]
	if remote and not remote_ok(remote):return out
	if not remote:
		source_names[1]="Field pack"
		out.append({"id":1,"stock":w.pilot.cargo})
		for vehicle in w.freight.parked(pos,Supply.RADIUS):
			source_names[vehicle.id]="Kestrel"
			out.append(vehicle)
		if w.get("expeditions") and w.expeditions.car and not w.expeditions.driving:
			var car:Dictionary=w.expeditions.car
			if car.p.distance_to(pos)<=Supply.RADIUS:
				source_names[car.id]="Wayfarer"
				out.append({"id":car.id,"stock":car.stock})
	for p in sites.values():
		if p.kind=="depot" and pos.distance_to(p.pos)<=Supply.RADIUS and (not remote or Relay.supplies(w,remote,p)):
			source_names[p.id]="Depot %03d"%p.id
			out.append({"id":p.id,"stock":w.net.machines[p.id].stock})
	return out

# The catalogue shows what is within reach of the player. A projection
# can cross the supply boundary even while the player stands still.
func _stranded_source(stores:Array,missing:Dictionary)->String:
	for source:Dictionary in sources(w.actor.position):
		if source.id==1 or stores.any(func(s):return s.id==source.id):continue
		for item in missing:
			if source.stock.get(item,0)>0:return source_names[source.id]
	return ""

func available(pos:Vector3,remote:=0)->Dictionary:
	var out:={}
	for source in sources(pos,remote):Supply.add(out,source.stock)
	return out

const Forecast:=preload("res://scripts/frontier/industry/parts_forecast.gd")
func workshop_stock(pos:Vector3)->Dictionary:
	return Forecast.count(w,pos)

const SUITES:={
	"quarters":{"title":"Furnished living module","parts":["room","bunk","mess"]},
	"biosystems":{"title":"Biosystems laboratory","parts":["room","lab","greenhouse"]},
	"infirmary":{"title":"Recovery room","parts":["room","clinic"]},
}

func suite_order(order:Dictionary)->Dictionary:
	# Earlier pinned lists stored just the quarters flag.
	return SUITES.get(order.get("suite","quarters"),SUITES.quarters)

func credit_construction(order:Dictionary,ids:Array)->void:
	if order.has("trip"):
		for id in ids:Pilot.mark(order,"design/"+sites[id].kind,1)
	elif order.has("design"):
		for id in ids:
			if sites[id].kind==order.design:order.n-=1
		if order.n<=0:order.clear()
	elif order.has("quarters"):
		var parts:Array=suite_order(order).parts
		for id in ids:
			var kind:String=sites[id].kind
			if kind in parts:order[kind]=mini(order.n,int(order.get(kind,0))+1)
		if parts.all(func(key):return order.get(key,0)>=order.n):order.clear()

func packing_parts(line:String)->Dictionary:
	var key:=line.get_slice("/",1)
	if line.begins_with("design/") and key in cards:
		return cards[key].cost.duplicate()
	if line.begins_with("item/") and key in w.net.items and not w.net.items[key].fluid and not w.ops.is_rare(key):
		return {key:1}
	return {}

func packing_bill(lines:Dictionary)->Dictionary:
	var goals:={}
	for line in lines:Supply.add(goals,packing_parts(line),lines[line])
	return goals

func target_items(order:Dictionary)->Dictionary:
	var count:int=order.get("n",1)
	if order.has("seam_kit"):
		if not order.seam_kit is String or not order.get("kit") is String:return {}
		return packing_bill(MiningKit.lines(w.net,order.seam_kit,order.kit))
	if order.has("link_tier"):
		if not order.link_tier is int or not order.get("grade") is int:return {}
		var tier:=upgrade_terms(order.link_tier,order.grade)
		return tier.cost if not tier.error else {}
	if order.has("refit"):
		var token:=[order.refit,order.get("mode",""),w.hab.revision,w.net.revision,w.unlimited]
		if token!=_refit_key:
			_refit_key=token
			_refit_cost={}
			if order.refit is int and sites.has(order.refit) and order.get("mode") is String:
				var offer:=Retrofit.quote(w,order.refit,order.mode)
				if offer.order:_refit_cost=offer.order.cost
		return _refit_cost.duplicate()
	if order.has("trip"):return packing_bill(order.trip)
	if order.has("packing"):return packing_bill(w.pilot.packing)
	if order.has("tech"):
		var key:String=order.tech
		if key not in w.career.TECH or w.career.has(key):return {}
		return w.career.TECH[key][3].duplicate()
	if order.has("quarters"):
		var goals:={}
		for key in suite_order(order).parts:
			var left:int=count-order.get(key,0)
			if left>0:Supply.add(goals,cards[key].cost,left)
		return goals
	if order.has("template"):
		var index:int=order.template
		if index<0 or index>=templates.size():return {}
		var goals:={}
		Supply.add(goals,template_bill(index),count)
		return goals
	if order.has("design") and cards.has(order.design):
		var goals:={}
		Supply.add(goals,cards[order.design].cost,count)
		return goals
	if order.has("shipment"):
		return w.career.outstanding() if w.career.era==order.shipment else {}
	if order.has("item"):return {order.item:count}
	return {}

func target_name(order:Dictionary)->String:
	if order.get("seam_kit") is String and order.seam_kit in w.net.book.RAW:return w.item(order.seam_kit)+" kit"
	if order.has("link_tier"):return "Line upgrade"
	if order.has("refit"):return "Factory pressure refit"
	if order.has("trip"):return "Field trip"
	if order.has("packing"):return "Expedition supplies"
	if order.has("tech") and order.tech in w.career.TECH:return w.career.TECH[order.tech][1]
	if order.has("quarters"):return suite_order(order).title
	if order.has("template") and order.template>=0 and order.template<templates.size():return templates[order.template].name
	if order.get("design","") in cards:return cards[order.design].name
	if order.has("shipment"):return "Programme shipment"
	if order.has("item"):return w.item(order.item)
	return "Parts"

func bill(pos:Vector3,cost:Dictionary,remote:=0)->Dictionary:
	return Supply.preview(cost,sources(pos,remote),w.unlimited)

func spend(pos:Vector3,cost:Dictionary,remote:=0)->bool:
	var list:=sources(pos,remote)
	return Supply.commit(Supply.preview(cost,list,w.unlimited),list)

func dimensions(piece:Dictionary)->Vector3:
	var size:Vector3=cards[piece.kind].size
	return size if piece.yaw%2==0 else Vector3(size.z,size.y,size.x)

func box(piece:Dictionary)->AABB:
	if w.hab.catalog.has(piece.kind):return w.hab.bounds(piece)
	if piece.kind=="kestrel":return Alignment.vehicle_frame(self,piece)*Alignment.chassis(self)
	var size:=dimensions(piece)
	return AABB(piece.pos-Vector3(size.x,0.,size.z)*.5,size)

func snap(kind:String,pos:Vector3,yaw:int,fine:bool,color:int)->Dictionary:
	var p:={"kind":kind,"pos":pos,"yaw":posmod(yaw,4),"color":color}
	if w.hab.catalog.has(kind):
		p.pos=w.hab.snap(kind,pos,yaw,fine)
	elif kind in ["digger","bore","oxy_station"]:
		var best:=8.
		for point in w.geo.deposits:
			if point.kind!=("frost" if kind=="oxy_station" else "seam") or point.pos.distance_to(pos)>=best:continue
			best=point.pos.distance_to(pos)
			p.pos=point.pos
			p.ore=point.item
			p.seam=point.id
	elif not fine:
		p.pos=Vector3(snappedf(pos.x,.5),pos.y,snappedf(pos.z,.5))
	return p

func _blocked(piece:Dictionary,q:Dictionary)->bool:
	if w.hab.catalog.has(piece.kind) and w.hab.catalog.has(q.kind):return false
	var volume:=box(piece).grow(-.018)
	if not volume.intersects(box(q)):return false
	if q.kind=="kestrel":return Alignment.chassis(self).intersects(Alignment.vehicle_frame(self,q).inverse()*volume)
	return true

func _access(piece:Dictionary,bounds:AABB,q:Dictionary)->bool:
	if q.kind in Approach.FRONT and Approach.blocks(w.hab,q,piece,bounds):return true
	return piece.kind in Approach.FRONT and Approach.blocks(w.hab,piece,q,box(q))

func landing_cost(piece:Dictionary)->Dictionary:
	if piece.kind!="hearth":return {}
	var sections:=Approach.sections(Approach.end(w.hab,piece))
	return {"plate":sections} if sections else {}

func seam_issue(piece:Dictionary)->String:
	if not piece.get("ore") is String or not w.net.extractor_for(piece.ore):return "Aim at an industrial seam"
	var seam:Dictionary=w.geo.survey.catalog.get(piece.get("seam",""),{})
	if seam.get("kind")!="seam" or seam.item!=piece.ore or seam.pos!=piece.pos:
		return "Centre the extractor on its seam · reset offsets"
	return ""

func check(piece:Dictionary,extra:Array=[],moving:=0)->String:
	var kind:String=piece.kind
	if not cards.has(kind) or cards[kind].era>w.era():return "Technology locked"
	var pos:Vector3=piece.pos
	if absf(pos.x)>7980. or absf(pos.z)>7980.:return "Outside the survey area"
	var bounds:=box(piece)
	if w.freight.carrier and w.freight.carrier.overlaps(bounds):return "Move the Outrider trailer clear of the site"
	var airspace:String=w.freight.transit.flight_conflict(bounds)
	if airspace!="":return airspace
	if bounds.intersects(AABB(w.geo.spawn-Vector3(1.6,0,1.6),Vector3(3.2,3.5,3.2))):return "Keep clear of the descent stage"
	if bounds.grow(-.035).intersects(AABB(w.actor.position+Vector3(-.31,.08,-.31),Vector3(.62,1.74,.62))):return "Step outside the footprint"
	for person:Vector3 in w.crew.positions():
		if bounds.grow(-.035).intersects(AABB(person+Vector3(-.29,.08,-.29),Vector3(.58,1.7,.58))):return CREW_CLEARANCE
	if w.hab.catalog.has(kind):
		var more:=[]
		for q in extra:
			if w.hab.catalog.has(q.kind):more.append(q)
		var reason:String=w.hab.validate(piece,more)
		if not reason.is_empty():return reason
		if kind=="hearth":
			var access:=Approach.landing(w.hab,piece)
			if access!="":return access
			for segment in Approach.passage(w.hab,piece):
				if segment.intersects(AABB(w.geo.spawn-Vector3(1.6,0,1.6),Vector3(3.2,3.5,3.2))):
					return "Ramp blocked by the descent stage · rotate or reposition"
	else:
		if kind=="oxy_station":
			var deposit:Dictionary=w.geo.survey.catalog.get(piece.get("seam",""),{})
			if deposit.get("kind")!="frost" or piece.get("ore")!="frost" or not pos.is_equal_approx(deposit.pos):
				return "Aim at shallow ice   ·   Scan for frost"
		if kind in ["digger","bore"]:
			var issue:=seam_issue(piece)
			if issue:return issue
			if w.net.extractor_for(piece.ore)=="bore" and kind!="bore":return "Deep seam · gallery borer required"
			if w.era()<w.net.extraction_era(piece.ore):return "Extract in "+str(w.career.ERAS[w.net.extraction_era(piece.ore)])
		if kind in ["digger","bore","oxy_station"]:
			# Older colonies can have a displaced miner. Its deposit is
			# still occupied even when the two footprints would be clear.
			for existing in sites.values()+extra:
				if existing.get("seam")==piece.seam and existing.get("id",-1)!=moving:
					return "This ice patch already has a station" if kind=="oxy_station" else "This seam already has an extractor"
		var floor_y:float=w.geo.floor_at(pos+Vector3.UP*.5)
		var supported:=absf(pos.y-floor_y)<1.3
		for q in w.hab.near(pos)+extra:
			if not w.hab.catalog.has(q.kind):continue
			if w.hab.shape(q) in ["floor","roof"] and box(q).grow(.07).has_point(pos):supported=true
		if not supported:return "Place on solid ground or a deck"
		if w.geo.solid(pos+Vector3.UP*.35):return "Excavate the site first"
		if kind in w.freight.cards:
			var issue:String=w.freight.check(piece)
			if issue!="":return issue
	var vehicle:bool=kind in Alignment.VEHICLES
	for q in sites.values():
		if moving and q.id==moving:continue
		if absf(q.pos.x-pos.x)>=54 or absf(q.pos.z-pos.z)>=54:continue
		if q.kind in Alignment.VEHICLES:vehicle=true
		if _blocked(piece,q):return "Overlaps "+str(cards[q.kind].name)
		if _access(piece,bounds,q):return Approach.KEEP
	for q in extra:
		if q.kind in Alignment.VEHICLES:vehicle=true
		if _blocked(piece,q):return "Overlap in selection"
		if _access(piece,bounds,q):return Approach.KEEP
	if vehicle:return Alignment.access(self,piece,extra,moving).get("error","")
	return ""

func can_relocate(id:int)->String:
	return Relocation.issue(w,id)

func move_quote(id:int,piece:Dictionary)->Dictionary:
	return _moves.preview(w,id,piece)

func relocate(offer:Dictionary)->String:
	var error:=_moves.commit(w,offer)
	if error=="":Staged.reopen(plans,offer.disconnected)
	return error

func stage(parts:Array,links:Array=[],remote:=0,append_to:=0,title:="")->Dictionary:
	return _staged.stage(w,parts,links,remote,append_to,title)

func plan_quote(id:int,selected:Array=[],remote:=0,include_links:=true)->Dictionary:
	return _staged.preview(w,plans.get(id,{}),selected,remote,include_links)

func build_plan(offer:Dictionary)->String:
	return _staged.commit(w,offer)

func discard_plan(id:int)->String:
	if not plans.erase(id):return Staged.GONE
	revision+=1
	return ""

func _validate_layout(parts:Array,remote:int,detail:Dictionary={})->String:
	if parts.is_empty():return "Choose a design"
	if remote:
		var problem:=Relay.issue(w,remote)
		if problem:return Relay.reason(problem,remote)
	var waiting:=[]
	for piece in parts:
		if piece.kind not in cards or not piece.pos.is_finite():return "Choose a valid design"
		if not Design.valid_fittings(piece):return Design.FITTINGS_ERROR
		if remote and piece.pos.distance_to(sites[remote].pos)>Relay.REACH:
			return "Keep the entire design within 36 m of the mast"
		if parts.size()>1 and (piece.kind in w.freight.cards or piece.kind in w.port.cards):
			return "Place transport and port facilities individually"
		if Routing.cabin(w.hab,piece):
			var hull:=box(piece)
			for link:Dictionary in w.net.links.values():
				if link.kind=="power":continue
				var shell:=hull.grow(Routing.clearance(link.kind))
				if not Routing.cuts(shell,link.path):continue
				detail.crossing={"id":link.id,"path":link.path,"box":shell,"hull":hull}
				var name:="%s %03d"%[link.kind.capitalize(),link.id]
				return "%s crosses room · Move the room or reroute the line"%name
		if piece.kind in Design.SEALED:
			for link in w.net.links.values():
				if Design.conflicts(w.hab,piece,link.path):return "Use a sealed feed-through around existing lines"
		if piece.kind in w.net.cards:
			var volume:=box(piece)
			for link in w.net.links.values():
				if link.kind=="power":continue
				if Routing.cuts(volume.grow(Routing.clearance(link.kind)),link.path):
					return "Crosses %s %03d · leave room for the line"%[link.kind,link.id]
		waiting.append(piece)
	# The anchor is a user's choice. Establish support from the ground up
	# without rearranging the part numbers referenced by the internal links.
	var seen:=[]
	while not waiting.is_empty():
		var deferred:=[]
		var reason:=""
		for piece in waiting:
			var error:=check(piece,seen)
			if error=="":
				seen.append(piece)
			elif error.begins_with("Needs support") or error=="Place on solid ground or a deck":
				deferred.append(piece)
				reason=error
			else:return error
		if deferred.size()==waiting.size():return reason
		waiting=deferred
	return w.hab.Egress.addition(w.hab,parts,w.next_id,w.occupants())

func proposal(parts:Array,remote:=0,connections:Array=[],external:Array=[])->Dictionary:
	var quote:={"cost":{},"landing":{},"costs":[],"paths":[],"ports":[],"routes":[]}
	quote.error=_validate_layout(parts,remote,quote)
	if quote.error!="":return quote
	var machinery:=false
	for p in parts:
		Supply.add(quote.cost,cards[p.kind].cost)
		if p.kind=="hearth":Supply.add(quote.landing,landing_cost(p))
		if p.kind in w.net.cards or (parts.size()==1 and p.kind=="hearth"):machinery=true
	Supply.add(quote.cost,quote.landing)
	if machinery or not connections.is_empty() or not external.is_empty():
		quote.error=_design.quote(w,parts,connections,external,quote,remote)
		if remote:
			for line in quote.routes:
				for point in line.via:
					if point.distance_to(sites[remote].pos)>Relay.REACH:
						quote.error="Keep all supports within 36 m of the mast"
						return quote
	if quote.error=="":
		var stores:=sources(parts[0].pos,remote)
		quote.receipt=Supply.preview(quote.cost,stores,w.unlimited)
		if not remote and quote.receipt.missing:
			var source:=_stranded_source(stores,quote.receipt.missing)
			if not source.is_empty():
				quote.supply_label="%s beyond %d m"%[source,Supply.RADIUS]
				quote.shortage="Need %s   ·   %s"%[w.goods(quote.receipt.missing),quote.supply_label]
		elif remote and quote.receipt.missing:
			# The link is live, but a depot by the antenna can still be
			# too far from the first piece. Keep the receipt unmodified.
			if not stores:
				quote.supply_label="No linked depot within 22 m"
				quote.shortage="Need a linked depot within 22 m of the first piece"
			else:
				quote.supply_label="Depot %03d"%stores[0].id if stores.size()==1 else "%d linked depots"%stores.size()
				quote.shortage=quote.supply_label+"    /    Need "+w.goods(quote.receipt.missing)
	return quote

func _install(piece:Dictionary)->int:
	var id:int=w.allocate()
	var p:=piece.duplicate(true)
	p.id=id
	sites[id]=p
	bills[id]=cards[p.kind].cost.duplicate() if not w.unlimited else {}
	if p.kind=="hearth" and not w.unlimited:Supply.add(bills[id],landing_cost(p))
	var kind:String=p.kind
	if w.hab.catalog.has(kind):
		w.hab.place(p)
		if kind=="hearth":w.commission.build(id)
	if w.net.cards.has(kind) or kind in ["hearth","air_plant"]:
		var issue:=Design.register(w.net,id,p,w)
		assert(issue=="","A verified station diverged from its preview")
		# A batch belongs to the new machine's queue, never the blueprint.
		p.erase("start_runs")
		for field in ["power_floor","heat_watch","pace","jacket_enabled","sieve_enabled"]:p.erase(field)
	elif w.freight.cards.has(kind):w.freight.install(p)
	elif w.port.cards.has(kind):w.port.install(p)
	if COMMISSION.has(kind):
		timers[id]=COMMISSION[kind]
		if w.net.machines.has(id):w.net.machines[id].enabled=false
	return id

func place(parts:Array,remote:=0,connections:Array=[])->String:
	# Rebuild the complete quote at the instant of confirmation. No live
	# machine, gas zone, timer or persistent ID exists for a failed quote.
	var info:=proposal(parts,remote,connections)
	if info.error!="":return info.error
	var ticket:Dictionary=info.receipt
	if not ticket.missing.is_empty():return info.get("shortage","Need "+w.goods(ticket.missing))
	if not Supply.commit(ticket,sources(parts[0].pos,remote)):return "Stock changed · review the design"
	var ids:=[]
	for p in parts:ids.append(_install(p))
	var routes:=[]
	for i in connections.size():
		var line:Dictionary=info.routes[i]
		line.a=ids[line.a-1]
		line.b=ids[line.b-1]
		var uid:int=w.allocate()
		var failure:=_connect(uid,line,info.costs[i])
		assert(failure=="","A verified internal link diverged from its preview")
		if not w.unlimited:w.pilot.credit_supplies(info.costs[i])
		routes.append(uid)
	_log_build(ids+routes)
	w.on_constructed(ids)
	return ""

func _log_build(ids:Array)->void:
	history.append(ids)
	if history.size()>32:history.pop_front()
	revision+=1

func validate_wire(line:Dictionary)->String:
	return Design.validate(w,w.net,line)

func line_cost(line:Dictionary)->Dictionary:
	return w.net.link_cost(line.kind,line.a,line.b,line.tier,line.via)

func _service_span(kind:String,a:int,b:int)->int:
	# Automatic routing may add bends. Quote a disposable line so opening
	# the work order never edits a route under construction.
	var hose:=kind=="pipe"
	var line:={"kind":kind,"a":a,"b":b,"tier":1,"via":[],"filter":"water" if hose else ""}
	if validate_wire(line):return -1
	return line_cost(line).get("cable" if hose else "wire",-1)

func service_cost(home:int,station:int)->Dictionary:
	# Negative means the route needs a player placement decision. Zero
	# means already connected. Cache geometry across live desk refreshes.
	if home not in w.net.machines or station not in w.net.machines:return {"cable":-1,"wire":-1}
	var array:=nearest("solar",sites[home].pos)
	var bank:=nearest("battery",sites[home].pos)
	var key:=[home,station,array,bank,revision,w.geo.revision,w.net.revision]
	for id in [home,station,array,bank]:key.append(w.net.machines.get(id,{}).get("bus",0))
	for l in w.net.links.values():
		if l.kind in ["power","pipe"]:key.append([l.id,l.enabled,l.filter])
	if key==_service_key:return _service_cost
	_service_key=key
	var connected:bool=w.net.links.values().any(func(line):return line.kind=="pipe" and line.a==station and line.b==home and line.enabled and line.filter in ["","water"])
	var cable:=0 if connected else _service_span("pipe",station,home)
	var wire:=-1
	if array and bank:
		# Estimate a star centred on the nearest array. Connect each existing
		# component once. Never charge a second lead to the same live grid.
		var joined:={}
		var source:int=w.net.machines[array].bus
		if source:joined[source]=true
		wire=0
		for site in [station,home,bank]:
			var bus:int=w.net.machines[site].bus
			if bus and joined.has(bus):continue
			var span:=_service_span("power",array,site)
			if span<0:
				wire=-1
				break
			wire+=span
			if bus:joined[bus]=true
	_service_cost={"cable":cable,"wire":wire}
	return _service_cost

func _connect(id:int,line:Dictionary,cost:Dictionary)->String:
	var error:String=w.net.wire(id,line.kind,line.a,line.b,line.filter,line.tier,line.via)
	if error=="":
		w.net.links[id].automatic=line.get("automatic",line.via.is_empty())
		w.net.links[id].priority=line.get("priority",1)
		bills[id]=cost if not w.unlimited else {}
	return error

func connect_line(design:Dictionary,receipt:Dictionary={})->String:
	receipt.clear()
	var line:=design.duplicate()
	var error:=validate_wire(line)
	if error!="":return error
	var cost:=line_cost(line)
	var list:=sources(w.net.machines[line.b].pos)
	var ticket:=Supply.preview(cost,list,w.unlimited)
	if not ticket.missing.is_empty():return "Need "+w.goods(ticket.missing)
	var id:int=w.allocate()
	error=_connect(id,line,cost)
	if error!="":return error
	if not Supply.commit(ticket,list):
		w.net.unwire(id)
		bills.erase(id)
		return "Stock changed"
	if not w.unlimited:w.pilot.credit_supplies(cost)
	_log_build([id])
	receipt.id=id
	return ""

func route_quote(id:int,flip:=false,room:=AABB())->Dictionary:
	if id not in w.net.links:return {"error":"Unknown line"}
	var current:Dictionary=w.net.links[id]
	var remote:int=w.work.remote
	var access:=Service.line_issue(w,current,remote)
	if access:return {"error":access}
	var proposed:Dictionary=w.net.route_change(current,flip)
	if not flip:proposed.automatic=true
	var panels:=[]
	var boxes:=[]
	Design.pending_for_line(w,proposed,panels,boxes)
	if room.has_volume():
		if flip or current.kind=="power":return {"error":"Select a material line to reroute"}
		if not Routing.cuts(room.grow(Routing.clearance(current.kind)),current.path):
			return {"error":"Line changed   ·   Check the room again"}
		# The projected room does not exist yet. Protect its actual hull
		# for this quote only, including a room beyond the first socket.
		boxes.append(room)
	var error:=Design.validate(w,w.net,proposed,panels,id,boxes,not flip,Design.work_area(w,remote))
	if error=="":error=w.net.preview_change(proposed)
	if error=="" and remote:error=Service.line_issue(w,proposed,remote)
	if error!="":return {"error":error}
	var paid:Dictionary=bills.get(id,{})
	var debit:=Supply.shortfall(proposed.cost,current.cost)
	var refund:=Supply.shortfall(paid,proposed.cost)
	var pos:Vector3=w.net.machines[proposed.b].pos
	var ticket:=bill(pos,debit,remote)
	# Review geometry and physical debits, leaving live parcel progress
	# and delivery rates free to advance between the two presses.
	var review:={"id":id,"a":proposed.a,"b":proposed.b,"tier":proposed.tier,"path":proposed.path,
		"original":current.path,"remote":remote,"ticket":ticket,"refund":refund}
	if room.has_volume():review.room=room
	return {"error":"","changed":flip or proposed.path!=current.path,"line":proposed,
		"pos":pos,"remote":remote,"ticket":ticket,"refund":refund,"review":review}

func change_route(id:int,flip:=false,estimate:Dictionary={},room:=AABB())->String:
	var quote:=route_quote(id,flip,room)
	if quote.error!="":return quote.error
	if estimate and estimate!=quote.review:return "Stock or route changed · review again"
	if not quote.changed:return "Route already clear"
	var ticket:Dictionary=quote.ticket
	if not ticket.missing.is_empty():return "Need "+w.goods(ticket.missing)
	if not Supply.commit(ticket,sources(quote.pos,quote.remote)):return "Stock changed · review the route"
	w.net.apply_change(quote.line)
	Supply.add(bills[id],ticket.paid)
	Supply.add(bills[id],quote.refund,-1)
	if not quote.refund.is_empty():w.refund(quote.refund,quote.pos)
	revision+=1
	return ""

# Section work and tracked lists need the installed price, independent
# of where the player is standing. Only a live quote can authorise payment.
func upgrade_terms(id:int,tier:=0)->Dictionary:
	var line:Dictionary=w.net.links.get(id,{})
	if line.is_empty() or id not in bills:return {"error":"Line no longer installed"}
	if line.kind=="power":return {"error":"Power leads have a fixed rating"}
	if not tier:tier=line.tier+1
	if tier<=line.tier or tier>5:return {"error":"Select a higher tier"}
	var next:Dictionary=w.net.performance(line.kind,line.length,tier)
	# The installed machine already owns the lower tiers. The ledger only
	# holds paid material, including when leaving unlimited stock mode.
	var cost:=Supply.shortfall(w.net.material_cost(line.kind,line.length,tier),
		w.net.material_cost(line.kind,line.length,line.tier))
	var era:int=(tier-1)*2
	if line.kind=="pipe":era=maxi(3,era)
	var error:="" if era<=w.era() else "Unlock in "+str(w.career.ERAS[era])
	return {"id":id,"a":line.a,"b":line.b,"kind":line.kind,"length":line.length,"before":line.tier,
		"tier":tier,"target":next,"era":era,"cost":{} if w.unlimited else cost,"error":error}

func upgrade_quote(id:int,tier:=0)->Dictionary:
	var offer:=upgrade_terms(id,tier)
	if not offer.has("target"):return offer
	var line:Dictionary=w.net.links[id]
	offer.remote=w.work.remote
	offer.path=line.path.duplicate()
	offer.access=Service.line_issue(w,line,offer.remote)
	if offer.access:offer.error=offer.access
	var pos:Vector3=w.net.machines[line.b].pos if offer.remote else w.actor.position
	offer.receipt=bill(pos,offer.cost,offer.remote)
	return offer

func upgrade(id:int,tier:=0,estimate:Dictionary={})->String:
	var offer:=upgrade_quote(id,tier)
	if offer.error:return offer.error
	if estimate and estimate!=offer:return "Stock or route changed · review the bill"
	var ticket:Dictionary=offer.receipt
	if ticket.missing:return "Need "+w.goods(ticket.missing)
	var pos:Vector3=w.net.machines[offer.b].pos if offer.remote else w.actor.position
	if not Supply.commit(ticket,sources(pos,offer.remote)):return "Stock changed · review the bill"
	apply_upgrade(id,offer.tier,ticket.paid)
	return ""

# Single-line and section work share the installed payment ledger.
func apply_upgrade(id:int,tier:int,paid:Dictionary)->void:
	var issue:String=w.net.upgrade(id,tier)
	assert(issue=="","Validated line changed during its transaction")
	Supply.add(bills[id],paid)
	w.pilot.credit_supplies(paid)
	if w.pilot.checklist.get("link_tier")==id and w.pilot.checklist.get("grade",6)<=tier:
		w.pilot.checklist={}
	revision+=1

func _erase(id:int)->Dictionary:
	var goods:={}
	var p:Dictionary=sites[id]
	if w.get("districts"):w.districts.forget(id)
	if w.get("orbit"):w.orbit.routes.forget(id)
	if w.net.machines.has(id):goods=w.net.remove(id)
	if p.kind=="hearth":Supply.add(goods,w.commission.reclaim(id))
	if w.hab.pieces.has(id):w.hab.remove(id)
	if p.kind in w.freight.cards:Supply.add(goods,w.freight.remove(id))
	if p.kind in w.port.cards:Supply.add(goods,w.port.remove(id))
	timers.erase(id)
	sites.erase(id)
	bills.erase(id)
	return goods

func can_remove(id:int)->String:
	return can_remove_group([id])

func can_remove_group(ids:Array)->String:
	if ids.is_empty():return "Select an installed piece"
	var chosen:={}
	var structure:={}
	for id in ids:
		if chosen.has(id):return "Piece selected twice"
		chosen[id]=true
		if w.net.links.has(id):continue
		if not sites.has(id):return "Selection changed · select installed pieces again"
		var p:Dictionary=sites[id]
		var issue:String=w.ops.dismount(id)
		if not issue and w.get("orbit"):issue=w.orbit.routes.release_reason(id)
		if issue!="":return issue
		if w.get("districts"):
			issue=w.districts.can_remove(id)
			if issue!="":return issue
		if w.hab.pieces.has(id):structure[id]=true
		if p.kind in w.freight.cards or p.kind in w.net.Holds.SLOTS or p.kind=="pad":issue=w.freight.can_remove(id)
		if p.kind in w.port.cards:issue=w.port.can_remove(id)
		if issue!="":return issue
	if not structure.is_empty():
		var issue:String=w.hab.can_remove_group(structure,w.occupants())
		if issue!="":return issue
		for id in structure:
			var p:Dictionary=sites[id]
			if w.hab.shape(p) not in ["floor","roof"]:continue
			var slab:=box(p).grow(.08)
			for q in sites.values():
				if not chosen.has(q.id) and not w.hab.pieces.has(q.id) and slab.has_point(q.pos):
					return "Include the equipment above or remove it first"
	return ""

func salvage_plan(ids:Array)->Dictionary:
	# Stages the entire set, including utility runs with only one selected
	# endpoint. A shared belt and the parcels inside it are counted once.
	var issue:=can_remove_group(ids)
	var out:={"error":issue,"parts":[],"links":[],"cost":{},"stock":{},"hearth_vent":0.,"pressure":{},
		"contents":{},"connections":[]}
	if issue!="":return out
	var chosen:={}
	for id in ids:
		chosen[id]=true
		if not sites.has(id):continue
		out.parts.append(id)
		Supply.add(out.cost,bills.get(id,{}))
		if sites[id].kind=="hearth":
			var gas:Dictionary=w.commission.air_recovery(id)
			if gas.pack:Supply.add(out.stock,{"cartridge":1})
			out.hearth_vent+=gas.vent
		if id in w.net.machines:
			var m:Dictionary=w.net.machines[id]
			Supply.add(out.stock,m.stock)
			Supply.add(out.stock,m.batch)
		if w.get("expeditions") and w.expeditions.car.get("id",-1)==id:
			Supply.add(out.stock,w.expeditions.contents())
		if id==w.freight.vehicle:
			Supply.add(out.stock,w.freight.cargo)
			if w.freight.upgrade_paid:Supply.add(out.stock,{"traction":1})
		if id in w.port.manifests:Supply.add(out.stock,w.port.manifests[id].paid)
	out.pressure=w.hab.removal_air(out.parts)
	out.contents=out.stock.duplicate()
	for line in w.net.links.values():
		if not (chosen.has(line.id) or chosen.has(line.a) or chosen.has(line.b)):continue
		out.links.append(line.id)
		Supply.add(out.cost,bills.get(line.id,{}))
		# Parcels return at the sending station. Once delivered they
		# belong to the receiver, even if the combined count is unchanged.
		# Ordinary progress along a belt has no effect on this estimate.
		var cargo:={}
		for packet in line.packets:Supply.add(cargo,{packet.item:1})
		out.connections.append({"id":line.id,"kind":line.kind,"a":line.a,"b":line.b,"cargo":cargo})
		Supply.add(out.stock,cargo)
	return out

func dismantle(id:int)->String:
	return salvage([id])

func salvage(ids:Array)->String:
	var plan:=salvage_plan(ids)
	if plan.error!="":return plan.error
	Staged.reopen(plans,plan.links+plan.parts)
	# The preflight above is the only fallible step. Disconnect all lines
	# before deleting either endpoint. Refund near each source, even if an
	# undo happens kilometres from the original build.
	var refunds:={}
	for id in plan.links:
		var a:int=w.net.links[id].a
		if not refunds.has(a):refunds[a]={}
		Supply.add(refunds[a],bills.get(id,{}))
		Supply.add(refunds[a],w.net.unwire(id))
		bills.erase(id)
		if w.pilot.checklist.get("link_tier")==id:w.pilot.checklist={}
	var places:={}
	for id in refunds:places[id]=w.net.machines[id].pos
	for id in plan.parts:
		places[id]=sites[id].pos
		if not refunds.has(id):refunds[id]={}
		Supply.add(refunds[id],bills.get(id,{}))
		Supply.add(refunds[id],_erase(id))
		w.pilot.visited.erase(id)
		if is_same(w.pilot.pin.get("id"),id) or w.pilot.pin.get("site")==id:w.pilot.pin={}
	for id in refunds:w.refund(refunds[id],places[id])
	revision+=1
	return ""

func history_item(index:int)->Dictionary:
	var entry:Variant=history[index]
	if entry is Dictionary:
		if Retrofit.Account.valid(w,entry):return {"ids":entry.ids,"refit":entry}
		return {"ids":[]}
	return {"ids":entry.filter(func(id):return bills.has(id))}

func undo()->String:
	while not history.is_empty():
		var pending:=history_item(-1)
		if pending.has("refit"):
			var problem:=Retrofit.undo(w,pending.refit)
			if not problem:history.pop_back()
			return problem
		var remaining:Array=pending.ids
		if not remaining.is_empty():
			var error:=salvage(remaining)
			if error!="":return error
			history.pop_back()
			return ""
		history.pop_back()
	return "No recent construction"

func record(ids:Array,reviewed:Dictionary={},names:Dictionary={})->String:
	var plan:={}
	var err:=copy_preview(ids,plan)
	if err:return err
	if reviewed and reviewed!=plan:return "Layout changed · check the connections again"
	for i in names:
		var issue:=Service.rename(names[i],plan.outside,i)
		if issue:return issue
	templates.append(plan)
	return ""

func copy_preview(ids:Array,result:Dictionary)->String:
	if ids.is_empty():return "Select a piece to anchor the design"
	var checked:={}
	for id in ids:
		if not sites.has(id) or checked.has(id):return "Selection changed · select installed pieces again"
		checked[id]=true
	var parts:=[]
	var connections:=[]
	var outside:=[]
	var origin:Vector3=sites[ids[0]].pos
	var bounds:=box(sites[ids[0]])
	for id in ids:
		var p:Dictionary=sites[id]
		if p.kind in w.freight.cards or p.kind in w.port.cards or p.kind in ["digger","bore","oxy_station"]:return "Keep vehicles, seams and port facilities outside the blueprint"
		var copy:Dictionary=p.duplicate(true)
		copy.erase("id")
		copy.erase("services")
		copy.pos-=origin
		if w.net.cards.has(p.kind):
			var m:Dictionary=w.net.machines[id]
			copy.recipe=m.recipe
			copy.priority=m.priority
			if m.has("jacket"):copy.jacket_enabled=m.jacket.enabled
			if m.has("sieve"):copy.sieve_enabled=m.sieve
			if m.recipe!="" and m.pace!=100:copy.pace=m.pace
			if m.has("power_floor"):
				copy.power_floor=m.power_floor
				copy.heat_watch=m.heat_watch
		if p.kind=="depot":copy.limits=w.net.machines[id].limits.duplicate()
		parts.append(copy)
		bounds=bounds.merge(box(p))
	var limit:=Vector3(48,32,48) if w.career.has("construction") else Vector3(24,16,24)
	if not (limit-bounds.size+Vector3.ONE*.25).is_equal_approx((limit-bounds.size+Vector3.ONE*.25).abs()):return "Reduce to %d × %d × %d m"%[limit.x,limit.z,limit.y]
	for link in w.net.links.values():
		var a:int=ids.find(link.a)
		var b:int=ids.find(link.b)
		if a<0 and b<0:continue
		var tier:int=1 if link.kind=="power" else link.tier
		if a<0 or b<0:
			var edge:={"part":maxi(a,b),"out":a>=0,"kind":link.kind,"filter":link.filter,
				"tier":tier,"priority":link.priority}
			edge.name=Service.name_for(w,edge,outside.size())
			outside.append(edge)
			continue
		var via:=[]
		for point in link.via:via.append(point-origin)
		connections.append({"a":a,"b":b,"kind":link.kind,"tier":tier,"filter":link.filter,"via":via,"priority":link.priority,
			"automatic":link.get("automatic",via.is_empty())})
	result.merge({"name":"%s · %02d"%[site_name(ids.front()),templates.size()+1],"parts":parts,"links":connections,"outside":outside})
	return ""

func drawing(index:int)->Dictionary:
	# Use the same endpoints, bends and tier rules as an installed run.
	# The order is advisory. Placement still recalculates against the local
	# terrain, physical supply sources and every terminal before spending.
	if _drawings.has(index):return _drawings[index]
	var plan:Dictionary=templates[index]
	var cost:={}
	for p in plan.parts:Supply.add(cost,cards[p.kind].cost)
	_drawings[index]=_design.drawing(w,plan,cost)
	return _drawings[index]

func template_bill(index:int)->Dictionary:
	return drawing(index).cost.duplicate()

func anchor_at(index:int,at:Vector3,yaw:int,fine:bool)->Vector3:
	# The pilot's first pick is the handle. Align the bottom support even
	# when the first piece picked belonged to the upper storey.
	var parts:Array=templates[index].parts
	var support:Dictionary={}
	for p in parts:
		if p.kind not in w.hab.catalog or w.hab.shape(p) not in ["floor","module","column","lock"]:continue
		if support.is_empty() or p.pos.y<support.pos.y:support=p
	if support.is_empty():return snap(parts[0].kind,at,parts[0].yaw+yaw,fine,0).pos
	var offset:Vector3=w.hab.turn(support.pos,yaw)
	var base:Vector3=at+Vector3(offset.x,0.,offset.z)
	return snap(support.kind,base,support.yaw+yaw,fine,0).pos-offset

func stamp(index:int,pos:Vector3,yaw:int)->Dictionary:
	var out:Dictionary=templates[index].duplicate(true)
	Service.attach(w,out)
	_design.recover_fittings(out)
	for p in out.parts:
		p.pos=pos+w.hab.turn(p.pos,yaw)
		p.yaw=posmod(p.yaw+yaw,4)
	for line in out.links:
		for i in line.via.size():line.via[i]=pos+w.hab.turn(line.via[i],yaw)
	return out

func step(dt:float)->void:
	for id in timers.keys():
		timers[id]-=dt
		if timers[id]<=0.:
			timers.erase(id)
			if w.net.machines.has(id):w.net.machines[id].enabled=true
			w.report(cards[sites[id].kind].name,"Commissioning complete")
