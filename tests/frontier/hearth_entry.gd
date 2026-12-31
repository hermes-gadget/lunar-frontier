extends "res://tests/frontier/first_light.gd"
## Regression for the Landing Bench 606183 save. Establish the known site and
## kit directly, then cross the apron, both hatches and cabin on actual inputs.
## Pass --retained to use a disposable copy of Manual 01 in the quick slot.
const Approach:=preload("res://scripts/frontier/hab/approach.gd")
const Manifest:=preload("res://scripts/frontier/sim/manifest.gd")
var w:Node

func _entry_order(label:String)->void:
	var current:String=w.pilot.project
	w.pilot.project="hearth"
	w.book.open("desk")
	verify(w.book.rows.any(func(e):return e.id=="ramp" and e.note==label and e.verb=="Mark ramp"),"Orders reflects the actual position · "+label)
	w.book.close()
	w.pilot.project=current

func _cabin_notice(pump:int)->void:
	var v=w.visor
	var scale:float=v.interface_scale
	var capturing:bool=v.capturing
	var size:Vector2i=root.size
	var focus:Dictionary=w.focus
	var prior:Dictionary=w.pilot.pin
	var reserve:float=w.pilot.reserve
	var running:bool=w.is_physics_processing()
	w.set_physics_process(false)
	root.size=Vector2i(960,540)
	v.interface_scale=1.25
	v.capturing=true
	w.focus={"id":"entry-ore","kind":"sample","item":"ore","pos":w.actor.position+Vector3.RIGHT*94.}
	w.pilot.pin={"id":pump,"name":"Oxygen station","pos":w.net_view.valve_at(pump)}
	w.pilot.reserve=72.
	v.duration=0.
	v.notify("Breathable",w.survival.stow_note())
	v.queue_redraw()
	await process_frame
	await process_frame
	var words:=PackedStringArray()
	for t in v.cap_texts:words.append(t.s)
	var text:=" ".join(words)
	verify(text.count("Refill needs water and power")==1 and "Suit 8%" in text and "Suit stowed" not in text,"Show only the live dry dock warning on entry")
	verify("AIR" in text and "SUIT" in text and "Mark valve" in text,"Keep room air, suit status and the next action distinct")
	verify("Sample" in text and "Pin   ·   Oxygen station" in text,"Keep both bearings at 960 × 540 and 125%")
	for i in v._windows.size():
		for j in i:
			verify(not v._windows[i].intersects(v._windows[j]),"Keep cabin warnings clear of the compass, bearings and controls")
	w.focus={}
	w.pilot.pin={}
	v.notify("Solar event approaching","Seek shelter")
	v.queue_redraw()
	await process_frame
	await process_frame
	verify(v.cap_texts.any(func(t):return t.s=="Solar event approaching"),"A dock warning cannot suppress an urgent notice")
	v.duration=0.
	v.notify("Breathable",w.survival.stow_note())
	w.pilot.reserve=450.
	v.queue_redraw()
	await process_frame
	await process_frame
	verify(v.cap_texts.any(func(t):return "Suit stowed" in t.s),"Retain the entry notice without a low-air warning")
	v.duration=0.
	v.capturing=capturing
	v.interface_scale=scale
	root.size=size
	w.pilot.reserve=reserve
	w.pilot.pin=prior
	w.focus=focus
	w.set_physics_process(running)

