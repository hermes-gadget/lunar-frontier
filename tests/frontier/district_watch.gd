extends "res://tests/frontier/room_desk.gd"
## Two independent homes, paid stocks and a heat-producing factory. Rig
## geometry is preinstalled. The supplies, circuits and isolation are live.
var store:int
var station:int
var plant:int
var supply:int
var remote:int
var second:int
var near_press:int
var spare:int

func install(kind:String,pos:Vector3,recipe:="")->int:
	var p:={"kind":kind,"pos":pos,"yaw":0,"color":0}
	if recipe!="":p.recipe=recipe
	return w.works._install(p)

func line(a:int,b:int,kind:String,filter:="")->void:
	var id:int=w.allocate()
	var msg:String=w.net.wire(id,kind,a,b,filter)
	verify(msg=="","Install %s from %d to %d  %s"%[kind,a,b,msg])
	w.works.bills[id]={}

func utilities(id:int)->void:
	var at:Vector3=w.hab.pieces[id].pos
	# Mount a deterministic test head to isolate room operation from the
	# separate 15-start test of physical frost, route and sunlight.
	var tap_id:int=w.works._install({"kind":"oxy_station","pos":at-Vector3.RIGHT*16.,"yaw":0,"color":0,"ore":"frost"})
	if id==home:station=tap_id
	line(tap_id,id,"pipe","water")
	var bank:=install("battery",at+Vector3(0,0,13))
	for i in 4:
		var panel:=install("solar",at+Vector3(i*10-12,0,24))
		line(panel,bank,"power")
	line(bank,tap_id,"power")
	line(bank,id,"power")
	if id==home:
		for site in [near_press,supply,plant,spare,store]:
			line(bank,site,"power")
	else:line(bank,remote,"power")
	w.net.machines[bank].charge=2.

func stock_checks()->bool:
	var p=w.pilot
	var s=w.survival
	var net=w.net
	var h=w.hab
	var growth:float=h.galley.beds[garden].growth
	verify(growth>0.,"A real water supply reaches the cultivation rack")
	net.machines[home].stock.erase("water")
	net.machines[home].life.water=0.
	h.tick(30.,{home:true})
	verify(h.galley.beds[garden].growth==growth and h.galley.dry.has(garden),"No growth without water")
	net.machines[home].stock.water=1
	h.tick(120.,{home:true})
	if not verify(h.galley.ripe(garden),"One ripe crop with power and water"):return false
	var left:float=net.life_reading(home).water
	verify(is_equal_approx(left,1.-.25*(120.-growth)/120.),"Only the unfinished crop is watered")
	h.tick(120.,{home:true})
	verify(net.life_reading(home).water==left,"Unpicked mature tray draws no water")
	p.load_limit=p.load_kg()
	s.kitchen("harvest",garden)
	verify(h.galley.ripe(garden),"Picking into a full pack never consumes a crop")
	p.load_limit=135.
	s.kitchen("harvest",garden)
	s.kitchen("harvest",garden)
	verify(p.cargo.get("produce")==1 and not h.galley.ripe(garden),"One crop per harvest")
	p.health=23.
	s.eat("produce")
	verify(p.health==58. and not p.cargo.has("produce"),"Eat 35 points of fresh produce")
	s.eat("ration")
	s.eat("ration")
	verify(p.health==100. and p.cargo.get("ration")==4,"A ration fully heals, full health never eats another")
	for i in 2:
		h.tick(120.,{home:true})
		s.kitchen("harvest",garden)
		if not i:
			s.kitchen("cook",table)
			verify(p.cargo.get("produce")==1 and not p.cargo.has("meal"),"Meal requires two crops")
	s.kitchen("cook",table)
	verify(p.cargo.get("meal")==1 and not p.cargo.has("produce"),"Exchange two crops for one meal")
	p.health=1.
	s.eat("meal")
	verify(p.health==100. and not p.cargo.has("meal"),"Meal is a portable full heal")
	p.retain("medical",1)
	p.health=65.
	s.kitchen("treat",garden)
	verify(p.health==65. and p.cargo.has("medical"),"Check the actual treatment station")
	s.kitchen("treat",clinic)
	verify(p.health==100. and not p.cargo.has("medical"),"Treatment consumes one medical supply")
	return true

func rig()->void:
	near_press=install("press",centre+Vector3(0.,0.,30.),"press")
	plant=install("assembler",centre+Vector3(10.,0.,40.),"life_kit")
	spare=install("assembler",centre+Vector3(28.,0.,40.),"life_kit")
	supply=install("press",centre+Vector3(-10.,0.,40.),"filter")
	store=install("depot",centre+Vector3(21.,0.,16.))
	line(supply,plant,"belt","filter")
	line(plant,home,"belt","life_kit")
	line(store,home,"belt","life_kit")
	w.net.machines[near_press].stock.ore=6
	w.net.machines[supply].stock.ceramic=4
	w.net.machines[plant].stock={"clean_water":4,"seal":4}
	second=install("hearth",centre+Vector3(102.,0.,0.))
	install("crew_wing",w.hab.pieces[second].pos+Vector3.BACK*10.)
	remote=install("press",w.hab.pieces[second].pos+Vector3.BACK*33.,"press")
	utilities(home)
	utilities(second)
	w.hab.tick(10.,{home:true,second:true})
	w.hab.supply(second,"cartridge",1)
	w.hab.tick(20.,{home:true,second:true})
	w.works.revision+=1
	w.career.refresh(w,true)
	var demand:Dictionary=w.hab.demand()
	for id in demand:w.net.consumer(id,w.hab.pieces[id].pos,demand[id])
	w.survival.prepare(demand,false)
	w.net.step(200.)
	w.survival.supplied(demand)
	w.career.refresh(w,true)

