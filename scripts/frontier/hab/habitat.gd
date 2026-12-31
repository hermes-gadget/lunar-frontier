extends "res://scripts/frontier/hab/layout.gd"
## Independent pressure domains. Breaking a connection shuts its collars.
## Dormant rooms use the same mass and energy rules as occupied rooms.
const Enclosure := preload("res://scripts/frontier/hab/enclosure.gd")
const Layout := preload("res://scripts/frontier/hab/layout.gd")
const Egress := preload("res://scripts/frontier/hab/egress.gd")
const Approach := preload("res://scripts/frontier/hab/approach.gd")
const Fittings := preload("res://scripts/frontier/hab/fittings.gd")
const Lift := preload("res://scripts/frontier/hab/pressure_lift.gd")
const Recovery:=preload("res://scripts/frontier/hab/reclamation.gd")
const CELL_KWS := 3600.
const CHARGE_MAX := 3.*CELL_KWS
const LOCK_VOLUME := 18.
const AIR_PACK := {"air":100.,"cartridge":300.}
const START_AIR := 300.
const FLOW_PER_PLANT:=25.
const VOLUME := {"hearth":144.,"crew_wing":200.,"workshop":200.}
const TRANSIT := ["hearth","airlock"]
var hull := Enclosure.new()
var zones := {}
var state := {}
var links := {}
var owners := {}
var circuits := {}
var circuits_by_zone := {}
var fixtures := {}
var fittings := Fittings.new()
var water_supply := Callable()
var galley := preload("res://scripts/frontier/hab/galley.gd").new()
var vented := 0.
var crew_count := 0
var residents := []
var drawers := preload("res://scripts/frontier/hab/drawers.gd").new()
var _dirty := false
var _faces_dirty := false
var _removed_panels:=[]
var _removal_volumes:={}

func place(piece:Dictionary)->void:
	var record:=clean(piece)
	var id:int=piece.id
	record.id=id
	pieces[id]=record
	index_piece(record)
	galley.install(record)
	if record.kind=="bunk":drawers.holds[id]={}
	var role:=shape(record)
	if role in ["module","lock","lift"] or record.kind in ["air_plant","air_reservoir","gate"]:
		state[id]=_initial_state(record)
		if record.kind=="shaft":Lift.initialise(state[id])
	revision+=1
	_faces_dirty=_faces_dirty or catalog[record.kind].rated
	_dirty=_dirty or _faces_dirty or role in ["module","lock","furniture"]

func _initial_state(p:Dictionary)->Dictionary:
	var hearth:bool=p.kind=="hearth"
	return {"reserve":START_AIR if hearth else 0.,"charge":CHARGE_MAX if hearth else 0.,
		"power":hearth,"outer":0.,"inner":0.,"target":0,"held":0.,"chamber":0.,
		"manual":false,"egress":false,"lift":0.,"open":false,"commission":0.}

# A paid shell remains isolated from adjacent rooms until it passes its
# own pressure test. Existing commissioned modules have no seal_stage.
func seal_stage(id:int)->int:
	return state.get(id,{}).get("seal_stage",4)

func set_stage(id:int,phase:int)->void:
	if not state.has(id) or pieces[id].kind!="hearth":return
	var s:Dictionary=state[id]
	s.seal_stage=phase
	if phase==0:
		s.charge=0.
		s.reserve=0.
		s.power=false
		s.fit_left=0.
		s.test_hold=0.
	_dirty=true

func remove(id:int)->void:
	if not pieces.has(id):return
	var piece:Dictionary=pieces[id]
	galley.remove(id)
	drawers.holds.erase(id)
	if state.has(id):
		vented+=state[id].chamber+state[id].reserve
		state.erase(id)
	if zones.has(id):
		vented+=zones[id].air
		zones.erase(id)
	revision+=1
	erase_piece(piece)
	pieces.erase(id)
	_faces_dirty=_faces_dirty or catalog[piece.kind].rated
	_dirty=_dirty or _faces_dirty or shape(piece) in ["module","lock","furniture"]

# Match _rebuild_hulls cell for cell. A missing floor or roof can delete
# volume immediately. Air in cells that remain but open to vacuum leaks
# over time. Opening a partition between sealed bays costs no gas.
func _project_removal(panels:Array)->void:
	if panels==_removed_panels:return
	_removed_panels=panels
	_removal_volumes.clear()
	var layout:=Layout.new()
	layout.pieces=pieces.duplicate()
	for id in panels:layout.pieces.erase(id)
	var after:=Enclosure.new()
	after.rebuild(layout)
	for cell in hull.cells:
		var room:int=hull.cells[cell]
		var dest:int=after.cells.get(cell,0)
		if dest and (hull.leaks.has(room) or not after.leaks.has(dest)):continue
		var loss:Dictionary=_removal_volumes.get_or_add(room,{})
		var kind:="breach" if dest else "room"
		loss[kind]=loss.get(kind,0.)+4.

func pressure_piece(id:int)->bool:
	return state.has(id) or (pieces.has(id) and catalog[pieces[id].kind].rated)

