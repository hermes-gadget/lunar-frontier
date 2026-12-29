extends "res://tests/frontier/first_light.gd"
## A hands-on, ordinary-resource replay. No state writes. Land, use scanner
## returns, carry ore, craft, build, enter and leave the first home.
var w:Node
var home:int=0
var _aborting:=false
var _last_frame:=0
var _stuck:=0

func capture(label:String):
	RenderingServer.render_loop_enabled=images
	await super.capture(label)
	RenderingServer.render_loop_enabled=false

func look(yaw:float,pitch:float):
	var e:=InputEventMouseMotion.new()
	e.relative=Vector2(w.actor.yaw-yaw,w.actor.pitch-pitch)/w.controls.mouse_gain
	e.screen_relative=e.relative
	event(e)
	await wait(2)

func face(p:Vector3):
	var delta:Vector3=p-w.camera.position
	await look(atan2(-delta.x,-delta.z),atan2(delta.y,Vector2(delta.x,delta.z).length()))

func walk(p:Vector3,stop:=2.6,run:=true):
	# The hull has no doors. Detour around the sprawled feet if the
	# straight bearing to this survey return crosses the pod.
	var pad:Vector3=w.geo.spawn
	var a:=Vector2(w.actor.position.x-pad.x,w.actor.position.z-pad.z)
	var b:=Vector2(p.x-pad.x,p.z-pad.z)
	var closest:=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,a,b)
	if closest.length()<2.4 and minf(a.length(),b.length())>2.7 and a.dot(b)<0.:
		var across:Vector2=(b-a).normalized().orthogonal()
		if across.dot(a)<0.:across=-across
		if not await _stride(pad+Vector3(across.x,0.,across.y)*5.8,1.,false):return false
	return await _stride(p,stop,run)

func _stride(p:Vector3,stop:float,run:bool):
	var driver:=Vector2(p.x,p.z)
	var start:Vector3=w.actor.position
	var gap:=INF
	var last:=start
	var remaining:=roundi((start.distance_to(p)+25)*60.)
	var blocked:=0
	key(KEY_W,true)
	if run:key(KEY_SHIFT,true)
	while remaining>0:
		var pos:Vector3=w.actor.position
		var delta:=driver-Vector2(pos.x,pos.z)
		gap=delta.length()
		if gap<=stop:break
		var angle:=atan2(-delta.x,-delta.y)
		if absf(w.actor.yaw-angle)>.016:await look(angle,-.147)
		await wait(6)
		remaining-=6
		if last.distance_to(pos)<.045:
			blocked+=1
			if blocked%16==7:await tap(KEY_SPACE)
			if blocked>35:break
		else:blocked=0
		last=pos
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	await wait(37)
	if not verify(gap<=stop,"Reached target %s at %s gap %.1f"%[p,w.actor.position,gap]):
		await capture("stuck")
		return false
	return true

func write_text(value:String)->void:
	for letter in value:
		var e:=InputEventKey.new()
		e.keycode=OS.find_keycode_from_string(letter)
		e.physical_keycode=e.keycode
		e.unicode=letter.unicode_at(0)
		e.pressed=true
		event(e)
		await wait()
		key(e.keycode,false)
	await wait(2)

func pick(k:String)->bool:
	if not w.book.visible:return false
	if w.book.page=="desk" and k!="instruments" and not w.book.rows.any(func(e):return e.id==k) and w.book.rows.any(func(e):return e.id=="instruments"):
		if not await pick("instruments"):return false
	if w.book._face_page():
		# Operation is now a faceplate. Exercise the visible actions through
		# real input instead of looking for hidden legacy ledger rows.
		if k=="rules":
			await tap(KEY_Q)
		else:
			var actions:={"config":4,"trace":5,"cargo":7,"pin":9,"haul":10}
			if not actions.has(k):return verify(false,"Unknown machine face action "+k)
			for i in 12:
				var pos:int=w.book.context.get("face_focus",0)
				if pos==actions[k]:
					await tap(KEY_ENTER)
					return true
				await tap(KEY_DOWN if pos<actions[k] else KEY_UP)
			return verify(false,"Machine face could not reach "+k)
	for i in w.book.rows.size():
		if w.book.current().id==k:
			await tap(KEY_ENTER)
			if k in ["hand","deliver"] and w.book.page=="handover":
				if not verify(w.book.current().id=="send","Review physical shipment"):return false
				await tap(KEY_ENTER)
			return true
		await tap(KEY_DOWN)
	return verify(false,"Cannot reach "+k+" in "+w.book.page)

