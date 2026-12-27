extends "res://tests/frontier/roadheader.gd"
## Ordinary era 07 equipment with explicit bills. Protect the occupied
## volume without reserving a rectangular exclusion zone around each line.

func _ball(at:Vector3,mode:="fill",diameter:=6.)->Dictionary:
	return {"mode":mode,"pos":at,"size":Vector3.ONE*diameter}

func _denied(op:Dictionary,why:String)->void:
	var before:=[w.geo.revision,w.ops.spoil,w.pilot.charge]
	var offer:=w.ops.terrain(op,false)
	check(not offer.ok and offer.reason.contains(why),"Preview "+why+" · "+offer.reason)
	var placed:=w.ops.terrain(op,true)
	check(not placed.ok and placed.reason==offer.reason,"Commit matches preview · "+why)
	check(before==[w.geo.revision,w.ops.spoil,w.pilot.charge],"No charge or material on refusal · "+why)

func _paid(op:Dictionary)->void:
	var revision:=w.geo.revision
	var spoil:=w.ops.spoil
	var charge:=w.pilot.charge
	var offer:=w.ops.terrain(op,false)
	var paid:=w.ops.terrain(op,true)
	if not check(offer.ok and paid.ok and offer.cut==paid.cut and offer.fill==paid.fill,"Paid "+op.mode+" · "+paid.reason):return
	check(w.geo.revision==revision+1 and absf(w.ops.spoil-spoil-offer.cut+offer.fill)<.0001,"Spoil matches the changed volume")
	check(absf(charge-w.pilot.charge-(offer.cut+offer.fill)*.000035)<.00001,"Only changed material draws suit power")

func _tunnel(at:Vector3)->void:
	var op:={"mode":"tunnel","pos":at-Vector3.UP*9.,"size":Vector3(6,4,16)}
	_paid(op)
	_denied(op,"No terrain change")

func _cases()->void:
	var pos:=w.geo.ground(Vector2(20,20))
	_tunnel(pos)
	for rescue in [false,true]:
		var uid:=w.next_id
		w.make_cache({"ore":3},pos,rescue)
		var p:Vector3=w.caches[uid].pos
		var mound:=_ball(p+Vector3.UP*.22,"fill",3.)
		_denied(mound,"cargo case")
		_denied(_ball(p,"dig"),"cargo case")
		check(w.ops.mole.guard({"mode":"grade","pos":p,"size":Vector3(6,4,8),"yaw":0.},0).contains("cargo case"),"Mole respects the same case")
		if rescue:
			# Simulate a legacy save made before fill was guarded. Clear
			# only the material above the floor and recover the original ore.
			check(w.geo.edit(mound).ok and w.geo.solid(p+Vector3.UP*.3),"Legacy buried recovery")
			var record:Dictionary=bytes_to_var(var_to_bytes(w.snapshot()))
			check(w.Manifest.valid(record),"Archive with real terrain and cases")
			w.free()
			await process_frame
			_world(record)
			check(w.caches[uid].stock=={"ore":3} and w.geo.solid(p+Vector3.UP*.3),"Restore buried stock")
			_paid({"mode":"grade","pos":p,"size":Vector3(4,4,4)})
			check(not w.geo.solid(p+Vector3.UP*.3),"Expose the case again")
		w.actor.warp(p+Vector3(4,.2,0))
		w.pilot.cargo={}
		check(w.ops.transfer(uid,1,"ore",3).begins_with("Moved") and uid not in w.caches and w.pilot.cargo=={"ore":3},"Recover all three ore once")
		check(w.ops.terrain(mound,false).ok,"Released patch can be filled")

func _depot()->void:
	var xz:=Vector2(54,27)
	var pos:=w.geo.ground(xz)
	_paid({"mode":"grade","pos":pos,"size":Vector3(12,5,12)})
	w.actor.warp(pos+Vector3(7,.3,0))
	var id:=_buy("depot",xz)
	if not id:return
	var hole:=_ball(pos,"dig")
	_denied(hole,"solid ground")
	_tunnel(pos)
	check(w.works.dismantle(id)=="","Remove the protected depot first")
	_paid(hole)

func _belt()->void:
	w.actor.warp(w.geo.ground(Vector2(29,-23))+Vector3.UP*.1)
	var a:=_buy("press",Vector2(26,-30))
	var b:=_buy("depot",Vector2(44,-30))
	w.pilot.cargo={"plate":8}
	var issue:=w.works.connect_line({"kind":"belt","a":a,"b":b,"filter":"frame","tier":1,"via":[]})
	if not check(issue=="" and w.pilot.cargo.get("plate",0)<8,"Paid conveyor · "+issue):return
	var path:PackedVector3Array=w.net.links.values().back().path
	var centre:=path[0].lerp(path[-1],.5)
	_denied(_ball(centre),"belt")
	_tunnel(centre)
	var bank:=_ball(centre+Vector3(0.,-1.5,-2.59),"fill",4.)
	_paid(bank)
	check(not w.geo.solid(centre),"Rounded fill stays below belt even when its bounds overlap")

func _track(kind:String,xz:Vector2)->void:
	w.actor.warp(w.geo.ground(xz+Vector2(-12,0))+Vector3.UP*.12)
	var a:=_buy(kind,xz)
	w.actor.warp(w.geo.ground(xz+Vector2(96,-12))+Vector3.UP*.12)
	var b:=_buy(kind,xz+Vector2(96,0))
	if not a or not b:return
	w.actor.warp(w.geo.ground(xz+Vector2(-12,0))+Vector3.UP*.12)
	w.freight.trail.assign([w.works.sites[a].pos,w.works.sites[b].pos])
	if kind=="station":
		var trench:=w.geo.ground(xz+Vector2(24,0))-Vector3.UP*7.
		_paid({"mode":"grade","pos":trench,"size":Vector3(11,9,8)})
	var d=w.freight.transit
	var q:Dictionary=d.proposal(a,b)
	if not check(q.error=="","Survey "+kind+" · "+q.error):return
	w.pilot.cargo=q.cost.duplicate()
	var line:=w.next_id
	var issue:String=d.create(a,b,"ice")
	if not check(issue=="" and w.pilot.cargo.is_empty(),"Paid service "+kind+" · "+issue):return
	if kind=="station":
		# A service can span a deep cutting. The legs extend much
		# farther down than the track itself.
		var support:Vector3=q.path[6]
		var post:=support
		post.y=w.geo.floor_at(post)
		check(support.y-post.y>5.,"Bridge stands above the cutting")
		_denied(_ball(post,"dig",3.),"Switchback")
		var stroke:={"mode":"tunnel","pos":post-Vector3.UP*2.5,"size":Vector3(6,4,8),"yaw":0.}
		check(w.ops.mole.guard(stroke,0).contains("Switchback"),"Protect the same pier from a powered cut")
	var p:Vector3=d.Profile.sample(q,q.length*.5)
	_denied(_ball(p),d.CLASS[kind])
	d.recall(line)
	_denied(_ball(p,"dig"),d.CLASS[kind])
	_tunnel(p)
	check(d.retire(line)=="","Retire at origin")
	_paid(_ball(p,"dig"))

func _run()->void:
	controls.configure()
	root.add_child(mix)
	mix.library.clear()
	_world()
	w.career.era=6
	await _cases()
	_depot()
	_belt()
	_track("station",Vector2(-36,50))
	_track("terminal",Vector2(-36,74))
	w.free()
	mix.stand_down()
	mix.queue_free()
	await process_frame
	print("%d excavation clearance checks · %d failures"%[checks,failures])
	quit(1 if failures else 0)