func _empty_suit(home:int)->void:
	var saved:float=w.pilot.reserve
	var prior:Dictionary=w.pilot.pin
	var ready:Dictionary=w.net.machines[home]
	var held_power:bool=ready.powered
	var old_era:int=w.career.era
	var original:Dictionary=w.pilot.cargo.duplicate()
	var fitting:bool=w.pilot.emergency
	var old_air:float=ready.life.oxygen
	var route=w.return_walk
	var b=w.book
	var strip=w.visor.exposure
	var frost:Dictionary=w.geo.nearest("frost",w.actor.position,1,"frost").front()
	var dock:Dictionary=w.works.snap("oxy_station",frost.pos,0,false,0)
	var pump:int=w.works._install(dock)
	w.on_constructed([pump])
	w.works.step(20.)
	var station:Dictionary=w.net.machines[pump]
	station.powered=false
	ready.powered=false
	route.update(w,true)
	await _cabin_notice(pump)
	ready.powered=held_power
	w.pilot.reserve=153.
	route.update(w,true)
	var warning:Dictionary=strip.read(w)
	verify("Suit 17%" in warning.get("title","") and "Refill needs water" in warning.title,"Warn before the pilot leaves a dry cabin")
	verify("Mark valve" in warning.get("action","") and w.pilot.pin==prior,"Offer a refill direction without stealing the current pin")
	verify(route.id==home and route.safe and not route.valve,"A dry shelter remains a valid emergency destination")
	verify(route.refill.get("id")==pump and route.refill.manual and route.refill.pos==w.net_view.valve_at(pump),"Pack chooses the exact hand-powered coupling")
	w.pilot.reserve=0.
	warning=strip.read(w)
	verify("Suit empty" in warning.get("title","") and "Airlock drains health" in warning.action and "Health" not in warning.title,"The cabin is safe but the lock uses suit air")
	w.career.era=3
	w.pilot.cargo.oxygen_pack=1
	ready.powered=false
	route.update(w,true)
	verify(not w.survival.can_fit_cartridge() and "Mark valve" in strip.read(w).action,"An unfittable oxygen pack cannot hide a working valve")
	b.open("inventory")
	if not b.tab:b.change_tab(1)
	var row:int=b.rows.find_custom(func(e):return e.id=="gas")
	if verify(row>=0,"Suit oxygen in Equipment"):
		b.choose(row)
		verify(b.current().verb=="Mark valve" and "will not cover" in b.current().description,"Do not promise the empty suit can cover the walk")
		b.accept()
		verify(not b.visible and w.pilot.pin.get("pos")==w.net_view.valve_at(pump) and w.pilot.reserve==0.,"A refill pin leads to the coupling without filling the tank")
	if b.visible:b.close()
	ready.powered=true
	route.update(w,true)
	verify(w.survival.can_fit_cartridge() and "Fit cartridge" in strip.read(w).action,"Fittings work at a powered dry dock")
	b.open("inventory")
	if not b.tab:b.change_tab(1)
	row=b.rows.find_custom(func(e):return e.id=="gas")
	if verify(row>=0 and b.rows[row].verb=="Fit cartridge","Equipment agrees with the dry dock warning"):
		b.choose(row)
		ready.powered=false
		b.accept()
		verify(w.pilot.cargo.get("oxygen_pack")==1 and not w.pilot.emergency,"A blackout during review preserves the cartridge")
	if b.visible:b.close()
	ready.powered=false
	station.tripped=true
	w.pilot.pin=prior
	verify(not route.mark_refill(w,pump) and w.pilot.pin==prior and not route.refill,"A tripped supplier loses its route before confirmation")
	verify("Airlock drains health" in strip.read(w).action and "Stay inside" in strip.read(w).action,"No working valve means stay inside")
	w.pilot.emergency=true
	verify("Release reserve" in strip.read(w).action and "Airlock drains health" in strip.read(w).action,"Release fitted oxygen before the dry airlock")
	w.pilot.emergency=fitting
	w.pilot.cargo=original
	w.career.era=old_era
	ready.powered=true
	ready.life.oxygen=90.
	route.update(w,true)
	verify(route.refill.get("id")==home and not route.refill.valve,"Stored oxygen can supply a powered dry cabin")
	ready.powered=false
	route.update(w,true)
	verify(route.refill.is_empty() and route.safe and "power" in strip.read(w).get("title",""),"The compressor still needs power")
	ready.powered=held_power
	ready.life.oxygen=old_air
	station.tripped=false
	w.pilot.reserve=saved
	w.pilot.pin=prior
	route.update(w,true)

