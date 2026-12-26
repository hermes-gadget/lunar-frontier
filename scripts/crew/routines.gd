extends Node3D
## Owns the local watch on one connected Hearth, crew wing and field lab.
## Staff assignments persist even if a wing is being rebuilt elsewhere.
const Works:=preload("res://scripts/structures/field_works.gd")
const Watch:=preload("res://scripts/crew/watch.gd")
const Art:=preload("res://scripts/crew/crew_art.gd")
var camp:Works
var team:Array[Watch]=[]
var quarters:=0
var lab:=0
var _saved:=[]
var _roster:=0
var _refresh:=true
var _elapsed:=0.


func setup(works:Works) -> void:
	name="Crew"
	camp=works
	camp.yard.changed.connect(_change)


func _change(reason:String,_id:int) -> void:
	if reason in ["restore","install","remove","wire"]:_refresh=true


func snapshot() -> Array:
	var records:=[]
	for member in team:records.append(member.snapshot())
	if records.is_empty() and not _saved.is_empty():return _saved.duplicate(true)
	return records


func restore(data:Array) -> void:
	_saved=data.duplicate(true)
	_refresh=true


func nearby(view:Camera3D,engineer:CharacterBody3D) -> Watch:
	if not quarters or not camp.cabin:return null
	var eye:=view.global_position
	var forward:=-view.global_basis.z
	var contact:Watch
	var best:=5.2
	for member in team:
		if not member.actor.visible:continue
		var chest:=member.actor.global_position+Vector3.UP*(1.10 if member.at_desk else 1.32)
		var d:=(chest-eye).dot(forward)
		if d<.26 or d>=best:continue
		var miss:=eye+forward*d-chest
		if Vector2(miss.x,miss.z).length()>.45 or absf(miss.y)>.51:continue
		var ray:=PhysicsRayQueryParameters3D.create(eye,chest,1,[engineer.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():continue
		contact=member
		best=d
	return contact


func _habitat() -> void:
	_refresh=false
	var yard:=camp.yard
	var wing:=0
	var best:=-1
	for u:Dictionary in yard.units.values():
		if u.kind!="crew_wing" or u.deploy>0. or not yard.units.has(u.parent):continue
		var next:int=camp.next_rooms.get(u.id,0)
		var score:=int(u.id==quarters)+2*int(u.powered)+4*int(next!=0)
		if score>best:
			best=score
			wing=u.id
	quarters=wing
	var attached:int=camp.next_rooms.get(quarters,0)
	lab=attached if attached and yard.units[attached].kind=="workshop" and yard.units[attached].deploy<=0. else 0
	if camp.yard.sandbox:
		if quarters:camp.residents=3
	if not quarters:
		for member in team:member.actor.hide()
		return
	while team.size()<_roster:
		var index:=team.size()
		var runner:=Watch.new(index,_saved[index] if _saved.size()>index else {})
		team.append(runner)
		add_child(runner.actor)
	for member in team:
		if member.cabin!=quarters:member.bind(camp,quarters,lab)


func advance(dt:float,eye:Vector3,feet:Vector3) -> void:
	camp.inbound.clear()
	camp.crew_passage.clear()
	if not camp.residents and not camp.yard.sandbox:return
	if _roster!=camp.residents:
		_roster=camp.residents
		_refresh=true
	_elapsed+=dt
	if _refresh or _elapsed>=1.:
		_elapsed=0.
		_habitat()
	if not quarters or _roster==0:return
	var duty:=lab if lab and camp.yard.units[lab].powered else 0
	var boarding:=false
	for member in team:
		if member.entering:
			# Keep the pressure lock to one inbound passenger at a time.
			if boarding:
				member.actor.hide()
				continue
			boarding=true
		member.step(camp,dt,eye,feet,duty)
