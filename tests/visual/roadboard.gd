extends "res://tests/visual/tern.gd"
## Operate the vehicle through a real exchange console, including a rejected
## no-survey attempt, an interruption and a complete shuttle. The two stations
## and power at Departure Terrace are the controlled fixture in tern.gd.


func select_row(key:String,enter:=true) -> bool:
	var screen=game.panel
	if not screen or not "rows" in screen:
		fail("No active row for "+key)
		return false
	for _i in screen.rows.size():
		if screen.rows[screen.selected].id==key:
			check(true,"Found "+key)
			if enter:
				pad(JOY_BUTTON_A)
				await tick(5)
			return true
		pad(JOY_BUTTON_DPAD_DOWN)
		await tick(1)
	fail("Missing "+key+" at "+str(screen.rows.map(func(row):return row.id))+"  "+screen.message)
	return false


func route() -> void:
	var y=game.yard
	fleet=y.fleet
	y.units[depot].stock.ice=3
	var view=game.dispatch
	check(game.target==station,"Stand beside exchange")
	capture("gantry")
	tap(KEY_E)
	await tick(5)
	check(game.panel==game.terminal,"Open exchange with E")
	if not await select_row("dispatch"):return
	check(game.panel==view,"Dispatch from console")
	capture("select")
	if not await select_row("plan:"+str(depot)):return
	check(not view.survey.ok and view.survey.code=="history","Reject missing tracks")
	capture("no_survey")
	pad(JOY_BUTTON_B)
	await tick(5)
	if not await select_row("arm"):return
	pad(JOY_BUTTON_B)
	await tick(4)
	check(game.panel==game.terminal,"Return to exchange controls")
	if not await select_row("dispatch"):return
	check(view._arm,"Manual start survives leaving console")
	for i in 36:fleet.history.record(base+Vector3(-1.2,0.,15.-i))
	if not await select_row("plan:"+str(depot)):return
	check(view.survey.ok and not view._arm,"Real drive certified")
	if failed:return
	capture("grade")
	if not await select_row("manifest"):return
	if not await select_row("choose:1"):return
	check(view.rows.size()>100,"Load index available")
	if not await select_row("select:ice",false):return
	capture("cargo")
	tap(KEY_ENTER)
	await tick(5)
	check(view.manifest==["","ice"],"Bring back frozen feed")
	if not await select_row("minimum",false):return
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(view.least==6,"Increase trigger")
	pad(JOY_BUTTON_DPAD_LEFT)
	check(view.least==3,"Return trigger")
	if not await select_row("rate",false):return
	pad(JOY_BUTTON_DPAD_LEFT)
	await tick(3)
	capture("charge")
	if not await select_row("sign"):return
	check(view.serial>0 and view.tab==view.SERVICE,"Accept manifest "+str(view.message))
	if failed:return
	line=fleet.lines[view.serial]
	check(line.minimum==3 and line.rate==0 and line.sending==["","ice"],"Schedule truck from UI")
	if not await goal(3.,"moving",false,1.):return
	if not await select_row("map"):return
	check(game.panel==game.atlas and game.atlas.tab==4,"Live freight map")
	capture("overview")
	pad(JOY_BUTTON_B)
	await tick(3)
	tap(KEY_TAB)
	await tick(3)
	if not await select_row("dispatch:"+str(station)):return
	check(game.panel==view and view.tab==view.SERVICE,"Service accessible from field desk")
	if not await goal(24.,"transfer",true,2.6):return
	capture("loading")
	if not await select_row("pause"):return
	await tick(24)
	var stopped:float=line.timer
	await tick(60)
	check(not line.enabled and line.timer==stopped,"Held load")
	capture("hold")
	if not await select_row("pause"):return
	if not await select_row("wait"):return
	check(game.shift.remaining>0. and game.shift.until_truck==line.id,"Advance to delivery")
	var then:float=game.yard.time
	var partial:=false
	while game.shift.remaining>0. and game.yard.time-then<90.:
		await tick(3)
		if not partial and line.unloading and line.pallets==1:
			check(view.delivery_counter(line)=="1 of 3 landed","Report partial progress at the receiver")
			capture("landed")
			partial=true
	check(partial,"Observe the crane before it lands the second pallet")
	check(view.delivery_counter(line)=="1 load    /    3 pallets","One journey with three pallets")
	check(line.journeys==1 and game.shift.remaining<=0. and y.units[station].stock.get("ice",0)==3,
		"End wait on delivery "+line.status+"  "+game.shift.reason)
	capture("delivery")
	if not await select_row("retire"):return
	check(fleet.lines.has(line.id),"First retirement asks for confirmation")
	pad(JOY_BUTTON_A)
	await tick(6)
	check(game.panel==null and not fleet.lines.has(line.id),"Retire and free both stops")
	capture("closed")
