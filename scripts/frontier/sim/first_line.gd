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
