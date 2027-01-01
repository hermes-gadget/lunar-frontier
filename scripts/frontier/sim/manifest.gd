extends RefCounted
const Run:=preload("res://scripts/storage/expedition_record.gd")
const Pilot:=preload("res://scripts/frontier/sim/pilot_record.gd")
const Collection:=preload("res://scripts/frontier/sim/specimens.gd")
const Drawers:=preload("res://scripts/frontier/hab/drawers.gd")
const DISTRICTS:=["Landing Bench","Meridian Ridge","Frost Basin","Tycho Scar","Hollow Highlands"]
const BRIEF:=["Level factory sites · balanced starter seams", "Long daylight · 135% silica · steep approaches", "165% ice · long periods of shade", "140% iron · 165% ilmenite · scarce volatiles", "150% sulphur · cave access · broken ground"]
const Carrier:=preload("res://scripts/frontier/sim/carrier_record.gd")
const Trials:=preload("res://scripts/frontier/port/service_trials.gd")
const Career:=preload("res://scripts/frontier/sim/career.gd")
const Staged:=preload("res://scripts/frontier/sim/staged_plans.gd")
const Districts:=preload("res://scripts/frontier/sim/districts.gd")
const StorageRecord:=preload("res://scripts/frontier/industry/storage_record.gd")
const FORMAT:=3

static func valid(state:Dictionary)->bool:
	if state.get("schema")!=FORMAT or not state.get("district") is int or state.district<0 or state.district>=DISTRICTS.size():return false
	if not state.get("seed") is int or not state.get("next_id") is int or state.next_id<2:return false
	if not state.get("seconds") is float or state.seconds<0 or not is_finite(state.seconds):return false
	if state.has("flight_kj") and (not state.flight_kj is float or not is_finite(state.flight_kj) or state.flight_kj<0. or state.flight_kj>10800.):return false
	if not state.get("sandbox") is bool or not state.get("unlimited") is bool or (state.unlimited and not state.sandbox):return false
	for key in ["actor","pilot","geography","hab","industry","construction","freight","career","port"]:
		if not state.get(key) is Dictionary:return false
	if not Pilot.valid(state.pilot):return false
	if not preload("res://scripts/frontier/range/record.gd").valid(state):return false
	if state.has("survival"):
		var life=state.survival
		if not life is Dictionary or not Run.valid_id(life.get("run")):return false
		if not life.get("protected") is bool or not life.get("home") is int or life.home<0:return false
		var valve=life.get("station",0)
		if not valve is int or valve<0:return false
		if valve:
			var equipment=state.industry.get("machines")
			if not equipment is Dictionary or not equipment.get(valve) is Dictionary:return false
			if equipment[valve].get("kind")!="oxy_station":return false
		if not life.get("grace") is float or not is_finite(life.grace) or life.grace<0. or life.grace>Run.GRACE:return false
		if not life.get("converted") is bool or not state.pilot.has("tank"):return false
		if life.grace>0. and (not life.converted or life.protected):return false
		if not state.get("caches") is Dictionary:return false
		for id in state.caches:
			var box=state.caches[id]
			if not id is int or not box is Dictionary or not is_same(box.get("id"),id):return false
			if not box.get("stock") is Dictionary or not box.get("pos") is Vector3 or not box.pos.is_finite():return false
			for key in box.stock:
				if not key is String or not box.stock[key] is int or box.stock[key]<=0:return false
	if not Districts.valid(state):return false
	if not preload("res://scripts/frontier/legacy/record.gd").valid(state):return false
	if not Carrier.valid(state.freight):return false
	var orbital_boxes:=[]
	if not preload("res://scripts/frontier/orbit/archive.gd").valid(state,orbital_boxes):return false
	if not StorageRecord.valid(state.industry,state.freight.get("transit",{}),orbital_boxes):return false
	if not Trials.valid_log(state.port,state.seconds):return false
	if not preload("res://scripts/frontier/port/payload.gd").valid(state.industry,state.port,preload("res://scripts/frontier/orbit/station_record.gd").racks(state),
		preload("res://scripts/frontier/orbit/station_record.gd").reserve(state)):return false
	if not state.actor.get("crouched",false) is bool:return false
	if not state.actor.get("tucked",false) is bool:return false
	if state.actor.get("tucked",false) and not state.actor.get("crouched",false):return false
	if not Collection.valid(state):return false
	if not Career.Proof.valid(state):return false
	if not preload("res://scripts/frontier/industry/concentrates.gd").valid(state):return false
	if not Drawers.valid(state):return false
	if not Staged.valid(state):return false
	for k in ["p","v"]:
		if not state.actor.get(k) is Vector3 or not state.actor[k].is_finite():return false
	for k in ["yaw","pitch"]:
		if not state.actor.get(k) is float or not is_finite(state.actor[k]):return false
	if not state.career.get("era") is int or state.career.era<0 or state.career.era>9:return false
	if not Career.valid_project(state):return false
	var slot:Variant=state.career.get("surface_slot",0)
	if not slot is int or slot<0 or slot>=Career.SURFACE.size():return false
	var delivered:Variant=state.career.get("contract",0)
	if not delivered is int or delivered<0:return false
	var p:Vector3=state.actor.p
	return absf(p.x)<8100. and absf(p.z)<8100. and absf(p.y)<12000.
