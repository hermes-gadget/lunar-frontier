extends "res://tests/frontier/morrow.gd"
## The other set of commissioning choices, a timed failure, supplies,
## a breadcrumb escort in a curved gallery and a real pressure transfer.
## The test shortens the return journey between two grade-checked bays.
const SUIT:=preload("res://scripts/frontier/range/record.gd")
var stop:Vector3

func prepare_rover()->bool:
	var pos:Vector3=rig.story.posts[4]
	await close_pages()
	for dist:float in [13.,20.,28.,39.,47.]:
		for i in 20:
			var where:=pos+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/20.)*dist
			where.y=w.geo.height(where.x,where.z)
			var plan:Dictionary=w.works.snap("wayfarer",where,0,true,0)
			if not w.works.place([plan]):
				stop=plan.pos
				break
		if rig.car:break
	if not verify(rig.car and stop.distance_to(pos)<60.,"Bay near the emergency refuge"):return false
	approach=rig.mobile.transform*rig.mobile.OUT
	w.actor.warp(approach+Vector3.UP*.34)
	await wait(11)
	if not verify(rig.at_hatch(),"At the rescue vehicle"):return false
	rig.module("jump_seats")
	rig.module("storm_lining")
	return verify(rig.has_module("jump_seats") and rig.has_module("storm_lining"),"Seats and storm liner")

func _surface_at(p:Vector3,lower_floor:bool)->Vector3:
	var terrain:Array=w.geo.bed.column(p.x,p.z)
	p.y=terrain.front() if lower_floor else terrain.back()
	return p+Vector3.UP*.05

func _marker(p:Vector3)->void:
	# Supply the escort a reproducible walking trace. The pilot moves
	# only along the surveyed cave centreline, never through the ridge.
	var start:Vector3=w.actor.position
	var count:=maxi(1,ceili(start.distance_to(p)/.69))
	for j in count:
		w.actor.position=start.lerp(p,float(j+1)/count)
		rig.convoy.step(.206)
		rig.story.step(rig,.206)

func _trail()->bool:
	var c:Dictionary=w.geo.caves[W8.GALLERIES[4]]
	var op:Dictionary=c.passages[0]
	for k in range(69,-1,-1):
		var a:=Cavern.axis_point(op,k*.01)
		_marker(_surface_at(Vector3(a.x,0.,a.y),true))
		if k==48:
			if not verify(Manifest.valid(w.snapshot()),"Mid-escort record"):return false
			var hold:Dictionary=rig.convoy.snapshot()
			var bad:Dictionary=w.snapshot().duplicate(true)
			bad.range.team.index[0]=999999
			verify(not SUIT.valid(bad),"Bad route cursor rejected")
			rig.convoy.restore(hold)
	for k in 72:
		var t:=lerpf(op.span.x,-1.,(k+1)/72.)
		var drift:float=op.bend*op.width*.48*sin(t*TAU)*(1.-absf(t))
		var xy:Vector2=op.origin+op.front*t*op.length+op.side*drift
		_marker(_surface_at(Vector3(xy.x,0.,xy.y),true))
	var emerge:Vector3=w.actor.position
	for k in 70:_marker(_surface_at(emerge.lerp(approach,(k+1)/70.),false))
	for j in 48:rig.convoy.step(.125)
	print("ARRIVAL    ",w.actor.position,"    ",rig.convoy.feet,"    ",rig.story.left)
	return verify(rig.together() and rig.story.rescue=="escort","Both reach rear hatch   "+str(rig.convoy.distance()))

