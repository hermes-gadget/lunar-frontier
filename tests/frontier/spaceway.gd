extends "res://tests/frontier/transactions.gd"
## Controlled commercial trial with a live press, belt, physical pad,
## collectible box and paid propulsion. No edits to archived stock.
const Archive:=preload("res://scripts/frontier/orbit/archive.gd")
const M:=Archive.M
const Ledger:=preload("res://scripts/frontier/sim/manifest.gd")
const Storage:=preload("res://scripts/frontier/industry/storage_record.gd")
const LOADS:=["01-apron","03-core","04-order","05-clear","09-receipt","11-catalogue"]
var installations:={}
var carrier
var line
var uid:=0
var factory:=0
var container:=0
var tank_a:=0
var tank_b:=0
var bay:=0
var cryo:={}
var belt:=0

func capture(label:String):
	var args:=OS.get_cmdline_user_args()
	if "--single-shuttle" in args and label!="01-apron":return
	if label in ["00-title","01-site","02-descent"]:return
	var live:=RenderingServer.render_loop_enabled
	RenderingServer.render_loop_enabled=images
	await super.capture(label)
	RenderingServer.render_loop_enabled=live

func configure_quality()->void:
	var level:=2 if "--high" in OS.get_cmdline_user_args() else 0
	shell.options.set_preset(level)
	shell.options.render(root)
	shell._preferences()

func attach_world()->void:
	w=shell.world
	works=w.works
	carrier=w.orbit
	line=carrier.routes

func order()->Dictionary:return line.fleet.get(uid,{})

func run_clock(seconds:float)->void:
	for i in roundi(seconds*10.):w._simulate(.1,false)

func leg(phase:String,max_seconds:=210.)->bool:
	for i in ceili(max_seconds*10.):
		if order().phase==phase:return true
		w._simulate(.1,false)
	return verify(false,"Expected "+phase+" at %d. Current "%w.elapsed+order().get("phase","missing")+" "+str(line.alerts)+" "+w.port._block(uid))

func window()->void:
	var wait_seconds:float=line.window()
	if not wait_seconds and line._last_window==line.orbital_shift():wait_seconds=line.clock_period()-fposmod(w.elapsed,line.clock_period())
	run_clock(wait_seconds+.2)

func choose(id:String,aux:=false)->bool:
	var b=w.book
	var at_index:int=b.rows.find_custom(func(e):return e.id==id)
	if not verify(at_index>=0,"Visible "+id+" in "+b.page+"  "+str(b.rows.map(func(e):return e.id)).left(300)):return false
	b.choose(at_index)
	b._reveal()
	b.invoke(id,aux)
	return true

func observe(pos:Vector3,aim:Vector3)->void:
	var delta:=aim-pos
	w.actor.warp(pos,atan2(-delta.x,-delta.z),asin(delta.normalized().y))
	w.camera.transform=w.actor.eye_transform()
	w.camera.reset_physics_interpolation()

func _machine(key:String,place:Vector3)->int:
	var design:=piece(key,place)
	design.pos.y=w.geo.floor_at(design.pos+Vector3.UP*8.)
	var id:int=works._install(design)
	if id in works.timers:
		works.timers.erase(id)
		w.net.machines[id].enabled=true
	return id

func build_site()->bool:
	at(42.,15.)
	var layout:={"fission":Vector2(-33,-18),"radiator":Vector2(-34,4),"press":Vector2(-19,3),
		"pad":Vector2(26,-22),"assembly_hall":Vector2(-4,-26),"telemetry":Vector2(6,10),
		"depot":Vector2(12,2),"tank":Vector2(8,-15),"second":Vector2(31,-4),
		"cradle":Vector2(20,9),"cargo_bay":Vector2(-9,3),"water":Vector2(38,0)}
	var ids:=[]
	for label:String in layout:
		var kind:="tank" if label in ["second","water"] else label
		var id:=_machine(kind,Vector3(layout[label].x,0.,layout[label].y))
		ids.append(id)
		installations[label]=id
		if label!="fission":
			var cable:int=w.allocate()
			var issue:String=w.net.wire(cable,"power",installations.fission,id)
			if not verify(issue=="","Power "+kind+" "+issue):return false
			works.bills[cable]={}
	works._log_build(ids)
	w.on_constructed(ids)
	uid=installations.pad
	factory=installations.press
	tank_a=installations.tank
	tank_b=installations.second
	container=installations.cradle
	bay=installations.cargo_bay
	belt=w.allocate()
	works.bills[belt]={}
	var link:String=w.net.wire(belt,"belt",factory,bay,"frame")
	if not verify(link.is_empty(),"Belt to launch bay "+link):return false
	var here:Vector3=w.port.stations[uid].pos
	var start:Vector3=here+Vector3(23.,0.,21.)
	start.y=w.geo.floor_at(start+Vector3.UP*8.)+.07
	observe(start,here+Vector3.UP*8.)
	run_clock(2.)
	await wait(8)
	if not verify(w.port.ready_site(),"Powered range "+w.port._block(uid)):return false
	return true

