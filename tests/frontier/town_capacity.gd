extends "res://tests/frontier/district_watch.gd"
## Three physically separate circuits. Preinstall the building geometry
## as in district_watch, then book, pay, lose and recover real jobs.
const Residents:=preload("res://scripts/frontier/sim/neighbourhood.gd")
var addresses:=[]
var power:={}
const SECTIONS:=[[0,1,2],[3,4,5,6],[7,8,9,10]]

func build_deck(start:Vector3)->int:
	var root:=install("hearth",start)
	w.districts._entry(root)
	power[root]=true
	install("room",start+Vector3.BACK*9.)
	install("clinic",start+Vector3(-2.25,0.,6.))
	install("workbench",start+Vector3(2.25,0.,6.))
	install("lab",start+Vector3(-2.25,0.,12.))
	for j in 4:install("crew_wing",start+Vector3.BACK*(18.+j*10.))
	install("workshop",start+Vector3.BACK*58.)
	w.works._install({"kind":"control","pos":start+Vector3.BACK*67.,"yaw":2,"color":0})
	var source:int=w.works._install({"kind":"oxy_station","pos":start-Vector3.RIGHT*16.,"yaw":0,"color":0,"ore":"frost"})
	var bank:=install("battery",start+Vector3(-9,0,-15))
	for k in 10:
		var panel:=install("solar",start+Vector3(10*(k%5)-23,0,-24-12*floori(k/5.)))
		line(panel,bank,"power")
	for k in 3:
		var reserve:=install("battery",start+Vector3(10+7*k,0,-15))
		line(bank,reserve,"power")
		w.net.machines[reserve].charge=2.
	for k in 4:
		var rad:=install("radiator",start+Vector3(10+k*7,0,0))
		line(bank,rad,"power")
	var mast:=install("mast",start+Vector3(-17,0,14))
	line(bank,mast,"power")
	line(source,root,"pipe","water")
	line(bank,source,"power")
	line(bank,root,"power")
	w.net.machines[bank].charge=2.
	return root

func assemble()->bool:
	for k in 3:
		var at:=Vector3((k-1)*101.,3.,80.)
		addresses.append(build_deck(at))
	w.works.revision+=1
	var h=w.hab
	h.tick(1.,power)
	for id in addresses:h.supply(id,"cartridge",10)
	for k in 20:h.tick(10.,power)
	var demand:Dictionary=h.demand()
	for id in demand:w.net.consumer(id,h.pieces[id].pos,demand[id])
	w.survival.prepare(demand,false)
	w.net.step(310.)
	w.survival.supplied(demand)
	home=addresses[0]
	for i in 3:
		var map:Dictionary=w.districts.town.floorplan(addresses[i])
		print("Deck ",addresses[i],"   ",map,"  feed ",w.net.life_reading(addresses[i]).note,"   T ",w.net.machines[addresses[i]].heat,"   tripped ",w.net.machines[addresses[i]].tripped)
		if not verify(map.beds==12 and map.seats>=12,"Rooms must be connected to the assigned Hearth"):return false
		w.career._rooms(w,true)
	if not verify(w.career.crew==3,"All three working leads present   "+str(w.districts.roster)):return false
	return verify(w.districts.members(home).size()==3,"Leads share the first address   "+str(w.districts.roster))

func invite_all()->bool:
	var d=w.districts
	var t=d.town
	for k in addresses.size():
		var at:int=addresses[k]
		w.actor.warp(w.hab.inside(at))
		if not verify(d.console(at),"Local invitation desk"):return false
		if k==0:
			w.unlimited=false
			w.net.machines[at].stock.life_kit=2
			verify(t.invite(0,at).contains("kit") and not t.groups.has(0),"Leave the last seat empty without its kit")
			w.net.machines[at].stock.life_kit=9
		for i in SECTIONS[k]:
			var msg:String=t.invite(i,at)
			if not verify(t.groups.has(i),"Invite "+Residents.TEAMS[i][0]+"   "+msg):return false
		if not verify(t.count(at)==12 and d.outstanding(at)==SECTIONS[k].size()*3,"Reserve every seat"):return false
		if k<2:verify(t.conditions(SECTIONS[k+1][0],at).contains("12"),"Thirteenth resident refused")
		t.step(37.)
		for i in SECTIONS[k]:
			if k==0:
				w.pilot.cargo=Residents.TEAMS[i][6].duplicate()
				var old:Dictionary=t.order(i)
				w.pilot.cargo.erase(Residents.TEAMS[i][6].keys()[0])
				verify(t.install(i,old).contains("changed") and not t.groups[i].paid,"Reject stale stock without charging")
				w.pilot.cargo=Residents.TEAMS[i][6].duplicate()
			var quote:Dictionary=t.order(i)
			var msg:String=t.install(i,quote)
			if k==0:verify(w.pilot.cargo.is_empty() and not t.order(i),"Take only the reviewed project bill")
			if not verify(t.groups[i].paid,"Supply each project at its own address   "+msg):return false
		w.unlimited=true
		t.step(91.)
		for i in SECTIONS[k]:verify(t.enabled(i,at),"Staffed service "+Residents.TEAMS[i][0])
		verify(d.members(at).size()==12,"Full shift")
	return true

func shelter_case()->bool:
	var d=w.districts
	var t=d.town
	var at:int=addresses[1]
	w.unlimited=false
	for site in addresses:
		if not verify(w.survival.usable(site),"Proved circuit   "+str(w.net.life_reading(site))):return false
		if site!=at:w.net.machines[site].stock.life_kit=12
	d.step(1.)
	d.step(1.)
	verify(d.refuge(at) and not d.refuge(home) and not t.enabled(5) and t.enabled(0),"Isolate the one failing district")
	w.net.machines[at].stock.life_kit=11
	d.step(1.)
	verify(d.refuge(at) and d.sealed(at)==11,"Insufficient kits remain unopened")
	w.net.machines[at].stock.life_kit=12
	t.manual[at]=true
	d.step(1.)
	verify(d.refuge(at) and d.sealed(at)==12,"Respect a manual restart")
	t.manual.erase(at)
	d.step(1.)
	if not verify(not d.refuge(at) and d.sealed(at)==0 and t.enabled(5,at),"Recovery spends one kit per resident"):return false
	verify(is_equal_approx(d.homes[at].credit,12.*(d.KIT-1.)),"Exactly one person-second drawn for each resident")
	var s:Dictionary=w.snapshot()
	if not verify(Manifest.valid(s),"Full watch and open supply cases survive validation"):return false
	s.districts.town.groups[8].home=at
	verify(not Manifest.valid(s),"No overbooked town saves")
	w.unlimited=true
	return true

func exercise()->void:
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		if await assemble() and invite_all():
			for frame in 22:w.crew.step(.34)
			var t=w.districts.town
			print("Roster ",t.total()," plus ",w.crew.staff.size()," leads, mounted ",w.crew.residents.agents.size())
			verify(t.total()+w.crew.staff.size()==36 and w.hab.crew_count==36,"36 physical residents")
			verify(t.shifts.size()==33 and w.crew.residents.agents.size()<=12,"Every shift simulated away from the camera")
			if shelter_case() and await reload():
				await wait(62)
				verify(w.districts.town.total()==33 and w.hab.crew_count==36,"All watches reload")
				for i in 11:verify(w.districts.town.enabled(i),"Restored service "+str(i))
	finish()
