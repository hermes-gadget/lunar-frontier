extends "res://tests/frontier/interface.gd"
## Controlled First Breath inventory. All reads and mutations use the live book.
func exercise():
	await cold()
	seed(48211)
	if not await fresh():
		finish()
		return
	w=shell.world
	w.survival.select_project("hearth")
	var b=w.book
	if OS.has_environment("LF_UI_SCALE"):
		b.interface_scale=clampf(OS.get_environment("LF_UI_SCALE").to_float(),.75,1.25)
	w.pilot.cargo={"frame":1,"plate":2}
	w.open_recipe("field_seal")
	await wait(8)
	await capture("01-seals")
	if images:print("Craft viewport ",root.size,"   scale ",b.interface_scale,"   layout ",b.span)
	verify(b.current().id=="field_seal" and b.current().details.missing=={"basalt":1,"silica":1},"Both ingredients individually missing")
	if images:
		if not await click("ingredient/field_seal/silica"):finish();return
	else:b.accept("ingredient/field_seal/silica")
	verify(not b.visible and w.pilot.preferred=="silica" and w.resume_recipe=="field_seal","Scan second ingredient without changing craft")
	await tap(KEY_C)
	await wait(8)
	verify(b.page=="craft" and b.current().id=="field_seal","Resume selected recipe")
	w.make_cache({"silica":1,"basalt":1},w.actor.position+Vector3.BACK)
	var cache:Dictionary=w.caches.values().back()
	b.rebuild()
	await capture("02-collect")
	verify(b.current().verb=="Collect missing" and b.current().details.collect.parts=={"basalt":1,"silica":1},"Collection previews only ingredients")
	var pos:Vector3=cache.pos
	cache.pos+=Vector3.RIGHT*20.
	b.accept("")
	verify(cache.stock.size()==2 and not w.pilot.cargo.has("silica") and w.ops.forge.is_empty(),"Stale source cannot spend")
	cache.pos=pos
	b.rebuild()
	b.accept("")
	verify(w.pilot.cargo.get("silica",0)==1 and w.pilot.cargo.get("basalt",0)==1 and w.ops.forge.is_empty(),"Collect without starting a recipe")
	await capture("03-ready")
	b.accept("")
	verify(w.ops.forge.get("key")=="field_seal","Separate confirmation purchases one run")
	b.close()
	w.ops.step(40.)
	w.ops.receipt={}
	await tap(KEY_I)
	for i in b.rows.size():
		if b.rows[i].id=="stack/frame":
			b.choose(i)
			break
	await capture("04-pack")
	verify(b.current().details.get("goal",0)==4 and b.current().aux.begins_with("Drop"),"Tracked frame and secondary drop")
	b.accept("")
	verify(b.page=="craft" and b.current().id=="field_frame" and w.pilot.cargo.frame==1,"Inspect from pack cannot spend")
	b.back()
	b.accept("aux")
	verify(b.current().aux.begins_with("Confirm") and w.pilot.cargo.frame==1,"Review drop")
	b.accept("aux")
	verify(not w.pilot.cargo.has("frame"),"Explicit secondary confirmation drops one")
	w.open_recipe("field_regulator")
	await wait(8)
	await capture("05-three-inputs")
	finish()
