class_name SledTurnout
extends RefCounted
## One reserved pallet per deck. A denotes the left input, B the right
## output. C is either a second input or a second output for this connection.
## The stock bin owns the item until the departure track takes it over.
const Catalog:=preload("res://scripts/sim/catalog.gd")
const TRAVEL:=1.
const ROTATE:=1.25
const REACH:=2.38


static func sockets(u: Dictionary, lines: Dictionary, input: bool) -> Array[String]:
	var options: Array[String]=["A" if input else "B"]
	if u.kind=="junction": options.append("C")
	for line: Dictionary in lines.values():
		if line.a==u.id: options.erase(line.get("outlet","B"))
		if line.b==u.id: options.erase(line.get("inlet","A"))
	return options


static func initialise(u: Dictionary) -> void:
	u.deck={}
	u.accepting=false
	u.last_exit=0
	u.angle=0.
	u.merge=false


static func admit(u: Dictionary, incoming: Dictionary, item: String) -> void:
	var entry: String=incoming.get("inlet","A")
	u.deck={"item":item,"from":entry,"enter":PI*.5 if entry=="C" else 0.,
		"to":"","leave":0.,"out":0,"state":"align","elapsed":0.,"start":u.angle}
	u.last_entry=incoming.id


static func has_clearance(line: Dictionary) -> bool:
	return line.enabled and line.cooldown<=0. and (line.cars.is_empty() or line.cars[-1].s>2.25)


static func is_ready(u: Dictionary, line: Dictionary) -> bool:
	return not u.deck.is_empty() and u.deck.state=="handoff" and u.deck.out==line.id


static func release(u: Dictionary) -> void:
	u.last_exit=u.deck.out
	u.deck.clear()


static func reserve(u: Dictionary, choices: Array, lines: Dictionary) -> void:
	var d: Dictionary=u.deck
	if d.is_empty(): return
	if d.out and not lines.has(d.out):
		# Return the case to centre before looking for a replacement exit.
		d.out=0
		d.to=""
		d.state="center"
		d.elapsed=0.
		d.enter=u.angle
	if d.state!="center" or choices.is_empty(): return
	var line: Dictionary=choices[1] if choices.size()>1 and choices[0].id==u.last_exit else choices[0]
	d.out=line.id
	d.to=line.outlet
	d.leave=-PI*.5 if d.to=="C" else 0.
	d.state="turn"
	d.elapsed=0.
	d.start=u.angle


static func advance(u: Dictionary, dt: float) -> void:
	# Freeze admission for a complete movement step. A departure earlier
	# in the line order cannot allow a later inlet to jump the queue.
	u.accepting=u.deck.is_empty()
	if u.deck.is_empty():
		if u.powered: u.duty="waiting"
		return
	if not u.powered or not u.enabled or u.fault: return
	var d: Dictionary=u.deck
	u.running=d.state not in ["center","handoff"]
	u.duty="moving" if u.running else "blocked"
	d.elapsed+=dt
	match d.state:
		"align","turn":
			var finish: float=d.enter if d.state=="align" else d.leave
			u.angle=lerpf(d.start,finish,smoothstep(0.,ROTATE,d.elapsed))
			if absf(finish-d.start)<.001 or d.elapsed>=ROTATE:
				u.angle=finish
				d.state="receive" if d.state=="align" else "send"
				d.elapsed=0.
		"receive":
			if d.elapsed>=TRAVEL:
				d.state="center"
				d.elapsed=0.
		"send":
			if d.elapsed>=TRAVEL:
				d.state="handoff"
				d.elapsed=0.


static func pose(u: Dictionary, partial: float) -> Dictionary:
	if u.deck.is_empty(): return {"angle":u.angle,"payload":"","port":""}
	var d: Dictionary=u.deck
	var t: float=d.elapsed+(partial if u.running else 0.)
	var angle: float=u.angle
	var shift:=0.
	var body: float=u.angle
	match d.state:
		"align":
			angle=lerpf(d.start,d.enter,smoothstep(0.,ROTATE,t))
			body=d.enter
			shift=-REACH
		"receive": shift=REACH*(smoothstep(0.,TRAVEL,t)-1.)
		"turn":
			angle=lerpf(d.start,d.leave,smoothstep(0.,ROTATE,t))
			body=angle
		"send": shift=REACH*smoothstep(0.,TRAVEL,t)
		"handoff": shift=REACH
	var p: Vector3=Vector3.RIGHT.rotated(Vector3.UP,body)*shift
	var pose:=Transform3D(Basis(Vector3.UP,body-PI*.5),p)
	return {"angle":angle,"payload":d.item,"port":d.to,"frame":pose}
