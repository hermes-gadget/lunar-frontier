extends "res://tests/frontier/upper_deck.gd"

func inspect_rover()->bool:
	if not verify(w.career.era==2,"Heavy Industry already active"):return false
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	if not await pick("design/kestrel"):return false
	if not verify(w.book.page=="plan","Open rover plan from objectives"):return false
	var goals:Dictionary=w.works.target_items(w.book.context)
	if not verify(goals=={"chassis":1,"motor":2,"traction":1},"Complete rover parts"):return false
	var stock:Dictionary=w.works.available(w.actor.position)
	var plan:Dictionary=w.net.plan_bundle(goals,w.era(),stock)
	print("FIELD BILL  ",goals," in stock ",stock," to collect ",plan.missing,"  energy ",plan.kw_seconds/3600.," kWh")
	print("METHODS ",plan.runs)
	if not verify(plan.unavailable.is_empty(),"All required fabrication is unlocked · "+str(plan.unavailable)):return false
	await capture("43-bill")
	await tap(KEY_ENTER)
	if not verify(w.pilot.checklist.get("design")=="kestrel","Track rover parts"):return false
	for label in ["44-parts","45-steps","46-factory","47-stock"]:
		await tap(KEY_E)
		await capture(label)
	if not verify(w.works.available(w.actor.position)==stock,"Estimate spends nothing"):return false
	await close_pages()
	await wait(39)
	await capture("48-field-list")
	if not await reload():return false
	if not verify(w.pilot.checklist.get("design")=="kestrel","Save tracked order"):return false
	await tap(KEY_TAB)
	if not await pick("pinned"):return false
	if not verify(w.book.page=="plan","Reopen tracked list"):return false
	await close_pages()
	await tap(KEY_B)
	for i in w.book.tabs.size():
		if w.book.tabs[w.book.tab]=="Vehicles":break
		await tap(KEY_E)
	if not verify(w.book.current().get("id")=="kestrel","Rover catalogue entry"):return false
	await wait(15)
	await capture("49-rover")
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(w.book.page=="plan","Controller opens parts list from construction"):return false
	await pad(JOY_BUTTON_B)
	await tap(KEY_P)
	if not verify(w.book.page=="plan","Keyboard opens parts list from construction"):return false
	await close_pages()
	return true

# CI uses a supplied engineering yard. The pre-existing chapter route
# remains available separately. This fixture exercises connected machinery,
# paid claims, the real receipt and the next bill without needing a save.
func _elapsed(seconds:float)->void:
	for i in ceili(seconds*2.):w._simulate(.5)

func _site(kind:String,point:Vector3,yaw:=0)->int:
	var p:Dictionary=w.works.snap(kind,point,yaw,false,0)
	var offer:Dictionary=w.works.proposal([p])
	if not verify(offer.error=="","Yard · "+kind+" · "+offer.error):return 0
	var id:int=w.next_id
	w.pilot.cargo=offer.cost.duplicate()
	var issue:String=w.works.place([p])
	if not verify(issue=="" and w.pilot.cargo.is_empty(),"Pay for "+kind+" · "+issue):return 0
	return id

func _line(kind:String,a:int,b:int)->int:
	var design:={"kind":kind,"a":a,"b":b,"filter":"","tier":1,"via":[]}
	var issue:String=w.works.validate_wire(design)
	if not verify(issue=="","Yard route "+kind+" · "+issue):return 0
	w.pilot.cargo=w.works.line_cost(design)
	var id:int=w.next_id
	issue=w.works.connect_line(design)
	if not verify(issue=="" and w.pilot.cargo.is_empty(),"Pay for "+kind+" · "+issue):return 0
	return id