func removal_air(ids:Array)->Dictionary:
	if not ids.any(pressure_piece):return {}
	_update()
	var loss:={"room":0.,"chamber":0.,"reserve":0.,"breach":0.}
	var panels:=[]
	for id in ids:
		# Hearth's separate receipt accounts for its recoverable cartridge.
		if not pieces.has(id) or pieces[id].kind=="hearth":continue
		if catalog[pieces[id].kind].rated:panels.append(id)
		if zones.has(id):loss.room+=zones[id].air
		if state.has(id):
			loss.reserve+=state[id].reserve
			loss.chamber+=state[id].chamber
	if panels and hull.cells:
		# Cache only geometry while aiming. Filling, recovery and leaks
		# can change the charge without a construction revision.
		_project_removal(panels)
		for room in _removal_volumes:
			var z:Dictionary=zones[room]
			for kind in _removal_volumes[room]:
				loss[kind]+=z.air*(_removal_volumes[room][kind]/z.volume)
	for kind in loss.keys():
		if loss[kind]<=Recovery.EPS:loss.erase(kind)
	return loss

func can_remove(id:int,occupants:Array=[])->String:
	return can_remove_group({id:true},occupants)

func can_remove_group(removed:Dictionary,occupants:Array=[])->String:
	if removed.is_empty():return ""
	_update()
	for id in removed:
		if not pieces.has(id):return "No structure here."
		if not drawers.holds.get(id,{}).is_empty():return "Empty the Berth drawer first"
		var p:Dictionary=pieces[id]
		var box:=bounds(p).grow(.4)
		for at:Vector3 in occupants:
			if box.has_point(at):return "Clear occupants from this structure first."
			if Approach.occupied(self,p,at):return "Step off the airlock ramp first."
	var issue:=Egress.removal(self,removed,occupants)
	if issue:return issue
	if unsupported_without(removed):return "Support the connected pieces before removing this one."
	return ""

func entry(id:int)->Vector3:
	var p:Dictionary=pieces[id]
	var point:Vector3=p.pos+turn(Vector3.FORWARD*(13.5 if p.kind=="hearth" else dims_local(p).z*.5+1.),p.yaw)
	point.y=floor_level(point)+.12
	return point

func dims_local(p:Dictionary)->Vector3:
	return catalog[p.kind].size

func inside(id:int)->Vector3:
	var p:Dictionary=pieces[id]
	return p.pos+turn(Vector3(0,.06,-2.13 if p.kind=="hearth" else 0.),p.yaw)

func lock_center(id:int)->Vector3:
	var p:Dictionary=pieces[id]
	return p.pos+turn(Vector3.FORWARD*6.8,p.yaw) if p.kind=="hearth" else p.pos

func _new_zone(volume:float)->Dictionary:
	return {"volume":volume,"air":0.,"temperature":21.,"oxygen":.209,"co2":.0004,"leak":null,"crew":0}

func _rebuild_hulls()->void:
	_removed_panels=[]
	_removal_volumes.clear()
	var old:=hull
	hull=Enclosure.new()
	hull.rebuild(self)
	var next:={}
	for id in hull.volumes:
		var z:=_new_zone(hull.volumes[id])
		z.leak=hull.leaks.get(id)
		next[id]=z
	# Distribute old atmosphere by occupied volume. No gas transfers through
	# a new partition unless its own cells were pressurised before the edit.
	for cell in old.cells:
		var src:Dictionary=zones[old.cells[cell]]
		var units:float=4.*src.air/src.volume
		if not hull.cells.has(cell):
			vented+=units
			continue
		var dst:Dictionary=next[hull.cells[cell]]
		if units>0:
			for field in ["temperature","oxygen","co2"]:
				dst[field]=lerpf(dst[field],src[field],units/(dst.air+units))
			dst.air+=units
	for id in old.volumes:zones.erase(id)
	zones.merge(next,true)