func invitations()->void:
	# A running kit covers the existing residents. It cannot also be
	# promised to the next arrival, even at 29:59 remaining.
	var d=w.districts
	var c=w.career
	var b=w.book
	var m:Dictionary=w.net.machines[home]
	var initial:Dictionary=m.stock.duplicate()
	var old_power:int=c.powered_sites
	var services:Dictionary=c.housing.by_home[home]
	services.lab=room
	m.stock.erase("life_kit")
	d.homes[home].credit=1799.
	c.powered_sites=2
	for slot in [1,2]:
		c.era=slot+3
		c.crew=slot
		if slot==2:d.roster[1]=home
		var who:String=w.crew.NAMES[slot]
		verify(d.watch_ready() and d.duration(home)>890.,"Existing watch is still on duty for "+who)
		verify(d.arrival(slot,home)==0,"No extra sealed supply for "+who)
		var goal:Dictionary=c.checks(w).filter(func(v):return v.topic=="crew")[0]
		verify("sealed" in goal.note and d.name(home) in goal.note,"Name the missing supply and home for "+who)
		b.open("orders")
		for j in b.rows.size():
			if b.rows[j].id.begins_with("crew/"):b.choose(j);break
		verify(b.current().verb=="Plan kit" and who in b.current().description,"Crew order gives the next real step for "+who)
		b.accept("apply")
		verify(b.page=="plan" and b.context.get("item")=="life_kit" and b.context.get("n")==1,"Plan one kit from the crew order")
		b.close()
		b.open("district",{"id":home})
		verify(b.rows.any(func(e):return e.id=="invite" and who in e.name and "sealed" in e.note),"Show the next arrival on the district console")
		b.close()
		b.open("orders")
		for j in b.rows.size():
			if b.rows[j].id.begins_with("crew/"):b.choose(j);break
		b.secondary()
		verify(b.page=="district" and b.subject()==home and b.current().id=="rack","Open the intended supply rack directly")
		b.close()
		b.open("orders")
		for j in b.rows.size():
			if b.rows[j].id.begins_with("crew/"):b.choose(j);break
		verify(w.net.deliver_manual(home,"life_kit",1)==1,"Deliver the last kit while reviewing "+who)
		b.accept("apply")
		verify(b.page=="orders" and b.tab==0 and b.current().verb!="Plan kit","Refresh an outdated quote without opening a different operation")
		b.close()
		verify(d.arrival(slot,home)==home,"Admit "+who+" after the sealed delivery")
		m.stock.erase("life_kit")
	c.powered_sites=1
	var mast:Dictionary=c.checks(w).filter(func(v):return v.topic=="crew")[0]
	verify("mast" in mast.note and "sealed" not in mast.note,"Restore both masts before advising another kit")
	c.era=3
	c.crew=1
	d.roster.erase(1)
	d.homes[home].credit=0.
	c.powered_sites=old_power
	services.erase("lab")
	m.stock=initial

func eva_examples()->void:
	var p=w.pilot
	var b=w.book
	var before:Dictionary=p.cargo.duplicate()
	var entries:Dictionary=p.packing
	var armed:bool=p.emergency
	for era in [0,3,4]:
		w.career.era=era
		p.emergency=era==4
		p.packing={}
		b.open("packing")
		b.change_tab(3-b.tab)
		for j in b.rows.size():
			if b.rows[j].id=="example/walk":b.choose(j);break
		var intended:={"item/cell":1}
		if era==3:intended["item/oxygen_pack"]=1
		verify(b.current().id=="example/walk" and b.current().details.get("lines",{})==intended,"Long EVA lists only usable supplies in era %d"%era)
		verify(("dock" if era==3 else "return") in b.current().description.to_lower(),"Explain when to fit the reserve or start back")
		b.accept("apply")
		verify(p.packing==intended and p.cargo==before,"Advertised expedition list matches the selection without spending")
		b.close()
	w.career.era=3
	p.emergency=armed
	p.packing=entries
	var purpose:=preload("res://scripts/frontier/ui/manifest.gd").new().purpose(w,"suit_pack")
	verify("Traverse" in purpose and "component" in purpose,"A fabricated EVA pack is a component for the later tank")

func dock_fitting()->void:
	var p=w.pilot
	var n=w.net
	var m:Dictionary=n.machines[home]
	var before:Dictionary=p.cargo.duplicate()
	var armed:bool=p.emergency
	var tank:int=p.tank
	var air:float=p.reserve
	var stored:float=m.life.oxygen
	var hose:Dictionary={}
	for link:Dictionary in n.links.values():
		if link.kind=="pipe" and link.b==home:hose=link;break
	if not verify(not hose.is_empty(),"Hearth has a supply hose"):return
	hose.enabled=false
	p.emergency=false
	p.tank=0
	p.cargo.oxygen_pack=1
	p.cargo.tank_mk2=1
	verify(not n.life_reading(home).online and m.powered and w.survival.suit_dock()==home,"Inside a powered Hearth with its water valve closed")
	for flag in ["powered","enabled","commissioned","tripped"]:
		var was:bool=m[flag]
		m[flag]=flag=="tripped"
		w.survival.equip("oxygen_pack")
		verify(not p.emergency and p.cargo.get("oxygen_pack")==1,"Offline fitting refused without spending for "+flag)
		m[flag]=was
	w.survival.equip("oxygen_pack")
	w.survival.equip("tank_mk2")
	verify(p.emergency and p.tank==1 and p.cargo.get("oxygen_pack",0)==0 and p.cargo.get("tank_mk2",0)==0,"Powered fitting works independently of running electrolysis")
	verify(p.reserve==air and m.life.oxygen==stored,"Neither operation creates or consumes breathable gas")
	hose.enabled=true
	p.cargo=before
	p.tank=tank
	p.emergency=armed

