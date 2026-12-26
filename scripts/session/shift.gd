class_name ShiftClock
extends RefCounted
## An interruptible wait runs the colony clock in fixed steps. Rover motion,
## camera input and UI still use the ordinary physics tick.
const Yard:=preload("res://scripts/sim/yard.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")
const SPEED:=24.
var game: Node
var yard: Yard
var remaining:=0.
var period:=0.
var reason:=""
var until_item:=""
var until_total:=0
var until_job:=0
var until_truck:=0
var until_sun:=0
var sun_eta:=0.
var until_pass:=0
var _steady:=0.
var _unserved:Dictionary={}
var _restored:Dictionary={}
var _phase:=1
var _idle:=0.


func setup(world: Node) -> void:
	game=world
	yard=world.yard
	yard.power_gap.connect(_power_gap)
	yard.produced.connect(_produced)
	yard.work_ready.connect(_ready)
	yard.inspection.connect(_inspection)


func _inspection(notice:Dictionary) -> void:
	if notice.status in ["cleared","test"]:
		var rule:Dictionary=Yard.Condition.CASES[notice.kind]
		game.channel.pending.erase(rule.voice)
		if notice.status=="test":return
	var urgent:bool=notice.status in ["warning","hold"]
	var header:String=notice.title
	if notice.voice!="" and game.can_reach(notice.id):
		var crew_id:=1 if notice.voice.begins_with("sam_") else 0
		if game.crew.team.size()>crew_id:
			var member=game.crew.team[crew_id]
			if not member.entering and game.can_reach(member.hub):
				game.channel.offer(notice.voice)
	if urgent and remaining>0.:
		stop(header+". Open the field desk for service.")
		return
	elif game.panel:
		if urgent:game.panel.tip(header+". Check the field desk.",5.)
	elif urgent or game.can_reach(notice.id):
		game.report(header,notice.detail)
	if urgent:game.audio.one("select","Interface")


func _ready(id:int,product:String) -> void:
	var note:="Depot %02d has finished %s."%[id,product]
	if remaining>0. and until_job in [0,id]:
		stop(note)
		return
	if game.panel:game.panel.tip(note,4.5)
	else:game.report("Workshop ready",note)
	game.audio.one("submit","Interface")


func _monitored(bus:int) -> bool:
	# A job can span several electrical islands. Both ends of a road
	# matter even if the truck is in transit between them.
	if until_job:
		var task:Dictionary=yard.jobs.get(until_job,{})
		for id:int in task.get("nodes",[]):
			if yard.grid.parent.get(id,-1)==bus:return true
		return false
	if until_truck:
		var freight:Dictionary=yard.fleet.lines.get(until_truck,{})
		if freight.is_empty():return false
		return yard.grid.parent.get(freight.a,-1)==bus or yard.grid.parent.get(freight.b,-1)==bus
	return true


func _power_gap(bus: int) -> void:
	if remaining<=0. or until_sun or until_pass:return
	if not _monitored(bus):return
	var grid:Dictionary=yard.grid.nets.get(bus,{})
	for id:int in grid.get("shed",[]):
		stop("Grid %02d lost %s %02d. Check power."%[bus,Catalog.noun(yard.units[id].kind),id])
		return
	stop("Grid %02d cannot serve all loads."%bus)


func _produced(_id: int, output: Dictionary) -> void:
	if remaining<=0.: return
	if until_item!="" and output.has(until_item) and yard.printed.get(until_item,0)>=until_total:
		stop("Production target reached. Collect "+Catalog.noun(until_item).to_lower()+".")
	elif not game.creative and yard.phase==1 and output.has("frame") and yard.printed.get("frame",0)==12:
		stop("Twelve frames pressed. Deliver the order at Hearth.")


func stop(report: String="") -> void:
	if remaining<=0.: return
	remaining=0.
	reason=report
	until_item=""
	until_job=0
	until_truck=0
	until_sun=0
	sun_eta=0.
	until_pass=0
	_steady=0.
	_idle=0.
	if report!="":
		game.audio.one("select","Interface")
		if game.panel: game.panel.tip(report,4.5)
		else: game.report("Shift clock",report)


func unsafe() -> String:
	if not game.arrival.deployed(): return "Unpack the field kit before advancing time."
	if game.pilot.driving:
		if game.pilot.rover.speed_mps>.36: return "Stop Kestrel before advancing time."
		if game.pilot.charge<2.: return "Kestrel traction reserve is low."
	elif minf(game.oxygen,game.energy)<.23 and not game._onboard and game.camp.pressure<.82:
		return "Low suit reserve. Return to a cabin or the rover."
	if game.camp.zone=="airlock": return "Finish the pressure cycle first."
	return ""


func start(seconds: float, item:="", amount:=0) -> bool:
	if remaining>0.:
		stop("Returned to normal speed.")
		return false
	reason=unsafe()
	if not reason.is_empty():
		game.panel.say(reason)
		return false
	_phase=yard.phase
	_unserved=_essential_out()
	_restored.clear()
	game.panel.message=""
	period=clampf(seconds,1.,900.)
	remaining=period
	until_item=item
	until_total=amount
	game.audio.one("submit","Interface")
	return true


# An intentional wait through a supply gap leaves ordinary lines shed.
# Check every step so a worsening outage on the same bus still stops us.
func _essential_out() -> Dictionary:
	var out:={}
	for b:Dictionary in yard.grid.nets.values():
		for id:int in b.shed:
			if yard.units[id].priority<=1:out[id]=b.id
	return out


