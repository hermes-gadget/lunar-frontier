class_name RelayCoverage
extends RefCounted
## The suit handsets are short range. Relay desks can repeat a signal over
## unobstructed terrain, or carry control data over the DC cable harness.
const Yard:=preload("res://scripts/sim/yard.gd")
const HANDSET:=370.
const MAST_SPAN:=2200.
const HEIGHT:=6.07
const LOCAL:=10.
var yard: Yard
var linked: Dictionary={}
var reachable: Dictionary={}
var pairings: Array[Dictionary]=[]
var _last_tick:=-100.
var _last_feet:=Vector3.INF
var _revision:=-1


func setup(y: Yard) -> void:
	yard=y


func refresh(feet: Vector3, force:=false) -> void:
	if not force and _revision==yard.revision and yard.time>=_last_tick and yard.time-_last_tick<.85 and feet.distance_squared_to(_last_feet)<2.25:
		return
	_last_tick=yard.time
	_revision=yard.revision
	_last_feet=feet
	var live: Array[Dictionary]=[]
	var nets: Dictionary={}
	pairings.clear()
	linked.clear()
	reachable.clear()
	for u: Dictionary in yard.units.values():
		if u.kind!="mast" or not u.powered: continue
		var head: Vector3=u.position+Vector3.UP*HEIGHT
		if feet.distance_to(head)<HANDSET and not yard.field.covers_ray(feet+Vector3.UP*1.75,head,3.5):
			nets[u.bus]=true
		for other: Dictionary in live:
			if u.bus==other.bus: continue
			var far_head: Vector3=other.position+Vector3.UP*HEIGHT
			if head.distance_to(far_head)>MAST_SPAN: continue
			pairings.append({"a":u.id,"b":other.id,"x":u.bus,"y":other.bus,
				"clear":not yard.field.covers_ray(head,far_head,4.)})
		live.append(u)
	var grew:=true
	while grew:
		grew=false
		for p in pairings:
			if p.clear and nets.has(p.x)!=nets.has(p.y):
				nets[p.x]=true
				nets[p.y]=true
				grew=true
	for mast in live:
		if nets.has(mast.bus): linked[mast.id]=true
	for u: Dictionary in yard.units.values():
		if nets.has(u.bus): reachable[u.id]=true


func contact(id: int, feet: Vector3) -> bool:
	if not yard.units.has(id): return false
	if feet.distance_to(Yard.Catalog.panel(yard.units[id]))<=LOCAL: return true
	refresh(feet)
	return reachable.has(id)


func covered(position: Vector3) -> bool:
	for u: Dictionary in yard.units.values():
		if u.kind=="mast" and u.powered and position.distance_to(u.position)<HANDSET:
			if not yard.field.covers_ray(position+Vector3.UP*2.,u.position+Vector3.UP*HEIGHT): return true
	return false
