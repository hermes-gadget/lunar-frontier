extends "res://tests/frontier/relocation.gd"
const Rails:=preload("res://scripts/frontier/sim/alignment.gd")

func _approaches(label:String,reach:=6.5)->void:
	var rover=w.freight.rover
	var ahead:Vector3=-rover.basis.z.slide(Vector3.UP).normalized()
	var side:Vector3=ahead.cross(Vector3.UP)
	var nose:=piece("press",ahead*reach)
	var tail:=piece("press",-ahead*reach)
	var one:=Rails.access(works,nose,[],0,true)
	var both:=Rails.access(works,tail,[nose],0,true)
	verify(one.has("warning") and not one.has("error"),"Warn on the actual forward lane · "+label)
	verify(works.check(nose)=="","Leave one exit available · "+label)
	verify(both.has("error") and both.blocking.size()==2,"Identify both blocked lanes · "+label)
	verify(works.proposal([nose,tail]).error.contains("approach"),"Refuse a paid pair across both exits · "+label)
	verify(not works.proposal([piece("press",side*reach),piece("press",-side*reach)]).error,"The transverse axis stays open to construction · "+label)
	verify(works.check(piece("battery",ahead*4.55)).contains("Overlaps"),"Protect the turned chassis itself · "+label)

func _kestrel()->void:
	if not verify(not works.undo(),"Clear the alignment fixture"):return
	w.actor.warp(foundation+Vector3.BACK*13.+Vector3.UP*.3)
	var id:=_build([piece("kestrel")])
	if not id:return
	var rig=w.freight
	var centre:Vector3=rig.rover.position
	rig.board(id)
	rig.rover.restore_pose(Transform3D(Basis(Vector3.UP,PI*.5),centre))
	rig.step(0.)
	if not verify(rig.leave(),"Park and dismount after a quarter turn"):return
	w.actor.warp(foundation+Vector3.BACK*13.+Vector3.UP*.3)
	_approaches("east–west")
	if not verify(shell._save("quick",true),"Save a turned Kestrel · "+shell.archive.error):return
	await shell._load("quick")
	if not await settle():return
	w=shell.world
	works=w.works
	if not verify(w.freight.vehicle==id and absf(w.freight.rover.basis.z.x)>.99,"Restore the actual vehicle pose"):return
	_approaches("after reload")
	w.freight.rover.restore_pose(Transform3D(Basis(Vector3.UP,PI*.25),centre))
	w.freight.step(0.)
	_approaches("diagonal",7.25)
	var frame:Basis=w.freight.rover.basis
	var corner:=piece("sign",frame*Vector3(3.25,0.,-5.3))
	var lane:AABB=Rails.lanes(works,works.sites[id])[0]
	verify(lane.intersects(works.box(corner)) and Rails.access(works,corner,[],0,true).is_empty(),"A clear corner of the diagonal lane's enclosing box stays usable")
	verify(not works.dismantle(id),"Clear the Kestrel")

