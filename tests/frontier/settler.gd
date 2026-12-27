extends "res://tests/frontier/field_run.gd"
## Longer player routes. A previous chapter may be resumed by copying its
## ordinary profile into a fresh /tmp/lf-* directory. Never edit the save.
var last_id:=0
var legs:={}
var starting_time:=0.

func join_campaign()->bool:
	await cold()
	if shell.menu.latest=="":
		seed(48211)
		if not await fresh():return false
		w=shell.world
		if not await first_breath():return false
		await tap(KEY_F5)
	else:
		await tap(KEY_ENTER)
		if not await settle():return false
		w=shell.world
	if not verify(w.world_seed==115810 and not w.sandbox,"Ordinary Landing Bench campaign"):return false
	home=w.works.nearest("hearth",w.actor.position)
	if not verify(home>0,"Commissioned home present"):return false
	if not verify(w.career.objective(w)!="Choose a site","Restored objective"):return false
	starting_time=w.elapsed
	print("CONTINUE  ",w.career.name_for(),"  at ",w.actor.position,"  inventory ",w.pilot.cargo)
	return true

func close_leg(ok:bool,save:=true):
	if ok and save:
		await tap(KEY_F5)
		var data:Dictionary=shell.archive.read("quick")
		verify(not data.is_empty() and absf(data.state.seconds-w.elapsed)<1.,"Checkpoint write")
	elif not ok:
		if not failures:verify(false,"Unsuccessful campaign leg")
		if w:
			print("STOP  ",w.actor.position,"  prompt ",w.prompt,"  ",w.detail,"  ",w.visor.headline," / ",w.visor.sub,"  ",w.work.subtitle,"  ",w.book.message)
			await capture("failure")
	if w:print("SESSION %.1f s / %.1f s total · %.1f m on foot  "%[w.elapsed-starting_time,w.elapsed,w.pilot.travel],w.pilot.cargo)
	finish()

func reload()->bool:
	var old:Node=w
	var stored:Dictionary=w.pilot.cargo.duplicate()
	var position:Vector3=w.actor.position
	var map:Dictionary=w.works.sites.duplicate(true)
	var carried:Dictionary=w.net.produced.duplicate()
	var tick:float=w.net.clock
	# The first live frames can finish an order, even while the rover is
	# stationary. Check the exact production ledger while the restored
	# scene is mounted but before its physics and grid have resumed.
	var boundary:={}
	var previous_id:=old.get_instance_id()
	var observe:=func():
		if shell.loading and shell.world and shell.world.get_instance_id()!=previous_id and shell.world.live:
			boundary.clock=shell.world.net.clock
			boundary.produced=shell.world.net.produced.duplicate()
	process_frame.connect(observe)
	await tap(KEY_F5)
	await tap(KEY_F9)
	await tap(KEY_F9)
	var loaded:bool=await settle()
	process_frame.disconnect(observe)
	if not loaded:return false
	w=shell.world
	if not verify(boundary.get("clock")==tick and boundary.get("produced")==carried,"Restore exact pre-tick totals"):return false
	if carried!=w.net.produced:print("Production resumed at ",tick," s   →   ",w.net.clock," s")
	# Only a parked rover is allowed to settle on its struts. Every other
	# field on the rover and all fixed site records must still match.
	var vehicle:int=w.freight.vehicle
	if vehicle and map.has(vehicle) and w.works.sites.has(vehicle):
		if not verify(map[vehicle].pos.distance_to(w.works.sites[vehicle].pos)<.20,"Restored vehicle on the same ground"):return false
		map[vehicle].pos=w.works.sites[vehicle].pos
	return verify(old!=w and w.actor.position.distance_to(position)<.2 and w.pilot.cargo==stored and w.works.sites==map and w.net.clock>=tick,"Restored session, site, inventory and progress")

func exit_hearth()->bool:
	var cabin:Dictionary=w.works.sites[home]
	var chamber:Vector3=cabin.pos+Vector3.BACK*6.8
	var front:Vector3=cabin.pos+Vector3.BACK*3.85
	if not await walk(front,.24,false):return false
	await look(PI,-.025)
	await wait(9)
	if not verify(w._dock==home,"Inner lock control"):return false
	if w.hab.state[home].inner<.95:
		await tap(KEY_E)
		await wait(360)
	if not await walk(chamber,.32,false):return false
	await wait(12)
	if not verify(w.hab.chamber_at(w.actor.position)==home,"Lock egress"):return false
	await tap(KEY_E)
	await wait(360)
	await capture("20-leaving")
	if not await walk(w.hab.entry(home)+Vector3.BACK*2.,.5,false):return false
	return verify(not w.actor.comfortable,"Suit re-equipped for EVA")

func catalogue(k:String)->bool:
	await tap(KEY_B)
	var category:String=w.works.cards[k].category
	for n in w.book.tabs.size():
		if w.book.tabs[w.book.tab]==category:break
		await tap(KEY_E)
	if not await pick(k):return verify(false,"Locate "+k+" in "+category)
	return verify(w.work.kind==k,"Project "+k)

func project(k:String,pos:Vector3,turn:=0)->bool:
	await face(pos)
	if not await catalogue(k):return false
	for i in 4:
		if w.work.yaw==turn:break
		await tap(KEY_R)
	await wait(9)
	return true

func commit_projection(k:String,shot:="")->bool:
	var before:int=w.works.count(k)
	if w.work.problem!="":
		print("BUILD  ",k,"  ",w.work.problem,"  ",w.work._active,"  from ",w.actor.position)
		return verify(false,"Valid projection for "+k)
	if shot!="":await capture(shot)
	await tap(KEY_E)
	await wait(9)
	if not verify(w.works.count(k)==before+1,"Placed "+k+"  "+w.visor.sub):return false
	last_id=w.works.sites.keys().back()
	print("PLACED ",last_id,"  ",k,"  ",w.works.sites[last_id].pos)
	if w.work.tool!="":await tap(KEY_ESCAPE)
	return true