func _hatch_look(id:int)->void:
	var v=w.visor
	var before:float=w.actor.yaw
	var target:Dictionary=w.hab.lock_control(id,w.actor.position).get("crossing",{})
	if not verify(target.get("label","")=="Walk into the cabin","An open inner hatch names the cabin"):return
	var old:Dictionary=w.focus
	var pin:Dictionary=w.pilot.pin.duplicate(true)
	# The live scanner retires contacts missing from the geological survey.
	# Follow a real remote sample through the crossing, including its ID.
	var samples:Array=w.geo.nearest("ore",w.actor.position,16,"sample")
	var remote:int=samples.find_custom(func(d):return w.actor.position.distance_to(d.pos)>25.)
	if not verify(remote>=0,"Find a real sample beyond the contact outline"):return
	var reading:Dictionary=samples[remote].duplicate(true)
	w.focus=reading.duplicate(true)
	var capture_text:bool=v.capturing
	v.capturing=true
	for side in [1.,-1.,0.]:
		var mouse:=InputEventMouseMotion.new()
		mouse.relative=Vector2((w.actor.yaw-(before+side*PI*.5))/w.controls.mouse_gain,0)
		mouse.screen_relative=mouse.relative
		event(mouse)
		await wait(15)
		v.queue_redraw()
		await process_frame
		await process_frame
		var turn:="Turn right" if side>0. else "Turn left" if side<0. else "Ahead"
		verify(w.guiding_hatch and w.prompt==target.label and turn in w.detail,"Direction to cabin · "+turn+" / "+w.detail)
		verify(w.pilot.pin==pin and w.focus==reading,"Both remote targets survive the crossing cue")
		for text in v.cap_texts:verify(not "Sample" in text.s,"No unrelated lead through the cabin wall")
		await capture("door-"+turn.to_lower().replace(" ","-"))
	v.capturing=capture_text
	w.focus=old