func extraction()->bool:
	if not await prepare_rover():return false
	if not await plate(4):return false
	var s=rig.story
	print("EXTRACT  ",rig.clinic(),"   ",s.readiness(rig))
	if not verify(s.readiness(rig).is_empty(),"Physical requirements"):return false
	var cost:Dictionary=W8.BILLS[4][0]
	var before:Dictionary=w.pilot.cargo.duplicate()
	w.unlimited=false
	w.pilot.cargo=cost.duplicate()
	verify(s.start_rescue(rig).contains("transferred") and not w.pilot.cargo,"Actual transfer packs used")
	s.step(rig,s.WINDOW+1.)
	verify(s.rescue=="" and s.attempt==1 and s.progress[4].phase==4 and not w.pilot.cargo,"Timeout keeps team alive and no refund")
	verify(not s.start_rescue(rig).is_empty() and not s.rescue,"No free retry")
	w.pilot.cargo=before
	w.unlimited=true
	await close_pages()
	if not await plate(4):return false
	if not await press("result/0") or not await press("result/0"):return false
	if not verify(s.rescue=="window" and s.attempt==2,"Second attempt"):return false
	if not await lower(4):return false
	await wait(18)
	if images:await capture("patients")
	print("SEATS    ",s.escort(rig))
	if not verify(s.rescue=="escort" and rig.convoy.rigs.size()>0,"Surveyors ready"):return false
	verify(s.board(rig).contains("rear hatch"),"No remote seating")
	if not await reload():return false
	rig=w.expeditions
	s=rig.story
	if not verify(s.rescue=="escort" and s.left>270.,"Escort survives full reload"):return false
	if not _trail():return false
	var before_air:float=rig.car.air
	if not verify(s.board(rig).contains("aboard"),"Both patients board"):return false
	rig.convoy.step(.1)
	verify(rig.car.air==before_air-120. and not s.left,"Two sealed seats")
	verify(rig.module("jump_seats").contains("progress"),"Pallet lock")
	verify(not rig.can_remove().is_empty(),"No occupied dismantle")
	verify(s.land(rig).contains("48 m"),"No distant transfer")
	if not verify(Manifest.valid(w.snapshot()),"Safe with passengers"):return false
	w.actor.warp(approach+Vector3.UP*.15)
	if not verify(not rig.cycle(),"Suit lock opens"):return false
	await wait(24)
	s.abort(rig)
	verify(s.rescue=="aboard","No voluntary rollback after boarding")
	if images:
		w.actor.warp(rig.mobile.transform*Vector3(.45,1.62,1.32),rig.car.yaw+PI*.5,-.21)
		await wait(35)
		await capture("seated")
		if not await walk(rig.mobile.transform*Vector3(0.,1.54,4.12),.28,false):return false
		await wait(9)
	if not verify(rig.convoy.rigs.size()==2,"Two cabin passengers"):return false
	await close_pages()
	if not await reload():return false
	rig=w.expeditions
	s=rig.story
	verify(s.rescue=="aboard" and not s.left and rig.inside,"Passengers survive reload")
	if not verify(not rig.cycle(),"Exit to ground"):return false
	var home_base:Vector3=w.works.sites[home].pos
	var flat:=field(home_base.x+31.,home_base.z)
	rig.car.p=flat
	rig.mobile.position=flat
	w.works.sites[rig.car.id].pos=flat
	w.actor.warp(rig.mobile.transform*rig.mobile.OUT+Vector3.UP*.18)
	w.geo.follow(w.actor.position,w.actor.position)
	await wait(24)
	print("TRANSFER   ",rig.clinic(),"    ",s.land(rig))
	if not verify(s.done(4) and s.rescue=="home","Deliver the surveyors"):return false
	verify(rig.clinic_help(home),"Clinical support")
	verify(not s.land(rig).contains("complete"),"No second rescue award")
	# The returning pair should occupy a safe pressurised room.
	w.actor.warp(centre+Vector3(.0,.06,-2.76),PI,-.1)
	await wait(43)
	if images:await capture("clinic")
	for person in rig.convoy.rigs:
		verify(person.inside and not person._layers.Shade.visible and not person._layers.Headset.visible,"Cabin face exposed")
	if not await reload():return false
	rig=w.expeditions
	return verify(rig.story.done(4) and rig.clinic_help(home),"Permanent service on reload")

func exercise():
	await cold()
	seed(48211)
	alt=true
	if await fresh(2):
		w=shell.world
		if await build_house() and await _test():await extraction()
	finish()