func arrival_before_floorplan()->void:
	var b=w.book
	var c=w.career
	var before:=[w.sandbox,w.unlimited,c.era,c.crew]
	w.sandbox=false
	w.unlimited=false
	c.era=3
	c.crew=0
	var initial:Dictionary=w.pilot.cargo.duplicate()
	b.open("orders")
	verify(b.rows.any(func(e):return e.id.begins_with("crew/") and e.verb=="Crew rooms" and "kit" in e.description),"Explain the kit before planning quarters")
	b.change_tab(1)
	verify(b.rows.any(func(e):return e.id=="shipment" and "1 extra sterile water" in e.description),"Distinguish the rack allowance from the handover")
	b.change_tab(3)
	var i:int=b.rows.find_custom(func(e):return e.id=="arrival_kit")
	if verify(i>=0 and b.rows[i].verb=="Plan kit","C02 and custom rooms share a separate kit plan"):
		b.choose(i)
		b.accept("apply")
		verify(b.page=="plan" and b.context.get("item")=="life_kit" and b.context.get("n")==1,"Review one life-support kit before there is a home")
	b.close()
	verify(w.pilot.cargo==initial and c.outstanding().get("clean_water")==6,"Review changes neither stock nor shipment")
	c.era=2
	b.open("orders")
	b.change_tab(4)
	verify(not b.rows.any(func(e):return e.id=="arrival_kit"),"Keep the future arrival out of the rover order")
	b.close()
	w.sandbox=before[0]
	w.unlimited=before[1]
	c.era=before[2]
	c.crew=before[3]

func proof_order()->void:
	var m:Dictionary=w.net.machines[home]
	var c=w.career
	var b=w.book
	var old:float=m.life.seconds
	var old_crew:int=c.crew
	var original:int=c.housing.home
	c.housing.home=home
	c.crew=0
	m.life.seconds=0.
	var other:Dictionary=w.net.machines[second].life
	var seconds:float=other.seconds
	verify(w.districts.invitation(home).home==second,"Prefer a qualified alternative when another Hearth has all the rooms")
	other.seconds=0.
	var offer:Dictionary=w.districts.invitation(home)
	verify("Prove life support" in offer.note and offer.get("route")=="life","Furnished unproven home needs a life test before kit delivery")
	b.open("orders")
	for j in b.rows.size():
		if b.rows[j].id.begins_with("crew/"):b.choose(j);break
	verify(b.current().verb=="Life support" and b.current().details.get("reading")==offer.note,"Crew order points to proof at the named home")
	b.accept("apply")
	verify(b.page=="life" and b.subject()==home,"Open this Hearth's air and water gauges directly")
	b.close()
	m.life.seconds=old
	other.seconds=seconds
	c.crew=old_crew
	c.housing.home=original

func relief_wait()->void:
	var d=w.districts
	var m:Dictionary=w.net.machines[plant]
	var held:Dictionary=m.stock.duplicate()
	var work:Dictionary=m.made.duplicate()
	var old:bool=w.actor.comfortable
	var carried:Dictionary=w.pilot.cargo.duplicate()
	var initial:Dictionary=w.net.machines[home].stock.duplicate()
	w.actor.comfortable=true
	w.pilot.cargo.erase("life_kit")
	m.stock={"clean_water":1,"seal":1,"filter":1}
	var order:Dictionary=d.kit_watch(home)
	if verify(not order.is_empty(),"The operator can watch a stocked, active kit cell"):
		verify(d.kit_stop(order)=="" and order.site==plant,"A power pause can be observed without advancing a queued kit")
		d.homes[home].chain=spare
		verify(not d.kit_stop(order).is_empty(),"Changed the circuit")
		d.homes[home].chain=plant
		m.made.life_kit=order.made+1
		verify(d.kit_stop(order)=="Made","Receipt ends the shift even if a belt takes the kit")
		m.made=work
		w.net.machines[home].stock.life_kit=order.stored+1
		verify(d.kit_stop(order)=="Delivered","A kit from another line can finish the wait")
		w.net.machines[home].stock=initial
		m.stock.life_kit=d.members(home).size()
		verify(d.kit_watch(home).is_empty(),"No wait when the finished kits are ready to collect")
		m.stock.erase("life_kit")
		m.stock.erase("seal")
		verify(d.kit_watch(home).is_empty() and d.kit_stop(order)!="","No clock without materials")
		w.actor.comfortable=false
		m.stock.seal=1
		verify(d.kit_watch(home).is_empty(),"No relief wait from an unsafe cabin")
		verify(d.refuge(home) and d.sealed(home)==0 and d.homes[home].chain==plant,"Inspection was free of side effects")
	m.stock=held
	w.pilot.cargo=carried
	w.actor.comfortable=old

