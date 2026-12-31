extends "res://tests/frontier/room_desk.gd"
const Rooms:=preload("res://scripts/frontier/hab/civic_plans.gd")
const Town:=preload("res://scripts/frontier/sim/neighbourhood.gd")
const Life:=preload("res://scripts/frontier/industry/life_support.gd")

func licensed_rooms()->bool:
	var works=w.works
	var price:={}
	for i in Rooms.ROOMS.size():
		var original:=Rooms.design(i)
		var era:int=Rooms.ROOMS[i][1]
		for part in original.parts:
			verify(works.cards[part.kind].era<=era,"Fitting available · "+part.kind)
		w.book.open("blueprints")
		for index in w.book.rows.size():
			if w.book.rows[index].id=="kit/"+str(i):w.book.choose(index);break
		if not verify(w.book.current().id=="kit/"+str(i),"Inspect room offer"):return false
		if i==0:await capture("kit")
		await tap(KEY_ENTER)
		if not verify(w.book.page=="template" and works.templates.size()==i+1 and Rooms.index(w,i)==i,"Save preset "+original.name):return false
		var bill:Dictionary=works.template_bill(i)
		if not verify(bill.frame>=4 and bill.plate>=2 and bill.seal>=4,"Bill includes a sealed hull"):return false
		if i==0:await capture("drawing")
		if i==2:price=bill
		w.book.close()
		for yaw in 4:
			var at:Vector3=works.anchor_at(i,Vector3(-16.,0.,-15.),yaw,false)
			var stamp:Dictionary=works.stamp(i,at,yaw)
			var info:Dictionary=works.proposal(stamp.parts,0,stamp.links)
			if not verify(info.error=="","Placement "+original.name+" yaw "+str(yaw)+"   "+info.error):break
		verify(works.templates[i]==original,"Rotation never mutates the saved design")
	if failures:return false
	var a:Vector3=works.anchor_at(2,Vector3(-16.,0.,-15.),0,false)
	var stamp:Dictionary=works.stamp(2,a,0)
	var last:int=w.next_id
	w.unlimited=false
	w.pilot.cargo={}
	verify(works.place(stamp.parts)!="" and w.next_id==last,"Unpaid rooms never appear")
	w.pilot.cargo=price.duplicate()
	w.actor.warp(a+Vector3(0,.5,6.))
	var issue:String=works.place(stamp.parts)
	if not verify(not issue and w.pilot.cargo.is_empty(),"Pay the exact bill once · "+issue):return false
	w.unlimited=true
	verify(not w.hab.working(last),"Room shipped in vacuum")
	w.actor.warp(w.geo.spawn+Vector3(6.,1.,0.))
	if not await reload():return false
	return verify(w.works.templates.size()==Rooms.ROOMS.size() and Rooms.index(w,2)==2,"Room drawings and user library persist")

func service()->bool:
	if not await build_house():return false
	var wing:int=w.next_id
	var issue:String=w.works.place([_fit("crew_wing",9.,0.,1)])
	if not verify(issue=="","Crew quarters next to custom landing   "+issue):return false
	if not verify(w.works.dismantle(home+8)=="","Clear corridor"):return false
	var h=w.hab
	h.supply(home,"cartridge",1)
	h.tick(28.,{home:true})
	w.actor.warp(h.inside(home))
	await wait(8)
	var t=w.districts.town
	for i in [1,2]:
		var msg:String=t.invite(i,home)
		if not verify(i in t.groups,"Issue tickets   "+msg):return false
		t.step(Town.ARRIVAL+1.)
		if not verify(t.install(i,t.order(i)).contains("supplied"),"Local project "+str(i)):return false
		t.step(Town.INSTALL+1.)
		if not verify(t.enabled(i,home),"Staff on station"):return false
		if i==1:
			w.actor.warp(centre+Vector3(.85,.04,-1.2))
			w.pilot.health=27.
			w.pilot.cargo.erase("medical")
			var result:String=w.survival.kitchen("treat",clinic)
			verify(w.pilot.health==100. and not w.pilot.cargo.has("medical"),"Staffed clinic   "+result)
			w.actor.warp(h.inside(home))
		else:
			var water:=[0.]
			h.galley.beds[garden].growth=0.
			h.galley.grow([garden],96.,func(_sources,n):water[0]+=n;return true,[home])
			verify(h.galley.ripe(garden) and is_equal_approx(water[0],.25),"Faster grow cycle still pays the full irrigation volume")
		t.release(i)
		t.step(1.)
		verify(not t.enabled(i) and not h.galley.greenhouse_teams.has(home),"Withdraw service")
	return true

func exercise():
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		if await licensed_rooms():await service()
	finish()
