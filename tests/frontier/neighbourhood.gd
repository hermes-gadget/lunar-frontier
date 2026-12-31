extends "res://tests/frontier/room_desk.gd"
## One bespoke fitted room, then prefabricated sleeping space. This fixture
## does not give a family free equipment, a slot at another home or an air
## exception. Check a purchased service and the return path on a cold load.
const Town:=preload("res://scripts/frontier/sim/neighbourhood.gd")

func check_catalogue()->void:
	for group in Town.TEAMS:
		for key in group[6]:
			verify(w.net.items.has(key),"Unknown civic material "+key)
			var earliest:=100
			for rule in w.net.recipes.values():
				if not rule.alternate and rule.outputs.has(key):earliest=mini(earliest,rule.era)
			verify(earliest<=group[1],"Late civic stock "+key+" at era "+str(earliest)+" vs "+str(group[1]))

func help_watch()->bool:
	var town=w.districts.town
	var crew=w.crew.residents
	w.actor.warp(centre+Vector3(-.8,.04,-1.25))
	await wait(10)
	for frame in 72:
		w.crew.step(.4)
		for id in crew.people:
			var p:Dictionary=crew.people[id]
			if p.room!=room or p.pos.distance_to(w.actor.position)>3.25 or p.pos.distance_to(w.actor.position)<.7:continue
			await face(w.crew._point(p)+Vector3.UP*1.42)
			w._survey()
			if w._speaker!=id:continue
			await capture("ask")
			await tap(KEY_E)
			if not verify(w.book.visible and w.book.page=="district" and w.book.current().id=="team/talk","Speak in the workshop"):return false
			await capture("together")
			var before:float=town.groups[0].seconds
			await tap(KEY_ENTER)
			if not verify(town.groups[0].get("helped",false) and town.groups[0].seconds>=before+29.,"Finish the checks together"):return false
			var work:float=town.groups[0].seconds
			w.Visit.assist(w,home,id)
			verify(town.groups[0].seconds==work,"Help granted once per project")
			w.book.close()
			return true
	print("Crew on deck ",crew.people.size(),"   Last contact ",w._speaker,"   ",w.prompt)
	return verify(false,"Find a colleague in the working room")

func shared_supper()->bool:
	w.actor.warp(centre+Vector3(.95,.04,-1.2),PI,-.17)
	await wait(12)
	w.hab.galley.grow([garden],120.,w.survival.irrigate,[home])
	var message:String=w.crew.invite(room,table,garden)
	var accepted:=false
	for id in w.crew.residents.people:
		var p:Dictionary=w.crew.residents.people[id]
		if p.post.get("supper")==table:accepted=true
	print("Shared meal   ",message)
	if not verify(accepted and w.hab.galley.harvests==1,"An invited resident shares a harvested meal"):return false
	for i in 180:
		w.crew.step(.17)
		for p in w.crew.residents.people.values():
			if p.post.get("supper")==table and p.route.is_empty() and p.seat>.95:
				print("Seated ",w.Visit.person_name(w,p.person)," after ",.17*(i+1)," s")
				await face(w.hab.pieces[table].pos+Vector3.UP*.94)
				await capture("supper")
				return true
	return verify(false,"Visit the dining table on foot and take a seat")

