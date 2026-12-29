extends "res://tests/frontier/interface.gd"
## Reproduce the independent player's partial kit. Start from a pinned
## iron recipe, then switch materials directly from the bill and from Craft.
const Sheet:=preload("res://scripts/frontier/ui/work_order.gd")

func exercise()->void:
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(602286)
	if not await fresh():finish();return
	w=shell.world
	w.survival.select_project("hearth")
	var b=w.book
	w.visor.interface_scale=1.25
	b.interface_scale=1.25
	w.pilot.cargo={"frame":2,"plate":2,"liner":1,"regulator":1,"cartridge":1}
	w.pilot.pin={"name":"Future home","pos":w.actor.position+Vector3.RIGHT*20.,"id":-1}
	var marker:Dictionary=w.pilot.pin.duplicate(true)
	var pack:Dictionary=w.pilot.cargo.duplicate()
	w.job_part="plate"
	w.resume_recipe="field_plate"
	w.pilot.preferred="ore"
	w.wheel.seam=true
	w.scan()
	await wait(16)
	await tap(KEY_TAB)
	await wait(4)
	if not verify(b.current().id=="part/plate","Show the in-progress part"):finish();return
	var hint:=Sheet.part_brief(w,"plate")
	verify(hint[1].contains(w.item("ore")) and hint[1].contains("Recipe"),"Name the selected part's actual ingredient")
	await capture("01-part")
	await tap(KEY_DOWN)
	verify(b.current().id=="part/tiles" and Sheet.part_brief(w,"tiles")[1].contains(w.item("basalt")),"Move to a different material")
	await capture("02-tiles")
	b.close()
	b.open("plan",{"design":"hearth","n":1,"portable":true})
	await wait(6)
	if not verify(b.current().id=="bill","Hearth materials summary"):finish();return
	verify(b.rows.slice(1,4).all(func(e):return e.id.begins_with("scan/")),"All three missing minerals directly below the opening bill")
	await capture("03-minerals")
	await tap(KEY_ENTER)
	var tracked:Dictionary=w.pilot.checklist.duplicate(true)
	verify(tracked.get("design")=="hearth","Pin work without picking a mineral")
	for key in ["silica","basalt","ore"]:
		if images:
			await capture("04-bill-"+key)
			if not await click("bill_scan/"+key):finish();return
		else:b.accept("bill_scan/"+key)
		await wait(20)
		if not verify(not b.visible and not w.wheel.seam and w.pilot.preferred==key and w.focus.get("item")==key,"Scan selected mineral instead of old focus "+key):finish();return
		verify(w.pilot.checklist==tracked and w.pilot.pin==marker,"Scan keeps map pin and tracked requirements")
		await capture("05-scan-"+key)
		await tap(KEY_C)
		await wait(5)
		if not verify(b.page=="craft" and key in w.net.recipes[b.current().id].inputs,"Return to relevant recipe"):finish();return
		await capture("06-resume-"+key)
		await tap(KEY_ESCAPE)
		if not verify(b.page=="plan" and b.current().id=="bill","Back restores the exact bill"):finish();return
	await tap(KEY_DOWN)
	if not verify(b.current().id.begins_with("scan/"),"One keyboard step to a mineral"):finish();return
	var wanted:String=b.current().id.substr(5)
	await tap(KEY_ENTER)
	await wait(25)
	verify(not b.visible and w.pilot.preferred==wanted,"Enter matches the keyboard scan action")
	await tap(KEY_C)
	var first:String=b.current().id
	await tap(KEY_DOWN)
	verify(b.current().id!=first and b.page=="craft","Change the active recipe with Down")
	verify(w.pilot.cargo==pack and w.ops.forge.is_empty(),"Surveying never consumes or queues materials")
	b.close()
	w.pilot.cargo.ore=4
	w.open_recipe("field_frame")
	await wait(6)
	await tap(KEY_ENTER)
	await wait(10)
	if not verify(w.ops.forge.get("key")=="field_frame" and w.ops.forge.total==2,"Two frames paid before looking for tiles"):finish();return
	var escrow:Dictionary=w.ops.forge.escrow.duplicate()
	var held:Dictionary=w.pilot.cargo.duplicate()
	w.open_recipe("field_tiles")
	await wait(8)
	if not verify(b.current().verb=="Scan" and b.current().details.craft_op=="scan","The scanner is independent of suit production"):finish();return
	await capture("07-making-frames")
	if images:
		if not await click("ingredient/field_tiles/basalt"):finish();return
	else:b.accept("ingredient/field_tiles/basalt")
	await wait(10)
	if not verify(not b.visible and w.pilot.preferred=="basalt" and w.resume_recipe=="field_tiles","Scan from tile ingredient during a frame run"):finish();return
	await tap(KEY_C)
	verify(b.current().id=="field_tiles","Resume the next recipe while the previous one runs")
	w.open_recipe("field_seal")
	await wait(8)
	b.accept("aux")
	await wait(3)
	await capture("08-choose-silica")
	await tap(KEY_ENTER)
	verify(not b.visible and w.pilot.preferred=="silica" and w.resume_recipe=="field_seal","Next input and Confirm scan the second missing mineral")
	verify(w.pilot.cargo==held and w.ops.forge.get("escrow")==escrow and w.ops.forge.get("key")=="field_frame","Scanning never spends, collects or cancels")
	verify(w.pilot.pin==marker and w.pilot.checklist==tracked,"Scans keep both player pins")
	await tap(KEY_C)
	b.accept("ingredient/field_tiles/basalt")
	verify(b.visible and w.pilot.preferred=="silica","A stale ingredient from another recipe cannot change the scan")
	await wait(1120)
	verify(w.pilot.cargo.get("frame")==4 and w.ops.forge.is_empty(),"Original frame job completes exactly once")
	finish()