func relief_desk()->void:
	var n=w.net
	var d=w.districts
	var b=w.book
	var m:Dictionary=n.machines[plant]
	var tray:Dictionary=m.stock.duplicate()
	var before:Dictionary=w.pilot.pin.duplicate(true)
	var prior:String=m.status
	var was_running:bool=m.running
	var progress:float=m.progress
	var needed:int=d.members(home).size()-d.sealed(home)
	m.running=false
	m.status="Power deficit • check circuit"
	b.open("district",{"id":home})
	verify(needed>0 and b.current().id=="restart" and "Power shortfall" in b.current().description,"An idle relief line explains the power deficit")
	b.invoke("restart",false)
	var key:="relief/"+str(plant)
	verify(b.tab==2 and b.current().id==key and b.current().verb=="Mark site" and b.current().aux=="Isolate","Relief focuses the enabled line without disarming it")
	verify("kW" in b.current().description and "Power shortfall" in b.current().note,"Quote demand without promising a start time")
	m.running=true
	m.status="Running"
	m.progress=.5
	b.rebuild()
	verify("50%" in b.current().note,"Running kit progress")
	m.stock.life_kit=1
	b.rebuild()
	verify("1 kit ready here" in b.current().note and "50%" in b.current().description,"Finished stock and the next batch are distinct")
	b.change_tab(-2)
	verify(b.current().id=="restart" and b.current().verb=="Mark cell" and b.current().details.source==plant,"Offer the local cell instead of quoting its output as sealed stock")
	var balance:Dictionary=d.kit_balance(home)
	verify(balance.ready==1 and balance.rack==0 and balance.take==1 and balance.stow==0 and balance.inbound==0,"Tray is separate from the paid rack")
	verify("Output tray" in b.current().note and "°" in b.current().note and d.kit_instruction(balance)=="Collect 1 kit at Cell %03d"%plant,"Identify finished goods and give the bearing to the cell")
	verify("Take" in b.current().description and "Unload your pack" in b.current().description,"Show the two named controls in order")
	var saved_pack:Dictionary=w.pilot.cargo.duplicate()
	w.pilot.cargo.life_kit=needed
	b.invoke("restart",false)
	verify(b.visible and w.pilot.pin==before and d.homes[home].chain==plant,"A pack that now covers the cost invalidates a stale pickup")
	b.rebuild()
	balance=d.kit_balance(home)
	verify(balance.carried==needed and balance.take==0 and balance.stow==needed and balance.ready==1 and balance.rack==0,"Carried kits cannot also be requested from the assembler")
	verify(b.current().verb=="Transfer" and "in pack" in b.current().note and "Transfer" in d.kit_instruction(balance),"Unloading is separate from the restart")
	w.pilot.cargo=saved_pack
	b.rebuild()
	m.stock.erase("life_kit")
	b.invoke("restart",false)
	verify(b.visible and w.pilot.pin==before and d.homes[home].chain==plant,"A stale collection leaves the pin and circuit alone")
	m.stock.life_kit=2
	b.rebuild()
	b.invoke("restart",false)
	verify(not b.visible and w.pilot.pin.get("site")==plant and d.refuge(home) and m.stock.life_kit==2,"Mark the pickup without moving kits or releasing the crew")
	w.pilot.pin=before
	m.stock=tray
	m.running=was_running
	m.progress=progress
	m.status=prior

func receiving_rack()->void:
	var b=w.book
	var ui=b.manifest
	var n=w.net
	var m:Dictionary=n.machines[home]
	var old_pack:Dictionary=w.pilot.cargo.duplicate()
	var old_stock:Dictionary=m.stock.duplicate()
	w.pilot.cargo.clear()
	w.pilot.cargo.oxygen_pack=4
	w.pilot.cargo.life_kit=1
	var carried:Dictionary=w.pilot.cargo.duplicate()
	var slots:Dictionary=ui.receiving_slots(w,home,false)
	verify(slots.rack and slots.stored==11 and slots.processing==1 and slots.incoming==0 and slots.free==0 and slots.capacity==w.districts.RACK,"Eleven sealed kits and one in use fill the whole rack")
	verify(ui.receiving_slots(w,home,true)==n.manual_buffer(home) and n.manual_buffer(home).free>0,"Received supplies and returns still use the full Take hold")
	verify(ui.receiving_slots(w,store,false)==n.manual_buffer(store),"Ordinary depot still reads its combined hold")
	b.open("transfer",{"id":home})
	b.change_tab(1)
	for key:String in ["oxygen_pack","life_kit"]:
		for j in b.rows.size():
			if b.rows[j].id=="stack/"+key:b.choose(j);break
		var reason:="Kits only" if key=="oxygen_pack" else "Kit rack full"
		var offer:Dictionary=ui.projected(b,b.current())
		verify(not b.has_amount(),"Hide amount controls for "+key+" when nothing can move")
		verify(offer.get("blocked")==reason and offer.get("move")==0 and offer.get("spare")==0,"Name the actual restriction for "+key)
		ui.control(b,"quick")
		verify(b.message==reason and w.pilot.cargo==carried and m.stock==old_stock,"Quick move gives the same answer for "+key)
		verify(w.ops.transfer(1,home,key,1).begins_with(reason) and w.pilot.cargo==carried and m.stock==old_stock,"A late transfer is safe for "+key)
	b.close()
	n.withdraw(home,"life_kit",1)
	var gap:Dictionary=ui.receiving_slots(w,home,false)
	verify(gap.free==1 and gap.stored==10 and gap.processing==1,"Only a removed sealed kit opens a bay")
	b.open("transfer",{"id":home})
	b.change_tab(1)
	for j in b.rows.size():
		if b.rows[j].id=="stack/life_kit":b.choose(j);break
	verify(b.has_amount(),"A free bay restores the amount selector")
	b._start_digits()
	b._numbers(2)
	verify(b.amount_edit and b.quantity()==2 and ui.projected(b,b.current()).move==1,"Numeric input still works when the requested quantity exceeds the available space")
	verify(n.deliver_manual(home,"life_kit",2)==1 and m.stock==old_stock,"Only one slot can be refilled")
	b.rebuild()
	verify(not b.has_amount() and not b.amount_edit and w.pilot.cargo==carried,"Incoming kit closes an obsolete quantity editor without taking the player's stack")
	b.close()
	w.pilot.cargo.clear()
	w.pilot.cargo.merge(old_pack)

