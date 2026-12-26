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
var _phase:=1
var _idle:=0.


func setup(world: Node) -> void:
	game=world
	yard=world.yard
	yard.power_gap.connect(_power_gap)
	yard.produced.connect(_produced)
	yard.work_ready.connect(_ready)


func _ready(id:int,product:String) -> void:
	var note:="Depot %02d has finished %s."%[id,product]
	if remaining>0. and until_job in [0,id]:
		stop(note)
		return
	if game.panel:game.panel.tip(note,4.5)
	else:game.report("Workshop ready",note)
	game.audio.one("submit","Interface")


func _power_gap(bus: int) -> void:
	if remaining>0.: stop("Grid %02d cannot serve all loads."%bus)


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
	game.panel.message=""
	period=clampf(seconds,1.,900.)
	remaining=period
	until_item=item
	until_total=amount
	game.audio.one("submit","Interface")
	return true


func scale(dt: float) -> float:
	if remaining<=0.: return dt
	var trouble:=unsafe()
	if game.panel==null: stop()
	elif not trouble.is_empty(): stop(trouble)
	elif yard.phase!=_phase: stop("Order complete.")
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
	if remaining<=.00001: stop("Shift advanced.")
	return passed
