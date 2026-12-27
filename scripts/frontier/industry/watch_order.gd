extends RefCounted
## A shift ends only when buildable stock is nearby. A blueprint's estimate
## can credit parts on a belt, but those cannot end a shift until unloaded.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const STALL:=35.
const RADIUS:=36.
var goals:={}
var nodes:=[]
var span:={}
var last_move:=0.
var snapshot:=[]
var reason:=""

func begin(w:Node)->bool:
	goals=w.works.target_items(w.pilot.checklist)
	if goals.is_empty():return false
	last_move=w.elapsed
	nodes.clear()
	span.clear()
	snapshot.clear()
	for m in w.net.machines.values():
		if m.pos.distance_squared_to(w.actor.position)>RADIUS*RADIUS:continue
		if m.recipe!="":
			nodes.append(m.id)
			span[m.id]=true
		elif m.kind in ["depot","tank"]:span[m.id]=true
	reason=""
	return true

func check(w:Node)->String:
	if reason!="":return reason
	var stock:Dictionary=w.works.available(w.actor.position)
	var due:=Supply.shortfall(goals,stock)
	if due.is_empty():
		reason="Ready"
		return reason
	var sample:=[due]
	var diagnosis:=""
	if not w.ops.forge.is_empty():last_move=w.elapsed
	for id in nodes:
		if id not in w.net.machines:continue
		var m:Dictionary=w.net.machines[id]
		if not m.enabled or (m.limited and m.jobs.is_empty()):continue
		if m.limited or goals.has(m.recipe):
			if m.tripped:
				reason="Heat trip at station %03d"%id
				return reason
			if not m.powered and m.kw>.001:
				reason=w.net.grid.interruption(w.net,id)
				return reason
			sample.append([id,m.recipe,m.progress,m.completed,m.stock.duplicate()])
			if diagnosis=="" and not m.running:diagnosis="%03d  ·  "%id+m.status
	for l in w.net.links.values():
		if not l.enabled or not span.has(l.b) or l.kind=="power" or l.packets.is_empty():continue
		if l.kind=="pipe" and l.head<0.:continue
		# An unrelated continuous feed must not mask a stalled order.
		var p:Dictionary=l.packets[0]
		var m:Dictionary=w.net.machines[l.b]
		if m.limited and not m.jobs.is_empty() or due.has(p.item):
			sample.append([l.id,p.sent,l.delivered])
			if w.net.clock-p.sent<p.duration:last_move=w.elapsed
	if sample!=snapshot:
		last_move=w.elapsed
		snapshot=sample
	if w.elapsed-last_move>=STALL:
		var local:Dictionary=w.works.workshop_stock(w.actor.position)
		if Supply.shortfall(goals,local.total).is_empty():
			reason="Collect the finished parts from nearby machines"
			for key in due:
				if key in local.cases:reason="Inventory → Nearby   ·   collect from cases and machines"
		elif diagnosis!="":reason="Order stalled   /   "+diagnosis
		else:reason="No progress   /   Check recipes and delivery lines"
	return reason