func rack()->void:
	var d=w.districts
	var m:Dictionary=w.net.machines[home]
	var n=w.net
	verify(w.survival.proven(home) and w.survival.proven(second),"Two independent homes reach real proof")
	verify(d.roster.get(0)==home and d.members(second).is_empty(),"Inez has her own address")
	verify(near_press!=0 and d.owner(near_press)==home and d.owner(remote)==second,"Default factory boundaries")
	w.actor.warp(w.hab.inside(home))
	w.unlimited=false
	w.sandbox=false
	w.career.era=3
	invitations()
	eva_examples()
	proof_order()
	dock_fitting()
	var tank:float=w.pilot.reserve
	w.pilot.reserve=800.
	verify("Oxygen dock connected" in w.survival.stow_note(),"A powered, supplied dock reports its connection")
	m.powered=false
	verify("Refill needs power" in w.survival.stow_note(),"Stored oxygen still needs a powered compressor")
	m.powered=true
	w.pilot.reserve=tank
	m.stock.erase("life_kit")
	m.stock.erase("spent_kit")
	verify(n.deliver_manual(home,"life_kit",20)==12,"Physical rack accepts exactly 12 fresh kits")
	verify(d.duration(home)==21600.,"Twelve half-hour kits")
	d.step(30.)
	verify(d.sealed(home)==11 and n.available_space(home,"life_kit")==0 and d.duration(home)==21570.,"An active cartridge still occupies its bay")
	verify(d.homes[home].credit==1770. and m.life.oxygen<3600.,"Service consumes oxygen and kit time")
	receiving_rack()
	var save:Dictionary=w.snapshot().duplicate(true)
	verify(Manifest.valid(save),"Valid two-home ledger")
	for bad in [-1.,INF,NAN,5.*1800.,1800]:
		save.districts.homes[home].credit=bad
		verify(not Manifest.valid(save),"Reject invalid kit credit")
	save.districts.homes[home].credit=1770.
	d.restore(save)
	verify(d.duration(home)==21570.,"No extra partial kit after restoration")
	verify(w.works.can_remove(home).contains("Transfer"),"Staffed Hearth cannot disappear under residents")
	# A powerless, empty air buffer pauses only its local operators.
	m.life.oxygen=0.
	d.step(1.)
	verify(d.air_stop(home) and not d.refuge(home) and near_press in n.held and remote not in n.held,"No air pauses only local work")
	var book=w.book
	book.open("orders")
	for j in book.rows.size():
		if book.rows[j].details.get("watch",false):book.choose(j);break
	verify(d.watch_issue() in book.current().description and book.current().verb=="Open district","Show the same oxygen hold at Orders and the district")
	book.accept("apply")
	verify(book.page=="district" and book.subject()==home,"The stalled watch leads to the affected home")
	book.close()
	verify(d.hold(near_press).contains("Oxygen") and d.requirements(0,home,false).contains("oxygen"),"Supply loss has its own remedy")
	var outage:Dictionary=w.snapshot().duplicate(true)
	verify(Manifest.valid(outage),"Air-starved watch is serializable")
	d.restore(outage)
	verify(d.air_stop(home) and near_press in n.held,"Outage survives reload")
	m.life.oxygen=2400.
	d.step(1.)
	verify(not d.paused(home) and n.held.is_empty() and d.sealed(home)==11 and d.homes[home].credit==1768.,"Air returns without paying for a second kit")
	d.step(19768.)
	verify(d.duration(home)==1800. and d.homes[home].alarm==1,"30-minute clock")
	d.step(1200.)
	verify(d.duration(home)==600. and d.homes[home].alarm==2,"10-minute clock")
	w.net.machines[near_press].stock.ore=4
	w.net.machines[remote].stock.ore=4
	d.step(600.)
	verify(d.refuge(home) and m.stock.get("spent_kit")==12,"Last second closes the local watch")
	verify(d.restart_shortage(home)=="Bring 1 more kit to restart","Report the missing amount for this roster")
	verify(near_press in n.held and plant in n.held and remote not in n.held,"Only local manufacturing frozen")
	verify(not n.held.has(home) and station not in n.held and not n.held.has(store),"Emergency life support and depot still work")
	verify(d.research_hold()!="" and d.hold(near_press)!="" and d.hold(remote)=="","Only affected research and departures on hold")
	var before:Dictionary=n.machines[near_press].stock.duplicate()
	var shipped:int=n.machines[remote].made.get("frame",0)
	n.step(30.)
	verify(n.machines[near_press].stock==before and n.machines[remote].made.get("frame",0)>shipped,"Another factory actually keeps producing")
	w.crew.step(30.)
	verify(w.crew.staff[0].room==home and w.crew.staff[0].post.get("role")=="refuge","Specialist reports to the shelter")
	verify(d.assign(near_press,second).contains("Restart"),"An outage cannot be bypassed through reassignment")
	var shell_id:=install("hearth",centre+Vector3(0,0,46))
	w.works.revision+=1
	d.refresh()
	verify(d.owner(near_press)==home and near_press in n.held,"A closer shell cannot unlock affected production")
	var closed:Dictionary=w.snapshot().duplicate(true)
	verify(Manifest.valid(closed),"Locked districts can be saved")
	d.restore(closed)
	verify(d.owner(near_press)==home and near_press in n.held,"Paused boundaries persist across a reload")
	closed.districts.suspended[near_press]=second
	verify(not Manifest.valid(closed),"A forged suspension at an active home is invalid")
	w.works._erase(shell_id)
	w.works.revision+=1
	d.refresh()
	w.actor.warp(centre)
	d.relief(home,plant)
	verify(plant in n.held,"No remote emergency enable")
	w.actor.warp(w.hab.inside(home))
	# The sole installed assembler may have been making another
	# product when the rack ran dry. Retooling must not bypass the hold.
	var alternative:String=n.options(plant,3,false).filter(func(k):return k!="life_kit")[0]
	verify(n.configure(plant,alternative)=="","Retool in refuge")
	d.refresh()
	n.step(1.)
	verify(n.held.has(plant) and not n.machines[plant].powered,"Tool change alone cannot start the machine")
	verify(n.configure(plant,"life_kit")=="" and n.enqueue(plant,"life_kit",2,3)=="","Prepare a recovery job during shelter")
	d.refresh()
	verify(n.held.has(plant) and n.machines[plant].recipe=="life_kit","The local operator must still enable one line")
	d.relief(home,plant)
	verify(plant not in n.held and supply not in n.held and spare in n.held and near_press in n.held,"One selected relief line, including its filter feed")
	verify(n.refuge_recipes.get(plant)=="life_kit" and n.refuge_recipes.get(supply)=="filter","Emergency recipes are pinned while other jobs wait")
	relief_desk()
	relief_wait()
	d.relief(home,spare)
	verify(plant in n.held and supply in n.held and spare not in n.held,"Selecting another line releases the previous one")
	d.relief(home,0)
	n.machines[store].stock.life_kit=2
	n.step(35.)
	verify(d.sealed(home)>0 and d.refuge(home),"Inbound kits accepted, no silent restart")
	var balance:Dictionary=d.kit_balance(home)
	verify(balance.rack==d.sealed(home) and balance.gap==0 and not balance.stow and not balance.take and d.kit_instruction(balance)=="","A sealed rack never requests additional supplies")
	var proven_seconds:float=n.machines[home].life.seconds
	n.machines[home].life.seconds=60.
	var delivered:int=d.sealed(home)
	verify(d.restart(home,1)=="Prove life support before restart" and d.sealed(home)==delivered and d.refuge(home),"A live supply awaiting proof keeps the kits sealed and names the remaining test")
	n.machines[home].life.seconds=proven_seconds
	verify(d.restart_shortage(home)=="","Stop asking for more kits when freight supplies the rack")
	verify(d.restart(home,2).contains("Roster") and d.refuge(home),"Stale restart receipt cannot be spent")
	# Restart halfway through the next housing review. The first half
	# of this interval was spent in refuge.
	w.career.step(w,1.)
	w.career.step(w,.5)
	var kits:int=d.sealed(home)
	var note:String=d.restart(home,1)
	verify(not d.refuge(home) and d.sealed(home)==kits-1 and not n.held and not n.refuge_recipes,"Restart charges a kit per resident  "+note)
	restart_clock()

