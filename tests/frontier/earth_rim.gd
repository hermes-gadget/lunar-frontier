extends "res://tests/frontier/roadheader.gd"
## Cold restore with a staged stroke at the north rim, followed by a
## hold and a remote finish while the edited terrain is streamed out.

func exercise()->void:
	w.career.era=5
	var xz:=Vector2(0,-7976)
	face=w.geo.ground(xz+Vector2(8,0))+Vector3.UP*.1
	w.actor.warp(face)
	w.geo.follow(face)
	skid=_buy("roadheader",xz)
	if not skid:return
	var machine:Dictionary=w.net.machines[skid]
	plan=Course.STANDARD.duplicate()
	plan.mode="grade"
	plan.grade=0
	plan.count=3
	var verdict:=w.ops.mole.quote(skid,plan)
	if not check(verdict.at==2 and verdict.error.contains("perimeter"),"Third stroke out of bounds · "+verdict.error):return
	check(w.ops.mole.start(skid,plan)==verdict.error and not machine.has("drive"),"No partial commitment before a bad stroke")
	check(w.geo.revision==0 and w.ops.spoil==0.,"Rejected pass leaves untouched ground")
	plan.count=2
	expected=w.ops.mole.quote(skid,plan)
	if not check(expected.error=="" and expected.cut>0. and expected.fill==0.,"Legal grade just inside the boundary"):return
	_grid(skid,xz+Vector2(0,16))
	if failures:return
	if not check(w.ops.mole.start(skid,plan)=="","Commission two legal strokes"):return
	w.net.step(expected.first-1.)
	var charged:float=machine.drive.energy
	check(charged>0. and w.geo.revision==0 and not w.geo._surface._upcoming.is_empty(),"Staged the face without publishing it")
	w.net.machines[power].enabled=false
	w.net.step(2.)
	var record:Dictionary=bytes_to_var(var_to_bytes(w.snapshot()))
	if not check(w.Manifest.valid(record),"Cold archive near edge"):return
	w.free()
	await process_frame
	_world(record)
	machine=w.net.machines[skid]
	w.net.step(5.)
	if not check(machine.drive.energy==charged and machine.drive.index==0 and w.geo.revision==0,"Hold the interrupted job without another debit"):return
	var centre:=Course.point(machine,plan,4.)
	var uid:=w.next_id
	w.make_cache({"ore":1},w.geo.ground(Vector2(centre.x,centre.z)))
	w.net.machines[power].enabled=true
	w.net.step(2.)
	if not check(machine.drive.phase=="paused" and machine.drive.reason.contains("cargo case"),"Intervening cargo holds impact"):return
	check(w.geo.revision==0 and w.ops.spoil==0.,"No spoil before impact")
	w.actor.warp(w.geo.ground(Vector2(centre.x+7,centre.z))+.15*Vector3.UP)
	check(w.ops.transfer(uid,1,"ore",1).begins_with("Moved"),"Collect obstruction")
	check(w.ops.mole.resume(skid)=="","Resume the paid face")
	w.net.step(1.)
	if not check(w.geo.revision==1 and machine.drive.index==1,"Apply the held face once"):return
	w.actor.warp(w.geo.spawn+Vector3.RIGHT*6.)
	w.geo.follow(w.actor.position)
	for i in 2:await physics_frame
	w.net.step(expected.time+1.)
	check(machine.drive.phase=="finished" and w.geo.revision==2,"Complete the last legal stroke while streamed out")
	check(absf(w.ops.spoil-expected.cut)<.001,"Wall volume conserved across interruption and streaming")
	check(w.ops.mole.start(skid,plan).contains("No new"),"No paid spoil twice")
	w.actor.warp(face)
	w.geo.follow(face)
	for i in 3:await physics_frame
	var p:=Course.point(machine,plan,12.)
	var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*4.,p-Vector3.UP*3.,1)
	var hit:=w.get_world_3d().direct_space_state.intersect_ray(ray)
	check(hit and absf(hit.position.y-p.y)<.06,"Collision on the finished remote grade")

func _run()->void:
	controls.configure()
	root.add_child(mix)
	mix.library.clear()
	_world()
	await exercise()
	w.free()
	mix.stand_down()
	mix.queue_free()
	await process_frame
	print("%d powered perimeter checks · %d failures"%[checks,failures])
	quit(1 if failures else 0)
