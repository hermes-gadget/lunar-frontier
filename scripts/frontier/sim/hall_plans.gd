extends RefCounted
## Predict a factory shell in a private copy of the atmosphere solver.
## No panels are replaced, no air is transferred, and no build price changes.
const Habitat:=preload("res://scripts/frontier/hab/habitat.gd")
const Hull:=preload("res://scripts/frontier/hab/enclosure.gd")
const Kit:=preload("res://scripts/frontier/hab/catalog.gd")
const Design:=preload("res://scripts/frontier/sim/design.gd")

static func _add(model:RefCounted,p:Dictionary,id:int,plain:Dictionary)->void:
	var panel:=p.duplicate()
	panel.id=id
	if p.kind in Kit.LINERS:
		panel.kind=Kit.LINERS[p.kind]
		plain[id]=true
	model.place(panel)

static func _equivalent(w:Node,p:Dictionary)->int:
	# A partially built plan retains its original slot and coordinates.
	# Keep any live liner upgrades, stored gas or connected equipment.
	for existing in w.hab.near(p.pos):
		if not existing.pos.is_equal_approx(p.pos):continue
		if w.hab.shape(p)!=w.hab.shape(existing):continue
		if not w.hab.dims(p).is_equal_approx(w.hab.dims(existing)):continue
		if existing.kind==p.kind or w.hab.shape(p) in ["floor","wall","roof"]:return existing.id
	return 0

static func _project(w:Node,parts:Array,plain:Dictionary,ids:Dictionary)->RefCounted:
	var model:=Habitat.new()
	# The solver distributes current gas by occupied cell when a partition
	# changes. Old cell coordinates are read-only; rebuild produces a new hull.
	model.hull=w.hab.hull
	model.zones=w.hab.zones.duplicate(true)
	model._faces_dirty=w.hab._faces_dirty
	model._dirty=w.hab._dirty
	for p in w.hab.pieces.values():
		_add(model,p,p.id,plain)
		if w.hab.state.has(p.id):model.state[p.id]=w.hab.state[p.id].duplicate(true)
	for i in parts.size():
		if parts[i].kind not in model.catalog:continue
		var existing:=_equivalent(w,parts[i])
		ids[i]=existing if existing else w.next_id+i
		if not existing:_add(model,parts[i],ids[i],plain)
	model._update()
	return model

static func _missing_cap(model:RefCounted,p:Dictionary)->Vector3:
	# Use the height of the neighbouring bay. An isolated floor has no
	# established roof height yet, so its own centre is the only anchor.
	var rise:=1. if model.shape(p)=="floor" else -1.
	var best:=INF
	var marker:Vector3=p.pos
	for uid in model.hull.owners:
		var other:Dictionary=model.pieces[uid]
		if model.shape(other) not in ["floor","roof"]:continue
		var offset:Vector3=other.pos-p.pos
		if offset.y*rise<=0.:continue
		var edge:Vector3=offset.abs()-(model.dims(p)+model.dims(other))*.5
		if edge.x>.01 or edge.z>.01:continue
		if offset.length_squared()>=best:continue
		best=offset.length_squared()
		marker.y=other.pos.y
	return marker

static func _rooms(model:RefCounted,ids:Dictionary,parts:Array,out:Dictionary)->Dictionary:
	var rooms:={}
	var selected:={}
	for uid in ids.values():selected[uid]=true
	for zone in model.hull.boundaries:
		for uid in model.hull.boundaries[zone]:
			if selected.has(uid):
				rooms[zone]=true
				break
	for i in parts.size():
		var p:Dictionary=model.pieces[ids[i]] if ids.has(i) else parts[i]
		var zone:int=model.hull.locate(p.pos+Vector3.UP*.25)
		if zone:rooms[zone]=true
		if p.kind not in model.catalog:continue
		if p.kind=="gate":
			var axis:Vector3=model.turn(Vector3.BACK,p.yaw)
			for side in [-.5,.5]:
				zone=model.hull.locate(p.pos+Vector3.UP*2.+axis*side)
				if zone:rooms[zone]=true
			out.rated=false
			out.shutter=true
		if model.shape(p) not in ["floor","roof"]:continue
		if model.hull.owners.has(ids[i]):continue
		# No opposed cap means there is no enclosed cell to report a leak.
		out.unmatched.append(p.pos)
		out.openings.append(_missing_cap(model,p))
	return rooms

static func _requirements(model:RefCounted,zone:int,out:Dictionary)->void:
	var source:Dictionary=model.zones[zone]
	var circuit:Dictionary=model._circuit(zone)
	var volume:float=source.volume
	var reserve:=maxf(volume*.25,model._lock_reserve(circuit))
	var fill:=maxf(0.,volume-source.air)
	var plants:int=circuit.sources.size()
	var stored:=0.
	for id in circuit.sources:stored+=model.state[id].reserve
	var load:=Habitat.circulation(volume)
	var pump:=Habitat.pump_load(volume)
	var seconds:=fill/(maxi(1,plants)*Habitat.FLOW_PER_PLANT)
	var gap:=maxf(0.,fill+reserve-stored)
	var room:={"volume":volume,"air":fill,"reserve":reserve,"plants":plants,"gap":gap,
		"load":load,"pump":pump,"seconds":seconds,"leak":source.leak,"stored":stored}
	out.rooms.append(room)
	for key in ["volume","air","reserve","plants","gap","load","pump","stored"]:out[key]+=room[key]
	out.seconds=maxf(out.seconds,seconds)
	if not plants:out.unserved+=1