func account(label:String,full:=true)->bool:
	var snapshot:Dictionary=w.snapshot()
	var offsite:=[]
	var ok:=verify(Archive.valid(snapshot,offsite),label+"   shuttle account")
	ok=verify(Storage.valid(snapshot.industry,snapshot.freight.transit,offsite),label+"   unique box") and ok
	if full:ok=verify(Ledger.valid(snapshot),label+"   whole archive") and ok
	if not ok:print(label,"    ",carrier.snapshot())
	return ok

func reload_crossing(label:String)->bool:
	if not account(label):return false
	var ref_id:int=w.get_instance_id()
	var archived:Dictionary=order().load.duplicate(true)
	var pose:String=carrier.where
	var clock:float=w.elapsed
	var phase:String=order().phase
	await tap(KEY_F5)
	await tap(KEY_F9)
	await tap(KEY_F9)
	if not await settle():return false
	if not verify(is_instance_valid(shell.world) and shell.world.get_instance_id()!=ref_id,"Cold colony replacement   "+label):return false
	attach_world()
	if not verify(order().phase==phase and carrier.where==pose and order().load==archived,"Exactly one restored cargo and seat   "+label):return false
	verify(w.elapsed>=clock-.01 and w.elapsed<clock+1.,"Resume at captured crossing time")
	return account(label+" after reload")

func deploy_core()->bool:
	var b=w.book
	b.open("port",{"id":uid})
	if not choose("spaceway"):return false
	if not verify(b.page=="orbit" and b.subject()==uid,"Flight desk at the selected pad"):return false
	if not "--single-shuttle" in OS.get_cmdline_user_args():
		for design in ["install","core"]:
			var at_row:int=b.rows.find_custom(func(e):return e.id==design)
			if not verify(at_row>=0,"Manufacturing request "+design):return false
			b.choose(at_row)
			b._reveal()
			await capture("00-"+design)
	if not verify(line.attach(order(),true).contains("Stage") and not order().installed,"Requires a manufactured ship"):return false
	if not verify(w.net.deposit(uid,M.SHIP,1)==1 and w.net.deposit(uid,M.CORE,1)==1,"Stage both completed spacecraft"):return false
	b.rebuild()
	if not choose("install"):return false
	if not verify(order().installed and not w.net.machines[uid].stock.has(M.SHIP),"One fitted shuttle"):return false
	verify(w.port._launch_hold(uid).contains("Oriole") and works.can_remove(uid)!="","No double-booked flight or salvaged hull")
	b.close()
	await wait(4)
	await capture("01-apron")
	b.open("orbit",{"id":uid})
	if not choose("core"):return false
	if not verify(b.current().id=="commit","Review before spending"):return false
	if not choose("commit"):return false
	b.close()
	run_clock(2.)
	if not verify(order().phase=="stand" and M.CORE in w.net.machines[uid].stock and line.quote(order()).issue.contains("more"),"A fuel shortage holds the entire lift"):return false
	for key:String in {"oxygen_liquid":tank_a,"hydrogen_liquid":tank_b}:
		var tank:int=tank_a if key=="oxygen_liquid" else tank_b
		verify(w.net.deposit(tank,key,96)==96,"Supply "+key)
	if not leg("climb"):return false
	verify(not carrier.online() and not M.CORE in w.net.machines[uid].stock,"No premature core")
	if not account("core climb"):return false
	if not leg("berth",31.):return false
	if not verify(carrier.online() and carrier.origin==uid and carrier.dry().is_empty(),"Self-deploy the core exactly once"):return false
	if not account("core online"):return false
	if not leg("stand",38.):return false
	verify(line.stocks(uid).get("oxygen_liquid")==76 and line.stocks(uid).get("hydrogen_liquid")==76,"Charge both tanks")
	verify(line.queue(order(),"once",true)!="","One core per colony")
	b.open("orbit",{"id":uid})
	await capture("03-core")
	b.close()
	return true