func mine(k:String,amount:int):
	for attempt in 4:
		if w.pilot.cargo.get(k,0)>=amount:break
		key(KEY_G,true)
		await wait(18)
		await tap(KEY_1+w.wheel.ORES.find(k))
		if k=="ore":await capture("11-geology")
		key(KEY_G,false)
		await wait(5)
		if not verify(w.returns.size()>0 and w.returns[0].item==k,"Survey "+k):return false
		var deposit:Dictionary=w.returns[0]
		print("SURVEY ",k," ",deposit.pos," qty ",deposit.amount)
		var pos:Vector3=deposit.pos
		if w.actor.position.distance_to(pos)>4.:
			await face(pos)
			if not await walk(pos,3.35):return false
		await face(pos+Vector3.UP*.48)
		await wait(12)
		await capture("12-"+k)
		if not verify(w._resource.get("id")==deposit.id,"Mining prompt "+w.prompt):return false
		key(KEY_E,true)
		for n in 240:
			await wait(5)
			if w.pilot.cargo.get(k,0)>=amount or deposit.amount==0:break
		key(KEY_E,false)
		await wait(7)
		print("COLLECTED   ",w.pilot.cargo," prompt ",w.prompt," ",w.visor.headline)
	return verify(w.pilot.cargo.get(k,0)>=amount,"Mined "+str(amount)+" "+k)

func craft(k:String,count:int):
	await tap(KEY_C)
	if k in ["cell","liner","cartridge","regulator"]:await tap(KEY_E)
	# The bench opens on "For this job": use All recipes when the part is not listed.
	var listed:bool=false
	for i in w.book.rows.size():
		if w.book.rows[i].id=="field_"+k:listed=true
	if not listed:
		w.book.accept("tab/1")
		await wait(4)
	# Select the recipe, then set its run count exactly: the opening quote is
	# the useful quantity for the job, not one run.
	for i in w.book.rows.size():
		if w.book.rows[i].id=="field_"+k:
			w.book.choose(i)
			break
	for i in 40:
		if w.book.quantity()<=count:break
		await tap(KEY_LEFT)
	for i in 40:
		if w.book.quantity()>=count:break
		await tap(KEY_RIGHT)
	await wait(4)
	await tap(KEY_ENTER)
	if not verify(not w.ops.forge.is_empty(),"Fabrication of "+k+" "+w.book.message):return false
	if k=="frame":await capture("13-making-frames")
	await tap(KEY_ESCAPE)
	for i in 2000:
		if w.ops.forge.is_empty():break
		await wait(5)
	print("CRAFTED  ",k,"  ",w.pilot.cargo)
	return verify(w.pilot.cargo.get(k,0)>0,"Collected "+k)

func fit_hearth():
	if not verify(w.commission.at_ramp(home) and w.hab.seal_stage(home)==0 and not w.hab.inspect(home).safe,"Unpressurised shell at ramp"):return false
	var console:Node=w.hab_view.animate[home].console
	await face(console.aim_point())
	await wait(36)
	verify(console.phase==0,"Ramp console is ready")
	await capture("15a-liner")
	await pad(JOY_BUTTON_X)
	await tap(KEY_E)
	await wait(95)
	if not verify(w.hab.seal_stage(home)==1 and w.hab.state[home].fit_left==0.,"Mount liner once, ignore repeated input"):return false
	verify(console.phase==1,"Ramp shows mounted liner")
	await capture("15b-regulator")
	await tap(KEY_E)
	await wait(98)
	if not verify(w.hab.seal_stage(home)==2 and w.hab.state[home].charge>0. and w.commission.flight_kj==0.,"Transfer the pioneer reserve once"):return false
	verify(console.phase==2,"Ramp shows mounted regulator")
	await capture("15c-admit")
	await pad(JOY_BUTTON_X)
	await wait(178)
	var info:Dictionary=w.hab.inspect(home)
	if not verify(w.hab.seal_stage(home)==3 and info.powered and info.pressure>.2 and info.pressure<.8 and not info.safe,"Pumping at finite flow into a closed shell"):return false
	await capture("15d-filling")
	await wait(240)
	if not verify(w.hab.state[home].test_hold>0. and not w.hab.inspect(home).safe,"Full pressure still requires a hold"):return false
	await capture("15e-hold")
	await wait(210)
	verify(console.phase==4,"Ramp confirms successful test")
	await capture("15f-online")
	await look(0.,.035)
	return verify(not w.commission.pending.has(home) and w.hab.inspect(home).commissioned,"Test passed under reserve power")

