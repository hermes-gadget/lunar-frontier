extends RefCounted
## The map and camera reconstruction share one socket convention. Keep
## the physical hull in place while adding a new span or changing a seal.
const P:=preload("res://scripts/frontier/orbit/plans.gd")
const Architecture:=preload("res://scripts/frontier/orbit/architecture.gd")
const Wheel:=preload("res://scripts/frontier/orbit/wheel.gd")
const Details:=preload("res://scripts/frontier/orbit/habitat_details.gd")
const Lamps:=preload("res://scripts/frontier/orbit/working_light.gd")
const Berth:=preload("res://scripts/frontier/orbit/berth.gd")
const Visitors:=preload("res://scripts/frontier/orbit/visitors.gd")
var fitted:={}
var gaskets:={}
var seals:={}
var visitors:Visitors
var rev:=-1
var _population:=-1

static func build(kind:String,q:int,solid:bool)->Node3D:
	var part:=Wheel.make(q,solid) if kind=="wheel" else Architecture.make(kind,q,solid)
	if kind=="wheel":_cap_bearing(part,solid)
	if solid:Lamps.add_to(part,kind,q)
	return part

static func _cap_bearing(parent:Node3D,solid:bool)->void:
	# The modular wheel is through-bored. Only its south bearing opens
	# into a pressure spine. Finish the opposite bearing at assembly.
	var t:=preload("res://scripts/frontier/industry/fittings.gd").new()
	var centre:=Vector3(0.,0.,-5.84)
	t.rod(centre-Vector3.BACK*.119,centre+Vector3.BACK*.119,4.62,"shell")
	t.rod(centre,centre+Vector3.BACK*.161,3.45,"dark")
	t.rod(centre,centre+Vector3.BACK*.205,2.86,"alloy")
	for n in 12:
		var b:=Basis(Vector3.BACK,n*TAU/12.)
		t.put("box","amber",centre+b.y*1.55+Vector3.BACK*.194,Vector3(.47,.092,.077),b)
	t.flush(parent)
	if solid:
		var pieces:=preload("res://scripts/structures/solid.gd")
		var wall:=pieces.fixed(parent,"BearingBulkhead")
		wall.collision_layer=1
		wall.collision_mask=0
		pieces.box(wall,centre,Vector3(4.62,4.62,.38))

static func _name(s,id:int,face:int)->String:
	var m:Dictionary=s.modules[id]
	if not P.access(m,face):
		return "DOCK   /   %02d"%(s._dock_ids.find(id)+1)
	var near:int=P.id_for(s.modules,m.cell+P.DIR[face])
	if near:
		var other:Dictionary=s.modules[near]
		if P.access(other,posmod(face+2,4)) or (other.kind=="wheel" and other.parent==id):return ""
		return "OUT   /   "+P.TITLE[other.kind].to_upper()
	if id==1:return ["SPINE   /   01","PORT   /   02","DOCK   /   01","FIELD   /   04"][face]
	return P.LABEL[face].to_upper()+"   /   %02d"%id

static func _gasket(parent:Node3D,s,m:Dictionary,solid:bool)->Node3D:
	var seal:=Wheel.adapter(solid)
	parent.add_child(seal)
	seal.transform=P.socket(s.modules[m.parent],m.face)
	return seal

static func external(cabin,q:int,dock:int,include_ship:=true)->Node3D:
	var s=cabin.o.station
	var root:=Node3D.new()
	root.name="Cairn"
	var align:Transform3D=Transform3D(Basis.IDENTITY,Vector3.BACK*6.)*s.collar(dock).affine_inverse()
	var group:=Node3D.new()
	group.transform=align
	root.add_child(group)
	for id:int in s.modules:
		var m:Dictionary=s.modules[id]
		var part:=build(m.kind,q,false)
		group.add_child(part)
		part.transform=P.location(m)
		if include_ship and m.kind=="gantry" and cabin.o.get("voyage") and cabin.o.voyage.anchor==id:
			var berth:=Berth.new()
			berth.mount(part,q,true)
			berth.update(cabin.o,id,s.online(id))
		if m.kind=="wheel":
			part.rotation.z=s.life.phase
			_gasket(group,s,m,false)
		elif m.kind in P.PRESSURE:
			for face in 4:
				var label:=_name(s,id,face)
				if label:cabin.cap(part,posmod(face-m.yaw,4),false,label)
		else:Architecture.animate(part,m.kind,s.o.age(),s.online(id))
	return root

func reset()->void:
	for node in fitted.values()+gaskets.values():
		if is_instance_valid(node):node.free()
	fitted.clear()
	gaskets.clear()
	seals.clear()
	if is_instance_valid(visitors):visitors.free()
	visitors=null
	rev=-1
	_population=-1

func _cap(cabin,id:int,face:int)->void:
	var s=cabin.o.station
	var node:Node3D=fitted[id]
	var axis:=posmod(face-int(s.modules[id].yaw),4)
	var key:=id*4+axis
	var label:=_name(s,id,face)
	if seals.get(key)==label:return
	var old:=node.get_node_or_null("Seal"+str(axis))
	if old:old.free()
	if label:
		cabin.cap(node,axis,true,label)
		if cabin.dome:cabin.dome.isolate(node.get_node("Seal"+str(axis)))
	seals[key]=label

func sync(cabin,level:int)->void:
	var s=cabin.o.station
	if rev==s.revision:return
	rev=s.revision
	if not visitors:
		visitors=Visitors.new()
		cabin.scene.add_child(visitors)
	for id in fitted.keys():
		if not id in s.modules:
			fitted[id].free()
			fitted.erase(id)
			if id in gaskets:
				gaskets[id].free()
				gaskets.erase(id)
				_population=-1
			for i in 4:seals.erase(id*4+i)
	for id:int in s.modules:
		var m:Dictionary=s.modules[id]
		if not id in fitted:
			var part:=build(m.kind,level,true)
			Details.furnish(part,m.kind,level,id)
			part.name="Unit%03d"%id
			cabin.scene.add_child(part)
			part.transform=P.location(m)
			if m.kind=="gantry" and cabin.o.get("voyage"):
				var berth:=Berth.new()
				berth.mount(part,level,false)
				berth.update(cabin.o,id,s.online(id))
			if cabin.dome:cabin.dome.isolate(part)
			if m.kind=="wheel":
				var seal:=_gasket(cabin.scene,s,m,true)
				gaskets[id]=seal
				if cabin.dome:cabin.dome.isolate(seal)
				part.rotation.z=cabin.spin_angle()
			part.reset_physics_interpolation()
			fitted[id]=part
		if m.kind in P.PRESSURE:
			for face in 4:_cap(cabin,id,face)
	cabin.vessel=fitted[1]

func animate(cabin,dt:float)->void:
	var s=cabin.o.station
	var clock:float=cabin.o.age()
	for id:int in fitted:
		var part:Node3D=fitted[id]
		var kind:String=s.modules[id].kind
		var live:bool=s.online(id)
		if kind=="wheel":
			part.rotation.z=cabin.spin_angle()
			if _population!=s.occupants():
				_population=s.occupants()
				Wheel.set_residents(part,_population)
			Wheel.animate(part,clock,live)
			Lamps.update(part,live,cabin.rim.active,clock)
		else:
			if kind=="gantry":
				var berth:Berth=part.get_node_or_null("TransferBerth")
				if berth:berth.update(cabin.o,id,live,cabin.dome)
			Architecture.animate(part,kind,clock,live)
			Lamps.update(part,live,part.position.distance_squared_to(cabin.at)<15.*15.,clock)
	if cabin.dome:visitors.sync(cabin.o,dt)
