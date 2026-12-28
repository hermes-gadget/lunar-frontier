extends "res://tests/frontier/field_run.gd"
## The same physical controls as field_run, including the return through
## the chamber. No grants, warps, scripted suit changes, or state edits.

func capture(label:String):
	if label in ["16-ramp","17-lock","18-breath","failure","stuck"] or label.begins_with("watch"):
		await super.capture(label)

func uniform(inside:bool):
	var arms:Skeleton3D=w.hands.skeleton
	verify(w.actor.comfortable==inside,"Player environment")
	verify(arms.get_node("WorkHands").is_visible_in_tree()==inside,"Indoor skin")
	for item in ["Pressure","Gauntlets"]:
		verify(arms.get_node(item).is_visible_in_tree()!=inside,"Suit layer "+item)
	verify(w.lower._shadow.is_visible_in_tree()==inside,"Body silhouette")

func inspect_uniform(inside:bool,tag:String):
	await look(w.actor.yaw,-1.489)
	await wait(36)
	uniform(inside)
	verify(w.lower.rig.get_node("DayShift").is_visible_in_tree()==inside,"Shoe + trouser state")
	verify(w.lower.rig.get_node("Pressure").is_visible_in_tree()!=inside,"EVA boots")
	await capture("watch-"+tag+"-boots")

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():
		finish()
		return
	w=shell.world
	if not await first_breath():
		failures+=1
		await capture("failure")
		finish()
		return
	await inspect_uniform(true,"home")
	await look(0.,-.21)
	await tap(KEY_G)
	await wait(29)
	await capture("watch-survey")
	uniform(true)
	await wait(135)
	var pos:Vector3=w.works.sites[home].pos
	await look(PI,-.12)
	if not await walk(pos+Vector3.BACK*3.88,.37,false):
		finish()
		return
	await tap(KEY_E)
	await wait(180)
	if not await walk(pos+Vector3.BACK*6.8,.51,false):
		finish()
		return
	# On the way out the suit must be on before the outer hatch vents.
	uniform(false)
	await tap(KEY_E)
	await wait(300)
	await inspect_uniform(false,"surface")
	await look(PI,-.26)
	if await walk(pos+Vector3.BACK*13.6,.75,false):
		uniform(false)
		await capture("watch-return")
	finish()
