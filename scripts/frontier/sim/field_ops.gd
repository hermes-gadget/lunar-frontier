extends RefCounted
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Spall:=preload("res://scripts/world/spall.gd")
const Approach:=preload("res://scripts/frontier/hab/approach.gd")
const Clearance:=preload("res://scripts/frontier/dig/clearance.gd")
var w:Node
var mole:=preload("res://scripts/frontier/dig/head.gd").new()
var collection:=preload("res://scripts/frontier/sim/specimens.gd").new()
var forge:={}
## The last finished batch, kept as a non-spending receipt until reviewed.
var receipt:={}
## Short linger that shows the press at contact on a completed run.
var strike:=0.
## Recipe whose run landed last, so the hold renders in every view.
var strike_key:=""
var fragments:={}
var spoil:=0.
var tags:={}
var history:=[]
var _part_ids:={}
var _clock:=0.

func setup(owner:Node)->void:
	w=owner
	mole.setup(owner)

func snapshot()->Dictionary:
	return {"forge":forge,"fragments":fragments,"spoil":spoil,"tags":tags,"history":history,"part_ids":_part_ids,"collection":collection.snapshot()}

func restore(data:Dictionary)->void:
	for k in ["forge","fragments","spoil","tags","history"]:
		if data.has(k):set(k,data[k])
	_part_ids=data.get("part_ids",{})
	collection.restore(data.get("collection",{}))
	_reserve_mass()

func _reserve_mass()->void:
	if forge.is_empty():
		w.pilot.reserved_kg=0.
		return
	var recipe:Dictionary=w.net.recipes[forge.key]
	w.pilot.reserved_kg=maxf(w.pilot.mass(forge.escrow),w.pilot.mass(recipe.outputs)*forge.remaining)

func _stock(id:int)->Dictionary:
	if id==1:return w.pilot.cargo
	if w.caches.has(id):return w.caches[id].stock
	if id==w.freight.vehicle and id!=0:return w.freight.cargo
	if w.net.machines.has(id):return w.net.machines[id].stock
	if w.hab.drawers.holds.has(id):return w.hab.drawers.holds[id]
	return {}

func within_reach(id:int)->bool:
	if id==1:return true
	if w.caches.has(id):return w.caches[id].pos.distance_to(w.actor.position)<9.
	if id==w.freight.vehicle and id!=0:return not w.freight.parked(w.actor.position,10.).is_empty()
	if w.hab.drawers.holds.has(id):return w.hab.drawers.accessible(w.hab,id,w.actor.position)
	return w.net.machines.has(id) and w.net.machines[id].pos.distance_to(w.actor.position)<12.

func stock(id:int)->Dictionary:return _stock(id)
func is_rare(key:String)->bool:return key in collection.CATEGORIES or key in collection.Investigations.SITES

func tracked_load(deck:=false,packing:=false,bill:Dictionary={})->Dictionary:
	# This is a walk-up transfer. Do not borrow the wider build radius,
	# reach a remote site, or remove input or output from a live machine.
	var order:Dictionary={"packing":true} if packing else w.pilot.checklist
	var destination:int=w.freight.vehicle if deck else 1
	# A recipe may request just its ingredients without replacing the pinned job.
	var need:=Supply.shortfall(w.works.target_items(order) if bill.is_empty() else bill,_stock(destination))
	var sources:Array=w.freight.parked(w.actor.position,10.)
	if deck:
		if sources.is_empty():return {}
		sources=[{"id":1,"stock":w.pilot.cargo}]
	for m in w.net.machines.values():
		if m.kind=="depot" and within_reach(m.id):sources.append(m)
	for c in w.caches.values():
		if within_reach(c.id):sources.append(c)
	var supply:=Supply.preview(need,sources)
	var parts:={}
	var lines:=[]
	var kg:=0.
	var space:float=w.pilot.load_limit-w.pilot.load_kg()
	if deck:space=w.freight.capacity()-w.pilot.mass(w.freight.cargo)
	var limited:=false
	for line in supply.lines:
		var take:={}
		for key in line.parts:
			var item:Dictionary=w.net.items[key]
			if item.fluid or is_rare(key):continue
			var fit:=maxi(0,floori((space-kg+.0001)/maxf(.01,item.kg)))
			var count:=mini(line.parts[key],fit)
			if count<line.parts[key]:limited=true
			if count>0:
				take[key]=count
				kg+=count*item.kg
		if not take.is_empty():
			lines.append({"id":line.id,"parts":take})
			Supply.add(parts,take)
	return {"parts":parts,"lines":lines,"kg":kg,"missing":Supply.shortfall(need,parts),"limited":limited,
		"destination":destination,"packing":packing,"bill":bill.duplicate()}

