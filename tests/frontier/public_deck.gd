extends "res://tests/frontier/room_desk.gd"
## Fit a passenger lounge across a real twelve-metre glazed bridge.
const Rooms:=preload("res://scripts/frontier/hab/civic_plans.gd")
var garden_room:int
var bridge:int
var lounge:int

func capture(label:String):
	# A short, repeatable same-camera pair for machines with slow readback.
	if "--span-only" in OS.get_cmdline_user_args() and label!="span":return
	await super.capture(label)

func deck()->bool:
	var issue:=""
	var h=w.hab
	for a in [Vector3(18.,0.,-10.),Vector3(-18.,0.,-20.),Vector3(-24.,0.,-13.),Vector3(-11.,0.,14.),Vector3(8.,0.,13.)]:
		var base:Dictionary=w.works.snap("hearth",a,0,false,0)
		centre=base.pos
		var proposal:=[base]
		home=w.next_id
		garden_room=home+1
		proposal.append_array(h.stamp(Rooms.design(5),centre+Vector3.BACK*9.,0))
		bridge=home+proposal.size()
		proposal.append(_fit("skybridge",0,19.))
		lounge=home+proposal.size()
		proposal.append_array(h.stamp(Rooms.design(6),centre+Vector3.BACK*29.,2))
		issue=w.works.place(proposal)
		if issue=="":break
		print("Public site ",centre,"   ",issue)
	if not verify(issue=="","Build two halls and one span   "+issue):return false
	h.tick(1.,{home:true})
	verify(not h.fittings.public_use(lounge),"A drawing in vacuum offers no public service")
	h.supply(home,"cartridge",7)
	for i in 14:h.tick(8.,{home:true})
	var estimate:Dictionary=h.inspect(lounge)
	print("Glasshouse    ",h.fittings.public_use(garden_room),"   ",h.fittings.public_use(lounge),"   ",estimate.status,"    ",estimate.volume)
	if not verify(estimate.commissioned and is_equal_approx(estimate.volume,256.) and is_equal_approx(estimate.circuit_volume,848.),"Account for both public rooms, the bridge and Hearth"):return false
	verify(h.fittings.public_use(garden_room)=="Public garden","Growth, seating and public access")
	verify(h.fittings.public_use(lounge)=="Passenger lounge","Classify a waiting area across an accessible bridge")
	verify(w.works.place([_fit("chair",0.,19.)])!="","Keep the bridge as a public route")
	w.actor.warp(centre+Vector3(.55,.08,7.2))
	await wait(55)
	if not verify(w.actor.comfortable,"Breathe on the fitted public floor"):return false
	await face(centre+Vector3(1.3,2.18,13.))
	await capture("court")
	await face(centre+Vector3(0.,1.53,26.))
	if not await _stride(centre+Vector3(0.,0.,19.2),.81,false):return false
	verify(h.zone_at(w.actor.position)==bridge and w.actor.comfortable,"Cross the first pressure door")
	await face(centre+Vector3(-1.05,2.48,24.))
	await capture("span")
	if not await _stride(centre+Vector3(0.,0.,28.3),1.2,false):return false
	verify(h.zone_at(w.actor.position)==lounge and w.actor.comfortable,"Reach the waiting area on foot")
	await face(centre+Vector3(2.,1.46,31.))
	await capture("lounge")
	w.inspect(lounge)
	await wait(3)
	verify(w.book.visible and w.book.rows.any(func(e):return e.id=="floor" and e.name=="Passenger lounge"),"Inspect actual public use")
	for i in w.book.rows.size():
		if w.book.rows[i].id=="floor":w.book.choose(i);break
	await capture("air")
	w.book.close()
	if not await reload():return false
	if not verify(w.actor.comfortable and w.hab.zone_at(w.actor.position)==lounge,"Restore the far end of a pressure route"):return false
	return verify(w.works.can_remove(bridge)!="","Protect the occupied pressure path")

func exercise()->void:
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		await deck()
	finish()