func exercise():
	await cold()
	if "--retained" in OS.get_cmdline_user_args():
		await shell._load("quick")
		if not await settle():
			finish()
			return
		w=shell.world
	else:
		await tap(KEY_ENTER)
		await tap(KEY_ENTER)
		await tap(KEY_ENTER)
		shell.menu.world_seed=606183
		await tap(KEY_ENTER)
		await tap(KEY_ENTER)
		if not await settle():
			finish()
			return
		w=shell.world
		await tap(KEY_E)
		await wait(36)
		if not await _fixture():
			finish()
			return
	await wait(120)
	var id:int=w.works.nearest("hearth",w.actor.position)
	if not verify(id>0 and w.world_seed==606183,"Reproduce Landing Bench pressure lock"):
		finish()
		return
	var p:Dictionary=w.hab.pieces[id]
	var pin:Dictionary=w.works.site_pin(id)
	var atlas:Array=w.map.Readouts.status(w,5)
	var entry:Dictionary=atlas.filter(func(row):return row.pin.get("site",0)==id)[0]
	verify(pin.pos.distance_to(p.pos)>12.5 and pin.name.ends_with("Ramp") and entry.pin==pin,"A map pin points to the ramp, not the centre")
	var side:Vector3=pin.pos+w.hab.turn(Vector3.RIGHT*2.,p.yaw)
	verify(w.hab.lock_control(id,side).get("ramp",false) and not w.visor._at_pin(pin,side),"Behind the ramp rail the pin still gives directions")
	verify(w.visor._at_pin(pin,pin.pos) and w.visor._at_pin({"pos":pin.pos},side),"Ramp centre and ordinary markers acknowledge arrival")
	verify(not w.visor._at_pin({"pos":pin.pos,"name":"Hearth · airlock","id":id},side) and not w.visor._at_pin({"pos":pin.pos,"id":id,"return":true},side),"Automatic and return pins follow the same rail rule")
	verify(w.visor._at_pin({"pos":pin.pos,"id":"iron-07"},side),"Mineral contacts keep their own arrival radius")
	var center:Vector3=w.hab.lock_center(id)
	var far:Vector3=pin.pos+w.hab.turn(Vector3.FORWARD*8.,p.yaw)
	verify(w.works.walk_pin(pin,far)==pin and w.works.walk_pin(pin,side)==pin,"Approach from outside the rails still leads to the foot")
	var on_ramp:Vector3=pin.pos.lerp(center,.53)
	var guide:Dictionary=w.works.walk_pin(pin,on_ramp)
	verify(guide.get("hatch",false) and guide.pos==center and guide.name.ends_with("Airlock"),"Pin leads up the tread instead of turning back")
	verify(w.works.walk_pin(pin,pin.pos)==guide and pin==w.works.site_pin(id),"Handoff at the foot leaves the map pin intact")
	var plate=preload("res://scripts/frontier/ui/mission_plate.gd")
	var desk:={"site":p,"id":id,"near":false,"distance":pin.pos.distance_to(p.pos)}
	verify(plate.desk_label(w,desk).begins_with(pin.name.trim_suffix(" · Ramp")+" · "),"A default Hearth keeps its map name at the shipment desk")
	verify(plate.climbing(w,desk,pin.pos) and not plate.climbing(w,desk,side) and not plate.climbing(w,desk,far),"Give the uphill cue between the rails, not beside them")
	desk.near=true
	verify(not plate.climbing(w,desk,on_ramp) and "Review goods here" in plate.shipment_advice(w,desk),"An in-range desk needs no uphill cue")
	var sample:={"pos":pin.pos,"id":"iron-07"}
	verify(w.works.walk_pin(sample,on_ramp)==sample and w.works.walk_pin(pin,on_ramp+Vector3.UP*7.)==pin,"Mineral scans and overflight do not acquire a hatch")
	w.pilot.pin=pin
	_entry_order("Cycle the lock to enter")
	var drop:float=p.pos.y-.9-w.hab.floor_level(p.pos+Vector3(0,-.9,-12.6))
	print("ENTRY  nominal 10 cm, actual ",drop," m, boot ",w.actor.position)
	verify(drop>.09 and drop<.1,"Datum just below legacy lip threshold")
	verify(Approach.end(w.hab,p).is_finite(),"Tread reaches terrain")
	await tap(KEY_E)
	await wait(62)
	verify(w.hab.state[id].outer>.98,"Outer door opens")
	verify(w.detail.begins_with("Airlock") and w.detail.ends_with("Ahead"),"The field prompt agrees with the inward pin")
	await capture("ramp-lock")
	var door:Dictionary=w.hab.state[id]
	var exiting:bool=door.get("entered_from_inside",false)
	door.entered_from_inside=true
	verify(w.works.walk_pin(pin,on_ramp).is_empty() and w.hab.lock_control(id,on_ramp).message=="Outer hatch open","Leaving through the open hatch never tells the player to go back in")
	door.entered_from_inside=exiting
	key(KEY_W,true)
	await wait(195)
	key(KEY_W,false)
	await wait(18)
	if not verify(w.hab.chamber_at(w.actor.position)==id,"Walked up without jumping"):
		print("STOP ",w.actor.position," ",w.prompt)
		finish()
		return
	verify(w.works.walk_pin(pin,w.actor.position).is_empty() and w.pilot.pin==pin,"No return arrow inside the lock or loss of the pin")
	await capture("ramp-inside")
	await tap(KEY_E)
	await wait(245)
	verify(w.hab.state[id].inner>.98 and w.hab.breathable(w.actor.position),"Pressurised inner doorway")
	_entry_order("In the airlock")
	verify(not w.actor.comfortable and w.career.era==0,"Suit stays on in lock")
	if "--retained" not in OS.get_cmdline_user_args():await _hatch_look(id)
	w.survival.protected_home=true
	w.career.review(w)
	verify(w.career.era==0,"A proven cabin still requires an actual visit")
	w.survival.protected_home=false
	key(KEY_W,true)
	await wait(98)
	key(KEY_W,false)
	await wait(120)
	verify(w.hab.zone_at(w.actor.position)==id and w.actor.comfortable,"Stow in actual cabin")
	verify(not w.guiding_hatch,"Restore ordinary navigation once clear of the doorway")
	verify(w.works.walk_pin(pin,w.actor.position).is_empty() and w.works.walk_pin(pin,far)==pin,"Pin is quiet inside and available when leaving")
	await capture("ramp-cabin")
	_entry_order("Inside the cabin")
	verify(w.career.era==0 and w.career.counts.get("cabin_entered",0)>0,"Crossing is recorded. Air and power are still unproven.")
	verify("Refill needs water" in w.survival.stow_note(),"A breathable cabin must not promise a refill at a dry dock")
	if "--retained" not in OS.get_cmdline_user_args():await _empty_suit(id)
	# The plant fixtures cover the electrical and water supply. Supply the
	# completed qualification here to isolate the cabin and console gates.
	w.survival.protected_home=true
	w.career.review(w)
	verify(w.career.era==1,"A proven cabin and a real crossing unlock Foundations")
	w.book.open("station",{"id":id})
	var menu=w.book
	for i in menu.rows.size():
		if menu.current().id=="work_order":break
		await tap(KEY_DOWN)
	verify(menu.current().id=="work_order","Foundations at Hearth")
	await tap(KEY_ENTER)
	verify(menu.page=="desk" and menu.rows.any(func(e):return e.id=="line/press"),"Same diagram as Tab")
	await tap(KEY_ESCAPE)
	verify(menu.page=="station" and menu.current().id=="work_order","Return to the Hearth console")
	menu.close()
	await _high_site()
	finish()