func collect_tracked(quote:Dictionary)->String:
	if quote.is_empty() or quote!=tracked_load(quote.get("destination",1)!=1,quote.get("packing",false),quote.get("bill",{})):
		return "Load changed   ·   review the new quantities"
	if quote.parts.is_empty():return "No tracked cargo in reach"
	for line in quote.lines:
		for key in line.parts:transfer(line.id,quote.destination,key,line.parts[key])
	var count:int=w.net.total(quote.parts)
	return ("Packed" if quote.destination==1 else "Loaded")+" %d   ·   "%count+("List complete" if quote.missing.is_empty() else "%d outstanding"%w.net.total(quote.missing))

func queue_load(id:int,next_only:=false)->Dictionary:
	var window:Dictionary=w.net.queue_window(id) if next_only else {}
	var due:Dictionary=window.get("due",{}) if next_only else w.net.queue_missing(id)
	var ready:={}
	var packed:=false
	var solids:=false
	for key in due:
		if w.net.items[key].fluid or is_rare(key):continue
		solids=true
		var count:=mini(due[key],w.pilot.cargo.get(key,0))
		if count==0:continue
		packed=true
		count=mini(count,w.net.manual_space(id,key,ready))
		if count>0:ready[key]=count
	var buffer:Dictionary=w.net.manual_buffer(id)
	var reason:=""
	if due.is_empty():reason="Order supplied" if next_only else "Queue supplied"
	elif not solids:reason="Connect a pipe for the remaining fluids"
	elif not packed:reason="No matching inputs in your pack"
	elif ready.is_empty():
		reason="Buffer full   ·   take outputs or wait" if buffer.free==0 else "Space reserved for the next batch"
	return {"due":due,"ready":ready,"buffer":buffer,"reason":reason,"order":window.get("order",0)}


# A stalled press can be full of perfectly good inputs for later jobs.
# Offer one reversible withdrawal, protecting the next run and every paid
# input. Prices are in slots at the machine and kilograms in the pack.
func relief_quote(id:int)->Dictionary:
	if not within_reach(id):return {}
	var window:Dictionary=w.net.queue_window(id)
	if not window.get("blocked",0):return {}
	var m:Dictionary=w.net.machines[id]
	var recipe:Dictionary=w.net.recipes[window.recipe]
	var keys:Array=m.stock.keys().filter(func(k):return not w.net.items[k].fluid and not is_rare(k))
	keys.sort_custom(func(a,b):
		var ka:float=w.net.items[a].kg
		var kb:float=w.net.items[b].kg
		return a<b if ka==kb else ka<kb)
	var space:float=w.pilot.load_limit-w.pilot.load_kg()
	var size:=maxi(1,maxi(w.net.total(recipe.inputs),w.net.total(recipe.outputs)))
	var max_runs:=mini(window.runs,floori(float(m.capacity)/size))
	# Prefer the largest useful batch. Only remove the exact shortfall.
	# Finished surplus comes first, then future jobs, then excess units
	# of this same order when an oversized order has filled only one input.
	for n in range(max_runs,0,-1):
		var protect:={}
		var needed:int=n*window.growth-window.space
		for k in recipe.inputs:
			protect[k]=maxi(0,n*recipe.inputs[k]-window.promised.get(k,0))
			needed+=maxi(0,protect[k]-m.stock.get(k,0))
		var items:={}
		var kg:=0.
		for tier in 3:
			for k in keys:
				var row:Dictionary=window.room[k]
				var leave:int=[row.next+row.later,row.order,row.next][tier]
				var count:int=m.stock[k]-maxi(leave,protect.get(k,0))-items.get(k,0)
				if count<=0:continue
				var mass:float=w.net.items[k].kg
				var fit:=floori((space-kg+.0001)/maxf(.01,mass))
				var qty:=mini(needed,mini(count,fit))
				if qty<=0:continue
				items[k]=int(items.get(k,0))+qty
				kg+=mass*qty
				needed-=qty
				if needed==0:
					return {"id":id,"parts":items,"kg":kg,"order":window.order,"runs":n}
	return {}


