extends "res://tests/frontier/packing.gd"
## Review instrument legibility independently of the profile's accessibility
## and control preferences. All changes are local to this temporary session.
func plate(name:String)->void:
	await wait(4)
	await capture(name)
	if not images:return
	var v:Control=w.visor
	var bounds:=Rect2(Vector2.ZERO,v.span)
	for i in v._windows.size():
		var a:Rect2=v._windows[i]
		if not a.has_area():continue
		verify(bounds.encloses(a),name+" within display "+str(a))
		for j in i:
			var b:Rect2=v._windows[j]
			if b.has_area():verify(not a.intersects(b),name+" overlaps "+str(a)+" and "+str(b))

func readouts()->bool:
	var cabin:bool=w.actor.comfortable
	if cabin or w.freight.riding:
		await plate("01-interior")
		if cabin:
			if not verify(w.visor._cabin().get("safe",false),"Instrument reads actual room pressure"):return false
		return true
	await look(-.79,-.12)
	await plate("01-walk")
	await tap(KEY_G)
	await wait(19)
	await plate("02-search")
	w.pilot.checklist={"design":"assembly_hall","n":1}
	w.visor.guidance=2
	w.visor.radio("We have pressure at the airlock. I will check the pumps, then head to the survey post on the ridge.")
	await wait(24)
	if not verify(not w.visor._shown.is_empty(),"Packing list in the visor"):return false
	w.visor.interface_scale=1.50
	w.visor.caption_scale=1.5
	await plate("03-caption")
	w.visor.interface_scale=1.
	w.visor.caption_scale=1.
	w.visor.radio_t=0.
	w.visor.duration=0.
	for idx in range(1,11):w.pilot.hotbar[idx%10]=["hearth","deck","battery","solar","junction","press","airlock","room","depot","digger"][idx%10]
	await plate("04-slots")
	await tap(KEY_5)
	if not verify(w.work.kind=="press","Select saved slot with keyboard"):return false
	await plate("05-tool")
	w.visor.contrast=true
	w.visor.interface_scale=1.5
	await plate("06-contrast")
	await tap(KEY_ESCAPE)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	if not verify(w.book.page=="inventory" and w.book.visible,"Controller pack shortcut"):return false
	await pad(JOY_BUTTON_B)
	await plate("07-controller")
	return true

func exercise():
	if not await join_campaign():finish();return
	await close_leg(await readouts(),false)
