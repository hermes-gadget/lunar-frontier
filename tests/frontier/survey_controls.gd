extends "res://tests/frontier/site_surveys.gd"
const Sheet:=preload("res://scripts/frontier/ui/foundation_sheet.gd")

func focus_row(id:String,activate:=true)->bool:
	for i in w.book.rows.size()+1:
		if w.book.current().id==id:
			if activate:await tap(KEY_ENTER)
			return true
		await tap(KEY_DOWN)
	return verify(false,"Find "+id+" in "+w.book.page)

func review()->void:
	var kit=w.work
	var b=w.book
	at(42.,-16.)
	foundation.y+=.8
	var grid:Array=w.hab.cell_range(piece("deck"),foundation+Vector3(40,0,40),"rectangle")
	for slab in grid:
		for point in w.hab.footings(slab):foundation.y=maxf(foundation.y,w.geo.height(point.x,point.z)+.25)
	w.actor.warp(foundation+Vector3.FORWARD*7.)
	w.pilot.cargo={"frame":72}
	kit.select("place","deck")
	kit.anchor=piece("deck")
	kit.style="rectangle"
	kit.far_corner=foundation+Vector3(40,0,40)
	Sheet.pattern(b)
	await wait(10)
	await capture("01-pattern")
	if not verify(b.context.parts.size()==36 and b.context.missing=={"frame":72},"6 × 6 shortfall before spending · "+b.context.problem):return
	await tap(KEY_ENTER)
	verify(b.visible and works.sites.is_empty(),"No partial purchase on shortage")
	if not await focus_row("shape",false):return
	await tap(KEY_LEFT)
	verify(b.context.style=="line" and b.context.parts.size()==6 and b.context.cost=={"frame":24},"A 6 × 6 area becomes a six-plate row for 24 frames")
	verify(b.context.count==Vector3i(5,0,0) and b.rows[2].note.begins_with("6 cells ") and b.rows[3].note.begins_with("1 cell "),"Dimension labels follow the actual 6 × 1 drawing")
	b.close()
	Sheet.pattern(b)
	if not await focus_row("x",false):return
	await tap(KEY_LEFT)
	if not verify(b.context.parts.size()==30 and b.context.missing=={"frame":48},"Reduce one dimension"):return
	await tap(KEY_RIGHT)
	if not await focus_row("shape"):return
	verify(b.context.parts.size()==20,"Switch to perimeter")
	await capture("02-ring")
	if not await focus_row("later"):return
	if not await focus_row("save/0"):return
	verify(works.plans.size()==1 and w.pilot.cargo=={"frame":72},"Keep ring without spending")
	b.close()
	kit.cancel()
	at(42.,15.)
	foundation.y=w.hab.floor_level(foundation)+4.1
	b.open("tools")
	Sheet.study(b,"supports",[piece("deck")],[],0)
	await wait(8)
	await capture("03-jacks")
	if not verify(b.context.report.supports.size()==1 and b.context.report.cost==w.hab.catalog.foot.cost,"Separate jack price"):return
	var geo:int=w.geo.revision
	if not await focus_row("grade"):return
	await capture("04-grade")
	await tap(KEY_ESCAPE)
	verify(w.geo.revision==geo and b.context.mode=="supports","Back out of grading without terrain edits")
	b.close()
	at(-26.,-30.)
	foundation.y=snappedf(foundation.y+1.25,.25)
	var parts:=_shell(false)
	parts.pop_at(23)
	parts.pop_at(8)
	b.open("tools")
	Sheet.study(b,"air",parts,[],0)
	await wait(7)
	await capture("05-openings")
	if not verify(b.context.points.size()==2,"Show both gaps"):return
	if not await focus_row("airbill"):return
	await capture("06-airbill")
	verify(b.context.summary[2][1].contains("additional air"),"Show reserve and shortfall")
	await tap(KEY_ESCAPE)
	if not await focus_row("locate"):return
	verify(not b.visible and kit.outlines.markers.size()==2,"Show real openings in the world")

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
	w.pilot.load_limit=1000.
	await review()
	finish()