func relieve(quote:Dictionary)->String:
	if quote.is_empty() or quote!=relief_quote(quote.get("id",0)):
		return "Stock or order changed   ·   review the buffer"
	for k in quote.parts:
		var count:int=w.net.withdraw(quote.id,k,quote.parts[k])
		w.pilot.retain(k,count)
	return "Freed %d slots   ·   parts in pack"%w.net.total(quote.parts)

# Draining never touches a running batch, a parcel in a pipe, the sealed
# atmosphere of a room or a launch manifest. Requote after any stock change.
func drain_quote(id:int,key:String,count:int)->Dictionary:
	if count<=0 or (id not in w.net.machines and id not in w.caches) or not within_reach(id):return {}
	if key not in w.net.items or not w.net.items[key].fluid:return {}
	var held:int=_stock(id).get(key,0)
	if held<=0:return {}
	var n:=mini(count,held)
	return {"id":id,"key":key,"units":n,"held":held,"kg":n*w.net.items[key].kg,"ground":id in w.caches}

func _empty_case(id:int,key:String,n:int)->int:
	var contents:Dictionary=w.caches[id].stock
	var taken:int=w.net.take(contents,key,n)
	if contents.is_empty():w.remove_cache(id)
	return taken

func drain(quote:Dictionary)->String:
	if quote.is_empty() or quote!=drain_quote(quote.get("id",0),quote.get("key",""),quote.get("units",0)):
		return "Stock or distance changed   ·   review the loss again"
	var n:int=_empty_case(quote.id,quote.key,quote.units) if quote.ground else w.net.withdraw(quote.id,quote.key,quote.units)
	return "Drained %d × %s   ·   %.2f kg lost"%[n,w.item(quote.key),quote.kg]

# Salvaged fluid stays sealed in the case until a local tank accepts it.
# Quote both endpoints together. Only remove units the receiver took.
func recovery_options(id:int,key:String,count:int)->Array:
	if id not in w.caches:return []
	var source:=drain_quote(id,key,count)
	if source.is_empty():return []
	var targets:=[]
	for m:Dictionary in w.net.machines.values():
		if m.kind=="tank" and within_reach(m.id):targets.append(m.id)
	var space:Dictionary=w.freight.transit.receiving_space(targets,key)
	var options:=[]
	for tank:int in space:
		options.append({"source":source,"tank":tank,"free":space[tank],"units":mini(space[tank],source.units)})
	return options

func recover_fluid(quote:Dictionary)->String:
	var s:Dictionary=quote.get("source",{})
	if quote not in recovery_options(s.get("id",0),s.get("key",""),s.get("units",0)):
		return "Stock, space or distance changed   ·   check both holds"
	var moved:int=w.net.deposit(quote.tank,s.key,quote.units)
	_empty_case(s.id,s.key,moved)
	return "Recovered %d × %s   ·   tank %03d"%[moved,w.item(s.key),quote.tank]

