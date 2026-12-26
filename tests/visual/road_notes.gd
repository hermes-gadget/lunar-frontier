extends "res://tests/visual/turning.gd"
## A working draft has its own pins and drive, never an authorised
## mission. Exercise the save format through F5 / F9 and the field desk.


func round_trip() -> void:
	var original:=game.get_instance_id()
	tap(KEY_F5)
	await tick(26)
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	await tick(59)
	check(game.get_instance_id()!=original,"Read the expedition from the quick slot")


func route() -> void:
	fleet=game.yard.fleet
	for i in 36:
		fleet.history.record(base+Vector3(-1.2+2.8*sin(PI*i/35.),0.,15.-i))
	tap(KEY_E)
	await tick(5)
	if not await select_row("dispatch"):return
	if not await select_row("plan:"+str(depot)):return
	if not await select_row("pins"):return
	if not await select_row("east",false):return
	pad(JOY_BUTTON_DPAD_LEFT)
	await tick(3)
	var pins:PackedVector3Array=game.dispatch._pins.duplicate()
	if not await select_row("keep"):return
	check(fleet.history.draft_stop(station)==depot,"Store draft during editing")
	check(fleet.lines.is_empty(),"No mission or charges")
	capture("stored")
	for i in 4:
		pad(JOY_BUTTON_B)
		await tick(4)
	check(game.free_look,"Leave the exchange")
	fleet=null
	await round_trip()
	if failed:return
	fleet=game.yard.fleet
	check(fleet.history.draft_stop(station)==depot,"Keep selected stops")
	tap(KEY_E)
	await tick(5)
	if not await select_row("dispatch"):return
	capture("return")
	if not await select_row("resume"):return
	var v=game.dispatch
	check(v.survey.ok and v.survey.waypoints==pins,"Recheck loaded result")
	check(fleet.lines.is_empty(),"Approved draft cannot commission itself")
	capture("rated")
	if not await select_row("manifest"):return
	if not await select_row("sign"):return
	check(v.serial>0 and fleet.history.draft_stop(station)==0,"Commissioning retires the draft")


func independent() -> void:
	await boot()
	tap(KEY_ENTER)
	await wait_game()
	if not game:
		fail("Missing independent campaign")
		quit(1)
		return
	await tick(60)
	await presses([KEY_TAB,KEY_E,KEY_W,KEY_ENTER,KEY_S,KEY_ENTER,KEY_S,KEY_ENTER])
	if not await select_row("pins"):return
	await presses([KEY_S,KEY_S,KEY_D,KEY_S,KEY_S,KEY_ENTER])
	var v=game.dispatch
	check(v.survey.code=="corridor","Failed revision at the remote stop")
	if failed:return
	var p:PackedVector3Array=v._pins.duplicate()
	var drive:PackedVector2Array=v._map.proof.duplicate()
	var mark:Vector3=v.survey.at
	if not await select_row("keep_mark",false):return
	capture("keep")
	pad(JOY_BUTTON_A)
	await tick(5)
	check(game.free_look and game.chart.point==mark,"Mark the failure on the visor")
	v=null
	await round_trip()
	if failed:return
	check(game.chart.point==mark and game.yard.fleet.history.draft_stop(71)==68,"Remember stop and conflict")
	await presses([KEY_TAB,KEY_E,KEY_W,KEY_ENTER,KEY_S,KEY_ENTER])
	capture("resume")
	if not await select_row("resume"):return
	v=game.dispatch
	check(not v.survey.ok and v.survey.code=="corridor" and v.survey.at.is_equal_approx(mark),"New certification rejects the same bend")
	if not await select_row("pins"):return
	check(v._pins==p and v._map.proof==drive,"Restore every pin and the original evidence")
	check(game.yard.fleet.lines.is_empty(),"No mission from an invalid draft")
	capture("revised")
