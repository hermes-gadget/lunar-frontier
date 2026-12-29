extends RefCounted
## Trace the actual belt line from one press. A working miner across the
## valley cannot light up a disconnected press or another factory's depot.

static func accepts(m:Dictionary,role:String)->bool:
	match role:
		"digger":return m.kind=="digger" and m.recipe=="ore"
		"press":return m.kind=="press" and m.recipe=="press"
	return m.kind==role

static func active(m:Dictionary)->bool:
	if m.is_empty():return false
	match m.kind:
		"depot":return m.powered and (not m.arrivals.is_empty() or m.stock.get("frame",0)>0)
		"solar":return m.generation>0.
	return m.running

static func _endpoint(net,edges:Dictionary,press:int,role:String)->int:
	var queue:=[press]
	var seen:={press:true}
	var index:=0
	var idle:=0
	while index<queue.size():
		var id:int=queue[index]
		index+=1
		for next in edges.get(id,[]):
			if next in seen:continue
			seen[next]=true
			var m:Dictionary=net.machines.get(next,{})
			if m.is_empty():continue
			if accepts(m,role):
				if active(m):return next
				idle=next
			elif m.kind in ["junction","depot"]:queue.append(next)
	return idle

static func trace(net)->Dictionary:
	var inputs:={}
	var outputs:={}
	for link in net.links.values():
		if not link.enabled or link.kind not in ["belt","lift"]:continue
		if link.filter in ["","ore"]:inputs.get_or_add(link.b,[]).append(link.a)
		if link.filter in ["","frame"]:outputs.get_or_add(link.a,[]).append(link.b)
	var best:={}
	var quality:=-1
	for m in net.machines.values():
		if not accepts(m,"press"):continue
		var feed:=_endpoint(net,inputs,m.id,"digger")
		var output:=_endpoint(net,outputs,m.id,"depot")
		var score:=4*int(feed>0)+4*int(output>0)+2*int(active(m))+int(active(net.machines.get(feed,{})))
		if score>quality:
			best={"digger":feed,"press":m.id,"depot":output}
			quality=score
	return best

# Both arrows refer to the same press. A route says nothing about power,
# items in transit, a depot receipt or the player's shipment.
static func material_routes(path:Dictionary)->Dictionary:
	var fed:=int(path.get("digger",0))>0
	var routed:=int(path.get("depot",0))>0
	if fed and routed:
		return {"name":"Material routes linked","note":"Power uses separate leads","verb":"Tools",
			"info":"Both routes are linked. Watch for the first frame to reach the depot.",
			"short":"Routes linked. Watch for a frame at the depot."}
	if fed:
		return {"name":"Route frames to storage","note":"Press OUT to depot IN","verb":"Connect",
			"info":"Iron feed linked. Run a belt from the press outlet to the depot input.",
			"short":"Iron linked. Belt press OUT to depot IN."}
	if routed:
		return {"name":"Feed iron to the press","note":"Miner OUT to press IN","verb":"Connect",
			"info":"Depot route linked. Run a belt from the miner outlet to the press input.",
			"short":"Depot linked. Belt miner OUT to press IN."}
	return {"name":"Connect the line","note":"Power leads and directional belts","verb":"Connect",
		"info":"Connect power, then belt iron into the press and frames into the depot.",
		"short":"Power first. Belt iron to the press and frames to storage."}

# Highlight one useful connection within the actual build reach. Never
# change the chosen target or require this layout.
static func suggest(w:Node,kind:String,start:int,reach:float)->Dictionary:
	if w.sandbox or w.career.era!=1 or kind not in ["lift","belt","power"]:return {}
	var from:Dictionary=w.net.machines.get(start,{})
	var roles:Array=[]
	if kind=="power":
		if not start:roles=["solar"]
		elif from.get("kind")=="solar":roles=["digger","press","depot"]
		else:roles=["solar"]
	elif start:
		if from.get("kind")=="digger" and from.recipe=="ore":roles=["press"]
		elif from.get("kind")=="press" and from.recipe=="press":roles=["depot"]
	else:roles=["digger","press"]
	var best:={}
	var distance:=reach
	for m in w.net.machines.values():
		if m.id==start or m.kind not in roles or not accepts(m,m.kind):continue
		if not w.net.has_port(m.id,kind,not start):continue
		var pos:Vector3=w.net.port(m.id,kind,not start)
		var delta:float=pos.distance_to(w.camera.position)
		if delta>=distance or w.camera.is_position_behind(pos):continue
		var redundant:=false
		for link in w.net.links.values():
			if not link.enabled:continue
			if kind=="power" and link.kind=="power" and start in [link.a,link.b] and m.id in [link.a,link.b]:redundant=true
			if kind!="power" and link.kind in ["belt","lift"] and link.a==(start if start else m.id):
				if not start or link.b==m.id:redundant=true
		if redundant:continue
		if start and w.net.can_wire(kind,start,m.id)!="":continue
		best={"pos":pos,"kind":kind,"out":not start,"suggested":true,"id":m.id}
		distance=delta
	return best

const Faults:=preload("res://scripts/frontier/industry/faults.gd")

# Surface a symptom only after the grid has actually shed a load. A
# nearby generator or an intact belt says nothing about electrical reach.
static func outage(net,path:Dictionary={})->Dictionary:
	if path.is_empty():path=trace(net)
	for kind in ["digger","press","depot"]:
		var options:=[]
		if path.get(kind,0):options.append(net.machines[path[kind]])
		else:
			for m in net.machines.values():
				if accepts(m,kind):options.append(m)
		for m in options:
			if not m.commissioned or m.powered or not m.enabled or m.tripped:continue
			if not m.status.begins_with("Power deficit") or not m.bus in net.grid.networks:continue
			var bus:Dictionary=net.grid.networks[m.bus]
			var reason:String=Faults.supply(net,bus).reason
			var name:String=net.cards[m.kind].name
			var cable:=reason in ["No supply connected","Storage only"]
			var label:="Grid %03d    /    %s"%[m.bus,reason]
			var info:="%s    ·    %.2f kW generated, %.2f kW needed."%[reason,bus.generation,bus.request]
			if cable:
				info="Run a power lead to the "+name.to_lower()+". Belts carry material only."
				for source in net.machines.values():
					if source.kind=="solar" and source.bus and source.bus!=m.bus:
						# The first array in the colony may be kilometres away.
						info="Solar is on a separate grid. Connect %s %03d to a powered grid with a lead."%[name.to_lower(),m.id]
						break
			var panel:=0
			if reason=="Ridge shadow":
				for id in bus.sources:
					var array:Dictionary=net.machines[id]
					if array.kind in ["solar","tracking","iris"] and array.enabled and array.commissioned and not array.tripped:
						panel=id
						break
				info="The ridge blocks sunlight. Check the shift clock before waiting or moving the array."
			return {"id":m.id,"panel":panel,"bus":m.bus,"machine":kind,"name":name,"cable":cable,"reason":reason,"label":label,"info":info}
	return {}
