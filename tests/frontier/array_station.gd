extends "res://tests/frontier/interface.gd"
## Reproduce the field report from Frost Basin. Keep the build tool out
## by enabling repeat, then after RT, re-aim it, then inspect the actual installed array using X.

func pull()->void:
	for value in [1.,0.]:
		var ev:=InputEventJoypadMotion.new()
		ev.axis=JOY_AXIS_TRIGGER_RIGHT
		ev.axis_value=value
		event(ev)
		await wait(10)

func array()->bool:
	var kit=w.work
	var b=w.book
	await look(-.85,-.29)
	if not await catalogue("solar"):return false
	await wait(18)
	if not verify(kit.problem=="","Array site "+kit.problem):return false
	await tap(KEY_Q)
	if not await pick("repeat"):return false
	if not verify(kit.repeat_build,"Repeat placement selected from Tool options"):return false
	await close_pages()
	await wait(8)
	await capture("10-ready")
	await pull()
	await wait(36)
	if not verify(w.works.count("solar")==1 and kit.kind=="solar","Build one array, retaining the projector"):return false
	var id:int=w.works.sites.keys().back()
	var site:Dictionary=w.works.sites[id]
	var array:Dictionary=w.net.machines[id]
	print("INSTALLED ",site.pos,"  ",kit.target,"  ",kit.problem,"  ",kit.installed)
	if not verify(kit.installed,"Projector acknowledges success on the newly placed site"):return false
	verify(not kit._ghost or not kit._ghost.visible,"No red twin over finished array")
	verify(not kit._stroke.get_surface_count() and not kit._glow.get_surface_count(),"No overlapping failure box")
	await capture("11-installed")
	await pull()
	verify(w.works.count("solar")==1 and kit.installed,"No repeat installation through the finished model")
	await look(.65,-.25)
	await wait(15)
	verify(not kit.installed and kit.kind=="solar" and kit._active.size()==1,"Repeats remain available elsewhere")
	await capture("12-next")
	await face(site.pos)
	await wait(12)
	verify(not kit.installed and kit.problem!="","Returning to the same spot shows a fresh conflict")
	await pad(JOY_BUTTON_B)
	if not await target(id):return false
	await pad(JOY_BUTTON_X)
	await wait(8)
	if not verify(b.visible and b.page=="station" and b.current().id=="config","Open array from the surface"):return false
	var row:Dictionary=b.current()
	print("READING  ",row.readout,"  ",row.description)
	verify(array.generation>0. and row.readout=="%.2f kW"%array.generation,"Read live generator output")
	verify("complete" not in row.description and "Stock" not in row.description,"No fictitious production cycle or storage")
	verify(row.details.guidance.begins_with("Ridge shadow in "),"Station reports the next window")
	# The expedition clock keeps running while the row is selected. The
	# detail pane samples the current time again on each draw.
	var seen:String=b.power.station_note(w,array)
	await wait(75)
	verify(b.power.station_note(w,array)==w.daylight.explain(w,id) and seen!=w.daylight.explain(w,id),"Station follows the forecast while open")
	await capture("13-generation")
	await pad(JOY_BUTTON_A)
	verify(b.page=="grid","Open power outlook")
	await capture("14-forecast")
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_B)
	verify(not b.visible and w.works.count("solar")==1,"Exit to a single array")
	return true

func miner()->bool:
	var seam:Dictionary=await survey("ore",true)
	if not verify(seam.get("kind")=="seam","Select ore seams"):return false
	if not await walk(seam.pos,8.):return false
	if not await project("digger",seam.pos):return false
	var kit=w.work
	if not verify(kit.problem=="","Miner site "+kit.problem):return false
	await pull()
	await wait(25)
	print("MINER ",seam.pos,"  ",kit.target,"  ",kit.problem,"  ",kit.installed)
	verify(w.works.count("digger")==1 and kit.tool=="" and w.works.sites.values().any(func(s):return s.kind=="digger" and s.pos.distance_to(seam.pos)<1.),"A single miner stays on the seam and returns control to the player")
	verify(not kit._ghost or not kit._ghost.visible,"No red ghost through the frame")
	await capture("15-miner")
	await pull()
	verify(w.works.count("digger")==1,"No second miner")
	await pad(JOY_BUTTON_B)
	return true

func exercise():
	await cold()
	seed(48211)
	if not await fresh(2,2):finish();return
	w=shell.world
	w.book.interface_scale=1.1
	await wait(86)
	if not await array() or not await miner():verify(false,"Complete field inspection")
	finish()
