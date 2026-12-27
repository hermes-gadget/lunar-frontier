extends "res://tests/frontier/settler.gd"
## Replay with the normal campaign checkpoint from rollout. The survey and
## marker are chosen from the actual map while the pilot is on foot.
func aft_view(held:bool)->void:
	var input:=InputEventJoypadButton.new()
	input.button_index=JOY_BUTTON_B
	input.pressed=held
	event(input)
	await wait(22)

func run()->bool:
	if not verify(w.freight.driving,"Start seated"):return false
	await tap(KEY_E)
	await wait(40)
	if not verify(not w.freight.riding,"Park at base"):return false
	key(KEY_G,true)
	await wait(20)
	await tap(KEY_1+w.wheel.ORES.find("ice"))
	key(KEY_G,false)
	await wait(10)
	if not verify(w.returns.size()>0 and w.returns[0].item=="ice","Ice survey"):return false
	if not verify(w.visor.duration>0.,"Survey prompt active before reading the atlas"):return false
	await tap(KEY_M)
	if not verify(w.visor.duration<=0.,"Reading the map retires the survey shortcut"):return false
	await wait(6)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(not w.pilot.pin.is_empty() and w.pilot.pin.get("item")=="ice","Pin ice"):return false
	await capture("01-map")
	if w.map.visible:await tap(KEY_ESCAPE)
	var rover:int=w.freight.vehicle
	await face(w.works.sites[rover].pos+Vector3.UP*1.5)
	await wait(15)
	await tap(KEY_E)
	if not verify(w.book.visible and w.book.page=="vehicle","Reopen rover"):return false
	if not await pick("board"):return verify(false,"Board rover")
	await wait(70)
	var a:Dictionary=w.visor.route_target()
	if not verify(w.freight.driving and not a.is_empty() and a.range>600.,"Destination in cockpit"):return false
	if images:
		var console=w.freight.console
		if not verify(console._pilot.get_node("Units").text=="KM/H","Dashboard and visor use km/h"):return false
		console._dial(4.)
		verify(console._speed.text=="+14.4","Match forward speed on both instruments")
		console._dial(-2.)
		verify(console._speed.text=="-7.2","Match reversing speed on both instruments")
		console._dial(w.freight.rover.forward_mps)
	await capture("02-cockpit")
	if images:
		var rig=w.freight.console
		var map=rig.console
		verify(w.visor._using_dash,"Use the physical speedometer in the default seating position")
		if not verify(rig._plot_face.visible and map.refreshes>0 and map._fix.is_finite(),"Atlas target on starboard display"):return false
		verify(absf(map._remaining-a.range)<.5 and map.project(map._at).distance_to(map.ORIGIN)<.01,"Cab, compass and chassis agree")
		verify(map._nearby.size()>0,"Draw the surrounding workshop")
		await aft_view(true)
		if not verify(rig.rear_active and not rig._plot_face.visible,"Rear camera takes over from the chart"):return false
		var count:int=map.refreshes
		await capture("02-rear")
		await wait(18)
		verify(map.refreshes==count,"No map draws under the rear view")
		await aft_view(false)
		if not verify(rig._plot_face.visible and map.refreshes>count,"Forward display resumes"):return false
	await tap(KEY_V)
	var clock:int=w.freight.console.console.refreshes if images else 0
	await wait(230)
	if images:verify(clock==w.freight.console.console.refreshes,"No chart redraws while driving in chase")
	var b:Dictionary=w.visor.route_target()
	if not verify(absf(b.range-a.range)<.15 and absf(b.bearing-a.bearing)<.1,"Chase camera does not move the target"):return false
	await capture("03-chase")
	if images:verify(not w.visor._using_dash,"Visor speed returns in chase view")
	w.report("Cabin test","Keep non-survey messages visible")
	await tap(KEY_M)
	await tap(KEY_ESCAPE)
	if not verify(w.visor.duration>0. and w.visor.headline=="Cabin test","Atlas keeps unrelated notices"):return false
	if not verify(w.visor.route_target().pos==a.pos,"Keep bearing after map roundtrip"):return false
	if not await reload():return false
	await wait(30)
	if not verify(w.visor.route_target().pos==a.pos,"Restore destination during drive"):return false
	await tap(KEY_M)
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_B)
	await wait(18)
	if images:
		await tap(KEY_V)
		await wait(30)
		verify(not w.freight.console.console._fix.is_finite(),"Clear removed target on mounted display")
	return verify(w.visor.route_target().is_empty(),"Clearing map pin removes guidance")

func exercise():
	if not await join_campaign():
		finish()
		return
	await close_leg(await run(),false)