# A free slot is not necessarily free for this material. Count inbound
# deliveries just as the automatic depot intake does.
const Holds:=preload("res://scripts/frontier/industry/holds.gd")
func depot_room(id:int,key:String,request:int)->Dictionary:
	var m:Dictionary=w.net.machines.get(id,{})
	var stack:bool=Holds.owns(m)
	if (m.get("kind","")!="depot" and not stack) or not w.net.accepts(m,key):return {}
	var inbound:Dictionary=w.net.incoming(id)
	var held:int=m.stock.get(key,0)
	var booked:Dictionary=w.net.freight_reserved(id)
	var arriving:int=inbound.get(key,0)+booked.get(key,0)
	var free:=maxi(0,m.capacity-w.net.total(m.stock)-w.net.total(inbound)-w.net.total(booked))
	var max_count:=Holds.ceiling(w.net.items,m,key)
	if stack:
		w.net.merge(inbound,booked)
		free=Holds.room(w.net.items,m,key,inbound,false)
	var limit:int=m.limits.get(key,max_count)
	var accept:=maxi(0,limit-held-arriving)
	var reason:=""
	if not Holds.has_box(m):reason="Container travelling"
	elif free==0 and not booked.is_empty():reason="Space reserved for incoming freight   ·   wait for delivery or free space"
	elif free==0 and stack:reason="At capacity   ·   check space and payload"
	elif free==0:reason="Depot full   ·   free space or wait for an outgoing belt"
	elif accept==0 and booked.has(key):reason="%s   ·   %d reserved for incoming freight"%[w.item(key),booked[key]]
	elif accept==0:reason="%s intake limit   ·   %d stored   /   %d allowed"%[w.item(key),held,limit]
	var edit:bool=free>0 and accept==0 and limit<max_count
	return {"reason":reason,"held":held,"arriving":arriving,"free":free,"limit":limit,
		"room":mini(free,accept),"raise_to":mini(max_count,held+arriving+mini(request,free)) if edit else 0}

# Explain the same restriction on Store, quick moves and a late transfer.
# Fresh kit bays are independent of the water reserve and spent returns.
func intake_reason(id:int,key:String)->String:
	var m:Dictionary=w.net.machines[id]
	if m.get("site_kind","")=="hearth":
		if key=="life_kit":return "Kit rack full"
		return "Kits only"
	if m.kind in ["digger","bore","oxy_station"]:return "Output only"
	if m.limited and not m.jobs.is_empty():
		if w.net.queue_missing(id).has(key):return "Free storage first"
		for job in m.jobs:
			if w.net.recipes[job.recipe].inputs.has(key):return "No more needed"
		return "Not in queue"
	if m.kind in w.net.STORAGE or m.kind=="fuel_cell":return "Pipes only"
	if m.limited and m.jobs.is_empty():return "No active order"
	if not w.net.accepts(m,key):return "Wrong input"
	if Holds.owns(m):
		if not Holds.has_box(m):return "Container travelling"
		var pending:Dictionary=Holds.ledger(w.net,id).units
		if Holds.room(w.net.items,m,key,pending,false)>0:return "Intake limit"
		if is_finite(Holds.mass_limit(Holds.kind_of(m))) and Holds.mass(w.net.items,m.stock)+Holds.mass(w.net.items,pending)+w.net.items[key].kg>Holds.mass_limit(Holds.kind_of(m))+.00001:return "Payload limit"
		return "Storage full"
	if w.net.manual_buffer(id).free>0:return "Intake limit"
	return "Storage full"