# A live room needs only one leak to depressurise. A designer needs a
# marker at each missing run of panels. Group the solver's exposed 1 m
# edges along a single wall and storey, including half-width openings.
static func _runs(bands:Dictionary,axis:Vector3i,out:Array)->void:
	for base:Vector3i in bands:
		var edges:Array=bands[base]
		edges.sort()
		var start:int=edges[0]
		for i in range(1,edges.size()+1):
			if i<edges.size() and edges[i]-edges[i-1]==4:continue
			out.append((Vector3(base)+Vector3(axis)*((start+edges[i-1])*.5))*.25)
			if i<edges.size():start=edges[i]

static func _openings(model:RefCounted,rooms:Dictionary,out:Array)->void:
	var hull:RefCounted=model.hull
	if not rooms or not hull.leaks:return
	var walls:={}
	var along_x:={}
	var along_z:={}
	for zone in rooms:
		if not hull.leaks.has(zone):continue
		for uid in hull.boundaries[zone]:
			var p:Dictionary=model.pieces[uid]
			if model.shape(p)!="wall":continue
			var size:Vector3=model.dims(p)
			var width:=roundi(maxf(size.x,size.z))
			var axis:=Vector3i.RIGHT if size.x>size.z else Vector3i.BACK
			var origin:=Hull.key(p.pos+Vector3.UP*2.)-axis*(width*2-2)
			for i in width:walls[origin+axis*(i*4)]=true
	for cell:Vector3i in hull.cells:
		var zone:int=hull.cells[cell]
		if not rooms.has(zone) or not hull.leaks.has(zone):continue
		for i in 4:
			var d:Vector3i=Hull.DELTA[i]
			if hull.cells.has(cell+d):continue
			var face:=cell+Vector3i(2,8,2)+d/2
			if walls.has(face):continue
			if d.x:along_z.get_or_add(Vector3i(face.x,face.y,0),[]).append(face.z)
			else:along_x.get_or_add(Vector3i(0,face.y,face.z),[]).append(face.x)
	_runs(along_x,Vector3i.RIGHT,out)
	_runs(along_z,Vector3i.BACK,out)

static func _services(w:Node,parts:Array,links:Array,model:RefCounted,faces:Dictionary,out:Dictionary)->void:
	var paths:=[]
	for line in w.net.links.values():paths.append(line.path)
	if links:
		# Use projected bends when the layout is placeable. A rated wall
		# across a run can block placement itself, so also handle that case.
		var quote:Dictionary=w.works.proposal(parts,0,links)
		if quote.paths.size()==links.size():paths.append_array(quote.paths)
		else:
			var design:=Design.new()
			var sketch:=design.drawing(w,{"parts":parts,"links":links,"outside":[]},{})
			for run in sketch.paths:paths.append(run.points)
	for uid in faces:
		var p:Dictionary=model.pieces[uid]
		if p.kind in Kit.DOCKS:out.docks+=1
		for path in paths:
			if not Design.conflicts(model,p,path):continue
			if model.shape(p)=="wall":
				out.ports+=1
				out.feed_at.append(model.bounds(p).get_center())
			else:
				out.crossings+=1
				out.openings.append(p.pos)
			break

static func _advice(out:Dictionary)->String:
	if out.unmatched:return "Match the floor and roof in each marked bay."
	if not out.rooms:return "Match a floor and roof, then close the walls."
	if out.shutter:return "Replace the shutter with a docking wall and lock."
	if out.crossings:return "Reroute the line through a rated wall port."
	if out.openings:return "Close the marked gaps with pressure panels."
	if out.ports:return "Fit rated feed-throughs where lines cross the walls."
	if not out.rated:return "Vacuum as drawn. Use rated floors, walls and roofs to hold air."
	if out.unserved:return "Add a powered air plant inside each separate room."
	if not out.docks:return "Fit a docking wall and airlock for entry."
	return "Shell closed. Supply air and power before entering without a suit."

static func inspect(w:Node,parts:Array,links:Array=[])->Dictionary:
	var out:={"error":"","advice":"","volume":0.,"air":0.,"gap":0.,"reserve":0.,"stored":0.,
		"load":0.,"pump":0.,"peak":0.,"plants":0,"seconds":0.,"rated":true,"sealed":false,
		"rooms":[],"openings":[],"unmatched":[],"docks":0,"ports":0,"crossings":0,"feed_at":[],
		"unserved":0,"shutter":false}
	if not parts:
		out.error="Select a factory shell"
		out.advice=out.error
		return out
	var plain:={}
	var ids:={}
	var model:=_project(w,parts,plain,ids)
	var rooms:=_rooms(model,ids,parts,out)
	var faces:={}
	for zone in rooms:
		_requirements(model,zone,out)
		faces.merge(model.hull.boundaries[zone])
	for uid in faces:
		if plain.has(uid):out.rated=false
	_openings(model,rooms,out.openings)
	_services(w,parts,links,model,faces,out)
	out.peak=out.load+out.pump
	out.sealed=not rooms.is_empty() and not out.openings and not out.shutter and not out.ports
	out.advice=_advice(out)
	return out
