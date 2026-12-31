extends "res://tests/frontier/room_desk.gd"
## A deposit is a place, not a menu permission. A stale sheet and a
## second click cannot repeat the cut or teach a recipe away from home.
const Cores:=preload("res://scripts/frontier/sim/cores.gd")

func find_ice()->bool:
	var d:Dictionary=w.geo.nearest("ice",w.geo.spawn,1,"seam")[0]
	verify(Cores.take(w,"ice",d.id).begins_with("Stand"),"Closed from the pod")
	var side:=Vector3(0.,.07,2.1)
	w.actor.warp(surface(d.pos+side)+Vector3.UP*.1,0.,-.53)
	await wait(25)
	print("Ice   ",w.actor.position,"   ",d.pos,"   ",w.prompt,"   ",w.detail)
	if not verify(Cores.site(w,"ice").get("id")==d.id,"Exposed seam is in reach"):return false
	w.camera.look_at(d.pos+Vector3.UP*.4)
	w._survey()
	if w._resource.get("item")!="ice":return verify(false,"Aim at ice")
	await capture("intake")
	await tap(KEY_E)
	if not verify(w.book.visible and w.book.page=="seam","Field kit opened by hand"):return false
	var b=w.book
	var slot:int=b.rows.find_custom(func(e):return e.id=="cores/ice")
	if not verify(slot>=0,"Visible sampling choice"):return false
	b.choose(slot)
	await capture("kit")
	var before:float=w.pilot.charge
	if not await pick("cores/ice"):return false
	verify(w.pilot.cargo.get("core_ice")==1 and w.pilot.charge<before-.044,"Physical core and tool energy")
	verify(Cores.take(w,"ice",d.id).contains("already"),"Second cut refused")
	verify(Cores.teach(w,"ice").contains("Return"),"Cannot teach from field")
	await close_pages()
	return true

func study_at_home()->bool:
	var b=w.book
	b.open("research")
	b.tab=2
	b.rebuild(false)
	var slot:int=b.rows.find_custom(func(e):return e.id=="cores/ice")
	if not verify(slot>=0,"Finds includes the core"):return false
	b.choose(slot)
	verify(b.current().verb=="Calibrate","Use the work bench   "+str(b.current()))
	await capture("assay")
	if not await pick("cores/ice"):return false
	if not verify(w.net.learned.has("assay_ice") and not w.pilot.cargo.has("core_ice"),"Hand over geological specimen"):return false
	verify(Cores.teach(w,"ice").contains("already"),"No repeated research")
	var save:Dictionary=w.snapshot()
	verify(Manifest.valid(save),"Preserve legitimate method")
	save.career.counts=save.career.counts.duplicate()
	save.career.counts.erase("assayed_ice")
	verify(not Manifest.valid(save),"Reject missing calibration")
	await capture("learned")
	return true

func exercise()->void:
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		if await find_ice() and await build_house():await study_at_home()
	finish()
