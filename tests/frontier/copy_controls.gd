extends "res://tests/frontier/outline_controls.gd"
const Box:=preload("res://scripts/frontier/play/copy_area.gd")

func copy_test()->void:
	at(42.,15.)
	var parts:=[piece("press"),piece("depot",Vector3.RIGHT*12.),piece("solar",Vector3.BACK*10.)]
	var belt:={"kind":"belt","a":0,"b":1,"tier":1,"filter":"frame","via":[]}
	var cord:={"kind":"power","a":2,"b":0,"tier":1,"filter":"","via":[]}
	var id:=_build(parts,[belt,cord])
	if not id:return
	var kit=w.work
	var b=w.book
	w.actor.warp(foundation+Vector3.FORWARD*7.+Vector3.UP*.2)
	kit.select("selection")
	await tap(KEY_Q)
	if not await choose_row("floor"):return
	if not verify(not b.visible and kit.selection_mode=="floor","Choose one storey in the tool options"):return
	var high:=foundation+Vector3.UP*4.
	var floor_rect:=Box.bounds(foundation,foundation+Vector3(12.,10.,0.),"floor")
	var volume:=Box.bounds(foundation,foundation+Vector3(12.,10.,0.),"box")
	verify(not floor_rect.has_point(high) and volume.has_point(high),"One floor excludes the storey above")
	for corner in [foundation,foundation+Vector3.RIGHT*12.]:
		kit.locked=true
		kit.fixed=corner
		kit.target=0
		kit._point=corner
		Box.apply(kit)
	verify(kit.selection==[id,id+1] and kit.selection_mode=="piece","Select two pieces then return to individual edits")
	await tap(KEY_G)
	if not await choose_row("save"):return
	if not verify(b.page=="outlines" and b.context.mode=="copy","Review design before saving"):return
	verify(b.context.plan_data.outside.size()==1 and b.context.plan_data.links.size()==1 and not works.templates,"Separate internal belt from external supply")
	await capture("01-review")
	w.net.machines[id].priority=3
	if not await choose_row("copy"):return
	verify(works.templates.is_empty() and b.visible,"Changed settings require a second review")
	await tap(KEY_ESCAPE)
	if not await choose_row("save"):return
	if not await choose_row("copy"):return
	if not verify(works.templates.size()==1 and not b.visible and kit.tool=="","Commit only the approved copy"):return
	var design:Dictionary=works.templates.front()
	verify(design.links[0].filter=="frame" and design.outside[0].kind=="power" and design.parts[0].priority==3,"Keep filter and revised settings")
	verify(w.net.links.size()==2 and works.sites.size()==3,"Original factory untouched")

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	var scale:=float(OS.get_environment("LF_UI_SCALE"))
	if scale>0.:
		w.visor.interface_scale=scale
		w.book.interface_scale=scale
	works=w.works
	w.pilot.load_limit=500.
	await copy_test()
	finish()