func place(k:String,pos:Vector3,turn:=0,shot:="")->bool:
	if not await project(k,pos,turn):return false
	return await commit_projection(k,shot)

func target(id:int)->bool:
	var site:Dictionary=w.works.sites[id]
	var approach:Vector3=w.actor.position-site.pos
	approach.y=0
	var size:Vector3=w.works.dimensions(site)
	var front:=approach.normalized()*minf(size.x,size.z)*.42
	var points:=[Vector3.UP*.96,Vector3.UP*1.75,Vector3.UP*.44,Vector3.UP*2.6,Vector3.UP*.18,
			front+Vector3.UP*size.y*.75,front+Vector3.UP*size.y*.9,front+Vector3.UP*size.y*.4]
	# A freight lane is open in the middle. Use the near edge of the
	# walkable deck when the sight line goes straight through the gate.
	if site.kind in ["terminal","station","hopper"]:points.append(front*.76+Vector3.UP*.1)
	for offset in points:
		await face(site.pos+offset)
		await wait(5)
		if w.work.tool!="" and w.work.target==id or w.work.tool=="" and w._target==id:return true
	print("TARGET  ",id,"  ",site.kind,"  Hit ",w.work.target," / ",w._target," at ",w.work._point," from ",w.actor.position," to ",site.pos)
	return verify(false,"Sight line to "+site.kind)

func wire(k:String,a:int,b:int,shot:="")->bool:
	var before:int=w.net.links.size()
	if w.work.tool!="link" or w.work.kind!=k:
		if w.work.tool!="":await tap(KEY_ESCAPE)
		await tap(KEY_T)
		if not await pick(k):return verify(false,"Select "+k)
	if not await target(a):return false
	await tap(KEY_E)
	if not verify(w.work.start==a,"Output for "+k):return false
	if not await target(b):return false
	if shot!="":await capture(shot)
	if not verify(w.work.problem=="","Connect "+k+"  "+w.work.problem):return false
	await tap(KEY_E)
	await wait(8)
	return verify(w.net.links.size()==before+1,"Linked %d → %d "%[a,b]+w.visor.sub)

func survey(k:String,seams:=false)->Dictionary:
	key(KEY_G,true)
	await wait(20)
	if w.wheel.seam!=seams:await tap(KEY_TAB)
	await tap(KEY_1+w.wheel.ORES.find(k))
	key(KEY_G,false)
	await wait(8)
	if not verify(w.returns.size()>0 and w.returns[0].item==k,"Survey "+k):return {}
	return w.returns[0]

func surface(point:Vector3)->Vector3:
	return Vector3(point.x,w.geo.floor_at(point+Vector3.UP*3.),point.z)

func harvest(k:String,n:int)->bool:
	var end:int=w.pilot.cargo.get(k,0)+n
	for i in 9:
		if w.pilot.cargo.get(k,0)>=end:return true
		var p:Dictionary=await survey(k)
		if p.is_empty():return false
		print("SAMPLE ",p.item," ",p.pos," stock ",p.amount)
		if w.actor.position.distance_to(p.pos)>4. and not await walk(p.pos,3.25):return false
		await face(p.pos+Vector3.UP*.38)
		await wait(8)
		if not verify(w._resource.get("id")==p.id,"Facing "+k):return false
		key(KEY_E,true)
		var before:int=w.pilot.cargo.get(k,0)
		for j in 350:
			await wait(5)
			if w.pilot.cargo.get(k,0)>=end or p.amount==0 or not w.pilot.room(k):break
		key(KEY_E,false)
		await wait(6)
		if not verify(w.pilot.cargo.get(k,0)>before,"Mining "+k+" · "+w.visor.headline):return false
	return verify(w.pilot.cargo.get(k,0)>=end,"Working stock "+k)

func close_pages():
	for i in 8:
		if not w.book.visible:break
		await tap(KEY_ESCAPE)

func inspect_station(id:int)->bool:
	if not await target(id):return false
	await tap(KEY_E)
	return verify(w.book.visible and w.book.subject()==id,"Open "+str(id)+" controls")

func toggle_line(id:int,link:int)->bool:
	var old:bool=w.net.links[link].enabled
	if not await inspect_station(id):return false
	await tap(KEY_E)
	if not await pick("line/"+str(link)) or not await pick("switch"):return false
	await close_pages()
	return verify(w.net.links[link].enabled!=old,"Line isolation")

func cargo(id:int,k:String,count:int,take:=true)->bool:
	var old:int=w.pilot.cargo.get(k,0)
	if not await inspect_station(id):return false
	if not await pick("cargo"):return false
	if not take:await tap(KEY_E)
	for i in range(count-1):await tap(KEY_RIGHT)
	if not await pick("stack/"+k):return verify(false,"Stocked "+k+" at %d "%id+str(w.ops.stock(id)))
	await wait(6)
	if not verify(w.pilot.cargo.get(k,0)==old+(count if take else -count),"Move %d × %s "%[count,k]+w.book.message):return false
	await close_pages()
	return true

func scroll_height(metres:int):
	for i in absi(metres):
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_WHEEL_UP if metres>0 else MOUSE_BUTTON_WHEEL_DOWN
		e.pressed=true
		e.factor=1.
		event(e)
		await wait()
		e=e.duplicate()
		e.pressed=false
		event(e)
		await wait()
	await wait(8)