func _update()->void:
	if not _dirty:return
	_dirty=false
	if _faces_dirty:
		_rebuild_hulls()
		_faces_dirty=false
	links.clear()
	fixtures.clear()
	circuits.clear()
	circuits_by_zone.clear()
	owners=hull.owners.duplicate()
	var connectors:={}
	var doors:=[]
	for id in pieces:
		var p:Dictionary=pieces[id]
		var family:=shape(p)
		if family=="module":
			if not zones.has(id):
				var size:=dims_local(p)
				zones[id]=_new_zone(VOLUME.get(p.kind,size.x*size.z*size.y))
			owners[id]=id
		if family in ["module","lock"] or p.kind in Catalog.DOCKS:
			links[id]={}
			for s in sockets(p):
				var key:=Enclosure.key(s.pos)
				if not connectors.has(key):connectors[key]=[]
				for prior in connectors[key]:
					if prior.id!=id and prior.dir==-s.dir:
						links[prior.id][prior.slot]=id
						links[id][s.slot]=prior.id
				s.id=id
				connectors[key].append(s)
		if family=="furniture":doors.append(id)
	for id in doors:
		var zone:=zone_at(pieces[id].pos+Vector3.UP*.25)
		if zone:
			owners[id]=zone
			if not fixtures.has(zone):fixtures[zone]=[]
			fixtures[zone].append(id)
	for id in links:
		if pieces[id].kind=="airlock" and links[id].has(2):
			var owner:int=owners.get(links[id][2],0)
			if owner:owners[id]=owner
	for id in zones:
		if circuits_by_zone.has(id):continue
		var circuit:={"rooms":[],"sources":[],"volume":0.,"locks":[],"tanks":0,"trays":{},"active":false,"draw":0.}
		var queue:=[id]
		while not queue.is_empty():
			var here:int=queue.pop_back()
			if circuits_by_zone.has(here):continue
			circuit.rooms.append(here)
			circuit.volume+=zones[here].volume
			circuits_by_zone[here]=id
			if here>0:
				if pieces[here].kind=="hearth" and seal_stage(here)>=3:circuit.sources.append(here)
				for peer in links.get(here,{}).values():
					# A collar can already meet an unfinished Hearth.
					if seal_stage(peer)<4:
						circuit.pending_home=peer
						continue
					if seal_stage(here)<4:continue
					if zones.has(peer):queue.append(peer)
			if seal_stage(here)<4:continue
			for fixture in fixtures.get(here,[]):
				if pieces[fixture].kind=="air_plant":circuit.sources.append(fixture)
				if pieces[fixture].kind=="air_reservoir":circuit.tanks+=1
		circuit.rooms.sort()
		circuit.sources.sort()
		# Rebuilds and quickloads do not draw another tick of energy. Keep
		# the last physical state of each supply until the next grid step.
		circuit.active=not circuit.sources.is_empty() and circuit.sources.all(func(source):return state[source].power)
		circuits[id]=circuit
	for id in links:
		if pieces[id].kind=="airlock" and owners.get(id,0)<0:
			_circuit(id).locks.append(id)
	fittings.rebuild(self)

func _circuit(id:int)->Dictionary:
	var zone:int=owners.get(id,id)
	return circuits.get(circuits_by_zone.get(zone,0),{})

func _source(id:int)->int:
	var c:=_circuit(id)
	return c.sources[0] if c and not c.sources.is_empty() else 0

func _capacity(source:int)->float:
	var c:=_circuit(source)
	if c.is_empty():return 0.
	return maxf(START_AIR,ceilf(c.volume*1.25/100.)*100.+float(c.tanks)*1000.)

func supply(id:int,item:String,amount:int)->int:
	_update()
	var source:=_source(id)
	if source==0 or amount<=0:return 0
	var unit:Dictionary=state[source]
	if item=="cell":
		var accepted:=mini(amount,floori((CHARGE_MAX-unit.charge)/CELL_KWS))
		unit.charge+=CELL_KWS*accepted
		return accepted
	if AIR_PACK.has(item):
		if Recovery.selected(self,_circuit(id)):return 0
		var count:=clampi(floori((_capacity(source)-unit.reserve)/AIR_PACK[item]),0,amount)
		unit.reserve+=AIR_PACK[item]*count
		return count
	return 0

static func circulation(volume:float,rooms:=1)->float:
	return .5*rooms+.004*volume

static func pump_load(volume:float)->float:
	return .25+.003*volume

func _draw(c:Dictionary)->float:
	if Recovery.selected(self,c):
		return circulation(c.volume)+pump_load(c.volume) if zones[c.rooms[0]].air>.001 else .05*c.sources.size()
	var load:=circulation(c.volume,c.rooms.size())
	# Cultivation offsets the work of the scrubber. It never supplies fill
	# gas, runs a pump for free or changes the cost of an unoccupied room.
	var per_person:=Fittings.PERSON_KW-Fittings.TRAY_KW*fittings.trays(c)
	for zone in c.rooms:
		var z:Dictionary=zones[zone]
		if zone>0 and pieces[zone].kind=="shaft" and state[zone].lift!=Lift.target(state[zone]):load+=Lift.MOTOR_KW
		if z.air<z.volume-.01 and z.leak==null:load+=pump_load(z.volume)
		load+=per_person*z.crew
	return load

func demand()->Dictionary:
	_update()
	var result:={}
	# Reserve the electrical terminal even if the plant is built before its
	# roof. Closing the shell later must not require rebuilding the machine.
	for id in state:
		if pieces[id].kind=="air_plant":result[id]=.05
		if seal_stage(id)<3:
			# Test the external line at full pumping demand once a regulator
			# is fitted. A cell must not be spent to find a live supply.
			result[id]=_draw(_circuit(id)) if seal_stage(id)==2 else 0.
	for c in circuits.values():
		if c.sources.is_empty():continue
		var draw:float=_draw(c)/c.sources.size()
		for id in c.sources:result[id]=draw
	return result

func backup_requests()->Dictionary:
	var pending:={}
	for c in circuits.values():
		for id in c.sources:
			if state[id].charge<CHARGE_MAX:pending[id]=CHARGE_MAX-state[id].charge
	return pending

func store_surplus(kj:Dictionary)->void:
	for id in kj:
		if id in state:state[id].charge=minf(CHARGE_MAX,state[id].charge+maxf(0.,kj[id]))