func _critical() -> String:
	# The engineer can resume after acknowledging a shortfall. A restored
	# load is protected again after six seconds of steady output.
	var down:=_essential_out()
	for id:int in down:
		if not _unserved.has(id):
			return "Grid %02d lost %s %02d. Check essential loads."%[down[id],Catalog.noun(yard.units[id].kind),id]
	for id:int in _unserved.keys():
		if down.has(id):
			_restored.erase(id)
		elif not _restored.has(id):
			_restored[id]=yard.time
		elif yard.time-_restored[id]>=6.:
			_unserved.erase(id)
			_restored.erase(id)
	return ""


func sunrise_site() -> int:
	var nearest:=yard.closest("solar",game.actor.position,INF,true)
	var range_m:float=game.actor.position.distance_to(yard.units[nearest].position) if nearest else INF
	var engine:=yard.closest("iris",game.actor.position,range_m,true)
	if engine:nearest=engine
	if not nearest:return 0
	var bus:=yard.grid.bus_for(nearest)
	if light_available(bus)>=solar_target(bus):return 0
	return nearest


# Sunlight can go into an Iris core instead of appearing on the bus.
# Measure the available sunlight before diversion. Heat leaving the
# core during darkness must never be mistaken for sunrise.
func light_available(bus:Dictionary) -> float:
	var power:float=bus.solar
	for dish:Dictionary in bus.dishes:
		if dish.powered:power+=minf(dish.sun_kw,Yard.Power.Iris.RATING)*(1.-bus.loss)
	return power


func solar_target(bus:Dictionary) -> float:
	var n:=0
	for u:Dictionary in bus.arrays:
		if u.powered:n+=1
	var light:=n*1.1
	for dish:Dictionary in bus.dishes:
		if dish.powered:light+=3.4
	return minf(4.6,light)


func wait_for_sun() -> void:
	var id:=sunrise_site()
	if not id or not start(900.):return
	until_sun=id
	# Report an approximate first opening, then use real dispatch for the
	# stop. A strip of light between two ridges may vanish in seconds.
	var bus:=yard.grid.bus_for(id)
	var goal:=solar_target(bus)
	for i in range(1,16):
		var at:=yard.time+60.*i
		var output:=0.
		for panel:Dictionary in bus.arrays:
			if not panel.powered:continue
			output+=yard.grid.panel_at(panel.position,panel.yaw,at,panel.id).kw*panel.get("multiplier",1.)
		for dish:Dictionary in bus.dishes:
			if dish.powered:output+=minf(yard.grid.dish_at(dish.position,at,dish.id).kw,Yard.Power.Iris.RATING)
		if output*(1.-bus.loss)>=goal:
			sun_eta=at
			break


func light_status(bus:Dictionary) -> String:
	for panel:Dictionary in bus.arrays:
		if not panel.powered:continue
		if panel.light_note:return panel.light_note
	for dish:Dictionary in bus.dishes:
		if dish.powered and dish.light_note:return dish.light_note
	return "Weak light" if light_available(bus)<solar_target(bus) else "In sunlight"


func wait_for_pass(id:int) -> void:
	if not yard.units.has(id) or yard.units[id].kind!="receiver":return
	if start(780.):until_pass=id


func _generation(dt:float) -> void:
	if until_sun:
		var b:=yard.grid.bus_for(until_sun)
		if b.is_empty() or not yard.units[until_sun].powered:
			stop("Solar collector unavailable. Check isolation.")
			return
		_steady=_steady+dt if light_available(b)>=solar_target(b) else 0.
		if _steady>=24.:stop("Grid %02d is back in sunlight. Review the power forecast."%b.id)
	elif until_pass:
		var u:Dictionary=yard.units.get(until_pass,{})
		if u.is_empty() or not u.enabled:stop("Meridian receiver isolated.")
		elif u.link==Yard.Power.Meridian.LINK:stop("Meridian link acquired. Receiving %.1f kW."%u.flow)


func scale(dt: float) -> float:
	if remaining<=0.: return dt
	var trouble:=unsafe()
	# Watch essentials on every circuit even when a different, ordinary
	# load on the same circuit was already unpowered at the start.
	if trouble.is_empty():trouble=_critical()
	if game.panel==null: stop()
	elif not trouble.is_empty(): stop(trouble)
	elif yard.phase!=_phase: stop("Order complete.")
	elif until_sun or until_pass:_generation(minf(remaining,minf(.5,dt*SPEED)))
	elif until_truck:
		var freight:Dictionary=yard.fleet.lines.get(until_truck,{})
		if freight.is_empty() or not freight.enabled:stop("Resume the route before waiting.")
		elif not freight.road.ok or freight.warned:stop(freight.status)
	elif until_job:
		var run:Dictionary=yard.jobs.get(until_job,{})
		if run.is_empty() or run.completed:stop("Workshop stopped.")
		elif not run.get("stall","").is_empty():
			_idle+=dt
			if _idle>(1.5 if run.stall=="idle" else .36):stop("Workshop waiting. "+run.status+".")
		else:_idle=0.
	if remaining<=0.: return dt
	var passed:=minf(remaining,maxf(dt,minf(.5,dt*SPEED)))
	if game.pilot.driving:
		game.pilot.charge=maxf(0.,game.pilot.charge-maxf(0.,passed-dt)*.84/3600.)
	remaining=maxf(.000001,remaining-passed)
	if remaining<=.00001:
		if until_sun:stop("Sunlight still too weak. Check array alignment and the forecast.")
		elif until_pass:stop("No link this pass. Check the view from the receiver.")
		else:stop("Shift advanced.")
	return passed
