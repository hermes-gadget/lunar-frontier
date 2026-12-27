extends "res://tests/frontier/refit_station.gd"
## Controlled, paid shell and starting pack. Place the lock by hand, enter
## the live room, try an unsafe undo, then recover the air and open the wall.
const Approach:=preload("res://scripts/frontier/hab/approach.gd")
var door:int
var panel:int
var centre:Vector3

func _factory()->bool:
	origin=surface(Vector3(44.,0.,-30.))+Vector3.UP*1.25
	origin.y=snappedf(origin.y,.25)
	centre=origin+Vector3(-2,0,4)
	w.actor.position=surface(centre+Vector3.BACK*8.5)+Vector3.UP*.08
	var shell_parts:=[]
	for s:float in [-1.,1.]:
		var x:=Vector3.RIGHT*2.*s
		shell_parts.append_array([piece("pressure_quarter_floor",x),piece("pressure_quarter_roof",x+Vector3.UP*4),
			piece("half_bulkhead",x+Vector3.BACK*2),piece("pressure_half_wall",x+Vector3.FORWARD*2),
			piece("pressure_half_wall",x*2,1)])
	deck_id=install(shell_parts)
	if not deck_id:return false
	entrance=deck_id+2
	plant_id=install([piece("air_plant",Vector3(-2,0,-1))])
	if not plant_id:return false
	await wait(215)
	var bill:Dictionary=w.works.cards.airlock.cost.duplicate()
	w.pilot.cargo=bill.duplicate()
	if not await place("airlock",w.works.sites[entrance].pos+Vector3.UP*.85,2,"10-first-lock"):return false
	door=last_id
	if not verify(w.works.sites[door].pos.is_equal_approx(centre) and w.works.bills[door]==bill and not w.pilot.cargo,"First lock snaps to its own bulkhead and consumes the exact bill"):return false
	await wait(31)
	return verify(w.hab_view.models[door].get_node("AccessDeck").visible,"Exterior entrance ramp at the fitted lock")

func _obstruction()->bool:
	var p:Dictionary=w.works.sites[door]
	var toe:Vector3=p.pos+w.hab.turn(Approach.threshold(p),p.yaw)
	var point:Vector3=p.pos+w.hab.turn(Approach.end(w.hab,p),p.yaw)
	point.y=w.geo.floor_at(point)
	var spoil:={"mode":"fill","pos":point+Vector3.UP*.28,"size":Vector3.ONE*3.}
	var soil:int=w.geo.revision
	var charge:float=w.pilot.charge
	w.ops.spoil=20.
	for apply in [false,true]:
		var issue:Dictionary=w.ops.terrain(spoil,apply)
		if not verify(not issue.ok and issue.reason.contains("airlock"),"Prevent burial at the end of the lip   "+issue.reason):return false
	verify(w.geo.revision==soil and w.ops.spoil==20. and w.pilot.charge==charge,"No cost on rejected burial")
	# An older save can have spoil right over the entrance. Inject that
	# fault below the field tool, then use normal save, load and repair.
	if not verify(w.geo.edit(spoil).ok,"Stage the old earthwork"):return false
	await wait(32)
	if not await reload():return false
	await wait(40)
	var raised:Node=w.hab_view.models[door].get_node("AccessDeck")
	if not verify(w.geo.solid(point+Vector3.UP) and raised.get_meta("foot").y>0.,"Old obstruction persists across a restart"):return false
	await face(point+Vector3.UP*1.3)
	await wait(35)
	await capture("11-obstruction")
	var grade:={"mode":"grade","pos":point+Vector3.UP*.03,"size":Vector3(4,3,4)}
	var cut:Dictionary=w.ops.terrain(grade,true)
	if not verify(cut.ok and cut.cut>cut.fill and w.ops.spoil>20.,"Grade the old spoil clear   "+cut.reason):return false
	await wait(72)
	var lip:Node=w.hab_view.models[door].get_node("AccessDeck")
	var base:Vector3=w.works.sites[door].pos+w.hab.turn(lip.get_meta("foot"),p.yaw)
	var mid:=toe.lerp(base,.5)
	var hit:Dictionary=w.cast_ray(mid+Vector3.UP,mid-Vector3.UP,false)
	if not verify(raised==lip and hit.get("collider")==lip and hit.position.distance_to(mid)<.02,"A single refitted walking surface matches the lowered ramp"):return false
	await capture("12-cleared")
	return true