func transfer(a:int,b:int,key:String,count:int)->String:
	if a==b or not within_reach(a) or not within_reach(b):return "Stand by the cargo hold"
	if a!=1 and b!=1 and (a in w.hab.drawers.holds or b in w.hab.drawers.holds):return "Move drawer contents through your pack"
	var salvage:Dictionary=w.caches.get(a,{}).get("specimens",{})
	if is_rare(key) and (b!=1 or not salvage.values().has(key)):return "Use special finds at the lab or on equipment"
	if w.net.machines.get(a,{}).get("lashed",false) or w.net.machines.get(b,{}).get("lashed",false):
		return "Flight in progress   ·   cargo secured"
	var origin:=_stock(a)
	var quantity:=mini(count,origin.get(key,0))
	if quantity<1:return "No cargo available"
	if is_rare(key):
		if not w.caches[a].get("rescue",false):return "Recover this find from the incident case"
		var claimed:=0
		for serial in salvage:
			if salvage[serial]!=key:continue
			var sample:Dictionary=w.geo.survey.catalog.get(serial,{})
			if sample.get("item")!=key or sample.get("amount")!=0 or fragments.has(serial):return "Check the specimen serial"
			claimed+=1
		if claimed!=origin[key]:return "Check the specimen count"
	var stored:=0
	if b==1:
		stored=w.pilot.retain(key,quantity)
	elif b in w.hab.drawers.holds:
		if w.net.items[key].fluid:return "Use a pipe or sealed container"
		stored=w.hab.drawers.deposit(b,key,quantity)
		if not stored:return "Drawer full   ·   take a parcel first"
	elif b==w.freight.vehicle:
		if w.net.items[key].fluid:return "Use a pipe or sealed container"
		var space:float=w.freight.capacity()-w.pilot.mass(w.freight.cargo)
		stored=mini(quantity,maxi(0,floori((space+.0001)/maxf(.01,w.net.items[key].kg))))
		if stored:w.freight.cargo[key]=w.freight.cargo.get(key,0)+stored
	elif w.net.machines.has(b):
		if w.net.machines[b].kind in ["digger","bore"]:return "Output only   ·   use Take to collect ore"
		stored=w.net.deliver_manual(b,key,quantity)
		if stored<=0 and w.net.machines[b].kind=="depot":
			var note:String=depot_room(b,key,quantity).get("reason","")
			if note!="":return note
		if stored<=0:
			match intake_reason(b,key):
				"Kits only":return "Kits only   ·   Deliver shipments through Orders"
				"No active order":return "No active order   ·   Choose a batch in Recipe and orders"
				"No more needed":return "No more needed by this queue"
				"Free storage first":return "Clear outputs to free queue space"
				var reason:return reason
	if stored==0:return "Full or incompatible hold"
	if is_rare(key):
		for i in stored:
			var serial=salvage.find_key(key)
			fragments[serial]=key
			salvage.erase(serial)
	if a in w.net.machines:w.net.withdraw(a,key,stored)
	else:
		origin[key]-=stored
		if origin[key]==0:origin.erase(key)
	if origin.is_empty() and a in w.caches:w.remove_cache(a)
	return "Moved %d × %s"%[stored,w.item(key)]

func load_queue(id:int,order:=0)->String:
	if id not in w.net.machines or not within_reach(id):return "Stand beside the machine"
	var loadout:=queue_load(id,order!=0)
	if order and order!=loadout.order:return "Order changed   ·   review inputs"
	if not loadout.reason.is_empty():return loadout.reason
	var moved:={}
	for key in loadout.ready:
		var amount:int=w.net.deliver_manual(id,key,loadout.ready[key])
		if amount>0:
			w.pilot.take(key,amount)
			moved[key]=amount
	var left:Dictionary=w.net.queue_window(id).due if order else w.net.queue_missing(id)
	var supplied:="Order supplied" if order else "Queue supplied"
	return "Loaded %d   ·   "%w.net.total(moved)+(supplied if left.is_empty() else "%d still needed"%w.net.total(left))

func drop(key:String,count:int)->String:
	if is_rare(key):return "Research → Finds   ·   use or store discoveries"
	var n:int=w.pilot.take(key,count)
	if not n:return "No stock"
	w.make_cache({key:n},w.actor.position+Vector3.FORWARD.rotated(Vector3.UP,w.actor.yaw)*1.5,false,true)
	return "Dropped %d × %s"%[n,w.item(key)]

