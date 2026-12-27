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

func pick(k:String)->bool:
	if not w.book.visible:return false
	for i in w.book.rows.size():
		if w.book.current().id==k:
			await tap(KEY_ENTER)
			return true
		await tap(KEY_DOWN)
	return false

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
	for i in range([1,2,4,8,10,12,16,20,24,32,50,100].find(count)):await tap(KEY_RIGHT)
	if not await pick("field_"+k):return false
	if not verify(not w.ops.forge.is_empty(),"Fabrication of "+k+" "+w.book.message):return false
	if k=="frame":await capture("13-making-frames")
	await tap(KEY_ESCAPE)
	for i in 2000:
		if w.ops.forge.is_empty():break
		await wait(5)
	print("CRAFTED  ",k,"  ",w.pilot.cargo)
	return verify(w.pilot.cargo.get(k,0)>0,"Collected "+k)

func shelter():
	# Wide, relatively flat apron north of the touchdown point.
	var bench:Vector3=w.geo.spawn+Vector3(0,0,-20)
	if not await walk(bench,2.5):return false
	await look(0.,-.094)
	await tap(KEY_B)
	await tap(KEY_ENTER)
	await wait(15)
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
	return verify(w.actor.comfortable and w.career.era==1,"Safe breathing and Foundations")

func first_breath():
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
	seed(48211)
	if not await fresh():
		finish()
		return
	w=shell.world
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