func _yard()->bool:
	# Seed just the previous milestone and its installed pressure vessel.
	# districts.gd pays for both utility networks and qualifies the home.
	w.career.era=1
	w.survival.protected_home=true
	w.career.counts.cabin_entered=1
	home=_site("hearth",surface(Vector3(0,0,-34)))
	if not home:return false
	w.survival.home=home
	w.actor.warp(w.hab.entry(home))
	for phase in 3:
		w.commission.use(home)
		_elapsed(1.5)
	_elapsed(14.)
	if not verify(w.hab.inspect(home).commissioned,"Pressure test in the supplied yard"):return false
	w.net.machines[home].life.seconds=120.
	seam=w.geo.nearest("ore",w.actor.position,1,"seam")[0]
	var pos:Vector3=seam.pos
	print("YARD   ",pos)
	miner=_site("digger",pos)
	press_id=_site("press",surface(pos+Vector3.RIGHT*10.))
	west=_site("solar",surface(pos+Vector3.BACK*12.))
	east=_site("solar",surface(pos+Vector3(10,0,12)))
	if not miner or not press_id or not west or not east:return false
	if not _line("power",miner,west) or not _line("power",east,press_id) or not _line("power",west,east):return false
	# A separate charged reserve keeps this input-starvation fixture
	# deterministic during the landing bench's initial shadow.
	var backup:=_site("battery",surface(pos+Vector3(-10.,0.,12.)))
	if not backup or not _line("power",west,backup):return false
	w.net.machines[backup].charge=1.
	var feed:=_line("belt",miner,press_id)
	if not feed:return false
	w.actor.warp(surface(pos+Vector3(5.,0.,5.5))+Vector3.UP*.12)
	await wait(42)
	_elapsed(24.)
	if not verify(w.net.produced.get("ore",0)>0,"Active miner"):return false
	if not await toggle_line(miner,feed):return false
	var press:Dictionary=w.net.machines[press_id]
	for j in 24:
		_elapsed(6.)
		if press.status.contains("Needs"):break
	if not await inspect_station(press_id):return false
	await capture("28-starved")
	if not verify(press.powered and press.status.contains("Needs"),"Read input starvation, not power loss · "+press.status):return false
	await close_pages()
	if not await cargo(miner,"ore",1) or not await toggle_line(miner,feed):return false
	if not await craft("plate",1):return false
	_elapsed(34.)
	if not verify(w.net.produced.get("frame",0)>0 and w.net.links[feed].enabled,"Resume pressing via normal controls"):return false
	deck_id=_site("deck",surface(pos+Vector3(23,0,1)))
	if not deck_id:return false
	var base:Vector3=w.works.sites[deck_id].pos
	var wall:=_site("wall",base+Vector3.FORWARD*3.91)
	if not wall:return false
	loft_id=_site("deck",w.works.sites[wall].pos+Vector3.UP*3.91)
	if not loft_id:return false
	var top:Vector3=w.works.sites[loft_id].pos
	if not verify(top.distance_to(base+Vector3.UP*4.)<.12,"Upper store aligns with floor"):return false
	if not _site("stairs",surface(base+Vector3.BACK*8)):return false
	storehouse=_site("depot",top+Vector3.FORWARD*.4)
	if not storehouse or not _line("power",press_id,storehouse) or not _line("lift",press_id,storehouse):return false
	var store:Dictionary=w.net.machines[storehouse]
	for i in 60:
		_elapsed(6.)
		if store.stock.get("frame",0)>=12:break
	if not verify(store.powered and store.stock.get("frame",0)>=12 and w.career.counts.get("stored")==1,"Upstairs delivery · "+str(store.stock)+" · "+press.status):return false
	w.actor.warp(surface(base+Vector3.BACK*15.)+Vector3.UP*.12)
	await wait(40)
	if not await walk(top+Vector3.BACK*3.5,.38,false):return false
	if not verify(w.actor.position.y>top.y-.4,"Climb the installed stairs"):return false
	w.pilot.cargo={"basalt":4}
	if not await craft("tiles",4):return false
	if not await inspect_station(storehouse):return false
	await capture("37-depot")
	if not await pick("hand"):return false
	await wait(90)
	await close_pages()
	if not verify(w.career.era==2 and w.career.receipts.back().delivered=={"frame":12,"tiles":8},"Confirm the exact mixed-source shipment"):return false
	if not await reload():return false
	if not await inspect_atlas():return false
	return await inspect_rover()

func exercise():
	if "--preview" in OS.get_cmdline_user_args():
		RenderingServer.render_loop_enabled=false
		await cold()
		seed(48211)
		if not await fresh():finish();return
		w=shell.world
		await close_leg(await _yard(),false)
		return
	if not await join_campaign():
		finish()
		return
	if w.career.era<2 and not await in_field():
		await close_leg(false)
		return
	await close_leg(await inspect_rover())