func craft(key:String,n:int)->String:
	if not forge.is_empty():return "Fabricator busy"
	if key not in w.net.recipes or n<1 or n>100:return "Invalid batch"
	var r:Dictionary=w.net.recipes[key]
	if r.maker!="field" or r.era>w.era():return "Needs a specialised workshop"
	var cost:={}
	Supply.add(cost,r.inputs,n)
	var missing:=Supply.shortfall(cost,w.pilot.cargo)
	if not missing.is_empty():return "Need "+w.goods(missing)
	if w.pilot.load_kg()-w.pilot.mass(cost)+w.pilot.mass(r.outputs)*n>w.pilot.load_limit+.0001:
		return "Free space for the finished parts first"
	Supply.add(w.pilot.cargo,cost,-1)
	receipt={}
	forge={"key":key,"remaining":n,"total":n,"time":0.,"escrow":cost}
	_reserve_mass()
	w.audio.one("glove")
	return "Fabricating · "+r.name

func cancel_craft()->void:
	if forge.is_empty():return
	var returned:Dictionary=forge.escrow
	receipt={}
	forge.clear()
	_reserve_mass()
	w.refund(returned,w.actor.position)

func craft_rate()->float:
	return (2. if w.career.has("processing") else 1.)*w.hab.fabrication_rate(w.actor.position)

func step(dt:float)->void:
	collection.receiver.tick(w,dt,collection.echoes)
	if strike>0:strike=maxf(0.,strike-dt)
	if forge.is_empty():return
	var r:Dictionary=w.net.recipes[forge.key]
	# Store work already performed. Leaving the bench changes subsequent
	# ticks, never the escrow, output count or work that has been paid for.
	forge.time+=dt*craft_rate()
	while forge.time>=r.seconds and forge.remaining>0:
		forge.time-=r.seconds
		forge.remaining-=1
		Supply.add(forge.escrow,r.inputs,-1)
		_reserve_mass()
		w.career.record("crafted")
		strike=0.18
		strike_key=r.id
		w.refund(r.outputs,w.actor.position)
		if w.career.era==0 and r.id=="field_frame" and not w.career.counts.get("first_frame",0):
			w.career.counts.first_frame=1
			# A scan or a new part chosen while the suit worked takes precedence.
			if w.job_part in ["","frame"]:
				w.job_part=""
				w.resume_recipe=""
				w._recipe_path.clear()
			if forge.remaining>0:w.report("Frame ready",w.controls.hint("log")+"   Choose next part")
	if forge.remaining==0:
		w.report("Batch complete",r.name+" · stored in your pack")
		w.audio.one("latch")
		receipt={"key":r.id,"n":forge.total,"outputs":r.outputs.duplicate(),"completed":w.elapsed}
		forge.clear()

func cut_rock(rock:Dictionary)->String:
	# Check sight and cost again at impact. The player can step away
	# or a parked vehicle may roll in front of the cutter.
	var found:Dictionary=w.geo.target_rock(w.camera.position,-w.camera.global_basis.z,w.actor.get_rid(),8.)
	if found.is_empty() or found.id!=rock.id:return "Rock outside cutter reach"
	return _split(found)

func keel_rock()->Dictionary:
	# A port on the deployed jack carriage guides the cutter to the rock
	# physically supporting this rover. It cannot clear nearby terrain.
	var vehicle=w.freight.rover
	if not is_instance_valid(vehicle) or w.freight.riding or not vehicle.parked:return {}
	if vehicle.jack_stroke<vehicle.JACK_LIFT or not vehicle.high_centered or not vehicle.keel_on_rock:return {}
	if w.actor.position.distance_to(vehicle.position)>8. or not is_instance_valid(vehicle.keel_contact):return {}
	return w.geo.supported_rock(vehicle.keel_contact)

func cut_keel(id:Vector3i)->String:
	var rock:=keel_rock()
	if rock.is_empty() or rock.id!=id:return "Check the contact under the raised chassis"
	return _split(rock)