func _console()->bool:
	await face(centre+Vector3.UP)
	await wait(9)
	if not verify(w._dock==door,"Operate the intended lock"):return false
	for value in [1.,0.]:
		var ev:=InputEventJoypadMotion.new()
		ev.axis=JOY_AXIS_TRIGGER_RIGHT
		ev.axis_value=value
		event(ev)
		await wait(6)
	return verify(w.book.visible and w.book.subject()==door,"Reach service from the ramp")

func _cycle(inner:bool)->bool:
	var key:="inner" if inner else "outer"
	var target:Vector3=centre+Vector3.UP*1.35
	if w.hab.chamber_at(w.actor.position)==door:
		target+=(Vector3.FORWARD if inner else Vector3.BACK)*3.
	await face(target)
	await wait(12)
	if not verify(w._dock==door,"Control the lock during the crossing"):return false
	if w.hab.state[door][key]<.999:await tap(KEY_E)
	for i in 70:
		await wait(6)
		if w.hab.state[door][key]>.999:return true
	return verify(false,"Complete cycle   "+key+"   "+w.prompt)

func _enter()->bool:
	panel=install([piece("pressure_half_wall",Vector3.ZERO,1)])
	if not panel:return false
	w.pilot.cargo={"cell":1,"cartridge":1}
	await wait(31)
	if not verify(w.hab.hull.shared.has(panel),"Shared pressure wall"):return false
	if not await walk(centre+Vector3.BACK*4.6,.26,false) or not await _console():return false
	if not await _row("cell"):return false
	await pad(JOY_BUTTON_A)
	if not await _row("air"):return false
	await pad(JOY_BUTTON_X)
	await wait(225)
	if not await _row("reclaim"):return false
	await _sheet("13-pressurised")
	await close_pages()
	await wait(20)
	var info:Dictionary=w.hab.inspect(door)
	if not verify(not w.pilot.cargo and info.safe and info.volume==64. and not w.hab.breathable(origin+Vector3.RIGHT*2.),"Power and gas consumed in only one bay"):return false
	await capture("14-ready")
	if not await _cycle(false) or not await walk(centre,.27,false):return false
	if not await _cycle(true) or not await walk(centre+Vector3.FORWARD*3.5,.31,false):return false
	await face(origin+Vector3(-.72,1.42,-1.3))
	await wait(24)
	await capture("15-west")
	return verify(w.actor.comfortable and w.hab.zone_at(w.actor.position)==w.hab.owners[door],"On foot inside the pressurised side of the wall")

func _undo()->bool:
	var before:Dictionary=w.works.bills[panel].duplicate()
	await tap(KEY_T)
	if not await pick("power"):return false
	await tap(KEY_Q)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await _row("undo"):return false
	var b=w.book
	if not verify(b.current().details.ids==[panel],"Only the partition selected"):return false
	await pad(JOY_BUTTON_A)
	await _sheet("16-undo")
	if not verify(b.message.contains("occupants") and w.works.bills[panel]==before and not w.pilot.cargo,"Guidance after an unsafe undo without a refund"):return false
	await close_pages()
	if w.work.tool!="":await tap(KEY_ESCAPE)
	await wait(21)
	if not await reload():return false
	await wait(31)
	return verify(w.actor.comfortable and w.works.bills[panel]==before and w.hab.vented==0.,"Pressure, location and material ledger after restart")

func _leave()->bool:
	if not await _cycle(true) or not await walk(centre,.27,false):return false
	if not await _cycle(false) or not await walk(centre+Vector3.BACK*4.1,.32,false):return false
	if not verify(not w.actor.comfortable,"EVA outside"):return false
	await face(centre+Vector3.UP)
	await wait(25)
	await capture("17-exit")
	if not await _console() or not await _row("reclaim"):return false
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	await wait(240)
	await _sheet("18-unoccupied")
	await close_pages()
	var info:Dictionary=w.hab.inspect(door)
	if not verify(info.air<.001 and is_equal_approx(info.reserve,300.),"Recover all gas before opening the partition"):return false
	var bill:Dictionary=w.works.bills[panel].duplicate()
	var result:String=w.works.dismantle(panel)
	await wait(31)
	return verify(result=="" and not w.works.sites.has(panel) and w.pilot.cargo==bill and w.hab.vented==0.,"Recover the dry partition with no loss   "+result)

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	if "--large" in OS.get_cmdline_user_args():w.book.interface_scale=1.25
	await wait(87)
	if not await _factory() or not await _obstruction() or not await _enter() or not await _undo() or not await _leave():
		verify(false,"Complete lock access   "+w.prompt+"   "+w.book.message)
		print("STOP  ",w.actor.position," / ",centre,"  ",w._dock,"  ",w.actor.comfortable,"  ",w.hab.inspect(door) if door else {})
		await capture("failed")
	finish()
