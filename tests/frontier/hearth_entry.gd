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
	w.survival.protected_home=true
	w.career.review(w)
	verify(w.career.era==0,"A proven cabin still requires an actual visit")
	w.survival.protected_home=false
	key(KEY_W,true)
	await wait(98)
	key(KEY_W,false)
	await wait(120)
	verify(w.hab.zone_at(w.actor.position)==id and w.actor.comfortable,"Stow in actual cabin")
	verify(w.works.walk_pin(pin,w.actor.position).is_empty() and w.works.walk_pin(pin,far)==pin,"Pin is quiet inside and available when leaving")
	await capture("ramp-cabin")
	_entry_order("Inside the cabin")
	verify(w.career.era==0 and w.career.counts.get("cabin_entered",0)>0,"Crossing is recorded. Air and power are still unproven.")
	verify("Refill needs water" in w.survival.stow_note(),"A breathable cabin must not promise a refill at a dry dock")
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
