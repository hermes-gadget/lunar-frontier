extends "res://tests/frontier/interface.gd"
## Headless navigation and hit geometry. No showroom or canvas required.
const Desk:=preload("res://scripts/frontier/ui/build_desk.gd")
const Assembly:=preload("res://scripts/frontier/ui/assembly_sheet.gd")

func exercise()->void:
	await cold()
	if not await fresh():finish();return
	w=shell.world
	var b=w.book
	await tap(KEY_B)
	if not verify(b.current().id=="oxy_station","The default project is available from landing"):finish();return
	await tap(KEY_DOWN)
	if not verify(b.page=="build" and b.current().id=="hearth","Start in Hearth designs"):finish();return
	var stock:Dictionary=w.pilot.cargo.duplicate()
	var cost:Dictionary=b.current().details.bill
	var keys:=cost.keys()
	verify(Assembly.view_label(-PI*.25)=="View 315°" and Assembly.view_label(TAU)=="View 0°","View angle wraps both ways")
	for i in 8:
		var angle:float=-.81+i*PI*.25
		var camera:=Basis.looking_at(-Vector3(sin(angle),.49,-cos(angle)),Vector3.UP)
		var expected:=["Ramp on left","Ramp facing you","Ramp on right","Ramp on right","Ramp on right","Rear collar facing you","Ramp on left","Ramp on left"]
		verify(Assembly.hearth_aspect(camera)==expected[i],"Hearth view "+str(i))
	verify(Assembly.part_action(b,"frame")=="Recipe" and Assembly.part_action(b,"ore")=="Catalog","Distinguish field recipe and catalog")
	for box in [Rect2(0,0,1189,284),Rect2(0,0,989,260)]:
		b.areas.clear()
		var cells:=Assembly.material_cells(b,box,cost)
		verify(cells.keys()==keys and b.areas.size()==cost.size(),"One hit target per part in bill order")
		for key in keys:
			var cell:Rect2=cells[key]
			verify(box.encloses(cell) and cell.size.y>=50.,"Full-height material "+key)
			for point in [cell.position+Vector2.ONE,cell.get_center(),cell.end-Vector2.ONE]:
				verify(b.hit(point).get("id")=="cost/"+key,"Icon, label and action select "+key)
	var target:Vector2=b.areas[0].rect.get_center()
	b._drawn_id="hearth"
	var previous_hit:Dictionary=b.hit(target).duplicate()
	b._pointer_action(b.hit(target))
	await wait(3)
	verify(b.page=="craft" and b.current().id=="field_frame","Material click opens its recipe")
	await tap(KEY_ESCAPE)
	if not verify(b.page=="build","Back to design"):finish();return
	await tap(KEY_RIGHT)
	verify(b.context.get("cost_item")==keys.front(),"Right enters first material")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	verify(b.context.get("cost_item")==keys[1],"Controller advances one material")
	await pad(JOY_BUTTON_A)
	verify(b.page=="craft" and w.job_part==keys[1],"A opens the focused recipe")
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_B)
	verify(b.visible and b.page=="build" and not b.context.has("cost_item"),"B returns from recipe then leaves part focus")
	await tap(KEY_LEFT)
	verify(b.context.get("cost_item")==keys.back(),"Left enters last material")
	b._search("solar")
	verify(not b.context.has("cost_item") and b.current().get("id")=="solar","Search releases part focus before another draw")
	b._pointer_action(previous_hit)
	verify(b.page=="build" and b.current().get("id")=="solar","Stale Hearth cost cannot open a recipe on the solar array")
	b._filter("zzzzzzz")
	Desk.reconcile_part(b)
	verify(b.rows.is_empty() and not b.context.has("cost_item"),"Empty search releases old recipe focus")
	verify(w.pilot.cargo==stock and w.ops.forge.is_empty(),"Browsing spends nothing")
	for page in ["earth","blueprints"]:
		b.open(page)
		b.areas.clear()
		Assembly.material_cells(b,Rect2(0,0,960,260),cost)
		verify(b.areas.is_empty(),"Read-only materials cannot invoke "+page)
	finish()
