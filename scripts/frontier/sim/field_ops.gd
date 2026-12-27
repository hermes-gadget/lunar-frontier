extends RefCounted
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Spall:=preload("res://scripts/world/spall.gd")
var w:Node
var mole:=preload("res://scripts/frontier/dig/head.gd").new()
var forge:={}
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
	return {"forge":forge,"fragments":fragments,"spoil":spoil,"tags":tags,"history":history,"part_ids":_part_ids}

func restore(data:Dictionary)->void:
	for k in ["forge","fragments","spoil","tags","history"]:
		if data.has(k):set(k,data[k])
	_part_ids=data.get("part_ids",{})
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
	return {}

func within_reach(id:int)->bool:
	if id==1:return true
	if w.caches.has(id):return w.caches[id].pos.distance_to(w.actor.position)<9.
	if id==w.freight.vehicle and id!=0:return not w.freight.parked(w.actor.position,10.).is_empty()
	return w.net.machines.has(id) and w.net.machines[id].pos.distance_to(w.actor.position)<12.

func stock(id:int)->Dictionary:return _stock(id)
func is_rare(key:String)->bool:return key in ["crystal","instrument","log","inclusion"]

func transfer(a:int,b:int,key:String,count:int)->String:
	if a==b or not within_reach(a) or not within_reach(b):return "Stand by the cargo hold"
	if is_rare(key):return "Use special finds at the lab or on equipment"
	var origin:=_stock(a)
	var quantity:=mini(count,origin.get(key,0))
	if quantity<1:return "No cargo available"
	var stored:=0
	if b==1:
		stored=w.pilot.retain(key,quantity)
	elif b==w.freight.vehicle:
		if w.net.items[key].fluid:return "Use a pipe or sealed container"
		var space:float=w.freight.capacity()-w.pilot.mass(w.freight.cargo)
		stored=mini(quantity,maxi(0,floori((space+.0001)/maxf(.01,w.net.items[key].kg))))
		if stored:w.freight.cargo[key]=w.freight.cargo.get(key,0)+stored
	elif w.net.machines.has(b):
		stored=w.net.deliver_manual(b,key,quantity)
		if stored<=0 and w.net.machines[b].limited:
			if not w.net.queue_missing(b).has(key):return "No more needed by this queue"
			return "Clear outputs to free queue space"
	if stored==0:return "Full or incompatible hold"
	if a in w.net.machines:w.net.withdraw(a,key,stored)
	else:
		origin[key]-=stored
		if origin[key]==0:origin.erase(key)
	if origin.is_empty() and a in w.caches:w.remove_cache(a)
	return "Moved %d × %s"%[stored,w.item(key)]

func load_queue(id:int)->String:
	if id not in w.net.machines or not within_reach(id):return "Stand beside the machine"
	var due:Dictionary=w.net.queue_missing(id)
	if due.is_empty():return "Queue supplied"
	var moved:={}
	for key in due:
		if w.net.items[key].fluid or is_rare(key):continue
		var amount:int=w.net.deliver_manual(id,key,mini(due[key],w.pilot.cargo.get(key,0)))
		if amount>0:
			w.pilot.take(key,amount)
			moved[key]=amount
	if moved.is_empty():return "Check needed inputs, pack and buffer space"
	var left:Dictionary=w.net.queue_missing(id)
	return "Loaded %d   ·   "%w.net.total(moved)+("Queue supplied" if left.is_empty() else "%d still needed"%w.net.total(left))

func drop(key:String,count:int)->String:
	if is_rare(key):return "Store discoveries on your suit"
	var n:int=w.pilot.take(key,count)
	if not n:return "No stock"
	w.make_cache({key:n},w.actor.position+Vector3.FORWARD.rotated(Vector3.UP,w.actor.yaw)*1.5)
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
	forge={"key":key,"remaining":n,"total":n,"time":0.,"escrow":cost}
	_reserve_mass()
	w.audio.one("glove")
	return "Fabricating · "+r.name

func cancel_craft()->void:
	if forge.is_empty():return
	var returned:Dictionary=forge.escrow
	forge.clear()
	_reserve_mass()
	w.refund(returned,w.actor.position)