func _take_gas(c:Dictionary,amount:float)->float:
	var remaining:=amount
	for source in c.sources:
		var used:=minf(state[source].reserve,remaining)
		state[source].reserve-=used
		remaining-=used
		if remaining<=0.:break
	return amount-remaining

func _lock_reserve(c:Dictionary)->float:
	# One complete ingress cycle per Hearth. Gas already in a chamber is
	# recovered into its circuit when the outer door is requested.
	var reserve:=0.
	for source in c.sources:
		if pieces[source].kind=="hearth":
			reserve+=maxf(0.,LOCK_VOLUME-state[source].chamber)
	for lock in c.locks:reserve+=maxf(0.,LOCK_VOLUME-state[lock].chamber)
	return reserve

func _recover(c:Dictionary,amount:float)->void:
	var left:=amount
	for source in c.get("sources",[]):
		var amount_stored:=minf(maxf(0.,_capacity(source)-state[source].reserve),left)
		state[source].reserve+=amount_stored
		left-=amount_stored
	vented+=left

func _safe(z:Dictionary)->bool:
	return z.air>=z.volume*.92 and z.co2<.01 and z.oxygen>.185 and z.temperature>5. and z.temperature<36.

func _step_air(c:Dictionary,dt:float,power:Dictionary)->void:
	var demand_kw:=_draw(c)
	c.draw=demand_kw
	var supplied:=0.
	for id in c.sources:
		var unit:Dictionary=state[id]
		var use:float=demand_kw*dt/c.sources.size()
		if power.get(id,false):
			supplied+=use
			unit.power=true
		else:
			var energy:=minf(unit.charge,use)
			supplied+=energy
			unit.charge-=energy
			unit.power=energy>=use
		unit.commission=minf(6.,unit.commission+dt)
	c.active=supplied+.000001>=demand_kw*dt and not c.sources.is_empty()
	# Finite throughput. Prioritise Hearth so joining empty accommodation
	# cannot dump a working home's atmosphere into an unfinished branch.
	var stored:float=-_lock_reserve(c)
	for source in c.sources:stored+=state[source].reserve
	var flow:float=minf(FLOW_PER_PLANT*c.sources.size()*dt,maxf(0.,stored))
	var evacuating:=Recovery.selected(self,c)
	# Finish an EVA maintenance crossing before a newly fed plant can
	# start filling the empty hall behind the open inner door.
	for lock in c.locks:
		if state[lock].inner>0. and state[lock].chamber<=.001:flow=0.
	var filtering:=.00004+.00002*fittings.trays(c)
	for id in c.rooms:
		var z:Dictionary=zones[id]
		if z.leak!=null:
			var lost:=minf(z.air,z.volume*dt*.08)
			z.air-=lost
			vented+=lost
			continue
		if evacuating:
			Recovery.step(self,c,z,dt)
			continue
		# Do not charge a newly commissioned tray for time spent filling
		# or conditioning this deck during a long simulation step.
		var planted:bool=c.active and c.trays.has(id) and seal_stage(id)==4 and _safe(z)
		if c.active:
			var filled:=_take_gas(c,minf(z.volume-z.air,flow))
			flow-=filled
			z.air+=filled
			z.co2=move_toward(z.co2,.0004,dt*filtering)
			z.oxygen=move_toward(z.oxygen,.209,dt*filtering)
			z.temperature=move_toward(z.temperature,21.,dt*.16)
		else:
			z.temperature=move_toward(z.temperature,-50.,dt*.004)
		var respiration:float=dt*float(z.crew)*.0015/maxf(z.volume,1.)
		z.co2+=respiration
		z.oxygen=maxf(0.,z.oxygen-respiration)
		if planted and _safe(z):galley.grow(fittings.installed[id].greenhouse,dt,water_supply,c.sources)

func _local(p:Dictionary,feet:Vector3)->Vector3:
	return turn(feet-p.pos,-p.yaw)

func zone_at(feet:Vector3)->int:
	_update()
	for p in near(feet,9.):
		if shape(p)!="module":continue
		var local:=_local(p,feet)
		var size:=dims_local(p)
		if p.kind=="hearth":size=Vector3(6,3,10)
		if local.y>=-.12 and local.y<size.y-.05 and absf(local.x)<=size.x*.5 and absf(local.z)<=size.z*.5:
			return p.id
	return hull.locate(feet+Vector3.UP*.1)

func chamber_at(feet:Vector3)->int:
	for p in near(feet,10.):
		if p.kind not in TRANSIT:continue
		var q:=_local(p,feet)
		if q.y<-.15 or q.y>3.2 or absf(q.x)>1.8:continue
		if p.kind=="hearth" and q.z>=-8.6 and q.z< -5.:return p.id
		if p.kind=="airlock" and absf(q.z)<2.:return p.id
	return 0

func breathable(feet:Vector3)->bool:
	_update()
	var chamber:=chamber_at(feet)
	if chamber:
		var lock:Dictionary=state[chamber]
		return lock.chamber>=LOCK_VOLUME*.92 and lock.target>=0
	var id:=zone_at(feet)
	return id!=0 and seal_stage(id)==4 and _safe(zones[id])

