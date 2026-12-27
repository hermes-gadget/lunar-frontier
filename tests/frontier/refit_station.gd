extends "res://tests/frontier/field_drawings.gd"
## Controlled, paid fixture. Stock, battery charge and starting position
## are seeded. The inspector, quote, shortage, fit, air supply and reload
## use the same controls as a normal EVA.
const Retrofit:=preload("res://scripts/frontier/hab/retrofit.gd")
var origin:Vector3
var deck_id:int
var entrance:int
var plant_id:int
var battery_id:int
var link_id:int
var store_id:int

func piece(kind:String,offset:=Vector3.ZERO,turn:=0)->Dictionary:
	return {"kind":kind,"pos":origin+offset,"yaw":turn,"color":0}

func install(parts:Array)->int:
	var q:Dictionary=w.works.proposal(parts)
	if not verify(q.error=="","Place shell   "+q.error):return 0
	w.pilot.cargo=q.cost.duplicate()
	var uid:int=w.next_id
	var reason:String=w.works.place(parts)
	if not verify(reason=="","Install   "+reason):return 0
	return uid

func build_hall()->bool:
	origin=surface(Vector3(-26,0,-30))+Vector3.UP*1.25
	origin.y=snappedf(origin.y,.25)
	w.actor.position=surface(origin+Vector3.BACK*10)+Vector3.UP*.08
	var panels:=[piece("deck"),piece("wall",Vector3.BACK*4),piece("wall",Vector3.RIGHT*4,1),
		piece("window",Vector3.LEFT*4,1),piece("wall",Vector3.FORWARD*4),piece("roof",Vector3.UP*4)]
	deck_id=install(panels)
	if not deck_id:return false
	entrance=deck_id+1
	plant_id=install([piece("air_plant",Vector3.RIGHT)])
	if not plant_id:return false
	battery_id=install([w.works.snap("battery",surface(origin+Vector3.RIGHT*8.),0,false,0)])
	if not battery_id:return false
	store_id=install([w.works.snap("depot",surface(origin+Vector3.LEFT*8.+Vector3.BACK*3.),0,false,0)])
	if not store_id:return false
	w.pilot.cargo={"wire":4}
	link_id=w.next_id
	var err:String=w.works.connect_line({"kind":"power","a":battery_id,"b":plant_id,"via":[],"filter":"","tier":1})
	if not verify(err=="","Live air plant line   "+err):return false
	w.net.machines[battery_id].charge=.81
	w.pilot.cargo={"cartridge":1}
	await wait(60)
	var scan:=Retrofit.survey(w,entrance)
	print("HULL  ",scan)
	verify(scan.plants==1 and scan.ports==1 and scan.dock==entrance and scan.issue=="","Retain installed plant, cable and selected doorway")
	if not await target(entrance):return false
	await capture("10-vacuum")
	return true

func plan_hall()->bool:
	var b=w.book
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="station" and b.current().id=="retrofit","Open at the aimed factory wall"):return false
	await _sheet("11-station")
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="retrofit" and b.current().id=="room","Survey entire hall"):return false
	await _sheet("12-survey")
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="reline" and b.current().details.plan.missing.seal==20,"See missing liners before spending"):return false
	await capture("13-short")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="plan" and b.current().details.goals.seal==20 and b.current().details.goals.cable==1,"Net requirements in production planner"):return false
	await capture("14-plan")
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.checklist.get("refit")==entrance,"Track the refit on the visor"):return false
	await close_pages()
	var requested:Dictionary=w.works.target_items(w.pilot.checklist)
	w.net.machines[store_id].stock=requested.duplicate()
	w.net.machines[store_id].stock.seal-=2
	w.pilot.cargo.seal=2
	await wait(31)
	await capture("15-supplied")
	return true

func apply_hall()->bool:
	var b=w.book
	if not await inspect_station(entrance):return false
	await pad(JOY_BUTTON_A)
	if not await _row("door"):return false
	await _sheet("16-collar")
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="reline" and not b.current().details.plan.missing,"Fund the same job"):return false
	await _sheet("17-paid")
	var path:PackedVector3Array=w.net.links[link_id].path.duplicate()
	if not await click("apply"):return false
	await wait(44)
	if not verify(not b.visible and w.hab.pieces[entrance].kind=="bulkhead","Commission the lined hall by mouse"):return false
	verify(w.pilot.checklist.is_empty() and w.pilot.cargo=={"cartridge":1,"frame":1},"Clear shopping list and return frame")
	verify(w.net.machines[store_id].stock.is_empty(),"Debit local depot after pack")
	verify(w.net.links[link_id].path==path and w.net.machines[plant_id].powered,"Air plant cable in service")
	await capture("18-fitted")
	if not await inspect_station(entrance):return false
	if not await _row("air"):return false
	await capture("19-air")
	await pad(JOY_BUTTON_X)
	await wait(88)
	verify(w.hab.inspect(entrance).air>1. and not w.pilot.cargo.has("cartridge"),"Supply air from outside")
	await close_pages()
	await wait(700)
	if not verify(w.hab.inspect(entrance).safe,"Power and air reach the fitted enclosure"):return false
	if not await reload():return false
	await wait(31)
	if not verify(w.hab.inspect(entrance).safe and w.net.links[link_id].path==path and w.works.bills[entrance].motor==1,"Keep live enclosure and ledger across restore"):return false
	if not await inspect_station(entrance):return false
	if not await _row("hull"):return false
	await capture("20-live")
	var desk=w.book
	if not await _row("reclaim"):return false
	await _sheet("21-pumps")
	await pad(JOY_BUTTON_A)
	verify(not desk.current().details.gas.held,"Arm only")
	await _sheet("22-hold")
	await pad(JOY_BUTTON_A)
	await wait(145)
	verify(w.hab.inspect(entrance).air<240. and w.hab.inspect(entrance).air>150.,"Recover part of the atmosphere")
	await _sheet("23-pump-down")
	await close_pages()
	if not await reload():return false
	await wait(590)
	if not verify(w.hab.inspect(entrance).air<.001 and is_equal_approx(w.hab.inspect(entrance).reserve,300.),"Full recovery across a cold restart"):return false
	if not await inspect_station(entrance) or not await _row("reclaim"):return false
	await _sheet("24-empty")
	await pad(JOY_BUTTON_A)
	await wait(720)
	verify(w.hab.inspect(entrance).safe and w.hab.vented==0.,"Reuse the recovered charge")
	return true

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	if "--large" in OS.get_cmdline_user_args():w.book.interface_scale=1.25
	await wait(87)
	if not await build_hall() or not await plan_hall() or not await apply_hall():
		verify(false,"Complete the paid refit   "+w.prompt+"   "+w.visor.headline)
		await capture("failed")
	finish()
