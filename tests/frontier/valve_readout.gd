extends "res://tests/frontier/panel_metrics.gd"
## Isolated field fixture. Utility placement and low starting reserve are supplied.
## Direct station access is supplied. Input connects and releases the hose.
func capture(label:String):
	if label in ["00-title","01-site","02-descent"]:return
	await super.capture(label)

func inspect_view(label:String,need:=[],absent:=[]):
	await wait(3)
	var r:=await sample_panel(label)
	var raw:=PackedStringArray()
	for text in r.texts:raw.append(text.s)
	var words:=" ".join(raw).to_lower()
	var v=w.visor
	var bounds:=Rect2(Vector2.ZERO,v.span).grow(1.)
	for word in need:verify(word.to_lower() in words,label+" visible "+word)
	for word in absent:verify(not word.to_lower() in words,label+" absent "+word)
	verify(not r.texts_past_right,label+" right margin")
	var dial:=Rect2(v.center-Vector2(80.,v.center.y*.52),Vector2(154.,v.center.y*.33))
	var windows:Array=v._windows.filter(func(box):return box.has_area())
	for i in windows.size():
		verify(not windows[i].intersects(dial),label+" leave the pressure dial clear "+str(windows[i]))
		verify(bounds.encloses(windows[i]),label+" panel within canvas "+str(windows[i]))
		for j in i:
			verify(not windows[i].intersects(windows[j]),label+" panels clear "+str(windows[i])+" and "+str(windows[j]))
	print("FIELD ",label," · walk ",w.return_walk.distance," m · air ",w.pilot.reserve," s · ",words)
	await capture(label)

func check_fill_time(station:int):
	var panel=preload("res://scripts/frontier/ui/life_panel.gd")
	var reserve:float=w.pilot.reserve
	var installed:int=w.pilot.tank
	for level in 3:
		w.pilot.tank=level
		for pair in [[false,[20,30,40]],[true,[5,8,10]]]:
			w.pilot.reserve=0.
			var estimate:String=panel.valve_note(w,station,pair[0])
			verify(estimate.contains("·   %d s to full"%pair[1][level]),"Empty tank "+str(level)+" · "+estimate)
			w.pilot.reserve=w.pilot.capacity()-.25
			verify(panel.valve_note(w,station,pair[0]).contains("·   1 s to full"),"Round the final fraction up")
			w.pilot.reserve=w.pilot.capacity()
			verify(panel.valve_note(w,station,pair[0])=="Suit tank full","Full tank does not ask to connect")
	w.pilot.tank=installed
	w.pilot.reserve=reserve

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	var v=w.visor
	v.interface_scale=1. if "--standard" in OS.get_cmdline_user_args() else 1.25
	v.contrast=true
	v.caption_scale=1.45
	v.subtitles=true
	var f:Dictionary=w.geo.nearest("frost",w.actor.position,1,"frost")[0]
	var part:Dictionary=w.works.snap("oxy_station",f.pos,0,false,0)
	w.pilot.cargo=w.works.proposal([part]).cost.duplicate()
	var station:int=w.next_id
	var reason:String=w.works.place([part])
	if not verify(reason=="","Place station "+reason):finish();return
	w.pilot.reserve=231.
	await wait(70)
	var valve:Vector3=w.net_view.valve_at(station)
	verify(valve.is_finite(),"Instrument has a physical valve")
	# From the back of the station the gauge and hose are out of view.
	var centre:Vector3=w.net.machines[station].pos+Vector3.UP
	w.actor.warp(centre+Vector3.BACK*3.6)
	await wait(75)
	await face(centre)
	await wait(10)
	verify(not w.survival.at_valve(station) and w._target==station,"The back panel can be inspected outside hose reach")
	verify("Valve on far side" in w.prompt and " m" in w.prompt,"Direct the player to the other side of the station")
	verify(not w.prompt.begins_with(w.controls.hint("use")+"   "),"Do not advertise an unavailable connection")
	await inspect_view("01-around",["Valve on far side","Inspect"],["Connect suit"])
	await tap(KEY_E)
	verify(w.survival.station==0 and "far side" in v.headline,"An early press repeats the direction and leaves the hose free")
	v.radio_t=0.
	# Place a standing engineer two metres from the coupling. The following
	# camera input and field control checks exercise the real contact survey.
	w.actor.warp(valve+Vector3.FORWARD*1.9)
	await wait(75)
	await face(valve)
	# Use one complete 0.13 s aim survey after the last mouse movement.
	# This is ordinary simulation time, with full exposure and no state overrides.
	await wait(9)
	v.radio("There is enough ice here. Stop beside the valve and keep the suit hose connected while you fill the tank.",8.)
	verify(w.survival.at_valve(station) and w._target==station,"Normal movement reaches the physical coupling")
	check_fill_time(station)
	await inspect_view("02-arrival",["Connect suit","Low oxygen","enough ice"],["Valve   ~","Reach the valve","Valve on far side"])
	w.pilot.preferred="ore"
	w.scan()
	await inspect_view("02a-scan",[w.item("ore"),"Connect suit","Low oxygen","enough ice"],["Reach the valve"])
	var before:float=w.pilot.reserve
	await tap(KEY_E)
	await wait(175)
	verify(w.survival.station==station,"Input attached the hose")
	var seconds:=ceili((w.pilot.capacity()-w.pilot.reserve)/45.)
	var note:String=preload("res://scripts/frontier/ui/life_panel.gd").valve_note(w,station,false)
	verify(note=="Stay at the valve   ·   %d s to full"%seconds,"Live hand fill shows the remaining time")
	await inspect_view("03-pumping",["Disconnect suit","Stay at the valve","s to full"],["Valve   ~","Low oxygen","Reach the valve"])
	await tap(KEY_E)
	var kept:float=w.pilot.reserve
	await wait(100)
	verify(w.survival.station==0 and kept>before+120. and absf(kept-w.pilot.reserve-100./60.)<.1,"Early disconnect preserves oxygen")
	v.radio_t=0.
	await inspect_view("04-released",["Connect suit"],["Valve   ~"])
	# Finish a fill between ordinary aim updates. The first released frame
	# must agree with the actual hose even when the view is unchanged.
	w.pilot.reserve=w.pilot.capacity()-2.
	await tap(KEY_E)
	for i in 40:
		if not w.survival.station:break
		await wait()
	verify(w.survival.station==0 and w.pilot.reserve>w.pilot.capacity()-.5,"Automatic valve release")
	verify(w._target==station and w.prompt==w.controls.hint("use")+"   Connect suit","Released valve action in the first visible frame")
	finish()