func test_home()->bool:
	var d=w.districts
	var town=d.town
	var h=w.hab
	var p:Vector3=h.inside(home)
	w.actor.warp(p)
	await wait(4)
	var map:Dictionary=town.floorplan(home)
	print("Occupied ",d.roster,"  tally ",map,"   first ",town.conditions(0,home))
	if not verify(map.beds==1 and map.seats>=4 and town.conditions(0,home).contains("berth"),"Respect the only bunk"):return false
	var plan:=[_fit("crew_wing",9.,0.,1)]
	var wing:int=w.next_id
	var msg:String=w.works.place(plan)
	if msg:msg=w.works.place([_fit("crew_wing",-9.,0.,3)])
	if not verify(msg=="","Extend with C02   "+msg):return false
	h.supply(home,"cartridge",1)
	h.tick(28.,{home:true})
	await wait(8)
	map=town.floorplan(home)
	if map.beds==1:
		print("Blocked lane · ",h.links[room]," · ",town._lanes.connected(home,h.pieces[home].pos).keys())
		var fixture:int=home+8 if h.pieces[wing].pos.x>centre.x else home+7
		verify(map.blocked.get("fixture")==fixture and town.conditions(0,home).begins_with("Clear "),"Identify the offending object")
		var reason:String=w.works.dismantle(fixture)
		verify(reason=="","Clear the planted hatch   "+reason)
		h.tick(2.,{home:true})
		await wait(12)
		map=town.floorplan(home)
	print("New floor ",map,"   ",town.conditions(0,home),"   ",h.inspect(wing).status)
	if not verify(map.beds==4 and d.console(home) and not town.conditions(0,home),"Reach all four bunks on foot"):return false
	w.book.open("district",{"id":home})
	w.book.change_tab(3)
	await tap(KEY_DOWN)
	if not verify(w.book.current().id=="team/0" and w.book.current().verb=="Invite team","Show terms before inviting"):return false
	await capture("invitation")
	await tap(KEY_ENTER)
	if not verify(town.groups.size()==1 and town.promised(home)==3 and d.outstanding(home)==3,"Booked headcount"):return false
	verify(town.conditions(1,home).contains("berth"),"Do not sell the same berth twice")
	w.book.close()
	d.step(37.)
	if not verify(d.members(home).size()==4 and town.total()==3,"New team shares the watch"):return false
	await wait(82)
	if not verify(w.crew.residents.people.size()==3 and w.crew.residents.agents.size()==3,"Mount the three nearby workers"):return false
	for id in w.crew.residents.people:
		var who:Dictionary=w.crew.residents.people[id]
		verify(h.working(who.room) and who.pos.is_finite(),"Reach a safe cabin")
		var model=w.crew.residents.agents[id].rig
		verify(model.visible and model.skeleton!=null,"Deck rig with portrait")
	var receipt:Dictionary=town.order(0)
	verify(not receipt.is_empty() and receipt.missing.is_empty(),"Free-build quotation")
	verify(town.install(0,{}).contains("changed"),"No unseen payment")
	verify(town.install(0,receipt).contains("supplied"),"Commission the compressor")
	d.step(42.)
	verify(not town.enabled(0,home),"Work is not instantaneous")
	var record:Dictionary=w.snapshot()
	if not verify(Manifest.valid(record),"Town is in the save"):return false
	record.districts.town.groups[0].ready=true
	verify(not Manifest.valid(record),"No service without completion")
	record.districts.town.groups[0].ready=false
	record.districts.town.groups[0].home=987654
	verify(not Manifest.valid(record),"Reject an orphaned address")
	if not await reload():return false
	d=w.districts
	town=d.town
	if not verify(town.groups.has(0) and town.groups[0].paid and town.groups[0].seconds>=42.,"Preserve material and time on cold load"):return false
	if not await help_watch():return false
	w.actor.warp(w.hab.inside(home))
	await wait(4)
	var work:=false
	var walk_seen:=false
	var approached:=false
	for n in 120:
		w.crew.step(.51)
		d.step(.51)
		for id in w.crew.residents.people:
			var who:Dictionary=w.crew.residents.people[id]
			walk_seen=walk_seen or who.action=="walk"
			if who.post.get("station")==workbench:
				approached=true
				work=work or (who.route.is_empty() and who.action in ["operate","inspect"])
	print("On shift ",town.total(),"  workshops approached ",approached,"  at work ",work)
	verify(walk_seen and approached and work,"Walk between shifts and attend the physical bench")
	var planted:Dictionary=w.crew.residents.fittings.mounts.get(0,{})
	verify(planted.get("id")==workbench and planted.lamps[0].visible,"A working compressor visible over the bench")
	verify(town.enabled(0,home) and home in w.net.compressors,"Staffed compressor plugged into the local grid")
	await wait(9)
	if images:
		w.actor.warp(centre+Vector3(-1.5,.06,1.7))
		await wait(8)
		await face(w.works.sites[workbench].pos+Vector3.UP*1.24+Vector3.BACK*.85)
		await capture("crew")
		w.actor.warp(w.hab.inside(home))
		await wait(8)
	w.book.open("district",{"id":home})
	w.book.change_tab(3)
	await tap(KEY_DOWN)
	if not verify(w.book.current().id=="team/0" and w.book.current().verb=="Find post","Show the live team"):return false
	await capture("on-shift")
	await tap(KEY_ENTER)
	verify(not w.book.visible and w.pilot.pin.get("site")==workbench,"Lead the player to the staffed post")
	w.book.close()
	if not verify(d.can_remove(home)!="","Occupied deck removal refused"):return false
	if not await shared_supper():return false
	w.actor.warp(w.hab.inside(home))
	await wait(3)
	verify(town.release(0).contains("transferred"),"Release at this Hearth")
	d.step(1.)
	w.crew.step(1.)
	verify(town.total()==0 and w.crew.residents.people.is_empty() and w.crew.residents.fittings.mounts.is_empty() and not w.net.compressors.has(home),"Remove benefit and visual roster")
	return true

func exercise():
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		check_catalogue()
		if await build_house():await test_home()
	finish()
