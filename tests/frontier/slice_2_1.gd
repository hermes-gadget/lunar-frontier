extends "res://tests/frontier/interface.gd"
## M1 representative slice captures for the 2.1 interface work: landing HUD,
## Build, Craft, Pack, one machine faceplate and one dense late-game screen.
## Run with a disposable LF_PROFILE under /tmp and LF_FRAMES set, e.g.
##   LF_PROFILE=$(mktemp -d /tmp/lf-slice-XXXXXXXX) LF_FRAMES=/tmp/slice-low \
##     tools/lf --fixed-fps 60 --rendering-method gl_compatibility \
##     --resolution 1280x720 -s tests/frontier/slice_2_1.gd
## Headless runs still traverse the same screens without writing images.
const Scenario:=preload("res://scripts/profiling/scenarios.gd")

func exercise():
	await cold()
	seed(48211)
	if not await fresh():
		finish()
		return
	w=shell.world
	var ui_env:=OS.get_environment("LF_UI_SCALE")
	if ui_env!="":w.visor.interface_scale=float(ui_env)
	await wait(24)
	# Fresh landing: the introduction wins before any survey attempt.
	if not verify(first_open()=="Build your first shelter","Fresh landing opens on the introduction   "+first_open()):return
	await capture("01-visor-landing")
	# Scenery without a deposit: no contextual offer.
	await face(w.actor.position+Vector3(0,40,0))
	await wait(20)
	if not verify(w.prompt=="","Scenery offers no action   "+w.prompt):return
	await capture("01l-visor-scenery")
	# The contextual action under the aim, at a surveyed deposit.
	w.pilot.preferred="ore"
	w.wheel.seam=false
	w.scan()
	for i in 200:
		if not w.returns.is_empty():break
		await wait(2)
	if not w.returns.is_empty():
		var dp:Dictionary=w.returns[0]
		# First stand off ~15 m so the single focused contact is in view.
		var away:Vector3=w.actor.position-dp.pos
		away.y=0.
		if away.length()<1.:away=Vector3(1,0,0)
		w.actor.warp(dp.pos+away.normalized()*15.+Vector3.UP*.12)
		await face(dp.pos+Vector3.UP*.2)
		await wait(30)
		await capture("01b-visor-focus")
		# Switch to another return through the survey selector, then turn away.
		var other:Dictionary={}
		for d in w.returns:
			if not is_same(d.id,dp.id):other=d
		if not other.is_empty():
			await tap(KEY_M)
			await wait(8)
			w.map._layer(0)
			await wait(4)
			for i in w.map.rows.size():
				var row:Dictionary=w.map.rows[i]
				var rp:Dictionary=row.get("pin",{})
				if rp.get("kind","") in ["sample","seam","rare"] and not is_same(rp.get("id"),dp.id):
					w.map._track(i)
					break
			await wait(6)
			if not w.focus.is_empty():other=w.focus.duplicate()
			await capture("01b1-selector-survey")
			await tap(KEY_ESCAPE)
			await wait(8)
			var back:Vector3=w.actor.position-other.pos
			back.y=0.
			if back.length()<1.:back=Vector3(1,0,0)
			await face(w.actor.position+back.normalized()*8.+Vector3.UP*.2)
			await wait(24)
			await capture("01b2-visor-select-away")
			# Go to the selected site: approach, then arrive.
			var to_b:Vector3=w.actor.position-other.pos
			to_b.y=0.
			if to_b.length()<1.:to_b=Vector3(1,0,0)
			w.actor.warp(other.pos+to_b.normalized()*6.+Vector3.UP*.12)
			await face(other.pos+Vector3.UP*.2)
			await wait(10)
			await capture("01b3-visor-approach-b")
			await walk(other.pos,3.35)
			await face(other.pos+Vector3.UP*.48)
			await wait(12)
			await capture("01b4-visor-arrived-b")
			# Hold to depletion at the selected site, then scan again.
			key(KEY_E,true)
			for i in 2000:
				if w.prompt=="":break
				await wait(1)
			key(KEY_E,false)
			await wait(8)
			verify(w.prompt=="","Depleted sample offers no hold   "+w.prompt)
			await capture("01b6-visor-depleted")
			w.scan()
			await wait(30)
			await capture("01b7-visor-rescan")
			# Back to the first site, followed again.
			w.focus=dp.duplicate()
			w.actor.warp(dp.pos+away.normalized()*15.+Vector3.UP*.12)
			await face(dp.pos+Vector3.UP*.2)
			await wait(16)
			await capture("01b5-visor-focus-a")
		await walk(dp.pos,3.35)
		await face(dp.pos+Vector3.UP*.48)
		await wait(20)
		verify(w.prompt!="","Mine prompt in view")
		await capture("01c-visor-prompt")
		await wait(30)
		await capture("01d-visor-prompt-hold")
		# A large caption with the action still offered, then after it clears.
		w.visor.radio("FIRST BREATH   ·   The seam is breccia, not regolith. Keep the reticle on the sample and hold to extract.",6.)
		await wait(8)
		await capture("01m-caption-action")
		var clash:=false
		var seen:Array=w.visor._windows
		for i in seen.size():
			for j in range(i+1,seen.size()):
				if seen[i].intersects(seen[j]):
					clash=true
					print("CLASH ",seen[i]," ",seen[j])
		verify(not clash,"Visor panels do not overlap with a caption showing")
		# The caption expires on its own and the action is restored.
		await wait(400)
		verify(w.visor.radio_t<=0.,"Caption expires without help")
		verify(w.prompt!="","Action returns after the caption")
		await capture("01n-caption-released")
		# The largest caption setting, same action on screen.
		w.visor.caption_scale=1.45
		w.visor.radio("FIRST BREATH   ·   The seam is breccia, not regolith. Keep the reticle on the sample and hold to extract.",6.)
		await wait(8)
		await capture("01o-caption-max")
		clash=false
		seen=w.visor._windows
		for i in seen.size():
			for j in range(i+1,seen.size()):
				if seen[i].intersects(seen[j]):
					clash=true
					print("CLASH ",seen[i]," ",seen[j])
		verify(not clash,"Visor panels do not overlap at the largest caption size")
		w.visor.notify("Cannot place","Blocked by the pod",4.)
		await wait(8)
		await capture("01r-warning-max-caption")
		w.visor.duration=0.
		w.visor.radio_t=0.
		w.visor.caption_scale=1.
		await wait(6)
		# An urgent warning, a queued routine notice and the live action together.
		w.visor.notify("Cannot place","Blocked by the pod",3.)
		w.visor.notify("Pack full","Make room",2.)
		w.visor.radio("FIRST BREATH   ·   The seam is breccia, not regolith. Keep the reticle on the sample and hold to extract.",5.)
		await wait(10)
		await capture("01p-warning-notice-caption")
		await wait(240)
		await capture("01q-notice-released")
		# A real hold on the sample: ring, binding and per-unit time.
		key(KEY_E,true)
		for i in 26:await wait(1)
		await capture("01e-visor-hold")
		for i in 120:
			if w.pilot.cargo.get("ore",0)>0:break
			await wait(1)
		key(KEY_E,false)
		await wait(8)
		await capture("01f-visor-mined")
		# Break a hold by looking away: the target is lost, with the reason.
		key(KEY_E,true)
		for i in 14:await wait(1)
		w.actor.warp(dp.pos+away.normalized()*12.+Vector3.UP*.12)
		for i in 8:await wait(1)
		await capture("01g-visor-interrupt")
		key(KEY_E,false)
		await walk(dp.pos,3.35)
		await face(dp.pos+Vector3.UP*.48)
		await wait(16)
		# A full pack refuses the sample and says what to do.
		w.pilot.cargo={"ore":400}
		await wait(6)
		key(KEY_E,true)
		for i in 70:await wait(1)
		key(KEY_E,false)
		await wait(6)
		await capture("01h-visor-pack-full")
		# A hand-mined seam: the prompt must state 3.25 s per unit.
		w.pilot.cargo={"ore":2}
		w.wheel.seam=true
		w.scan()
		for i in 240:
			if not w.returns.is_empty():break
			await wait(2)
		if not w.returns.is_empty() and w.returns[0].get("kind","")=="seam":
			var sp:Dictionary=w.returns[0]
			var sb:Vector3=w.actor.position-sp.pos
			sb.y=0.
			if sb.length()<1.:sb=Vector3(1,0,0)
			w.actor.warp(sp.pos+sb.normalized()*6.+Vector3.UP*.12)
			await face(sp.pos+Vector3.UP*.2)
			await wait(16)
			await walk(sp.pos,3.35)
			await face(sp.pos+Vector3.UP*.48)
			await wait(16)
			await capture("01i-seam-prompt")
			key(KEY_E,true)
			for i in 30:await wait(1)
			await capture("01j-seam-hold")
			key(KEY_E,false)
			await wait(6)
		# A seam that needs a machine: the offer names the extractor, not a hold.
		w.pilot.preferred="ice"
		w.scan()
		for i in 240:
			if not w.returns.is_empty():break
			await wait(2)
		if not w.returns.is_empty() and not w.net.hand_mineable(w.returns[0].get("item","")):
			var ep:Dictionary=w.returns[0]
			var eb:Vector3=w.actor.position-ep.pos
			eb.y=0.
			if eb.length()<1.:eb=Vector3(1,0,0)
			w.actor.warp(ep.pos+eb.normalized()*6.+Vector3.UP*.12)
			await face(ep.pos+Vector3.UP*.2)
			await wait(16)
			await walk(ep.pos,3.35)
			await face(ep.pos+Vector3.UP*.48)
			await wait(16)
			await capture("01k-extractor-prompt")
		w.wheel.seam=false
		w.pilot.preferred="ore"
	if OS.get_environment("LF_SLICE_VISOR")!="":
		finish()
		return
	await tap(KEY_B)
	await wait(8)
	await capture("02-build")
	# Every material row is a way in to the part: it opens the field recipe that makes it.
	if w.book.page=="build":
		w.book.accept("cost/seal")
		await wait(8)
		verify(w.book.page=="craft" and w.book.current().id=="field_seal","A material row opens its field recipe")
		w.book.back()
		await wait(6)
	await tap(KEY_ESCAPE)
	await wait(4)
	await tap(KEY_C)
	await wait(8)
	await capture("03-craft")
	# Supplied pack (test fixture): the ready, making and batch states.
	w.pilot.cargo.ore=7
	await tap(KEY_ESCAPE)
	await tap(KEY_C)
	await wait(8)
	await capture("03b-craft-ready")
	# Surplus stock: after this batch a further frame is still affordable.
	w.pilot.cargo.ore=12
	await tap(KEY_ENTER)
	await wait(12)
	await capture("03c-craft-making")
	await tap(KEY_E)
	await wait(4)
	await tap(KEY_E)
	await wait(4)
	await tap(KEY_E)
	await wait(6)
	await capture("03d-craft-batch")
	await tap(KEY_E)
	# Hold until a run lands: the contact frame of the press, then mid-stroke.
	for i in 800:
		if w.ops.strike>0.:break
		await wait(1)
	await capture("03c3-craft-contact")
	await wait(220)
	await capture("03c2-craft-midstroke")
	# Move to the Batch tab before the last run lands: its receipt must stay put.
	await tap(KEY_E)
	await wait(4)
	await tap(KEY_E)
	await wait(4)
	await tap(KEY_E)
	await wait(4)
	for i in 1600:
		if not w.ops.receipt.is_empty():break
		await wait(1)
	await capture("03e-batch-contact")
	for i in 40:
		if not w.ops.strike>0.:break
		await wait(1)
	await capture("03e2-batch-released")
	# Confirm on the Batch receipt returns to the recipes and never spends.
	await tap(KEY_ENTER)
	await wait(8)
	await capture("03f-craft-reviewed")
	# One more run completes the Hearth's four frames.
	await tap(KEY_ENTER)
	await wait(8)
	for i in 700:
		if not w.ops.receipt.is_empty():break
		await wait(1)
	await capture("03g-craft-complete")
	await tap(KEY_ENTER)
	await wait(8)
	await capture("03h-craft-return-build")
	# Goal-completing seals: the same receipt on a two-run batch of pairs.
	w.pilot.cargo={"basalt":4,"silica":4}
	await tap(KEY_ESCAPE)
	await wait(4)
	await tap(KEY_C)
	await wait(8)
	for i in w.book.rows.size():
		if "seal" in w.book.rows[i].id:
			w.book.choose(i)
			break
	await wait(4)
	await capture("03i-craft-seals-quote")
	await tap(KEY_ENTER)
	await wait(8)
	await tap(KEY_E)
	await wait(4)
	await tap(KEY_E)
	await wait(4)
	await tap(KEY_E)
	await wait(4)
	for i in 900:
		if not w.ops.receipt.is_empty():break
		await wait(1)
	await capture("03j-batch-seals-contact")
	for i in 40:
		if not w.ops.strike>0.:break
		await wait(1)
	await capture("03j2-batch-seals-released")
	await tap(KEY_ENTER)
	await wait(8)
	await capture("03j3-batch-seals-destination")
	# A single run: its only strike lands as the receipt settles.
	w.pilot.cargo={"ore":2}
	await tap(KEY_ESCAPE)
	await wait(4)
	await tap(KEY_C)
	await wait(8)
	w.book.change_tab(1)
	await wait(4)
	for i in w.book.rows.size():
		if w.book.rows[i].id=="field_frame":
			w.book.choose(i)
			break
	while w.book.quantity()>1:w.book.adjust(-1)
	await wait(4)
	await capture("03k-craft-single-quote")
	await tap(KEY_ENTER)
	await wait(8)
	for i in 700:
		if w.ops.strike>0. and w.ops.strike_key=="field_frame":break
		await wait(1)
	await capture("03l-craft-single-contact")
	for i in 30:
		if not w.ops.strike>0.:break
		await wait(1)
	await capture("03m-craft-single-receipt")
	await tap(KEY_ESCAPE)
	await wait(4)
	await tap(KEY_I)
	await wait(8)
	await capture("04-pack")
	await tap(KEY_ESCAPE)
	await wait(4)
	close_leg(true,false)


func first_open()->String:
	for c in w.career._checks:
		if not c.get("done",false):return str(c.get("title",""))
	return ""
