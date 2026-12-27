extends RefCounted
## Hold present requests steady and replay the grid's real priority, wire,
## dispatch and storage rules on an isolated copy of the selected circuit.
const Grid:=preload("res://scripts/frontier/industry/grid.gd")
const SLOT:=8

class CircuitCopy extends RefCounted:
	var revision:=0
	var machines:={}
	var links:={}
	var clock:=0.
	var sun_direction:=Vector3.ZERO
	var solar:Variant
	var offset:=0.

	func light(point:Vector3)->float:
		return Grid.sunlight(solar,point,offset)

	func withdraw(id:int,key:String,count:int)->void:
		var stock:Dictionary=machines[id].stock
		stock[key]-=count
		if stock[key]<=0:stock.erase(key)

static func sample(net:RefCounted,id:int,solar:Variant,horizon:int=360,local:Dictionary={})->Dictionary:
	if id not in net.machines or horizon<=0 or horizon>2160:return {}
	var bus:Dictionary=net.grid.networks.get(net.machines[id].bus,{})
	if bus.is_empty() or not bus.has("request"):return {}
	var model:=CircuitCopy.new()
	model.solar=solar
	var banks:=[]
	var capacity:float=local.get("capacity",0.)
	var stored:float=local.get("charge",0.)
	for uid in bus.members:
		var m:Dictionary=net.machines[uid].duplicate()
		if m.kind=="fuel_cell":m.stock=m.stock.duplicate()
		model.machines[uid]=m
		if m.kind not in Grid.STORAGE or m.tripped or not m.enabled or not m.commissioned:continue
		banks.append(m)
		capacity+=Grid.STORAGE[m.kind][0]
		stored+=m.charge
	for line in net.links.values():
		if line.kind=="power" and model.machines.has(line.a) and model.machines.has(line.b):
			model.links[line.id]=line.duplicate()
	var kw:float=bus.request+bus.loss
	var peak:=maxf(1.,kw)
	var available:=PackedFloat32Array()
	var reserve:=PackedFloat32Array()
	var deficit:=PackedByteArray()
	var storms:=PackedByteArray()
	var first:=-1.
	var recover:=-1.
	var backup:float=local.get("charge",0.)
	var engine:=Grid.new()
	for i in range(0,horizon+1,SLOT):
		model.offset=i
		model.clock=net.clock+i
		model.sun_direction=net.solar_position.call(float(i)) if net.solar_position.is_valid() else net.sun_direction
		var remaining:=backup
		for bank in banks:remaining+=bank.charge
		reserve.append(remaining)
		var dt:=minf(SLOT,horizon-i) if i<horizon else .5
		engine.evaluate(model,dt,model.light)
		var predicted:Dictionary=engine.networks[model.machines[id].bus]
		available.append(predicted.generation)
		storms.append(int(Grid.event_in(model.clock)==0.))
		peak=maxf(peak,predicted.generation)
		var shed:bool=not predicted.shed.is_empty()
		if shed and not local.is_empty():
			# An off-grid cabin uses its integral reserve, independent of
			# the main electrical network. It cannot power other buildings.
			var required:float=predicted.request*dt/3600.
			shed=backup+.000001<required
			backup=maxf(0.,backup-required)
		deficit.append(int(shed))
		if shed and first<0.:first=i
		if first>=0. and recover<0. and not shed:recover=i
	return {"generation":available,"reserve":reserve,"deficit":deficit,"storm":storms,
		"peak":peak,"capacity":capacity,"stored":stored,"kw":kw,"local":not local.is_empty(),
		"shortfall":first,"recovery":recover,"span":horizon,"conditional":not bus.cells.is_empty()}