func restart_clock()->void:
	var c=w.career
	verify(c.staff_ok and c.stable==0.,"Paid restart refreshes the roster without granting duty time")
	c.step(w,.5)
	verify(c.stable==.5,"Half a second after restart earns half a second of duty")
	var resumed=c.get_script().new()
	resumed.restore(c.snapshot())
	resumed.refresh(w,true)
	verify(resumed.stable==.5 and resumed.staff_ok,"Keep the fractional watch on reload")
	for i in 598:
		resumed.step(w,.5)
		if i==237:
			var task:Dictionary=resumed.checks(w).filter(func(row):return row.topic=="watch")[0]
			verify(not task.done and task.note.begins_with("119 / 120"),"Show only completed seconds before the first watch qualifies")
	verify(resumed.stable==299.5,"Five minutes cannot be earned at 299.5 seconds")
	resumed.step(w,.5)
	verify(resumed.stable==300.,"Exactly five continuous minutes")
	var m:Dictionary=w.net.machines[home]
	m.enabled=false
	c.step(w,.1)
	verify(not c.staff_ok and c.stable==0.,"A service break between housing reviews resets duty")
	m.enabled=true
	c.step(w,.1)
	verify(c.staff_ok and c.stable==0.,"Restoring a service cannot credit the preceding outage")
	for i in 1199:c.step(w,.1)
	verify(c.stable<120.,"Real-time ticks cannot qualify early")
	c.step(w,.1)
	verify(c.stable==120.,"Real-time ticks reach precisely two minutes")

