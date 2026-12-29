extends RefCounted
## An ordinary H01 purchase reserves the whole kit. Mounting a part does
## not debit it again. Air and battery energy become consumable at startup.
const HOLD:=4.
const FIT:=1.35
var w:Node
var flight_kj:=10800.
var pending:={}

func setup(owner:Node)->void:
	w=owner
	flight_kj=w.hab.CHARGE_MAX

func restore(save:Dictionary)->void:
	pending.clear()
	var virgin:bool=w.career.era==0
	for id in w.hab.state:
		if w.hab.pieces[id].kind!="hearth":continue
		virgin=false
		if w.hab.seal_stage(id)<4:pending[id]=true
		elif w.sandbox:
			# Older paid sandbox saves left a second copy in the bill
			# after the entire kit was commissioned automatically.
			w.works.bills.get(id,{}).erase("cartridge")
	flight_kj=clampf(save.get("flight_kj",w.hab.CHARGE_MAX if virgin else 0.),0.,w.hab.CHARGE_MAX)

func build(id:int)->void:
	if w.sandbox:
		# A ready H01 already holds its 300 units as gas. Free shells
		# have an empty bill and can never refund bottled air.
		w.works.bills[id].erase("cartridge")
		return
	w.hab.set_stage(id,0)
	pending[id]=true

func at_ramp(id:int)->bool:
	if not pending.has(id) or w.freight.riding:return false
	var p:Dictionary=w.hab.pieces[id]
	var local:Vector3=w.hab.turn(w.actor.position-p.pos,-p.yaw)
	return absf(local.x)<2.95 and local.z< -8.7 and local.z> -15.6 and absf(local.y)<2.3

static func progress(s:Dictionary)->float:
	if s.get("seal_stage",4)==3:return clampf(s.test_hold/HOLD,0.,1.)
	return 1.-clampf(s.get("fit_left",0.)/FIT,0.,1.)

func _external(id:int)->bool:
	var consumer:Dictionary=w.net.machines.get(id,{})
	return not consumer.is_empty() and consumer.kw>=1.75 and consumer.powered

func hint(id:int)->Dictionary:
	var h=w.hab
	var s:Dictionary=h.state[id]
	var label:=""
	var note:=""
	var enabled:=true
	if s.fit_left>0.:
		label="Seating liner" if s.seal_stage==1 else "Connecting regulator"
		note="Mounting   %d%%"%roundi(progress(s)*100.)
		enabled=false
	elif s.seal_stage==0:
		label="Fit pressure liner"
		note="H01   /   1 of 3   ·   Liner in the construction kit"
	elif s.seal_stage==1:
		label="Seat regulator"
		note="H01   /   2 of 3   ·   "
		note+="%.2f kWh launch reserve"%(flight_kj/3600.) if flight_kj>0. else "Wire power or fit a cell for the test"
	elif s.seal_stage==2:
		var backup:float=s.charge/3600.
		var external:=_external(id)
		label="Admit air and test"
		note="H01   /   3 of 3   ·   "
		if external:note+="Powered by site grid"
		elif backup>0.:note+="%.2f kWh backup"%backup
		else:
			label="Fit one cell and test" if w.pilot.cargo.get("cell",0)>0 else "Supply power to Hearth"
			note+="Connect power or carry an emergency cell"
			enabled=w.pilot.cargo.get("cell",0)>0
	else:
		var info:Dictionary=h.inspect(id)
		enabled=false
		label="Filling H01   /   %.0f%%"%(info.pressure*100.)
		note="Pumping   %.1f / %.0f m³   ·   %.2f kW"%[info.air,info.volume,info.kw]
		if not info.powered:
			enabled=w.pilot.cargo.get("cell",0)>0
			label="Fit emergency cell" if enabled else "Test interrupted   /   Restore power"
			note="Connect the grid or supply a cell"
		elif info.pressure>=.999:
			label="Checking seal   /   %.1f s"%(HOLD-s.test_hold)
			note="Holding pressure   ·   %.1f%% oxygen"%(info.oxygen*100.)
	return {"message":label,"detail":note,"enabled":enabled}