func shelter():
	# Wide, relatively flat apron north of the touchdown point.
	var bench:Vector3=w.geo.spawn+Vector3(0,0,-20)
	if OS.get_cmdline_user_args().has("--east-site"):bench.x+=30.
	if not await walk(bench,2.5):return false
	await look(0.,-.33 if OS.get_cmdline_user_args().has("--east-site") else -.094)
	await tap(KEY_B)
	await tap(KEY_ENTER)
	await wait(15)
	if OS.get_cmdline_user_args().has("--east-site"):
		if not verify(not w.work._active.is_empty() and w.work.title.contains("Ramp clearance"),"Steep aim clears the ramp"):return false
		var projection:Vector3=w.work._active[0].pos
		await tap(KEY_G)
		await look(.09,-.155)
		await wait(12)
		if not verify(w.work.locked and w.work._active[0].pos==projection,"Lock retains the corrected projection"):return false
		await tap(KEY_G)
		await look(0.,-.33)
		await wait(12)
	for i in 20:
		if w.work.problem=="":break
		await look(0.,-.078-i*.002)
		await wait(6)
	print("PROJECTION ",w.work.title," ",w.work.subtitle,"   ",w.work._active)
	await capture("14-hearth-plan")
	if not verify(w.work.problem=="","Buildable location"):return false
	await tap(KEY_E)
	await wait(480)
	home=w.works.nearest("hearth",w.actor.position)
	if not verify(home>0,"Hearth erected"):return false
	var site:Dictionary=w.works.sites[home]
	print("HEARTH ",site," ",w.hab.inspect(home).status)
	await capture("15-h01")
	var entry:Vector3=w.hab.entry(home)
	await face(entry)
	if w.actor.position.distance_to(entry)>2. and not await walk(entry,.88,false):return false
	await look(0.,.035)
	await wait(14)
	print("ACCESS ",w.actor.position," ",entry," ",w.prompt)
	if not await fit_hearth():return false
	await tap(KEY_E)
	await wait(180)
	await capture("16-ramp")
	if not await walk(site.pos+Vector3.BACK*6.8,.51,false):return false
	if not verify(w.hab.chamber_at(w.actor.position)==home,"Entered pressure lock"):return false
	await tap(KEY_E)
	await wait(420)
	await capture("17-lock")
	if not await walk(site.pos+Vector3.BACK*1.9,.5,false):return false
	await wait(85)
	await capture("18-breath")
	print("INSIDE ",w.actor.position,"  ",w.career.era," ",w.hab.inspect(home))
	return verify(w.actor.comfortable and w.career.era==0 and not w.survival.proven(),"Safe breathing is distinct from proving continuous supplies")

func first_breath():
	# This fixture covers only the optional Hearth-first installation.
	await tap(KEY_TAB)
	for i in w.book.rows.size():
		if w.book.current().id=="project/hearth":break
		await tap(KEY_DOWN)
	if not verify(w.book.current().get("id")=="project/hearth","Choose the shelter-first route"):return false
	await tap(KEY_ENTER)
	if not verify(w.pilot.project=="hearth","Track Hearth"):return false
	await tap(KEY_ESCAPE)
	if not await mine("ore",10):return false
	if not await craft("frame",4):return false
	if not await craft("plate",2):return false
	if not await mine("basalt",4):return false
	if not await mine("silica",2):return false
	if not await craft("tiles",2):return false
	if not await craft("seal",2):return false
	return await shelter()

func exercise():
	await cold()
	var district:=0
	var run_seed:=48211
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--landing="):district=int(arg.get_slice("=",1))
		if arg.begins_with("--run-seed="):run_seed=int(arg.get_slice("=",1))
	seed(run_seed)
	if not await fresh(0,district):
		finish()
		return
	w=shell.world
	verify(w.works.sites.is_empty() and w.net.machines.is_empty() and w.hab.pieces.is_empty(),"Start without structures or machines")
	verify(w.pilot.cargo=={"liner":1,"regulator":1,"cartridge":1,"cell":2,"ration":5},"Survey kit and finite emergency rations")
	print("FIELD SEED ",w.world_seed,"   ",w.actor.position)
	if not await first_breath():
		printerr("ABORTED   ",w.actor.position," ",w.prompt," ",w.detail," ",w.work.subtitle)
		await capture("failure")
		failures+=1
	else:
		await tap(KEY_F5)
		verify(not shell.archive.read("quick").is_empty(),"First home save")
	print("SIMULATION TIME ",w.elapsed," s / WALK ",w.pilot.travel," m")
	finish()
