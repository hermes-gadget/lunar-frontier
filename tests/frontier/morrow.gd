extends "res://tests/frontier/wayfarer.gd"
## Controlled field route. Long journeys are shortened only by placing
## the test pilot at a surveyed approach. At each stop use the actual
## world, gear, locks, survey records, weather and instrument transactions.
const Cavern:=preload("res://scripts/frontier/geo/cavern.gd")
const Readouts:=preload("res://scripts/frontier/ui/readouts.gd")
const Crossing:=preload("res://scripts/frontier/range/crossing.gd")
const Link:=preload("res://scripts/frontier/industry/utilities.gd")
var alt:=false
var ids:=[]
var anchor:=Vector3.ZERO

func press(row:String)->bool:
	if not verify(w.book.visible and w.book.page=="expedition","Inspect first   "+row):return false
	for i in w.book.rows.size():
		if w.book.rows[i].id!=row:continue
		w.book.choose(i)
		await tap(KEY_ENTER)
		return true
	return verify(false,"No action "+row+"   /   "+str(w.book.rows.map(func(e):return e.id)))

func plate(i:int)->bool:
	await close_pages()
	var s=rig.story
	var p:Vector3=s.posts[i]
	var dir:=Vector3.BACK.rotated(Vector3.UP,-.371*i)
	var q:=p+dir*3.23
	q.y=w.geo.floor_at(q+Vector3.UP*1.2)
	w.actor.warp(q+Vector3.UP*.13,-.371*i,-.13)
	w.geo.follow(w.actor.position,w.actor.position)
	rig.art.refresh()
	await wait(24)
	await face(p+Vector3.UP*1.412+dir*.89)
	w._survey()
	print("READ ",i,"  ",q,"  ",w.actor.position,"  ",w.prompt)
	if not verify(rig.target.get("i")==i and not rig.target.below,"Target surface "+W8.TITLES[i]):return false
	if images:await capture("surface-%d"%i)
	await tap(KEY_E)
	return verify(w.book.page=="expedition" and w.book.context.get("site_index")==i,"Opened physical panel")

func lower(i:int)->bool:
	await close_pages()
	var s=rig.story
	var site:Vector3=s.records[i]
	var gap:=INF
	var ground:=Vector3.INF
	for j in 24:
		var pos:Vector3=site+Vector3.BACK.rotated(Vector3.UP,j*TAU/24.)*2.57
		var column:Array=w.geo.bed.column(pos.x,pos.z)
		if column.size()<3 or column[1]-column[0]<2.91:continue
		pos.y=column[0]
		if absf(site.y-pos.y)<gap:
			ground=pos
			gap=absf(site.y-pos.y)
	if not verify(ground.is_finite() and gap<.96,"Reachable recorder   "+str(i)+"   "+str(site)+"   "+str(gap)):return false
	w.actor.warp(ground+Vector3.UP*.17)
	w.geo.follow(w.actor.position,w.actor.position)
	rig.art.refresh()
	await wait(24)
	await face(site+Vector3.UP*1.)
	w._survey()
	if not verify(rig.reach(site,4.76),"Reach underground   "+str(i)+" "+w.prompt+"   "+str(w.actor.position)):return false
	print("VAULT ",i,"  ",w.actor.position,"  ",w.prompt)
	return true

func deploy_tool(kind:String)->bool:
	var end:int=rig.serial
	var why:=""
	for j in 12:
		await look(w.actor.yaw+PI*.31,-.17)
		why=rig.tools.deploy(kind)
		if end<rig.serial:break
	print("DEPLOY ",kind,"    ",why)
	return verify(end<rig.serial,"Place "+kind+"   ·   "+why)

func open_log(i:int)->bool:
	if not await plate(i):return false
	var s=rig.story
	if not await press("read"):return false
	if not verify(s.progress[i].phase==1 and w.pilot.pin.pos==s.roots[i],"Morrow lead "+str(i)):return false
	if not await lower(i):return false
	if not verify(s.read(rig,i,true).contains("staff"),"No blind scan"):return false
	if not await deploy_tool("strata_probe"):return false
	if not verify(s.progress[i].staff and w.pilot.pin.pos==s.records[i],"Seismic bearing "+str(i)):return false
	w.pilot.lamp=false
	verify(s.read(rig,i,true).contains("Light"),"Require illumination")
	if not await deploy_tool("survey_lamp"):return false
	if s.unstable(i):
		verify(s.read(rig,i,true).contains("prop"),"Brace before recovery")
		if not await deploy_tool("rock_jack"):return false
		verify(rig.braced(i),"Surveyed roof supported")
	await face(s.records[i]+Vector3.UP)
	w._survey()
	if images:await capture("vault-%d"%i)
	if rig.target.get("i")==i:
		await tap(KEY_E)
		if not await press("record"):return false
	else:
		# The nearest piece of placed kit should not occlude the journal.
		w.book.open("expedition",{"site_index":i,"below":true})
		if not await press("record"):return false
	if not verify(s.progress[i].phase==2 and s.progress[i].log,"Sable evidence"):return false
	if images:await capture("account-%d"%i)
	return true