func transfer_person()->void:
	var d=w.districts
	w.actor.warp(w.hab.inside(second))
	w.net.deliver_manual(second,"life_kit",2)
	w.career.refresh(w,true)
	verify(second not in d.homes,"An unstaffed home has no explicit district yet")
	var note:String=d.move_person(0,second)
	if not verify(0 in d.transit,"Paid, furnished destination accepts a posting   "+note):return
	verify(Manifest.valid(w.snapshot()),"The accepted posting is saveable before takeoff")
	w.crew.step(1.)
	verify(d.away(0) and w.crew.positions().is_empty() and w.hab.crew_count==0,"Shuttle passenger is off both decks")
	var departed:Vector3=w.crew.staff[0].pos
	verify(w.crew._spacing({"pos":departed+Vector3.RIGHT*2.},departed),"An absent resident leaves no invisible obstacle")
	var state:Dictionary=w.snapshot().duplicate(true)
	verify(Manifest.valid(state),"Posting survives save boundary")
	# Recreate the empty roster of a fresh scene. An existing transit entry
	# would hide a load that mounted the passenger before reading the order.
	w.crew.restore([])
	var legacy:Array=state.crew.duplicate(true)
	legacy[0].room=99999
	legacy[0].pos=w.hab.pieces[second].pos+Vector3.RIGHT*12.
	var safe:int=w.career.safe_home
	w.career.safe_home=home
	d.restore({"crew":legacy},true)
	w.career.safe_home=safe
	verify(d.members(home)==[0] and w.crew.staff[0].room==home,"A legacy posting follows its repaired deck")
	d.restore(state,true)
	var model=w.crew.models[0]
	verify(d.away(0) and w.hab.residents.is_empty() and w.hab.crew_count==0 and w.crew.positions().is_empty(),"No passenger on either deck at load")
	verify(not model.visible and not model.player.active and model.player.current_animation_position==0.,"No passenger animation at load")
	verify(w.crew.staff==state.crew and d.snapshot()==state.districts,"No shift, travel time or kit credit spent at load")
	verify(w.elapsed==state.seconds and w._sim_dt==state.pending and w.net.clock==state.industry.clock and w.pilot.snapshot()==state.pilot,"No pilot or factory time spent at load")
	for id in state.industry.machines:
		var saved:Dictionary=state.industry.machines[id]
		var now:Dictionary=w.net.machines[id]
		if id in [home,second]:verify(now.life==saved.life and now.stock==saved.stock,"No oxygen or kit spent at load")
		if now.kind=="battery":verify(now.charge==saved.charge,"No battery charge spent at load")
	w.crew.step(60.)
	verify(not d.away(0) and d.members(second)==[0] and w.crew.staff[0].room==second,"Arrive inside the assigned home")
	verify(model.visible and model.player.active and w.hab.residents==[second],"Only arrival restores the passenger and cabin headcount")
	verify(d.members(home).is_empty() and d.requirements(0,second,false)=="","Watch follows its resident")
	verify(Manifest.valid(w.snapshot()),"The first resident at a new home may save immediately")
	var before:float=d.duration(second)
	d.step(1.)
	verify(is_equal_approx(d.duration(second),before-1.),"The first watch spends supplies without a site assignment")
	w.actor.warp(w.hab.inside(home))
	d.close_kit(home)
	verify(d.homes[home].credit==0.,"Empty district can dispose of opened supplies")
	verify(d.assign(near_press,second).contains(d.name(second)) and d.owner(near_press)==second,"Explicit district assignment")
	d.assign(near_press,0)
	verify(d.owner(near_press)==second,"Remote boundary changes require the responsible home console")
	w.actor.warp(w.hab.inside(second))
	d.assign(near_press,0)
	w.actor.warp(w.hab.inside(home))
	verify(d.owner(near_press)==home,"Return to automatic boundary")

func shared_pressure()->void:
	# A joined pressure network does not merge the two duty rosters.
	var d=w.districts
	var at:=centre+Vector3(165.,0.,0.)
	w.sandbox=true
	var a:=install("hearth",at)
	var b:int=w.works._install({"kind":"hearth","pos":at+Vector3.BACK*10.,"yaw":2,"color":0})
	w.sandbox=false
	w.works.revision+=1
	w.hab.tick(30.,{a:true,b:true})
	verify(w.hab._source(b)==a and w.hab.working(b),"Two working Hearths share the first pressure supply")
	d._entry(a).refuge=true
	d._entry(b).refuge=false
	d.refresh()
	w.actor.warp(w.hab.inside(b))
	verify(not d.research_hold(),"The operating home may research on a shared pressure circuit")
	d.homes[a].refuge=false
	d.homes[b].refuge=true
	d.refresh()
	verify(d.research_hold().contains(d.name(b)),"A sheltered bench is governed by its own district")
	w.actor.warp(w.hab.inside(a))
	verify(not d.research_hold(),"The adjacent operator remains active")
	d.homes[b].refuge=false
	# The first grid in rig() was already proven. A converted colony
	# only receives the migration timer before that first successful test.
	var old_protection:bool=w.survival.protected_home
	w.survival.protected_home=false
	w.survival.grace=599.
	d.roster[0]=a
	d.refresh()
	verify(d.migration_rack()==a and d.note(a).contains("Migration") and d.note(a).contains("09:59"),"Upgrade cover explains an empty supply rack")
	var alarm=w.visor.exposure
	alarm.owns("Existing colony   ·   Prove Hearth")
	var warning:Dictionary=alarm.read(w)
	verify("kit" in str(warning.get("action","")).to_lower(),"A staffed empty rack takes priority before the migration grace ends")
	# Proof at any home ends grace for the whole colony.
	w.book.open("life",{"id":b})
	var found:=false
	for j in w.book.rows.size():
		if w.book.rows[j].id=="migration":
			w.book.choose(j)
			found=true
			break
	verify(found and d.name(a) in w.book.current().note,"Test panel warns about the empty rack at another home")
	if found:
		w.book.secondary()
		verify(w.book.page=="plan" and w.book.context.get("item")=="life_kit" and w.book.context.get("n")==1,"Preview a kit for the current resident")
		w.book.back()
		w.book.accept("apply")
		verify(w.book.page=="district" and w.book.subject()==a and w.book.current().id=="rack","Open the affected rack directly")
	w.book.close()
	w.net.machines[a].stock.life_kit=1
	verify("kit" not in str(alarm.read(w).get("action","")).to_lower(),"Use the ordinary proof reminder after stocking the rack")
	w.net.machines[a].stock.erase("life_kit")
	w.survival.protected_home=old_protection
	w.survival.grace=0.
	d.roster[0]=second