# The lock may hold breathable air, but the suit rack is past its inner hatch.
# Keep gas pressure and eligibility to change out of the suit separate.
func can_stow(feet:Vector3)->bool:
	return chamber_at(feet)==0 and breathable(feet)

# Pressure connectivity and a physically clear floor are distinct. Routes
# can call an absent carriage, but neither door opens above an empty well.
func passage(id:int,slot:int)->bool:
	_update()
	if not links.has(id) or not links[id].has(slot):return false
	var peer:int=links[id][slot]
	if seal_stage(id)<4 or seal_stage(peer)<4:return false
	if pieces[peer].kind=="airlock":return state[peer].inner>.95
	var room:int=owners.get(id,0)
	var linked:int=owners.get(peer,0)
	return room!=0 and linked!=0 and _safe(zones[room]) and _safe(zones[linked])

func lift_online(id:int)->bool:
	_update()
	return zones.has(id) and _circuit(id).get("active",false) and _safe(zones[id])

func lift_landing(id:int,upper:bool)->bool:
	for face in [0,2]:
		var slot:int=face+(4 if upper else 0)
		if passage(id,slot) and zones.has(links[id][slot]):return true
	return false

func accessible(id:int,slot:int)->bool:
	if not passage(id,slot):return false
	var peer:int=links[id][slot]
	if pieces[id].kind=="shaft" and not Lift.docked(state[id],slot>=4):return false
	if pieces[peer].kind=="shaft":
		var height:float=pieces[id].pos.y+(Lift.HEIGHT if slot>=4 else 0.)
		if not Lift.docked(state[peer],height-pieces[peer].pos.y>2.):return false
	return true

func _vacuum_crossing(id:int)->bool:
	# Newly sealed factory. Both spaces must be empty and isolated from
	# incoming gas. A partly filled or unsafe pressure room stays locked.
	var owner:int=owners.get(id,0)
	if owner>=0 or zones[owner].air>.001 or state[id].chamber>.001:return false
	if Recovery.selected(self,_circuit(id)):return true
	for source in _circuit(id).sources:
		if state[source].reserve>.001:return false
	return true

func _step_lock(id:int,dt:float,occupants:Array)->void:
	var p:Dictionary=pieces[id]
	var lock:Dictionary=state[id]
	var chamber:float=-6.8 if p.kind=="hearth" else 0.
	var length:float=1.65 if p.kind=="hearth" else 1.85
	var occupied:=false
	var at_inner:=false
	var at_outer:=false
	for feet:Vector3 in occupants:
		var q:=_local(p,feet)
		if absf(q.x)>1.4 or q.y<-.2 or q.y>2.8:continue
		var dz:=q.z-chamber
		if absf(dz)<length-.55:occupied=true
		if absf(dz-length)<.67:at_inner=true
		if absf(dz+length)<.67:at_outer=true
	lock.held=maxf(0.,lock.held-dt)
	if lock.held<=0. and not occupied:lock.target=0
	var speed:=dt*(.5 if lock.manual else 1.7)
	var circuit:=_circuit(id)
	var safe:=owners.has(id) and _safe(zones[owners[id]])
	var dry:bool=lock.target==1 and _vacuum_crossing(id)
	if lock.target==1 and (not owners.has(id) or (not safe and not lock.egress and not dry)):lock.target=0
	if lock.target!=1 and not at_inner:lock.inner=move_toward(lock.inner,0.,speed)
	if lock.target!=-1 and not at_outer:lock.outer=move_toward(lock.outer,0.,speed)
	if lock.target==-1 and lock.inner==0.:
		var recovered:=minf(lock.chamber,speed*9.)
		_recover(circuit,recovered)
		lock.chamber-=recovered
		if lock.chamber<=.001:lock.outer=move_toward(lock.outer,1.,speed)
	if lock.target==1 and lock.outer==0.:
		var gas:=0. if dry else _take_gas(circuit,minf(LOCK_VOLUME-lock.chamber,speed*9.))
		lock.chamber+=gas
		if gas<=0. and lock.egress and owners.has(id):
			# A resident can always get out. Equalise a depleted installation
			# with the room's own air, then return it when venting the lock.
			var room:Dictionary=zones[owners[id]]
			var borrowed:=minf(minf(LOCK_VOLUME-lock.chamber,speed*9.),room.air)
			room.air-=borrowed
			lock.chamber+=borrowed
		if dry or lock.chamber>=LOCK_VOLUME-.001 or (lock.egress and zones[owners[id]].air<=.001):
			lock.inner=move_toward(lock.inner,1.,speed)

