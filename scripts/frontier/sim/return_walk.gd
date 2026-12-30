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
var valve:=false
var urgent:=false
# Equipment can mark a refill independently of the quickest refuge.
var refill:={}
var _next:=0.
var _revision:=-1

static func reserve_seconds(w:Node)->int:
	return w.pilot.air_seconds(w.career.has("life"),w.freight.riding)

static func walking_seconds(w:Node)->int:
	return w.pilot.air_seconds(w.career.has("life"),false,true)

func walk_margin(w:Node)->int:
	# Compare both sides at walking pace. Starting a sprint halves the
	# live tank clock, but cannot instantly remove gas from the tank.
	return walking_seconds(w)-seconds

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
	valve=false
	manual=false
	refill={}
	for slot in hab.state:
		var p:Dictionary=hab.pieces[slot]
		if p.kind not in ["airlock","hearth"]:continue
		var cabin:Dictionary=hab.inspect(slot)
		var available:float=cabin.reserve+hab.state[slot].chamber
		var air:bool=cabin.safe and available>=hab.LOCK_VOLUME-.001
		if not air and (safe or p.kind!="hearth"):continue
		var ramp:Vector3=w.works.site_pin(slot).pos
		var length:=here.distance_to(ramp)
		var delay:=0 if not air else 12 if cabin.powered else 24
		var estimate:=ceili(length/EVA.WALK)+delay
		if air and p.kind=="hearth" and w.survival.dock_issue(slot)=="":
			if refill.is_empty() or estimate<refill.seconds:
				refill={"id":slot,"pos":ramp,"name":"Hearth · refill","seconds":estimate,"valve":false,"manual":false}
		if id and safe==air and seconds<=estimate:continue
		id=slot
		name="Hearth" if p.kind=="hearth" else "Airlock"
		point=ramp
		distance=length
		seconds=estimate
		safe=air
		manual=air and not cabin.powered
	for site in w.works.sites.values():
		if site.kind!="oxy_station" or site.id not in w.net.machines:continue
		var m:Dictionary=w.net.machines[site.id]
		if not m.commissioned or not m.enabled or m.tripped or site.id in w.net.held:continue
		var tap:Vector3=w.net_view.valve_at(site.id)
		if not tap.is_finite():continue
		var length:=here.distance_to(tap)
		var estimate:=ceili(length/EVA.WALK)+2
		if refill.is_empty() or estimate<=refill.seconds:
			refill={"id":site.id,"pos":tap,"name":"Oxygen station · valve","seconds":estimate,"valve":true,"manual":not m.powered}
		if safe and seconds<=estimate:continue
		id=site.id
		point=tap
		name="Oxygen station"
		distance=length
		seconds=estimate
		valve=true
		safe=true
		manual=not m.powered
	urgent=not w.actor.comfortable and not w.unlimited and (walk_margin(w)<=MARGIN if safe else w.pilot.oxygen_fraction()<=.30)

func summary()->String:
	if safe:return "%s   /   %s walk   ·   %.0f m"%[name,duration(seconds),distance]
	return "%s   /   No air   ·   %.0f m"%[name,distance]

func detail(w:Node)->String:
	var result:="Oxygen on foot    "+duration(walking_seconds(w))+"\n"
	if safe:
		result+=("Direct walk and dock    " if valve else "Direct walk and lock    ")+duration(seconds)
		if valve:result+="\nHand crank required." if manual else "\nValve powered."
		else:result+="\nCycle the airlock by hand." if manual else "\nAirlock powered."
		result+=" Allow extra time for slopes, caves and detours."
		var spare:=walk_margin(w)
		if spare<0:
			result+="\n\n"+duration(-spare)+" short on foot. Sprinting uses twice as much air per second."
			if w.pilot.reserve_fits():result+=" Release the reserve in Equipment and check again."
			elif w.pilot.emergency:result+=" Return by transport or use the reserve when it fits."
			else:result+=" Find transport or a closer refill."
		elif urgent:
			if w.pilot.reserve_fits():result+="\n\nLow margin. Release the reserve in Equipment or arrange transport."
			elif w.pilot.emergency:result+="\n\nReturn now or take a ride. Save the cartridge until its full charge fits."
			else:result+="\n\nLow margin. Return now or arrange transport."
	elif id:result+="No usable airlock. Check the seal, air reserve and atmosphere before relying on this home."
	else:result+="The pod is a landmark. It cannot refill a suit. Build an oxygen station on shallow ice."
	return result

func mark_refill(w:Node,expected:int)->bool:
	update(w,true)
	if not expected or refill.get("id",0)!=expected:return false
	w.pilot.pin={"id":refill.id,"name":refill.name,"pos":refill.pos,"return":true}
	return true

func refill_note(w:Node)->String:
	if refill.is_empty():return "Scan shallow ice to build a refill station."
	var access:="Hand crank available" if refill.manual else "Powered valve" if refill.valve else "Powered suit dock"
	var result:="%s %03d   ·   %s direct walk."%[access,refill.id,duration(refill.seconds)]
	if walking_seconds(w)<=refill.seconds:result+=" Your tank will not cover the walk."
	return result

func mark(w:Node)->void:
	update(w,true)
	w.pilot.pin={"name":name+(" · valve" if valve else " · airlock" if safe else " · no air"),"pos":point,"id":id,"return":true}
