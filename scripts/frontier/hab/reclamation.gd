extends RefCounted
## Isolate a factory before changing its walls. The recovery pump must
## have somewhere to put every unit of gas, and the entire bay and its
## locks must be vacant. Hearth and residential modules never participate.
const EPS:=.001

static func selected(h,c:Dictionary)->bool:
	if not c or c.rooms[0]>=0:return false
	for id in c.sources:
		if h.state[id].get("recover_air",false):return true
	return false

static func headroom_for(h,c:Dictionary)->float:
	var amount:=0.
	for source in c.sources:
		amount+=maxf(0.,h._capacity(source)-h.state[source].reserve)
	return amount

static func report(h,id:int,occupants:Array=[])->Dictionary:
	h.tick(0.)
	var c:Dictionary=h._circuit(id)
	if not c or c.rooms[0]>=0 or not c.sources:return {}
	var room:int=c.rooms[0]
	var z:Dictionary=h.zones[room]
	var issue:=""
	var headroom:=headroom_for(h,c)
	var holding:=selected(h,c)
	if z.leak!=null:issue="Seal the leak first"
	elif z.air>headroom+EPS:issue="Add an air reservoir inside this hall"
	elif z.air>EPS:
		for feet:Vector3 in occupants:
			if h.zone_at(feet)==room or h.chamber_at(feet) in c.locks:
				issue="Clear the hall and its locks first"
				break
		if not issue:
			for lock in c.locks:
				if h.state[lock].inner>0. or h.state[lock].chamber>EPS:
					issue="Cycle the auxiliary lock out to vacuum"
					break
	var here:float=z.air
	var stored:=0.
	for source in c.sources:stored+=h.state[source].reserve
	var rate:float=h.FLOW_PER_PLANT*c.sources.size()
	if not issue and not c.active and (z.air>EPS or not holding):issue="Power the air plant first"
	var text:="Ready for recovery"
	if issue:text=issue
	elif holding:text="Holding vacuum" if here<=EPS else "Recovering air"
	elif here<=EPS:text="Ready to isolate"
	return {"held":holding,"status":text,"issue":issue,"volume":c.volume,"air":here,"space":headroom,
		"reserve":stored,"capacity":headroom+stored,"rate":rate,"seconds":here/rate,
		"kw":h.circulation(c.volume)+h.pump_load(c.volume),"standby":.05*c.sources.size()}

static func set_hold(h,id:int,enabled:bool,occupants:Array)->String:
	var info:=report(h,id,occupants)
	if not info:return "Connect a factory air plant"
	if enabled and info.issue:return info.issue
	for source in h._circuit(id).sources:
		if enabled:h.state[source].recover_air=true
		else:h.state[source].erase("recover_air")
	return ""

static func step(h,c:Dictionary,z:Dictionary,dt:float)->void:
	if not c.active or z.crew or z.air<=0.:return
	for lock in c.locks:
		if h.state[lock].inner>0. or h.state[lock].chamber>EPS:return
	var headroom:=headroom_for(h,c)
	if z.air>headroom+EPS:return
	var amount:=minf(z.air,h.FLOW_PER_PLANT*c.sources.size()*dt)
	# Filling a reservoir from an outside source or removing one during
	# recovery must never dump gas. Keep any unaccepted amount in the room.
	for source in c.sources:
		var accepted:=minf(amount,maxf(0.,h._capacity(source)-h.state[source].reserve))
		h.state[source].reserve+=accepted
		z.air-=accepted
		amount-=accepted
		if amount<=0.:break