func tick(dt:float,power:Dictionary={},occupants:Array=[])->void:
	_update()
	if dt<=0:return
	for z in zones.values():z.crew=0
	for feet:Vector3 in occupants:
		var id:=zone_at(feet)
		if id:zones[id].crew+=1
		elif not hull.cells.is_empty():
			var lock:=chamber_at(feet)
			var owner:int=owners.get(lock,0)
			if owner<0 and Recovery.selected(self,_circuit(lock)):zones[owner].crew+=1
	for c in circuits.values():_step_air(c,dt,power)
	galley.clear_table(dt)
	for id in state:
		var unit:Dictionary=state[id]
		match pieces[id].kind:
			"hearth","airlock":_step_lock(id,dt,occupants)
			"gate":unit.outer=move_toward(unit.outer,1. if unit.open else 0.,dt*.5)
			"shaft":Lift.step(self,id,dt,occupants)
			"lift":unit.lift=move_toward(unit.lift,4. if unit.open else 0.,dt*1.4)

func _lock_direction(id:int,feet:Vector3)->int:
	var p:Dictionary=pieces[id]
	var local:=_local(p,feet)
	var dz:=local.z+(6.8 if p.kind=="hearth" else 0.)
	if dz< -1.85:return -1
	if dz>1.85:return 1
	var lock:Dictionary=state[id]
	if lock.outer>.1 or lock.target==-1:return 1
	if lock.inner>.1 or lock.target==1:return -1
	return -1 if lock.chamber>LOCK_VOLUME*.5 else 1

func _lock_request(id:int,feet:Vector3)->Dictionary:
	if seal_stage(id)<4:return {"message":"Commission the air system at the ramp","target":0}
	var lock:Dictionary=state[id]
	var p:Dictionary=pieces[id]
	var dz:=_local(p,feet).z+(6.8 if p.kind=="hearth" else 0.)
	var direction:=_lock_direction(id,feet)
	var egress:=dz>1.85 and owners.has(id)
	var circuit:=_circuit(id)
	var manual:bool=not circuit.get("active",false)
	var reason:=""
	if direction>0:
		if _vacuum_crossing(id):
			return {"message":"Hand crank · EVA into vacuum" if not egress else "Hand crank · Open inner hatch","target":1,"manual":true,"egress":egress}
		var available:float=lock.chamber
		for source in circuit.get("sources",[]):available+=state[source].reserve
		if not owners.has(id):reason="Connect the rear collar to a safe room"
		elif Recovery.selected(self,circuit):reason="Recovering air · wait for vacuum"
		elif not _safe(zones[owners[id]]):reason="Inner hatch sealed · check air and power"
		elif available<LOCK_VOLUME-.001:reason="Add breathing air to cycle the lock"
		if not reason.is_empty():
			if egress:manual=true
			elif absf(dz)<=1.85:
				return {"message":"Exit to vacuum · "+reason,"target":-1,"egress":false,"manual":manual}
			else:return {"message":reason,"target":0}
	var text:="Pressurise and enter" if direction>0 else "Recover air and exit"
	if dz< -1.85:text="Open outer hatch"
	elif dz>1.85:text="Open inner hatch"
	if manual:text="Hand crank · "+text
	return {"message":text,"target":direction,"egress":egress,"manual":manual}

# Guide a crossing from the side that began this cycle. The destination
# sits just past the open door. A farther point can lead a sideways pilot
# into the jamb, particularly at the narrow exit onto the ramp.
func _crossing(id:int,inner:bool)->Dictionary:
	var p:Dictionary=pieces[id]
	var centre:=lock_center(id)
	var entering:bool=state[id].get("entered_from_inside",false)==inner
	if entering:return {"point":centre,"label":"Walk into the airlock"}
	var reach:=2.7 if p.kind=="hearth" else 2.9
	var point:Vector3=centre+turn(Vector3.BACK*reach*(1. if inner else -1.),p.yaw)
	var label:="Walk onto the ramp" if p.kind=="hearth" else "Walk outside"
	if inner:
		label="Walk into the cabin"
		if owners.get(id,0)<0:label="Stay suited · hall in vacuum" if _vacuum_crossing(id) else "Walk into the hall"
	return {"point":point,"label":label}