func rebuild_site(i:int)->bool:
	if not await plate(i):return false
	var s=rig.story
	var v:Vector2i=s.TARGET[i]
	if not await press("rebuild"):return false
	if not verify(s.progress[i].phase==3,"Restored hardware"):return false
	if not await press("test"):return false
	verify(s.progress[i].phase==3 and s.progress[i].trials==1,"Bad calibration does not advance")
	for axis in 2:
		for k in v[axis]:
			if not await press("axis/%d"%axis):return false
	if images:await capture("instrument-%d"%i)
	if not await press("test"):return false
	if not verify(s.progress[i].phase==4 and s.progress[i].trials==2,"Passed a live test"):return false
	if images:await capture("choice-%d"%i)
	if i==4:return true
	var side:=1 if alt else 0
	var action:="result/%d"%side
	if not await press(action):return false
	verify(not s.done(i),"Review before payment")
	if not await press(action):return false
	if not verify(s.done(i,side),"Selected permanent result "+str(i)+"   "+w.book.message):return false
	verify(s.decide(rig,i,1-side).contains("closed"),"Cannot replace the outcome")
	if images:await capture("restored-%d"%i)
	await close_pages()
	return true

func verify_outcomes()->bool:
	var s=rig.story
	verify(w.net.learned.has("fines_return" if alt else "brine_return"),"Filtration or recovery available")
	verify(w.net.reinforced==alt and w.net.reclaimed!=alt,"Persistent grid or heat controls")
	var rows:Array=Readouts.status(w,6)
	verify(rows.size()>5 if not alt else rows.size()==5,"Deep map or orbit tracking")
	if not alt:
		verify(Crossing.valid(w.geo.snapshot().edits),"Permanent crossing")
		for j in 49:
			var p:=Crossing.WEST.lerp(Crossing.EAST,j/48.)
			verify(not w.geo.solid(p+Vector3.UP*1.73),"Tunnel obstruction "+str(j))
	else:
		if not await plate(2):return false
		var order:Dictionary=s.EXCHANGE[floori(w.elapsed/600.)%s.EXCHANGE.size()][0]
		for k in order:w.pilot.retain(k,order[k])
		var problem:String=s.trade(rig)
		verify(s.exchanges==1,"Delivery debited   "+problem)
		verify(s.trade(rig).contains("Wait"),"No double claim")
		await close_pages()
	return true

func _test()->bool:
	rig=w.expeditions
	var s=rig.story
	verify(Manifest.valid(w.snapshot()),"Valid opening save")
	verify(not s.unlocked(1) and not s.unlocked(4),"Leads stay concealed")
	await tap(KEY_TAB)
	if not await pick("expedition"):return false
	if images:await capture("journal")
	if not await press("site/0"):return false
	if not await press("track"):return false
	verify(w.pilot.pin.pos==s.posts[0] and s.progress[0].phase==0,"No remote operation")
	for i in 4:
		if not await open_log(i) or not await rebuild_site(i):return false
		if not verify(Manifest.valid(w.snapshot()),"Archive checkpoint "+W8.TITLES[i]):return false
	if not await verify_outcomes():return false
	var corrupt:Dictionary=w.snapshot().duplicate(true)
	corrupt.range.archive.progress[0].setting=Vector2i(4,4)
	verify(not Manifest.valid(corrupt),"Edited test refused")
	corrupt=w.snapshot().duplicate(true)
	corrupt.range.archive.progress[0].result=int(not alt)
	verify(not Manifest.valid(corrupt),"Forged recipe refused")
	if not await reload():return false
	rig=w.expeditions
	if not await verify_outcomes():return false
	if not await open_log(4) or not await rebuild_site(4):return false
	verify(rig.story.readiness(rig).contains("Park"),"No involuntary countdown before rescue")
	return true

func exercise():
	await cold()
	seed(48211)
	alt="--alternate" in OS.get_cmdline_user_args()
	if await fresh(2):
		w=shell.world
		await _test()
	finish()