func _ore()->void:
	var seam:Dictionary=w.geo.nearest("ore",w.actor.position,1,"seam")[0]
	w.actor.warp(seam.pos+Vector3.BACK*9.+Vector3.UP*.4)
	var kit=w.work
	var site:Dictionary=works.snap("digger",seam.pos,0,false,0)
	var price:Dictionary=works.cards.digger.cost
	w.pilot.cargo=price.duplicate()
	kit.select("place","digger")
	kit.locked=true
	kit.fixed=site.pos
	kit._aim()
	if not verify(not kit.problem,"A valid surface seam · "+kit.problem):return
	w.book.open("tools")
	w.book.choose(w.book.rows.find_custom(func(row):return row.id=="east"))
	for i in 24:w.book.adjust(1)
	w.book.close()
	kit._aim()
	var shifted:Dictionary=kit._active[0]
	verify(shifted.pos==seam.pos+Vector3.RIGHT*6. and shifted.seam==seam.id,"Tool options applied a 6 m offset to the locked ore seam")
	var outline:Dictionary=works.stage([shifted])
	verify(outline.error.contains("seam"),"Do not save a displaced miner")
	verify(kit.problem==outline.error,"Placement and staging show the same off-seam correction · "+kit.problem)
	verify(works.check(site,[shifted]).contains("already"),"A historical offset miner still owns its seam")
	var before:=current()
	w.visor.notify("Batch complete","Pressed plate")
	kit.apply()
	verify(before==current(),"A displaced miner cannot spend, receive an ID or go live")
	verify(kit.subtitle==outline.error and w.visor.headline=="Batch complete","Explain the rejection on the tool without replacing the last receipt")
	kit.nudge=Vector3.ZERO
	kit._aim()
	verify(kit.problem=="" and w.visor.headline=="Batch complete","A legal preview does not inherit the rejected site's warning")
	kit.cancel()
	var invalid:Dictionary=site.duplicate()
	invalid.ore="basalt"
	verify(works.check(invalid).contains("seam"),"Ore type must match the patch")
	invalid=site.duplicate()
	invalid.erase("seam")
	verify(works.check(invalid).contains("seam"),"An extractor must identify its deposit")
	invalid=site.duplicate()
	invalid.kind="bore"
	invalid.pos.y+=.25
	verify(works.check(invalid).contains("seam"),"Vertical offsets also invalidate gallery borers")
	w.pilot.cargo=price.duplicate()
	var good:int=w.next_id
	if not verify(not works.place([site]),"Install one paid surface miner at its real location"):return
	verify(works.check(site).contains("already"),"A second installation cannot claim the same deposit")
	var battery:Dictionary=works.snap("battery",site.pos+Vector3.LEFT*8.,0,false,0)
	battery.pos.y=w.geo.floor_at(battery.pos+Vector3.UP*4.)
	var source:int=w.next_id
	w.pilot.cargo=works.cards.battery.cost.duplicate()
	if not verify(not works.place([battery]),"Install the test bank"):return
	w.net.machines[source].charge=w.net.Grid.STORAGE.battery[3]
	w.pilot.cargo={"wire":2}
	for p in works.sites.values():
		if p.kind=="digger":
			verify(not works.connect_line({"a":source,"b":p.id,"kind":"power","filter":"","tier":1,"via":[]}),"Supply miner %03d"%p.id)
	var spec:Dictionary=w.net.extraction("ore")
	w.net.step(spec.seconds,0.)
	var total:=0
	for m in w.net.machines.values():
		if m.kind=="digger":total+=int(m.stock.get("ore",0))
	print("ORE ",seam.id," miners=",works.count("digger")," output=",total," single batch=",spec.batch)
	verify(works.count("digger")==1 and w.net.machines[good].stock.get("ore")==spec.batch and total==spec.batch,"One seam pays out one powered batch")

func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	at(42,15)
	var id:=_build([piece("press",Vector3(0.,0.,.29))])
	if not id:finish();return
	var raw:=foundation+Vector3(12.,0.,.12)
	var p:Dictionary=works.snap("depot",raw,0,false,0)
	var guides:=Rails.align(w,p,raw)
	verify(guides.size()==1 and is_equal_approx(p.pos.z,works.sites[id].pos.z),"Fitting axis follows fractional machine")
	verify(guides[0][1].is_equal_approx(w.net.port(id,"belt",true)),"Guide ends on actual output")
	var beyond:=raw+Vector3.BACK
	verify(Rails.align(w,p,beyond).is_empty(),"Outside capture distance")
	verify(Rails.align(w,p,raw,id).is_empty(),"Never attract a moving machine to itself")
	verify(Rails.align(w,piece("digger"),raw).is_empty(),"Never override seam placement")
	var bay:=piece("terminal",Vector3.RIGHT*12.)
	var side:=piece("press",Vector3(12.,0.,-8.))
	var other:=piece("press",Vector3(12.,0.,8.))
	var one:=Rails.access(works,bay,[side],0,true)
	verify(one.has("warning") and not one.has("error"),"Only warn on a usable approach")
	var both:=Rails.access(works,bay,[side,other],0,true)
	verify(both.has("error") and both.blocking.size()==2,"Highlight both obstructions")
	verify(works.check(bay,[side,other]).contains("approach"),"Site validation refuses a trapped bay")
	verify(works.check(other,[side,bay]).contains("approach"),"Cannot obstruct last usable route later")
	var overlap:=Rails.access(works,piece("press"),[],0,true)
	verify(overlap.blocking==[works.box(works.sites[id])],"Show the collision volume of the installed piece")
	await _kestrel()
	_ore()
	finish()