# A lock keeps its target while the open door is held for an occupant.
# Only an unfinished cycle should mask the next available command.
func lock_control(id:int,feet:Vector3)->Dictionary:
	_update()
	var p:Dictionary=pieces[id]
	var s:Dictionary=state[id]
	var local:=_local(p,feet)
	var dz:float=local.z+(6.8 if p.kind=="hearth" else 0.)
	# Guide an approach from outside the rail before offering to open the
	# hatch. Waiting for the door to open leaves the visitor behind a rail.
	if p.kind=="hearth" and dz< -1.65 and absf(local.x)>1.05:
		return {"message":"Use the foot of the ramp","enabled":false,"ramp":true}
	var threshold:=1.65 if p.kind=="hearth" else 1.85
	var note:=""
	if s.target==1 and s.inner<.999:
		if s.outer>.001:note="Closing outer hatch"
		elif s.chamber<LOCK_VOLUME-.001 and not _vacuum_crossing(id):note="Pressurising"
		else:note="Opening inner hatch"
	elif s.target==-1 and s.outer<.999:
		if s.inner>.001:note="Closing inner hatch"
		elif s.chamber>.001:note="Recovering air"
		else:note="Opening outer hatch"
	if absf(absf(dz)-threshold)<.665:
		if (dz<0 and s.target==1 and s.outer>.001) or (dz>0 and s.target==-1 and s.inner>.001):
			note="Step clear of the hatch"
		elif note.is_empty() and (s.outer if dz<0 else s.inner)>=.999:
			return {"message":"Step through the hatch","enabled":false,"crossing":_crossing(id,dz>0.)}
	elif dz< -1.85 and s.outer>=.999 and p.kind=="hearth":
		if s.get("entered_from_inside",false):return {"message":"Outer hatch open","enabled":false}
		return {"message":"Walk into the lock","enabled":false,"approach":true}
	elif (dz< -1.85 and s.outer>=.999) or (dz>1.85 and s.inner>=.999):
		note="Walk into the lock"
	if not note.is_empty():return {"message":note,"enabled":false}
	var request:=_lock_request(id,feet)
	var exit_hint:=""
	if absf(dz)<threshold-.55:
		if s.inner>=.999 and not s.get("entered_from_inside",false):
			exit_hint="Inner hatch open · walk into the cabin"
			if owners.get(id,0)<0:
				exit_hint="Stay suited · hall in vacuum" if _vacuum_crossing(id) else "Inner hatch open · walk into the hall"
		elif s.outer>=.999 and s.get("entered_from_inside",false):exit_hint="Outer hatch open · walk outside"
	var control:={"message":request.message,"enabled":request.target!=0,"exit_hint":exit_hint}
	if exit_hint!="":control.crossing=_crossing(id,s.inner>=.999)
	return control

func hint(id:int,feet:Vector3)->String:
	_update()
	if not pieces.has(id):return ""
	var p:Dictionary=pieces[id]
	if p.kind in TRANSIT:
		return _lock_request(id,feet).message
	if p.kind=="gate":return "Lower shutter" if state[id].open else "Raise shutter"
	if p.kind=="shaft":return Lift.control(self,id,feet)
	if p.kind=="lift":return "Lower carriage" if state[id].open else "Raise carriage"
	return inspect(id).get("status","")

func interact(id:int,feet:Vector3)->String:
	var message:=hint(id,feet)
	if not pieces.has(id):return message
	var p:Dictionary=pieces[id]
	if p.kind in TRANSIT:
		var request:=_lock_request(id,feet)
		if request.target==0:return message
		var lock:Dictionary=state[id]
		lock.target=request.target
		lock.manual=request.manual
		lock.egress=request.egress
		if chamber_at(feet)!=id:lock.entered_from_inside=request.egress
		lock.held=18. if lock.manual else 12.
	if p.kind=="shaft":return Lift.control(self,id,feet,true)
	if p.kind in ["gate","lift"]:
		state[id].open=not state[id].open
	return message

func working(room:int)->bool:
	_update()
	return zones.has(room) and seal_stage(room)==4 and zones[room].leak==null and _safe(zones[room]) and _circuit(room).active

func room_functions(id:int)->Array:
	_update()
	var room:int=owners.get(id,id)
	return fittings.installed[room].keys() if working(room) else []

func stations_at(feet:Vector3,kind:String)->Array:
	var room:=zone_at(feet)
	if not working(room):return []
	return fittings.stations(room,kind,feet)

func fabrication_rate(feet:Vector3)->float:
	# The starter cabin still supports every workbench research project.
	# A full-size bench, free-standing or in W03, adds the second tool head.
	for id:int in stations_at(feet,"workbench"):
		if pieces[id].kind!="hearth":return Fittings.BENCH_RATE
	return 1.

func recovery_rate(feet:Vector3)->float:
	return Fittings.CLINIC_RATE if not stations_at(feet,"clinic").is_empty() else 1.

func local_crew(id:int)->int:
	# The roster owns the actual rooms on every load. In the absence of
	# a roster keep the count supplied by standalone habitat previews.
	if residents.is_empty():return crew_count
	var circuit:int=circuits_by_zone.get(owners.get(id,id),0)
	var count:=0
	for room:int in residents:
		if circuit and circuits_by_zone.get(room,0)==circuit:count+=1
	return count