func _fixture()->bool:
	var home:={"kind":"hearth","pos":Vector3(8,1,6),"yaw":0,"color":0}
	var offer:Dictionary=w.works.proposal([home])
	if not verify(offer.error=="" and offer.landing.is_empty(),"Standard apron in kit · "+offer.error):return false
	w.pilot.cargo=offer.cost.duplicate()
	var id:int=w.next_id
	var err:String=w.works.place([home])
	if not verify(err=="","Place H01 "+err):return false
	w.actor.warp(Vector3(8.193361,.004014,-6.838336),-PI+.013)
	await wait(75)
	for i in 3:
		await tap(KEY_E)
		await wait(105 if i<2 else 700)
	return verify(w.hab.inspect(id).commissioned,"Commission at the old saved boot position")

func _high_site()->void:
	var piece:={"kind":"hearth","pos":Vector3(-23,3.4,4),"yaw":0,"color":0}
	var q:Dictionary=w.works.proposal([piece])
	if not verify(q.error=="" and q.landing=={"plate":1},"High approach has a priced extension · "+q.error):return
	w.pilot.cargo=w.works.cards.hearth.cost.duplicate()
	var previous:Dictionary=w.pilot.cargo.duplicate()
	var id:int=w.next_id
	verify(w.works.place([piece])!="" and w.pilot.cargo==previous and w.next_id==id,"Shortage spends nothing")
	w.pilot.cargo.plate+=1
	var err:String=w.works.place([piece])
	if not verify(err=="","Accept high approach · "+err):return
	verify(w.pilot.cargo.is_empty() and w.works.bills[id].plate==5,"Charge and record extension exactly once")
	verify(Manifest.valid(w.snapshot()),"Priced tread persists in valid save")
	var foot:Vector3=piece.pos+Approach.end(w.hab,piece)
	verify(w.works.site_pin(id).pos.distance_to(foot)<.25,"Follow the extended ramp to its actual landing")
	var guide:Dictionary=w.works.site_pin(id)
	verify(w.works.walk_pin(guide,foot)==guide,"Unfinished landing leads to commissioning")
	var upper:Vector3=piece.pos+Approach.threshold(piece)
	var ascent:Vector3=foot.lerp(upper,.3)
	var marker:Dictionary=w.works.walk_pin(guide,ascent)
	verify(marker.get("name","").ends_with("Ramp console") and marker.get("pos",foot).distance_to(upper)<.25,"An unfinished long apron guides uphill on the rails")
	verify(w.works.walk_pin(guide,ascent+Vector3.RIGHT*2.)==guide,"Approach from outside the rails still leads to the landing")
	verify(w.works.walk_pin(guide,upper).is_empty() and guide==w.works.site_pin(id),"Console interaction takes over without changing the saved ramp pin")
	var start:Vector3=foot+Vector3.FORWARD*1.25
	start.y=w.hab.floor_level(start)+.025
	w.actor.warp(start,PI)
	await wait(25)
	key(KEY_W,true)
	await wait(390)
	key(KEY_W,false)
	await wait(8)
	print("HIGH ", start," → ",w.actor.position)
	verify(w.actor.position.y>piece.pos.y-.15 and w.actor.position.z>piece.pos.z-9.2,"Walk paid extension to the sealed door")
	var cliff:=piece.duplicate()
	cliff.pos=Vector3(-45,1,4)
	var sample:=func(at:Vector3)->float:return -12. if at.z < -8.3 else 0.
	verify(Approach.landing(w.hab,cliff,sample)!="","Reject a landing over a cliff")
