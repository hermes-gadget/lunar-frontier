extends SceneTree
## Paid construction and physical terrain with an Era 06 fixture. Exercise
## the same field projection, grid tick, save codec and streamed collision
## that a player uses. No sandbox or unlimited-material bypass.
const Expedition=preload("res://scripts/frontier/expedition.gd")
const Course=preload("res://scripts/frontier/dig/course.gd")
const Network=preload("res://scripts/frontier/industry/network.gd")
var w:Expedition
var controls:=Expedition.Inputs.new()
var mix:=Expedition.Audio.new()
var failures:=0
var checks:=0
var skid:=0
var power:=0
var face:=Vector3.ZERO
var plan:={}
var expected:={}


func _initialize()->void:
	if not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Use an isolated LF_PROFILE under /tmp/lf-")
		quit(2)
		return
	_run.call_deferred()


func check(ok:bool,why:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",why)
	return ok


func _world(save:Dictionary={})->void:
	w=Expedition.new()
	w.process_mode=Node.PROCESS_MODE_DISABLED
	root.add_child(w)
	var detail:=2 if "--quality=high" in OS.get_cmdline_user_args() else 0
	w.begin(controls,mix,detail,0,115810,false,false,save)
	# Keep the terrain live even though we drive the expedition clock ourselves.
	w.geo.process_mode=Node.PROCESS_MODE_ALWAYS
	if save.is_empty():w._descend(w.TOUCHDOWN)


func key(k:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=true
	w.input(e)


func pad(button:JoyButton)->void:
	var e:=InputEventJoypadButton.new()
	e.button_index=button
	e.pressed=true
	w.input(e)


func mouse(button:MouseButton)->void:
	var e:=InputEventMouseButton.new()
	e.button_index=button
	e.pressed=true
	w.input(e)


func _buy(kind:String,xz:Vector2,yaw:=0)->int:
	var part:=w.works.snap(kind,w.geo.ground(xz),yaw,false,0)
	var id:=w.next_id
	w.pilot.cargo=w.works.cards[kind].cost.duplicate()
	var reason:=w.works.place([part])
	if not check(reason=="" and w.pilot.cargo.is_empty(),"paid "+kind+" · "+reason):return 0
	return id


func _lead(a:int,b:int)->void:
	w.pilot.cargo={"wire":15}
	var issue:=w.works.connect_line({"kind":"power","a":a,"b":b,"via":[],"filter":"","tier":1})
	check(issue=="" and w.pilot.cargo.get("wire",0)<15,"power lead · "+issue)


func _grid(id:int,xz:Vector2)->void:
	power=_buy("fission",xz)
	var radiator:=_buy("radiator",xz+Vector2(12,9))
	_lead(power,id)
	_lead(power,radiator)
	w.works.step(17.)
	check(w.net.machines[power].enabled,"commissioned supply")


func _operator()->bool:
	var home:=w.geo.ground(Vector2(16,22))
	face=w.geo.ground(Vector2(22,23))
	w.actor.warp(face)
	w.career.era=4
	var piece:=w.works.snap("roadheader",home,0,false,0)
	check(w.works.check(piece)=="Technology locked","requires Era 06")
	w.career.era=5
	check(w.works.place([piece]).begins_with("Need "),"no free machine")
	w.pilot.cargo=w.works.cards.roadheader.cost.duplicate()
	skid=w.next_id
	w.book.open("earth")
	w.book.invoke("roadheader",false)
	check(w.work.tool=="place" and w.work.kind=="roadheader","earthworks catalogue")
	w.work.locked=true
	w.work.fixed=home
	w.work.yaw=0
	w.work.preview(.1)
	mouse(MOUSE_BUTTON_LEFT)
	if not check(skid in w.net.machines and w.pilot.cargo.is_empty(),"paid placement · "+w.work.problem):return false
	var m:Dictionary=w.net.machines[skid]
	check(not w.net.has_port(skid,"pipe",true) and w.net.has_port(skid,"power",false),"power-only skid")
	w.book.open("station",{"id":skid})
	check(w.book.current().id=="mole/survey","inspector selects survey")
	w.book.accept()
	if not check(w.work.tool=="drive","start projection"):return false
	mouse(MOUSE_BUTTON_WHEEL_UP)
	check(w.work.course.count==7,"wheel length")
	key(KEY_Z)
	check(w.work.course.count==6,"keyboard length")
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(w.work.course.count==7,"pad length")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(w.work.course.mode=="grade","pad profile")
	key(KEY_G)
	check(w.work.course.mode=="tunnel","keyboard profile")
	pad(JOY_BUTTON_LEFT_SHOULDER)
	check(w.book.visible and w.book.page=="tools" and w.book.current().id=="mode","pad tool menu")
	w.book.invoke("grade",true)
	w.book.invoke("grade",true)
	w.book.invoke("view",false)
	plan=w.work.course.duplicate()
	check(plan.grade==-16,"menu adjustment")
	w.work.preview(.2)
	expected=w.ops.mole.quote(skid,plan)
	if not check(expected.error=="" and expected.cut>0.,"survey · "+expected.error):return false
	check(w.work._paths.size()>=plan.count+4 and w.work.subtitle.contains("kWh"),"all sections and energy projected")
	w.actor.warp(Course.point(m,plan,3.)+Vector3.UP)
	w.work.preview(.6)
	check(w.work.problem.contains("people"),"cached volume still checks occupants")
	w.actor.warp(face)
	w.work.preview(.6)
	check(w.geo.revision==0 and not m.has("drive"),"survey is non-destructive")
	pad(JOY_BUTTON_X)
	if not check(Course.busy(m) and w.work.tool=="","engage by pad"):return false
	w.net.step(5.)
	check(not m.powered and m.drive.spent==0. and m.drive.energy==0.,"disconnected cutter")
	check(w.works.can_remove(skid).contains("Stop"),"no salvage while deployed")
	return true


func _interrupt()->bool:
	var m:Dictionary=w.net.machines[skid]
	_grid(skid,Vector2(16,40))
	w.net.step(1.5)
	if not check(m.running and is_equal_approx(m.drive.energy,27.),"18 kW load on served ticks · "+m.status):return false
	var paid:float=m.drive.spent
	w.net.machines[power].enabled=false
	w.net.step(12.)
	check(not m.powered and m.drive.spent==paid and m.drive.energy==27.,"power interruption preserves paid progress")
	w.net.machines[power].enabled=true
	var at:=Course.point(m,plan,4.)
	at.y=w.geo.height(at.x,at.z)
	w.actor.warp(at)
	w.net.step(1.)
	check(m.drive.phase=="paused" and m.drive.reason.contains("people"),"person safety trip")
	check(w.ops.mole.resume(skid)!="","cannot restart on an occupant")
	w.actor.warp(face)
	check(w.ops.mole.resume(skid)=="","resume after clearance")
	var block:=_buy("battery",Vector2(at.x,at.z))
	w.net.step(m.drive.need+2.)
	if not check(m.drive.phase=="paused" and w.geo.revision==0 and w.ops.spoil==0.,"building added after survey"):return false
	check(w.works.dismantle(block)=="","remove obstruction")
	check(w.ops.mole.resume(skid)=="","station reset")
	w.net.step(2.)
	if not check(m.drive.index==1 and m.drive.spent>0.,"partial second stroke · "+m.status):return false
	w.net_view.refresh(face)
	var rig=w.net_view.stations[skid].rig
	rig.sample(m,.1)
	var pose:Transform3D=rig._drum.transform
	rig.sample(m,.1)
	check(rig._drum.transform!=pose,"animated live cutter")
	w.net.step(m.drive.need-m.drive.spent-1.)
	check(not w.geo._surface._upcoming.is_empty() and w.geo.revision==1,"next surface staged, no early terrain mutation")
	w.net.machines[power].enabled=false
	w.net.step(1.)
	pose=rig._drum.transform
	rig.sample(m,.1)
	check(rig._drum.transform==pose,"unpowered cutter stationary")
	return true


func _reload()->bool:
	var record:Dictionary=bytes_to_var(var_to_bytes(w.snapshot()))
	if not check(w.Manifest.valid(record),"valid expedition archive"):return false
	var before:Dictionary=record.industry.machines[skid].drive.duplicate(true)
	var spoil:=w.ops.spoil
	var corrupt:Dictionary=record.industry.duplicate(true)
	corrupt.machines[skid].drive.plan.count=999
	check(not Network.new().restore(corrupt),"reject malformed stroke counts")
	w.free()
	await process_frame
	_world(record)
	var m:Dictionary=w.net.machines[skid]
	if not check(m.drive==before and w.geo.revision==1 and w.ops.spoil==spoil,"save mid-outage and reload"):return false
	check(w.geo._surface._upcoming.is_empty(),"closed worker jobs stay out of the archive")
	w.net.step(9.)
	check(m.drive==before,"no unpaid restart")
	w.net.machines[power].enabled=true
	w.net.step(expected.time+5.)
	if not check(m.drive.phase=="finished","completed after power restored · "+m.status+" · "+m.drive.reason):return false
	check(w.geo.revision==plan.count,"one persistent edit per new stroke")
	check(absf(w.ops.spoil-expected.cut)<.01 and is_equal_approx(m.drive.cut,w.ops.spoil),"spoil conserved across reload")
	check(m.drive.energy>=expected.time*Course.LOAD and m.demand==Course.IDLE,"idle demand restored after paid run")
	check(w.ops.mole.start(skid,plan).contains("No new"),"repeated path cannot duplicate spoil")
	check(w.net.produced.is_empty(),"spoil is not ore")
	print("Mole · %d strokes · %.1f m³ cut · %.3f kWh"%[m.drive.index,m.drive.cut,m.drive.energy/3600.])
	return true


func _walk_bore()->void:
	var m:Dictionary=w.net.machines[skid]
	var rock:=Course.point(m,plan,51.)
	check(w.geo.solid(rock+Vector3.UP*7.) and not w.geo.solid(rock+Vector3.UP*3.),"solid roof and hollow bore")
	for i in range(1,56):
		var floor_point:=Course.point(m,plan,i)
		check(absf(w.geo.floor_at(floor_point+Vector3.UP*1.5)-floor_point.y)<.01,"floor at %d m"%i)
	# Probe both sides of the z=0 and z=-32 tile joins in the physics world.
	w.geo.follow(rock,rock)
	await physics_frame
	await physics_frame
	for z:float in [.38,-.38,-31.62,-32.38]:
		var p:=Course.point(m,plan,m.pos.z-Course.START-z)
		var hit:=w.cast_ray(p+Vector3.UP*1.8,p-Vector3.UP*1.2)
		check(hit.has("position") and absf(hit.position.y-p.y)<.24,"collision across z=%.2f"%z)


func _grade()->void:
	var where:=Vector2(27,67)
	face=w.geo.ground(where+Vector2(1,6))
	w.actor.warp(face)
	var id:=_buy("roadheader",where,1)
	var m:Dictionary=w.net.machines[id]
	var p:={"mode":"grade","width":7,"height":5,"count":2,"grade":2,"lift":5}
	_grid(id,where+Vector2(16,0))
	var spoil:=w.ops.spoil
	w.ops.spoil=0.
	check(w.ops.mole.start(id,p).contains("loose spoil"),"no unfunded backfill")
	w.ops.spoil=spoil
	var q:=w.ops.mole.quote(id,p)
	if not check(q.error=="" and q.fill>q.cut,"grade preview · "+q.error):return
	check(w.ops.mole.start(id,p)=="","engage graded cut")
	w.net.step(1.)
	w.book.open("station",{"id":id})
	w.book.accept()
	w.net.step(3.)
	check(m.drive.phase=="paused" and m.drive.spent==1.,"hold while powered")
	w.book.accept()
	w.book.close()
	w.net.step(q.time+2.)
	check(m.drive.phase=="finished" and absf(w.ops.spoil-(spoil+q.cut-q.fill))<.01,"reuse spoil at exact cut/fill balance")
	var point:=Course.point(m,p,12.)
	check(absf(w.geo.height(point.x,point.z)-point.y)<.02,"east-west inclined road")
	check(w.works.can_remove(id)=="","redeploy after completion")
	print("Grade · %.1f m³ fill · %.1f m³ remaining"%[q.fill,w.ops.spoil])


func _banks()->void:
	var here:=Vector2(-16,-22)
	face=w.geo.ground(here+Vector2(6,-2))
	w.actor.warp(face)
	var id:=_buy("roadheader",here,2)
	var m:Dictionary=w.net.machines[id]
	var p:={"mode":"tunnel","width":8,"height":6,"count":24,"grade":-18,"lift":-3}
	var banks:=[]
	var capacity:=0.
	for x in [-10,-4,4,10]:
		var at:=here+Vector2(x,-9)
		var bank:=_buy("battery",at)
		w.actor.warp(w.geo.ground(at+Vector2(0,-3)))
		w.pilot.cargo={"cell":1}
		w.ops.prime(bank)
		capacity+=w.net.machines[bank].charge
		_lead(bank,id)
		banks.append(bank)
	w.actor.warp(face)
	var initial:=w.geo.revision
	var q:=w.ops.mole.quote(id,p)
	if not check(q.error=="" and w.ops.mole.start(id,p)=="","full tether · "+q.error):return
	for i in 3:w._simulate(.5,false)
	var remaining:=0.
	for bank in banks:remaining+=w.net.machines[bank].charge
	var used:=(capacity-remaining)*3600.
	check(m.drive.energy==27. and used>=27. and used<30.,"grid drained stored energy and cable losses")
	w.net.machines[banks[0]].enabled=false
	w.net.machines[banks[1]].enabled=false
	for i in 4:w._simulate(.5,false)
	check(m.drive.energy==27. and not m.powered,"insufficient peak capacity stalls the head")
	for bank in banks:w.net.machines[bank].enabled=true
	for i in 120:
		w.net.step(.5)
		if m.tripped:break
	check(m.tripped and not m.running,"uncooled drive trips")
	if "--long" in OS.get_cmdline_user_args():
		_grid(id,here-Vector2(0,33))
		w.net.step(q.time+150.)
		check(m.drive.phase=="finished" and w.geo.revision==initial+p.count,"full drive recovered from thermal hold")
		var end:=Course.point(m,p,191.)
		check(absf(w.geo.floor_at(end+Vector3.UP)-end.y)<.02,"far end of the 192 m tunnel")
		print("Long drive · %d strokes · %.1f m³ · %.2f kWh"%[m.drive.index,m.drive.cut,m.drive.energy/3600.])
		return
	var progress:=w.geo.revision
	w.book.open("station",{"id":id})
	w.book.invoke("mole/stop",false)
	check(Course.busy(m),"stopping requires confirmation")
	w.book.invoke("mole/stop",false)
	w.book.close()
	w.net.step(90.)
	check(not Course.busy(m) and w.works.can_remove(id)=="" and w.geo.revision==progress,"stop leaves paid strokes intact")


func _wait_for_stage(at:Vector3)->bool:
	var deadline:=Time.get_ticks_msec()+5000
	var jobs:Dictionary=w.geo._surface._upcoming
	while Time.get_ticks_msec()<deadline:
		w.geo.follow(at,at)
		if not jobs.is_empty() and jobs.values().all(func(job):return job.has("ready")):return true
		await process_frame
	return false


func _prediction()->void:
	# A different hand cut wins the same tile before the drive is paid.
	# Verify support and cast against the committed shape, then shut down
	# with a fresh worker still outstanding.
	var at:=w.geo.ground(Vector2(49,92))
	w.geo.follow(at,at)
	var op:={"mode":"tunnel","pos":at-Vector3.UP*2.5,"size":Vector3(6,6,8)}
	w.geo.stage_stroke(op)
	if not check(await _wait_for_stage(at),"build speculative surface"):return
	check(w.geo.solid(at-Vector3.UP*.45),"staging cannot alter support")
	op.pos=at-Vector3.UP*.85
	var q:=w.geo.edit(op)
	check(q.ok and w.geo.solid(at-Vector3.UP*1.2),"hand edit wins over predicted cut")
	await physics_frame
	await physics_frame
	var hit:=w.cast_ray(at+Vector3.UP,at-Vector3.UP*3.)
	check(hit.has("position") and absf(hit.position.y-op.pos.y)<.15,"old worker cannot replace hand collision")
	op.pos.y-=.6
	w.geo.stage_stroke(op)
	if not check(await _wait_for_stage(at),"recompute after stale edit"):return
	var tile:=w.geo.Bed.key(at.x,at.z)
	var ready:Dictionary=w.geo._surface._upcoming[tile].ready
	w.geo.edit(op)
	check(is_same(w.geo._surface._cache[tile],ready),"matching visual and physics swap together")
	op.pos.y-=.6
	w.geo.stage_stroke(op)
	check(not w.geo._surface._upcoming.is_empty(),"stage on shutdown")


func _run()->void:
	controls.configure()
	root.add_child(mix)
	mix.library.clear()
	_world()
	if _operator() and _interrupt() and await _reload():
		await _walk_bore()
		_grade()
		_banks()
		await _prediction()
	w.free()
	mix.stand_down()
	mix.queue_free()
	await process_frame
	print("%d roadheader checks · %d failures"%[checks,failures])
	quit(1 if failures else 0)
