extends "res://tests/frontier/field_run.gd"
## Write the active pressure test through F5 on a normal campaign route.
## A graphical run reads a copy of this save at the requested preset.
var saved:=false

func capture(label:String):
	if images or label!="15d-filling":return
	await tap(KEY_F5)
	saved=not shell.archive.read("quick").is_empty()

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	if not images:
		seed(5464)
		if not await fresh(0,1):
			finish()
			return
		w=shell.world
		var complete:bool=await first_breath()
		verify(complete and saved,"H01 checkpoint in a real campaign")
		finish()
		return
	if not verify(shell.menu.latest!="","Use a copy of the ramp save"):
		finish()
		return
	await tap(KEY_ENTER)
	if not await settle():
		finish()
		return
	w=shell.world
	home=w.works.nearest("hearth",w.actor.position)
	if not verify(home!=0 and w.commission.at_ramp(home) and w.hab.seal_stage(home)==3,"Resume pressure test"):
		finish()
		return
	await wait(12)
	verify(not w.actor.comfortable and w.hab.inspect(home).pressure<.97,"Still pumping")
	print("QUALITY ",w.quality," VIEWPORT ",root.size)
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	await super.capture("pump")
	finish()