# One resident on a proven, grid-fed home. Start four tenths into a
# dispatch, with enough oxygen for three tenths and the refill due in one.
func shift_clock()->void:
	var n=w.net
	var d=w.districts
	d.refresh()
	w.career.refresh(w,true)
	w._simulate(n.TICK-n._pending)
	w._simulate(.4)
	var oxygen:float=n.life_reading(second).oxygen
	if not verify(d.members(second)==[0] and oxygen>1. and not d.paused(second),"Healthy home before the staggered refill"):return
	n.life_take_breath(second,oxygen-.3)
	var kits:float=d.duration(second)
	var duty:float=w.career.stable
	var start:float=w.elapsed
	w._sim_dt=.05
	w.fast=60
	w._advance=10.
	w._physics_process(1./60.)
	verify(not d.air_stop(second) and w.fast==60 and w.career.staff_ok,"Dispatch before exhaustion preserves the watch")
	verify(is_equal_approx(n.life_reading(second).oxygen,29.3),"Account for one second of breathing and two oxygen dispatches")
	verify(is_equal_approx(kits-d.duration(second),1.) and is_equal_approx(w.career.stable,duty+1.),"Exactly one second of duty and supplies")
	verify(is_equal_approx(w.elapsed-start,1.) and is_equal_approx(w._sim_dt,.05),"Shift preserves normal clock carry")
	# This time supply is truly late. Stop on the first failed interval.
	n.life_take_breath(second,n.life_reading(second).oxygen)
	start=w.elapsed
	w._physics_process(1./60.)
	verify(not w.fast and d.air_stop(second) and w.career.stable==0.,"An actual oxygen interruption still stops the shift")
	verify(is_equal_approx(w.elapsed-start,.1) and is_equal_approx(w._sim_dt,.05),"Unused shift time does not leak into ordinary play")

# A subsequent forecast choice can take less than the four real seconds
# for which the last grid warning was on screen.
func shift_feedback()->void:
	var visor=w.visor
	w.report("Shift interrupted","Power lost at 013")
	w.report("Shift ended","Earlier completion")
	w.report("Workshop","Inspect the press")
	w.advance(1,true)
	verify(not w.fast and visor.headline=="Shift interrupted" and visor.duration>0.,"A rejected shift keeps the interruption")
	w.advance(1)
	if not verify(w.fast==60,"Admit the next forecast choice"):return
	verify(visor.duration<=0. or visor.headline!="Shift interrupted","Retire the interruption when another shift starts")
	verify(not visor._notice_queue.any(func(e):return e[0]=="Shift ended"),"Retire earlier queued results")
	verify(visor._notice_queue.any(func(e):return e[0]=="Workshop"),"Retain unrelated pending notices")
	w._tick_clock(1./60.)
	verify(visor.headline=="Shift ended" and visor.sub=="Requested interval complete","New result shown immediately")
	w.report("Solar event approaching","Solar output will fall")
	w.advance(1)
	verify(w.fast==60 and visor.duration>0. and visor.headline=="Solar event approaching","Keep independent safety warnings")
	w._tick_clock(1./60.)

func interrupted_wait()->void:
	# The housing fixture starts in unlimited sandbox. Check that it really
	# bypasses suit drain, then exercise the interruption with ordinary air use.
	var before:float=w.pilot.reserve
	var unlimited:bool=w.unlimited
	w.advance(1)
	w._tick_clock(1./60.)
	verify(w.unlimited and w.pilot.reserve==before,"Unlimited sandbox preserves suit oxygen during a wait")
	w.unlimited=false
	var start:float=w.elapsed
	var rate:float=w.pilot.air_rate(w.career.has("life"))
	w.pilot.reserve=w.pilot.capacity()*.30+2.25*rate
	w.advance(60)
	for i in 6:
		if not w.fast:break
		w._tick_clock(1./60.)
	var ran:float=w.elapsed-start
	verify(not w.fast and ran>=2. and ran<3.5,"Oxygen stops the requested minute after a few seconds")
	verify(w.visor.headline=="Shift interrupted" and w.visor.sub=="Low oxygen   ·   Waited 2 s","Report actual time rather than the requested minute")
	w.pilot.reserve=before
	w.unlimited=unlimited

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	await wait(48)
	if not verify(w.actor.is_on_floor(),"Begin the shift review on stable ground"):finish();return
	shift_feedback()
	interrupted_wait()
	arrival_before_floorplan()
	if not await build_house() or not stock_checks():finish();return
	w.set_physics_process(false)
	var address:String=w.works.site_name(home)
	verify(w.districts.name(home)==address and w.works.site_pin(home).name.begins_with(address),"Single home uses the map address")
	rig()
	var names=w.districts
	verify(second not in names.homes,"Identifying an unstaffed cabin creates no district")
	verify(names.name(home)==address+" · %03d"%home and names.name(second)!=names.name(home),"Disambiguate two H01 addresses")
	w.works.rename("South lab",second)
	verify(names.name(home)==address and names.name(second)=="South lab","Unique custom district names need no suffix")
	w.works.rename("South lab",home)
	verify(names.name(second)=="South lab · %03d"%second,"Two identical custom labels stay distinct")
	w.works.rename("",second)
	w.works.rename("",home)
	rack()
	w.book.open("district",{"id":home})
	await wait(6)
	verify(w.book.page=="district" and w.book.rows.size()>=4,"District instrument")
	await capture("watch-rack")
	var previous:String=w.net.machines[near_press].status
	w.net.machines[near_press].status="Output blocked"
	w.book.change_tab(1)
	await wait(4)
	verify(w.book.rows.any(func(e):return e.id=="move/"+str(near_press) and e.verb=="Assign" and "Collect the output" in e.description),"A blocked site explains the outlet separately from district assignment")
	await capture("watch-sites")
	w.book.close()
	w.net.machines[near_press].status=previous
	transfer_person()
	shared_pressure()
	shift_clock()
	finish()