func inspect(id:int)->Dictionary:
	_update()
	if not pieces.has(id):return {}
	var p:Dictionary=pieces[id]
	var title:String=catalog[p.kind].name
	var owner:int=owners.get(id,0)
	var result:={"name":title,"status":"Vacuum · EVA","safe":false,"commissioned":false,"volume":0.,"circuit_volume":0.,"air":0.,"reserve":0.,"capacity":0.,"kw":0.,"powered":false,"pressure":0.,"temperature":0.,"oxygen":0.,"co2":0.,"deficit":0.,"fill_gap":0.,"lock_air":0.,"cartridges":0,"with_reserve":0,"leak":null,"rooms":[],"charge":0.,"fill_time":0.}
	if not owner:
		if catalog[p.kind].rated or p.kind=="air_plant":result.status="Shell incomplete · fit a rated floor, roof and walls"
		return result
	var c:=_circuit(id)
	var z:Dictionary=zones[owner]
	result.volume=z.volume
	result.circuit_volume=c.volume
	result.air=z.air
	result.leak=z.leak
	result.powered=c.active
	result.kw=_draw(c)
	result.pressure=z.air/z.volume
	result.temperature=z.temperature
	result.oxygen=z.oxygen
	result.co2=z.co2
	result.safe=seal_stage(owner)==4 and _safe(z)
	result.commissioned=result.safe and result.powered and z.leak==null
	result.rooms=room_functions(id)
	for source in c.sources:
		result.reserve+=state[source].reserve
		result.capacity+=_capacity(source)
		result.charge+=state[source].charge/3600.
	for zone in c.rooms:result.deficit+=zones[zone].volume-zones[zone].air
	result.fill_time=result.deficit/(FLOW_PER_PLANT*maxi(1,c.sources.size()))
	result.lock_air=_lock_reserve(c)
	result.fill_gap=maxf(0.,result.deficit+result.lock_air-result.reserve)
	result.deficit=maxf(0.,result.deficit+maxf(result.lock_air,c.volume*.25)-result.reserve)
	result.cartridges=ceili(maxf(0.,result.fill_gap-.001)/AIR_PACK.cartridge)
	result.with_reserve=ceili(maxf(0.,result.deficit-.001)/AIR_PACK.cartridge)
	if seal_stage(owner)<4:result.status="Pressure test pending   ·   Use the ramp console"
	elif z.leak!=null:result.status="Leak · seal the opening at %s"%str(z.leak)
	elif c.sources.is_empty():
		result.status="Sealed hall · Air plant needed" if owner<0 else "No supply · Join pressure collars"
		if c.has("pending_home"):
			result.pending_home=c.pending_home
			result.status="Finish Hearth’s pressure test"
	elif Recovery.selected(self,c):result.status=Recovery.report(self,id).status
	elif not result.powered:result.status="Emergency reserve · restore power"
	elif result.safe:result.status="Breathable · %.0f m³ · %.2f kW"%[z.volume,result.kw]
	elif result.pressure>=.92:
		if z.co2>=.01:result.status="Filtering carbon dioxide · %.0f ppm"%(z.co2*1000000.)
		elif z.oxygen<=.185:result.status="Restoring oxygen · %.1f%%"%(z.oxygen*100.)
		else:result.status="Conditioning room · %.1f °C"%z.temperature
	elif result.reserve<=result.lock_air+.001:result.status="Add breathing air · %.0f units short"%result.fill_gap
	else:result.status="Filling · %.0f%% · %.1f s"%[result.pressure*100.,result.fill_time]
	return result

# Look-at text can show local contents, but a pressure or power warning
# must always replace a routine readout, including the unpowered drawer.
func site_hint(id:int,service:Dictionary={})->String:
	var info:=inspect(id)
	if not info.get("commissioned",false):return info.get("status","")
	if id in fittings.blocked:return fittings.blocked[id]
	# Pressure, the electrolyser and the suit dock share this feed. Use
	# its paid draw only for a healthy Hearth, preserving all warnings.
	if pieces[id].kind=="hearth" and info.status.begins_with("Breathable") and service.get("kw",0.)>0.:
		var suffix:="Refill paused" if service.get("dock_paused",false) else "%.0f m³"%info.volume
		return "Breathable · %s · %.2f kW"%[suffix,service.kw]
	if id in drawers.holds:
		var used:int=drawers.CAPACITY-drawers.space(id)
		return "Breathable · Drawer %d / %d"%[used,drawers.CAPACITY]
	if pieces[id].kind=="greenhouse":
		var bed:Dictionary=galley.beds[id]
		var ready:="ripe" if galley.ripe(id) else "%d s to harvest"%ceili(galley.GROW-bed.growth)
		if galley.dry.has(id):ready="Connect water to Hearth"
		return "Breathable · %s · %s"%[galley.PLANTS[bed.crop],ready]
	if id in galley.servings:
		return "Breathable · "+galley.DISHES[galley.servings[id].crop]
	return info.status

func save()->Dictionary:
	_update()
	return {"pieces":pieces.duplicate(true),"state":state.duplicate(true),"zones":zones.duplicate(true),
		"vented":vented,"crew":crew_count,"galley":galley.snapshot(),"drawers":drawers.snapshot()}

func restore(data:Dictionary)->void:
	pieces.clear()
	residents.clear()
	galley.beds.clear()
	drawers.holds.clear()
	sectors.clear()
	state.clear()
	zones.clear()
	hull=Enclosure.new()
	_dirty=true
	_faces_dirty=true
	for p in data.get("pieces",{}).values():place(p)
	_update()
	for id in state:
		if data.get("state",{}).has(id):
			state[id].merge(data.state[id],true)
	_dirty=true
	_update()
	for id in zones:
		if data.get("zones",{}).has(id):
			var previous:Dictionary=data.zones[id]
			for key in ["air","temperature","oxygen","co2"]:
				zones[id][key]=previous[key]
	vented=data.get("vented",0.)
	crew_count=data.get("crew",0)
	galley.restore(self,data.get("galley",{}))
	drawers.restore(data.get("drawers",{}))
	revision+=1