func _split(found:Dictionary)->String:
	var cost:float=found.cost*.01
	if not w.unlimited and w.pilot.charge+.000001<cost:return "Recharge the cutter first"
	if not w.geo.clear_rock(found.id):return "Loose rock already clear"
	if not w.unlimited:w.pilot.charge=maxf(0.,w.pilot.charge-cost)
	# Estimate compactable fill from the irregular exposed cap.
	var volume:=maxf(.01,snappedf(.22*pow(found.width,3.),.01))
	spoil+=volume
	if w.particles>0:
		var chips:=Spall.new()
		w.geo.add_child(chips)
		chips.launch(w.geo,w.geo.spall_mesh(),w.geo.rock_material,found,w.quality)
	w.hands.event("place")
	w.audio.one("lock","Suit",-1.,.64)
	w.controls.rumble(.66,.41,.26)
	return "Boulder split   ·   +%.2f m³ fill"%volume

func collect(d:Dictionary)->String:
	if d.get("kind")=="frost":return "Build an oxygen station on shallow ice"
	if d.amount==0:return "Sample depleted"
	if d.kind=="expedition" or d.item in collection.Investigations.SITES:
		var actual:Dictionary=w.geo.survey.catalog.get(d.id,{})
		if actual.get("kind")!="expedition" or d.kind!=actual.kind or d.item!=actual.item or d.pos!=actual.pos:return "Check the probe location"
	if w.actor.position.distance_to(d.pos)>5.:return "Move closer"
	if w.geo.covers_ray(w.actor.position+Vector3.UP*1.3,d.pos+Vector3.UP*.45,.22):return "Excavate a clear path"
	var key:String=d.item
	if w.pilot.room(key)==0:return "Pack full · craft or unload"
	if d.kind=="seam" and not w.net.hand_mineable(key):return "Industrial seam · install "+w.works.cards[w.net.extractor_for(key)].name
	if not w.geo.take(d.id,1):return "Depleted"
	w.pilot.retain(key,1)
	w.pilot.visited[d.id]=true
	w.career.record("samples")
	if d.kind in ["rare","expedition"]:
		fragments[d.id]=key
		if key=="log":history.append(d.name)
		if d.kind=="expedition":
			collection.echoes[key]=true
			history.append(d.name)
	w.controls.rumble(.16,.22,.11)
	w.audio.one("glove","Suit",0.,1.15)
	if d.amount==0 and is_same(w.pilot.pin.get("id"),d.id):w.pilot.pin={}
	return "+1 "+w.item(key)+("   ·   Analyse at a powered lab" if d.kind=="expedition" else "")

func calibrate(id:int,key:String,remove:=false)->String:
	if not within_reach(id) or id not in w.net.machines:return "Stand beside a machine"
	if key not in ["crystal","inclusion"]:return "Select a calibration sample"
	var m:Dictionary=w.net.machines[id]
	if m.recipe=="":return "Select a process first"
	var field:="boost" if key=="crystal" else "recovery"
	if remove:
		if id not in _part_ids or _part_ids[id].get(key,[]).is_empty():return "No upgrade fitted"
		if w.pilot.room(key)==0:return "Make room in your pack"
		var serial:String=_part_ids[id][key].pop_back()
		fragments[serial]=key
		w.pilot.retain(key,1)
		m[field]-=1
		return "Recovered "+w.item(key)
	if key=="inclusion" and w.net.recipes[m.recipe].waste_kg<=0.:return "This process has no recoverable waste"
	if m[field]>=3:return "Calibration at maximum"
	var serial=fragments.find_key(key)
	if serial==null or w.pilot.take(key,1)==0:return "Find a "+w.item(key)+" first"
	if not id in _part_ids:_part_ids[id]={"crystal":[],"inclusion":[]}
	_part_ids[id][key].append(serial)
	fragments.erase(serial)
	m[field]+=1
	return "Calibrated · level %d"%m[field]

func dismount(id:int)->String:
	if w.net.machines.get(id,{}).has("orbit_fit"):
		return "Remove the orbital service part before dismantling"
	if collection.drawers.has(id):return "Empty the specimen drawer first   ·   Research → Finds"
	if mole.engaged(id):return "Stop the roadheader pass before dismantling"
	if id not in _part_ids:return ""
	for key in _part_ids[id]:
		if not _part_ids[id][key].is_empty():return "Remove calibration upgrades before dismantling"
	return ""