func use(id:int)->void:
	if not at_ramp(id):return
	var info:=hint(id)
	if not info.enabled:return
	var s:Dictionary=w.hab.state[id]
	match s.seal_stage:
		0,1:
			var phase:int=s.seal_stage+1
			w.hab.set_stage(id,phase)
			s.fit_left=FIT
			if phase==2 and flight_kj>0.:
				s.charge=flight_kj
				flight_kj=0.
			w.hands.event("place")
			w.audio.one("latch","Suit")
		2:
			if s.charge<=0. and not _external(id):
				if w.pilot.consume("cell",1)==0:return
				s.charge=w.hab.CELL_KWS
			# The paid cartridge is now gas. Refund it only if the air
			# can actually be recovered, even across remodel and reload.
			w.works.bills[id].erase("cartridge")
			s.reserve=w.hab.START_AIR
			w.hab.set_stage(id,3)
			w.audio.one("regulator")
		3:
			if w.pilot.cargo.get("cell",0)>0 and w.hab.supply(id,"cell",1)>0:w.pilot.consume("cell",1)
	w.controls.rumble(.22,.28,.16)
	w._timer=0.

func step(dt:float)->void:
	if pending.is_empty():return
	for id in pending.keys():
		if id not in w.hab.state:
			pending.erase(id)
			continue
		var s:Dictionary=w.hab.state[id]
		if s.fit_left>0.:
			s.fit_left=maxf(0.,s.fit_left-dt)
			if s.fit_left==0.:w._timer=0.
		if s.seal_stage!=3:continue
		var z:Dictionary=w.hab.zones[id]
		if not s.power or z.air<z.volume*.999 or not w.hab._safe(z):
			s.test_hold=0.
			continue
		s.test_hold=minf(HOLD,s.test_hold+dt)
		if s.test_hold<HOLD:continue
		w.hab.set_stage(id,4)
		pending.erase(id)
		w.report("Hearth sealed","Pressure holds   ·   Cycle the airlock at the ramp")
		w.audio.one("latch","Suit")
		w._timer=0.
		w.milestone.emit("sealed")

func air_recovery(id:int)->Dictionary:
	var out:={"pack":false,"vent":0.}
	if not w.hab.state.has(id) or not w.hab.zones.has(id):return out
	if w.hab.pieces[id].kind!="hearth" or w.hab.seal_stage(id)<3:return out
	var s:Dictionary=w.hab.state[id]
	out.vent=s.reserve+s.chamber+w.hab.zones[id].air
	var bill:Dictionary=w.works.bills.get(id,{})
	if bill.has("cartridge") or (w.sandbox and bill.is_empty()):return out
	if out.vent>=w.hab.START_AIR-.00001:
		out.pack=true
		out.vent=maxf(0.,out.vent-w.hab.START_AIR)
	return out

func vent_note(units:float)->String:
	if units<=.001:return ""
	var note:="Hearth will vent %.1f units of air."%units
	if units<w.hab.START_AIR:return note+" A gas cartridge needs %.0f units."%w.hab.START_AIR
	return note+" Only one paid cartridge per shell can be recovered."

func reclaim(id:int)->Dictionary:
	var source:Dictionary=w.hab.state[id]
	pending.erase(id)
	# Only an engineer at the site can transfer charge into the field
	# regulator. Remote demolition deposits parts at the site.
	if not w.sandbox and w.actor.position.distance_to(w.hab.pieces[id].pos)<30.:
		flight_kj=minf(w.hab.CHARGE_MAX,flight_kj+source.charge)
	var result:={}
	if air_recovery(id).pack:
		var remaining:float=w.hab.START_AIR
		for key in ["reserve","chamber"]:
			var amount:=minf(source[key],remaining)
			source[key]-=amount
			remaining-=amount
		var z:Dictionary=w.hab.zones[id]
		z.air=maxf(0.,z.air-remaining)
		result["cartridge"]=1
	return result