func step(dt:float)->void:
	if forge.is_empty():return
	var r:Dictionary=w.net.recipes[forge.key]
	forge.time+=dt*(2. if w.career.has("processing") else 1.)
	while forge.time>=r.seconds and forge.remaining>0:
		forge.time-=r.seconds
		forge.remaining-=1
		Supply.add(forge.escrow,r.inputs,-1)
		_reserve_mass()
		w.career.record("crafted")
		w.refund(r.outputs,w.actor.position)
	if forge.remaining==0:
		w.report("Batch complete",r.name+" · stored in your pack")
		w.audio.one("latch")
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
	if d.amount==0:return "Sample depleted"
	if w.actor.position.distance_to(d.pos)>5.:return "Move closer"
	if w.geo.covers_ray(w.actor.position+Vector3.UP*1.3,d.pos+Vector3.UP*.45,.22):return "Excavate a clear path"
	var key:String=d.item
	if w.pilot.room(key)==0:return "Pack full · craft or unload"
	if d.kind=="seam" and d.tier>0:return "Industrial seam · install "+w.works.cards[w.net.extractor_for(key)].name
	if not w.geo.take(d.id,1):return "Depleted"
	w.pilot.retain(key,1)
	w.pilot.visited[d.id]=true
	w.career.record("samples")
	if d.kind=="rare":
		fragments[d.id]=key
		if key=="log":history.append(d.name)
	w.controls.rumble(.16,.22,.11)
	w.audio.one("glove","Suit",0.,1.15)
	if d.amount==0 and is_same(w.pilot.pin.get("id"),d.id):w.pilot.pin={}
	return "+1 "+w.item(key)

func calibrate(id:int,key:String,remove:=false)->String:
	if not within_reach(id) or id not in w.net.machines:return "Stand beside a machine"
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
	if m[field]>=3:return "Calibration at maximum"
	var serial=fragments.find_key(key)
	if serial==null or w.pilot.take(key,1)==0:return "Find a "+w.item(key)+" first"
	if not id in _part_ids:_part_ids[id]={"crystal":[],"inclusion":[]}
	_part_ids[id][key].append(serial)
	fragments.erase(serial)
	m[field]+=1
	return "Calibrated · level %d"%m[field]

func dismount(id:int)->String:
	if mole.engaged(id):return "Stop the roadheader pass before dismantling"
	if id not in _part_ids:return ""
	for key in _part_ids[id]:
		if not _part_ids[id][key].is_empty():return "Remove calibration upgrades before dismantling"
	return ""

func analyse(key:String)->String:
	if not w.career.room_here(w,"lab"):return "Requires an analysis bench in this room"
	if key not in w.net.recipes or not w.net.recipes[key].alternate or w.net.learned.has(key):return "Select an unknown method"
	var serial=fragments.find_key("instrument")
	if serial==null or w.pilot.take("instrument",1)==0:return "Recover a scientific instrument first"
	w.net.learned[key]=true
	fragments.erase(serial)
	history.append("Research · "+w.net.recipes[key].name)
	return "Learned "+w.net.recipes[key].name

func prime(id:int)->String:
	if not within_reach(id) or w.net.machines.get(id,{}).get("kind")!="battery":return "Stand beside a reserve bank"
	var m:Dictionary=w.net.machines[id]
	var spec:Array=w.net.grid.STORAGE.battery
	if m.charge+spec[3]>spec[0]+.00001:return "Bank needs room for a whole cell"
	if not w.pilot.take("cell",1):return "Carry a portable cell from the fabricator"
	m.charge+=spec[3]
	return "Emergency cell fitted · %.2f kWh stored"%m.charge

func fuel()->String:
	if not w.sandbox and not w.career.has("orbit"):return "Research orbital engineering first"
	if w.pilot.propellant>=179.9:return "Flight pack full"
	var id:int=w.works.nearest("tank",w.actor.position,12.)
	if not id and not w.unlimited:return "Stand beside a hydrogen reservoir"
	var n:=ceili((180.-w.pilot.propellant)/30.)
	if not w.unlimited:n=w.net.withdraw(id,"hydrogen",n)
	if not n:return "Reservoir needs hydrogen"
	w.pilot.propellant=minf(180.,w.pilot.propellant+n*30.)
	return "Flight reserve · %d seconds"%w.pilot.propellant

func terrain(op:Dictionary,apply:bool)->Dictionary:
	var keep:=[AABB(w.geo.spawn-Vector3(2.2,.8,2.2),Vector3(4.4,4.5,4.4)),AABB(w.actor.position-Vector3(.36,.02,.36),Vector3(.72,1.96,.72))]
	for piece in w.works.sites.values():
		if piece.pos.distance_to(op.pos)<60.:keep.append(w.works.box(piece))
	var result:Dictionary=w.geo.preview(op,keep)
	if not result.ok:return result
	if result.fill>0. and w.freight.transit.flight_conflict(result.bounds)!="":
		# Grade tools can dig one end and raise the other. Check the
		# added material alone, including the edge of rounded fills.
		result=w.geo.preview(op,keep,w.freight.transit.flight_conflict)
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
