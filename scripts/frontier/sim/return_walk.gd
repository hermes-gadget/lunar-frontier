extends RefCounted
## Direct walking estimates are a lower bound. A pin is a bearing to the
## outside of a working lock, never a promise of a passable path.
const EVA:=preload("res://scripts/actors/eva.gd")
const MARGIN:=60.
var id:=0
var name:=""
var point:=Vector3.ZERO
var distance:=0.
var seconds:=0
var safe:=false
var manual:=false
var urgent:=false
var _next:=0.
var _revision:=-1

static func reserve_seconds(w:Node)->int:
	return ceili(w.pilot.reserve/(.75 if w.career.has("life") else 1.))

static func duration(time:int)->String:
	return "%02d:%02d"%[time/60,time%60]

func update(w:Node,force:=false)->void:
	var hab=w.hab
	if not force and w.elapsed<_next and _revision==hab.revision:return
	_next=w.elapsed+1.
	_revision=hab.revision
	var here:Vector3=w.actor.position
	id=0
	name="Nadir"
	point=w._landing
	distance=here.distance_to(point)
	seconds=ceili(distance/EVA.WALK)
	safe=false
	manual=false
	for slot in hab.state:
		var p:Dictionary=hab.pieces[slot]
		if p.kind not in ["airlock","hearth"]:continue
		var cabin:Dictionary=hab.inspect(slot)
		var available:float=cabin.reserve+hab.state[slot].chamber
		var air:bool=cabin.safe and available>=hab.LOCK_VOLUME-.001
		if not air and (safe or p.kind!="hearth"):continue
		var ramp:Vector3=hab.entry(slot)
		var length:=here.distance_to(ramp)
		var delay:=0 if not air else 12 if cabin.powered else 24
		var estimate:=ceili(length/EVA.WALK)+delay
		if id and safe==air and seconds<=estimate:continue
		id=slot
		name="Hearth" if p.kind=="hearth" else "Airlock"
		point=ramp
		distance=length
		seconds=estimate
		safe=air
		manual=air and not cabin.powered
	var remaining:=reserve_seconds(w)
	urgent=not w.actor.comfortable and not w.unlimited and (remaining<=seconds+MARGIN if safe else remaining<=360)

func summary()->String:
	if safe:return "%s   /   %s walk   ·   %.0f m"%[name,duration(seconds),distance]
	return "%s   /   No air   ·   %.0f m"%[name,distance]

func detail(w:Node)->String:
	var result:="Oxygen on foot    "+duration(reserve_seconds(w))+"\n"
	if safe:
		result+="Direct walk and lock    "+duration(seconds)
		result+="\nHand crank required." if manual else "\nAirlock powered."
		result+=" Allow extra time for slopes, caves and detours."
		if urgent:result+="\n\nLow margin. Carry a cartridge or arrange transport."
	elif id:result+="No usable airlock. Check the seal, air reserve and atmosphere before relying on this home."
	else:result+="The pod is a landmark. It cannot refill a suit. Assemble Hearth, or use a spare cartridge from your pack."
	return result

func mark(w:Node)->void:
	update(w,true)
	w.pilot.pin={"name":name+(" · airlock" if safe else " · no air"),"pos":point,"id":id,"return":true}