func analyse(key:String)->String:
	return collection.study(w,key)

func prime(id:int)->String:
	if not within_reach(id) or w.net.machines.get(id,{}).get("kind")!="battery":return "Stand beside a reserve bank"
	var m:Dictionary=w.net.machines[id]
	var spec:Array=w.net.grid.STORAGE.battery
	if m.charge+spec[3]>spec[0]+.00001:return "Bank needs room for a whole cell"
	if not w.pilot.consume("cell",1):return "Carry a portable cell from the fabricator"
	m.charge+=spec[3]
	return "Emergency cell fitted · %.2f kWh stored"%m.charge

func fuel(id:=0)->String:
	if not w.sandbox and not w.career.has("orbit"):return "Research orbital engineering first"
	if w.pilot.propellant>=179.9:return "Flight pack full"
	# A tank's own Refuel action only ever opens that tank. The pack
	# can find a charged tank behind an empty or oxygen-filled one.
	if not w.unlimited:
		var best:=144.
		if id:
			var tank:Dictionary=w.net.machines.get(id,{})
			if tank.get("kind")!="tank" or w.actor.position.distance_squared_to(tank.pos)>best:
				return "Stand within 12 m of this reservoir"
		else:
			for m in w.net.machines.values():
				if m.kind!="tank" or m.stock.get("hydrogen",0)<=0:continue
				var dist:float=w.actor.position.distance_squared_to(m.pos)
				if dist<best or (dist==best and (not id or m.id<id)):
					best=dist
					id=m.id
			if not id:return "Need a tank with hydrogen within 12 m"
	var n:=ceili((180.-w.pilot.propellant)/30.)
	if not w.unlimited:n=w.net.withdraw(id,"hydrogen",n)
	if not n:return "Reservoir needs hydrogen"
	w.pilot.propellant=minf(180.,w.pilot.propellant+n*30.)
	return "Flight reserve · %d seconds"%w.pilot.propellant

func terrain(op:Dictionary,apply:bool)->Dictionary:
	var keep:=[AABB(w.geo.spawn-Vector3(2.2,.8,2.2),Vector3(4.4,4.5,4.4))]
	for feet:Vector3 in w.occupants():
		keep.append(AABB(feet-Vector3(.36,.02,.36),Vector3(.72,1.96,.72)))
	for piece in w.works.sites.values():
		if piece.pos.distance_to(op.pos)<60.:keep.append(w.works.box(piece))
	var result:Dictionary=w.geo.preview(op,keep)
	if not result.ok:return result
	var clearance:=Clearance.new()
	var brush:=Approach.Bed.prepare(op)
	var nearby:AABB=result.bounds.grow(26.)
	for p in w.works.sites.values():
		if not nearby.has_point(p.pos):continue
		var issue:=Clearance.foundation(w,p,brush)
		if issue:return {"ok":false,"reason":issue,"bounds":result.bounds}
		if result.fill>0. and p.kind in Approach.FRONT:
			for box in Approach.passage(w.hab,p):
				if box.intersects(result.bounds):clearance.passages.append(box)
	result=clearance.review(w,op,keep,result)
	if not result.ok:return result
	var delta:float=result.cut-result.fill
	if spoil+delta<-.001 and not w.unlimited:
		return {"ok":false,"reason":"Need %.1f m³ of loose spoil"%(-spoil-delta)}
	var cost:float=(result.cut+result.fill)*(.000035 if w.era()>=5 else .00025)
	if w.pilot.charge<cost and not w.unlimited:return {"ok":false,"reason":"Recharge the cutter first"}
	if apply:
		result=w.geo.edit(op,keep)
		if result.ok:
			spoil=maxf(0.,spoil+delta)
			if not w.unlimited:w.pilot.charge-=cost
			w.career.record("cuts")
			w.audio.one("crane","Suit")
	return result
