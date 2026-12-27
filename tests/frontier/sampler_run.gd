extends "res://tests/frontier/field_run.gd"
## Ordinary field inputs, no grants or character position edits.
## LF_SAMPLER_SEAM=1 adds the long on-foot approach to an industrial outcrop.

func cut(d: Dictionary):
	var pos: Vector3 = d.pos
	var deep: bool = d.kind == "seam"
	if w.actor.position.distance_to(pos) > 4.:
		await face(pos)
		if not await walk(pos, 3.35): return false
	await face(pos + Vector3.UP * .48)
	await wait(12)
	if not verify(w._resource.get("id") == d.id, "Target " + d.id + " " + w.prompt): return false
	print("Deposit ", d.id, " direct sunlight ", w.geo.sun_visible(pos + Vector3.UP * .36, w.lighting.direction))
	if OS.get_environment("LF_SAMPLER_SAVE") == "1":
		await tap(KEY_F5)
		return verify(not shell.archive.read("quick").is_empty(), "Campaign save at the outcrop")
	var before: int = w.pilot.cargo.get(d.item, 0)
	var label := "20-seam" if deep else "10-sample"
	key(KEY_E, true)
	await wait(10)
	if not verify(w.hands.sampler != null and w.hands.sampler.visible, "Drew the B18"):
		key(KEY_E, false)
		return false
	await capture(label + "-1-throw")
	await wait(82 if deep else 13)
	verify(w.hands.sampler.extension > .35, "Corer out at " + str(w.mining_t))
	verify(w.hands.sampler._spray.multimesh.visible_instance_count > 0, "Ballistic cuttings")
	await capture(label + "-2-cut")
	for frame in 210:
		if w.pilot.cargo.get(d.item, 0) > before: break
		await wait()
	verify(w.pilot.cargo.get(d.item, 0) > before, "Recovered a sample")
	if d.amount != 0:
		await wait(6)
		verify(w.hands.sampler.visible and w.hands.sampler.extension < .02, "No stow between cuts")
		await capture(label + "-3-return")
	key(KEY_E, false)
	await wait(32)
	verify(not w.hands.sampler.visible, "Sampler stows after release")
	if not deep: await capture(label + "-4-stowed")
	return true


func exercise():
	var review := images
	images = false
	await cold()
	if OS.get_environment("LF_SAMPLER_RESUME") == "1":
		if verify(shell.menu.latest != "", "No saved outcrop"): await tap(KEY_ENTER)
		if not failures and await settle():
			w = shell.world
			images = review
			if verify(not w._resource.is_empty(), "Campaign resumed looking at deposit"):
				key(KEY_E, true)
				await wait(22)
				verify(w.hands.sampler.extension > .35, "Cut after resume")
				await capture("10-sample-2-cut")
				key(KEY_E, false)
		finish()
		return
	seed(48211)
	if not await fresh():
		finish()
		return
	images = review
	w = shell.world
	if OS.get_environment("LF_SAMPLER_LAMP") == "1":
		await tap(KEY_F)
		verify(w.pilot.lamp, "Helmet light")
	key(KEY_G, true)
	await wait(18)
	await tap(KEY_1 + w.wheel.ORES.find("ore"))
	key(KEY_G, false)
	await wait(5)
	if verify(not w.returns.is_empty(), "Find ore") and await cut(w.returns[0]):
		if OS.get_environment("LF_SAMPLER_SEAM") == "1":
			var nearest: Array = w.geo.nearest("ore", w.actor.position, 1, "seam")
			if verify(not nearest.is_empty(), "Find industrial ore"):
				print("Seam approach ", w.actor.position.distance_to(nearest[0].pos))
				await cut(nearest[0])
	finish()