func rule_page()->bool:
	var b=w.book
	b.open("orbit",{"id":uid})
	if not choose("course"):return false
	if not choose("stand") or not choose("cradle"):return false
	var r:=order()
	if not verify(r.stand==bay and r.cradle==container,"Dedicated loading bay and box cradle"):return false
	if not choose("edit/up"):return false
	if not choose("fill"):return false
	b.context.n=6
	if not choose("min"):return false
	for i in 3:choose("wait")
	choose("fluid")
	if not verify(r.up.fluid=="water","Water tank option"):return false
	b.context.n=74
	choose("units",true)
	b.change_tab(3)
	b.query="Structural frame"
	b.rebuild()
	b.context.n=3
	if not choose("part/frame"):return false
	b.change_tab(-2)
	if not verify(b.query=="" and r.up.filter=={"frame":3} and r.up.wait==60 and r.up.minimum==6,"A real 3-frame limit, timed wait and combined minimum"):return false
	await capture("04-order")
	b.back()
	if not choose("edit/back"):return false
	b.change_tab(3)
	b.context.n=2
	if not choose("part/frame"):return false
	b.back()
	b.back()
	b.close()
	return true

func mixed()->bool:
	var r:=order()
	verify(w.net.configure(factory,"press")=="","Configure the structural press")
	verify(w.net.enqueue(factory,"press",4,9)=="" and w.net.deposit(factory,"ore",8)==6,"Start four batches with the normal three-batch hopper")
	run_clock(9.)
	verify(w.net.deposit(factory,"ore",2)==2,"Top up the press after it takes the first batch")
	verify(w.net.deposit(container,"wire",5)==5,"Sealed five-wire box")
	verify(w.net.deposit(installations.water,"water",6)==6,"Six units for a 6-unit cell")
	var box:int=w.net.machines[container].box_id
	var b=w.book
	b.open("orbit",{"id":uid})
	if not choose("repeat"):return false
	await capture("05-clear")
	if not choose("commit"):return false
	b.close()
	if not verify(r.mode=="repeat","Regular flight booked"):return false
	if not leg("climb"):return false
	if not verify(r.load.loose.get("frame")==3 and r.load.boxed=={"wire":5} and r.load.box==box and r.load.bulk=={"water":6},"A real three-source departure, measured by stack and mass   "+str(r.load)):return false
	verify(w.net.produced.get("frame",0)>=3,"Loaded the working factory output")
	verify(w.net.machines[container].box_id==0 and w.net.machines[container].lashed,"Cradle empty and held")
	verify(not works.can_remove(container).is_empty(),"Reserve the empty cradle")
	verify(line.attach(r,false)!="" and line.quote(r).issue!="","Cannot dispatch a second box")
	var bad:Dictionary=w.snapshot().duplicate(true)
	bad.orbit.fleet[uid].load.loose.frame+=1
	verify(not Ledger.valid(bad),"Reject cargo diverging from the flight ticket")
	if not await reload_crossing("mixed lift"):return false
	r=order()
	if not leg("berth",31.):return false
	verify(carrier.dry()=={"wire":5,"frame":3} and carrier.bulk=={"water":6},"Three receipts, same dock")
	if not account("transfer"):return false
	if not leg("fall",14.):return false
	verify(r.load.boxed=={"frame":2} and r.load.box==box and carrier.dry()=={"wire":5,"frame":1},"Automatic station return order")
	if not await reload_crossing("downward freight"):return false
	r=order()
	w.net.machines[bay].enabled=false
	if not leg("apron",26.):return false
	verify(r.load.box==box and r.returned==1,"Keep bill intact through a power failure")
	w.net.machines[bay].enabled=true
	if not leg("stand",10.):return false
	verify(w.net.machines[container].box_id==box and w.net.machines[container].stock=={"frame":2},"Return to originating cradle")
	var probe:=r.duplicate(true)
	probe.up.filter={}
	probe.up.fill=true
	verify(line.quote(probe).issue.contains("Cradle"),"Hold a returning box until local unloading")
	probe.up.filter={"frame":2}
	verify(not line.quote(probe).issue.contains("Cradle"),"An explicit outbound quantity permits re-export")
	verify(int(w.net.machines[bay].stock.get("frame",0))==1,"One frame over the limit remains at source")
	if not verify(carrier.runs==1 and r.returned==2 and r.mode=="repeat","Automatic turnaround"):return false
	b=w.book
	b.open("orbit",{"id":uid})
	b.change_tab(3)
	await capture("09-receipt")
	b.close()
	verify(line.queue(r,"off")=="","Park on the ground")
	return account("finished")

func exercise()->void:
	await cold()
	configure_quality()
	seed(48211)
	if await fresh(1):
		attach_world()
		if await build_site() and await deploy_core() and "--single-shuttle" not in OS.get_cmdline_user_args() and await rule_page():await mixed()
	finish()
