extends "res://tests/frontier/tow.gd"
## Review High views without re-running an entire Low drive on the CPU
## renderer. The Low pass saves the paid rig, moving turn and stop from the
## graphical tow test. Copy one slot unmodified to a fresh quick-save profile.
const SHOTS:={"03-stowed":"slot1","04-turn":"slot2","05-halt":"slot3"}

func capture(label:String)->void:
	if label=="00-title":
		RenderingServer.render_loop_enabled=false
		return
	if "--record" in OS.get_cmdline_user_args():
		if label in SHOTS:
			verify(shell.archive.save(SHOTS[label],w.snapshot(),w.sector(),w.visor.order),"Save rig at "+label)
	else:
		RenderingServer.render_loop_enabled=images
		for i in 3:await RenderingServer.frame_post_draw
	await super.capture(label)
	if label=="06-aft":
		if not verify(w.visor._windows.size()>=4,"Cab instruments drawn"):return
		var display:=Rect2(w.visor.span*Vector2(.68,.78),w.visor.span*Vector2(.32,.22))
		for rect in w.visor._windows:
			verify(not display.intersects(rect),"Dashboard clear of cab controls")
	RenderingServer.render_loop_enabled=false

func exercise()->void:
	if not verify(images,"Graphical rover stills"):finish();return
	if "--record" in OS.get_cmdline_user_args():
		await super.exercise()
		return
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	var f=w.freight
	truck=f.vehicle
	if not verify(f.carrier and f.carrier.paid and f.cargo.get("ore")==250,"Paid Outrider and 2,000 kg load"):finish();return
	await wait(3)
	print("RIG ",w.quality,"    ",root.size,"    ",f.carrier.payload," kg")
	if f.driving:
		if not verify(f.chase,"Restore external camera"):finish();return
		if f.rover.speed_mps>.6:
			if verify(absf(f.carrier.bend())>.05,"Articulated turn"):await capture("04-turn")
		else:
			if not await reverse_lens():verify(false,"Rear view on High")
	else:
		if verify(f.carrier.payload==900. and w._target==truck,"Inspect fully loaded trailer"):await capture("03-stowed")
	finish()
