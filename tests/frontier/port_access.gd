extends "res://tests/frontier/settler.gd"
## Aim through the tracking crane instead of at one of the narrow legs.
## Optional --pilot uses a copy of a manually saved colony at the hall door.
func inspect_bay(id:int,label:String)->bool:
	var pos:Vector3=w.works.sites[id].pos
	await wait(8)
	print("AIRFIELD ",w.camera.position," to ",pos,"  ",w.prompt,"  ID ",w._target)
	if not verify(w._target==id,"EVA identifies "+label):return false
	await capture(label+"-prompt")
	await tap(KEY_E)
	if not verify(w.book.visible and w.book.page=="port" and w.book.subject()==w.works.nearest("pad",pos),"Open operations at "+label):return false
	await close_pages()
	await tap(KEY_T)
	if not await pick("power"):return false
	await wait(10)
	await capture(label+"-wire")
	if not verify(w.work.target==id and w.work.problem=="","Cable target across "+label+" "+w.work.problem):return false
	await tap(KEY_E)
	if not verify(w.work.start==id,"Begin a feed at "+label):return false
	await tap(KEY_ESCAPE)
	if w.work.tool!="":await tap(KEY_ESCAPE)
	return verify(w.work.tool=="" and w.work.start==0,"Clear the link tool")

func apron()->void:
	var hall:=Vector3(209,0,61)
	hall.y=w.geo.floor_at(hall+Vector3.UP*10.)
	var pad_site:=Vector3(228,0,44.5)
	pad_site.y=w.geo.floor_at(pad_site+Vector3.UP*10.)
	var id:int=w.works._install({"kind":"assembly_hall","pos":hall,"yaw":0,"color":0})
	var apron_id:int=w.works._install({"kind":"pad","pos":pad_site,"yaw":1,"color":0})
	var front:=hall+Vector3(0,1.45,-8.6)
	var across:=front+Vector3.BACK*8.
	verify(w.port_target(front,across).get("id")==id,"Sight line intersects the open volume")
	verify(w.port_target(front,front+Vector3.BACK*2.).is_empty(),"Occluded before reaching the floor")
	verify(w.port_target(front,front+Vector3.FORWARD*8.).is_empty(),"Looking away")
	verify(w.port_target(front+Vector3.UP*13.,across+Vector3.UP*13.).is_empty(),"No invisible wall above the roof")
	w.actor.position=front-Vector3.UP*1.1
	await wait(50)
	await face(hall+Vector3.UP*1.15)
	if not await inspect_bay(id,"hall"):return
	w.actor.position=pad_site+Vector3(-18,1.,0.)
	await wait(70)
	await face(pad_site+Vector3.UP*1.45)
	if not await inspect_bay(apron_id,"apron"):return
	await face(w.actor.position+Vector3.UP+Vector3.LEFT*5.)
	await wait(6)
	verify(w._target!=apron_id,"Facing away clears the apron")

func exercise()->void:
	await cold()
	if "--pilot" in OS.get_cmdline_user_args():
		await tap(KEY_ENTER)
		if await settle():
			w=shell.world
			await inspect_bay(w.works.nearest("assembly_hall",w.actor.position),"pilot")
	else:
		seed(48211)
		if await fresh(2):
			w=shell.world
			await apron()
	finish()
