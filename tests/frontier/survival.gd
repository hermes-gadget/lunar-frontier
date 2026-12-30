extends "res://tests/frontier/first_light.gd"
## Boundary fixtures for suit physics, treatment and durable expedition death.
## Use the archive in the isolated profile only. No campaign progress required.
const Manifest:=preload("res://scripts/frontier/sim/manifest.gd")
const Run:=preload("res://scripts/storage/expedition_record.gd")
const Pilot:=preload("res://scripts/frontier/sim/pilot_record.gd")
var w:Node

func rates()->void:
	var p=w.pilot
	var s=w.survival
	verify(p.reserve>898. and p.reserve<=900. and p.capacity()==900.,"15-minute tank at touchdown")
	verify(p.health==100. and p.cargo.get("ration")==5 and p.tank==0 and not p.emergency,"Five meals, healthy engineer and no free cartridges")
	verify(w.caches.size()==5 and w.caches.values().all(func(c):return c.rescue_cache and c.stock=={"ration":2}),"Finite emergency stores")
	verify(w.visor.cargo_groups().is_empty(),"Distant ration cases stay on the map instead of crowding the landing visor")
	var store:Dictionary=w.caches.values()[0]
	var before:Vector3=store.pos
	store.pos=w.actor.position+Vector3.RIGHT*16.
	var labels:Array=w.visor.cargo_groups()
	verify(labels.size()==1 and labels[0].rations,"A nearby sealed case identifies its rations")
	store.pos=before
	verify(not s.can_return() and s.status_hint().contains("No respawn"),"Unproven new home carries a visible risk")
	verify("Death ends run" in s.status_hint(),"Before a home exists either project can be the first build")
	var boot:Dictionary=p.snapshot().duplicate(true)
	p.reserve=900.
	p.sprinting=true
	verify(p.air_seconds(false)==450 and p.air_seconds(false,false,true)==900,"Sprint prediction and walking range")
	s.vitals(10.,false)
	verify(p.reserve==880. and p.air_seconds(false)==440,"Sprint doubles real consumption")
	p.sprinting=false
	s.vitals(10.,false)
	verify(p.reserve==870. and p.air_seconds(false)==870,"Ordinary movement")
	verify(p.air_seconds(true)==1160 and is_equal_approx(p.air_rate(true,true),.135),"Scrubber and sealed cab")
	s.vitals(60.,true)
	verify(p.reserve==870.,"Indoor air saves tank")
	w._impact(9.)
	verify(p.health==85. and s.last_harm=="Hard landing","Hard fall")
	verify(s.eat("ration").contains("indoors") and p.cargo.ration==5,"Helmet remains sealed")
	p.health=33.0000000000456
	verify(p.health_points()==33 and p.health_points("produce")==68,"Discard tick residue in both ends of the preview")
	verify(p.health_points("meal")==100 and p.health_points("ration")==100,"Full recovery from a single serving")
	verify(p.health_points("water")==33 and s.eat("water")=="Select food" and p.health==33.0000000000456,"A health preview cannot treat or spend")
	p.health=99.9
	verify(p.health_points()==99 and p.health_points("produce")==100,"Only full health closes the gauge")
	p.health=.00000001
	verify(p.health_points()==1,"No zero on a living engineer")
	p.health=0.
	verify(p.health_points()==0,"Zero health has no minimum point")
	p.health=100.
	p.reserve=.25
	s.vitals(.5,false)
	verify(is_equal_approx(p.health,100.-.25*100./60.),"Only bill time actually spent at zero")
	for i in 59:s.vitals(1.,false)
	verify(p.health>0. and p.health<2.,"Last second of suffocation")
	s.vitals(.75,false)
	verify(p.health==0. and s.last_harm=="Oxygen deprivation","Full health lasts 60 seconds without air")
	w.sandbox=true
	verify(s.can_return(),"Sandbox is always recoverable")
	w.unlimited=true
	p.health=100.
	p.reserve=150.
	s.vitals(500.,false)
	s.hurt(25.,"injury")
	verify(p.reserve==150. and p.health==100.,"Unlimited supplies protect health and air")
	w.unlimited=false
	w.sandbox=false
	p.restore(boot)
	p.emergency=true
	p.reserve=900.
	s.use_reserve()
	verify(p.emergency,"Full tank never wastes the emergency charge")
	p.reserve=899.5
	verify(s.use_reserve()=="Suit tank full" and p.emergency and p.reserve==899.5,"A subsecond gap cannot consume a cartridge for a displayed zero gain")
	p.reserve=17.
	s.use_reserve()
	s.use_reserve()
	verify(not p.emergency and p.reserve==317.,"Single manual five minute charge")
	p.restore(boot)
	s.last_harm=""

func migration()->void:
	var initial:Dictionary=w.snapshot().duplicate(true)
	verify(Manifest.valid(initial),"Validate a fresh world")
	var old:=initial.duplicate(true)
	old.erase("survival")
	for key in ["project","health","tank","emergency"]:old.pilot.erase(key)
	old.pilot.reserve=1200.
	old.caches.clear()
	verify(Manifest.valid(old),"Unconverted saves still accepted")
	var p:=Pilot.new(w.net.items)
	p.restore(old.pilot)
	verify(p.reserve==450. and p.health==100. and p.project=="hearth","Preserve legacy air fraction")
	var s=w.survival
	s.restore(old)
	var identity:String=s.run_id
	verify(Run.valid_id(identity) and s.grace==3600. and s.can_return(),"Migrated save has a real hour")
	w.fast=5
	s.active_time(21.)
	w.fast=0
	verify(s.grace==3579.,"Acceleration excluded from migration grace")
	s.restore(old)
	verify(s.grace==3579. and s.run_id==identity,"Loading the same old slot does not reset protection")
	var refuge:int=w.works._install({"kind":"hearth","pos":w.actor.position+Vector3.RIGHT*30.,"yaw":0,"color":0})
	for phase in 4:
		w.hab.set_stage(refuge,phase)
		verify(s.return_home(w.actor.position)==0,"Never recover into a sealed shell at stage %d"%phase)
		verify(s._home_hint(s.home_step(refuge))=="Seal Hearth","Pressure first at stage %d"%phase)
	w.hab.set_stage(refuge,4)
	verify(s.return_home(w.actor.position)==refuge,"Completed emergency berth is available")
	var life:Dictionary=w.net.machines[refuge].life
	var grace:float=s.grace
	s.grace=0.
	life.note="Connect a working water supply"
	verify("Pipe in water" in s.status_hint(),"A pressure seal alone does not restore respawn")
	life.note="Melting ice · 25 s"
	verify("Ice melt 25 s" in s.status_hint(),"Distinguish normal extraction from a missing pipe")
	life.note="Water arriving · 13 s"
	verify("Water in 13 s" in s.status_hint(),"Show the time of the first parcel")
	life.note="Testing live generation"
	life.seconds=59.5
	verify("Grid 59/60 s" in s.status_hint(),"Never round the live test up to a pass")
	verify(s.status_hint(true).ends_with("Test 1 of 2"),"One grid clock when the programme tile is shown")
	life.seconds=60.
	life.note="Connect a reserve bank to grid 099"
	verify("Connect a bank" in s.status_hint(),"Missing storage gives a concrete next step")
	life.note="Charge reserve banks on grid 099"
	verify("Charge the bank" in s.status_hint(),"Discharged storage needs power instead of more banks")
	life.note="Connect and charge a reserve bank"
	verify(s.home_status(refuge).contains(life.note),"A stalled qualification reports the missing supply")
	verify("Bank test paused" in s.status_hint(),"A paused test never advertises active progress")
	life.note="Testing reserve bank"
	verify(s.home_status(refuge).contains("Bank  0 / 60 s"),"Resume bank progress when the supply returns")
	verify("Bank 0/60 s" in s.status_hint(),"Count the bank separately")
	verify(s.status_hint(true).ends_with("Test 2 of 2"),"One bank clock when the programme tile is shown")
	s.grace=grace
	verify(s.status_hint().begins_with("Migration protection"),"Migration clock takes priority")
	# Prove a migrated home between scheduled checkpoints. A crash or a
	# quit without saving must leave previous unproven copies recoverable.
	var earlier:={"survival":s.snapshot()}
	s.active_time(9.)
	life.seconds=120.
	s.supplied({refuge:1.})
	verify(s.protected_home and s.home==refuge and s.grace==0.,"Proof replaces the active branch's countdown")
	verify(s.status_hint().is_empty(),"Retire the warning after proof")
	var proof:={"survival":s.snapshot()}
	s.checkpoint()
	s.restore(old)
	verify(not s.protected_home and s.grace==3570. and s.can_return(),"Unwritten proof preserves the old slot's earned balance")
	s.active_time(17.25)
	s.checkpoint()
	s.restore(proof)
	s.checkpoint()
	verify(s.protected_home and s.can_return() and s.grace==0.,"Loading the proven branch uses its home")
	s.restore(earlier)
	verify(s.grace==3552.75 and not s.protected_home,"The first converted copy shares only time spent before proof")
	w.works._erase(refuge)
	s.active_time(3579.)
	s.restore(old)
	verify(not s.can_return() and s.grace==0.,"A genuinely exhausted migration clock stays exhausted")
	verify(w.visor.cargo_groups().is_empty(),"Distant ration cases stay on the map instead of crowding the landing visor")
	var store:Dictionary=w.caches.values()[0]
	var before:Vector3=store.pos
	store.pos=w.actor.position+Vector3.RIGHT*16.
	var labels:Array=w.visor.cargo_groups()
	verify(labels.size()==1 and labels[0].rations,"A nearby sealed case identifies its rations")
	store.pos=before
	verify(not s.can_return(),"Migration ends cleanly")
	s.restore(initial)
	for field in ["health","reserve","tank","project","emergency"]:
		var bad:=initial.duplicate(true)
		bad.pilot[field]=NAN
		verify(not Manifest.valid(bad),"Reject invalid "+field)
	for id in ["","../slot1", "-0123456789012345678901234567890", "0".repeat(33)]:
		var bad:=initial.duplicate(true)
		bad.survival.run=id
		verify(not Manifest.valid(bad),"Reject invalid expedition identity "+id)
	for id in ["1",-1,2,1.5]:
		var bad:=initial.duplicate(true)
		bad.survival.station=id
		verify(not Manifest.valid(bad),"Reject a malformed or unavailable valve ID")
	initial.survival.erase("station")
	s.restore(initial)
	verify(Manifest.valid(initial) and s.station==0,"An older save starts with an unattached hose")
	verify(s.run_id==initial.survival.run and not s.can_return(),"Return to fresh unproven save")

func station_fixture()->void:
	var s=w.survival
	var p=w.pilot
	var site:Dictionary=w.geo.nearest("frost",w.actor.position,1,"frost").front()
	var plan:Dictionary=w.works.snap("oxy_station",site.pos,0,false,0)
	p.cargo=w.works.cards.oxy_station.cost.duplicate()
	w.actor.warp(site.pos+Vector3.BACK*4.)
	var id:int=w.next_id
	var issue:String=w.works.place([plan])
	if not verify(issue.is_empty(),"Real shallow-ice installation   "+issue):return
	w.works.step(10.)
	var m:Dictionary=w.net.machines[id]
	verify(m.ore=="frost" and w.works.check(plan)!="","Station occupies one patch")
	p.reserve=0.
	w.actor.warp(w.net_view.valve_at(id)+Vector3.BACK)
	s.connect_suit(id)
	if not verify(s.station==id,"Attach to the actual valve"):return
	var attached:Dictionary={"survival":s.snapshot()}
	s.restore(attached)
	s.refresh_hose()
	verify(s.station==id,"Restore a connected hose at an accessible valve")
	s.prepare({},true)
	w.net.step(7.)
	s.supplied({})
	s.vitals(7.,false)
	verify(p.reserve==315. and s.station==id,"Seven seconds at the hand crank")
	s.connect_suit(id)
	verify(s.station==0 and p.reserve==315.,"Detach retains partial fill")
	s.connect_suit(id)
	w.actor.warp(site.pos+Vector3.BACK*9.)
	s.restore(attached)
	s.refresh_hose()
	verify(s.station==0,"Hose does not reach remote pilot")
	w.actor.warp(w.net_view.valve_at(id)+Vector3.BACK)
	m.enabled=false
	s.restore(attached)
	s.prepare({},true)
	verify(not s.station and not s.source,"A disabled valve cannot provide a refill after load")
	s.connect_suit(id)
	verify(not s.station,"Isolated valve cannot stop suffocation")
	m.enabled=true
	s.connect_suit(id)
	s.prepare({},true)
	w.net.step(13.)
	s.supplied({})
	verify(p.reserve==900. and not s.station,"Full tank automatically releases the coupling")
	p.reserve=600.
	p.emergency=true
	s.connect_suit(id)
	s.prepare({},true)
	s.use_reserve(300)
	verify(not p.emergency and p.reserve==900. and not s.station,"A fitted cartridge releases a full hose before dispatch")
	s.restore(attached)
	s.refresh_hose()
	verify(not s.station,"Restore a full tank at a valve without leaving the hose latched")
	w.career.era=4
	p.cargo={"oxygen_pack":1,"tank_mk2":1,"tank_mk3":1}
	s.equip("oxygen_pack")
	verify(not p.emergency and p.cargo.oxygen_pack==1,"A hand crank does not power the workshop")
	m.powered=true
	s.equip("oxygen_pack")
	s.equip("tank_mk2")
	verify(p.emergency and p.tank==1 and p.capacity()==1350. and p.reserve==900.,"Powered service works at a full tank and adds no gas")
	s.equip("tank_mk3")
	verify(p.tank==2 and p.capacity()==1800. and p.reserve==900. and p.cargo.is_empty(),"No air or kit duplication on final upgrade")
	w.career.era=0
	m.heat=81.
	p.health=100.
	w.actor.warp(m.pos+Vector3.UP)
	for i in 7:s.vitals(.5,false)
	verify(p.health<100. and s.last_harm=="Heat exposure","Two-second warning then contact hazard")
	var health:float=p.health
	s.vitals(5.,true)
	verify(p.health==health,"Safe inside a sealed cabin")
	m.heat=22.
	p.health=100.

func retirement()->void:
	var state:Dictionary=w.snapshot().duplicate(true)
	var run_id:String=state.survival.run
	var a=shell.archive
	if not verify(Manifest.valid(state),"Pre-incident state validates"):return
	for slot in ["quick","slot1","auto1","auto2","auto3","quick"]:
		if not verify(a.save(slot,state,"Test district","First Breath"),"Create "+slot+"  "+a.error):return
	var same_seed:=state.duplicate(true)
	same_seed.survival.run=Run.fresh()
	verify(a.save("slot2",same_seed,"Test district","First Breath"),"Another campaign on the same seed")
	var proven:=state.duplicate(true)
	proven.survival.protected=true
	proven.career.era=1
	proven.career.counts.cabin_entered=1
	verify(a.save("slot4",proven,"Test district","Foundations"),"Keep progress from the later proven branch")
	verify(a.save("slot5",proven,"Test district","Foundations") and a.save("slot5",state,"Test district","First Breath"),"Older branch over a proven backup")
	verify(a.save("slot6",same_seed,"Another expedition","First Breath") and a.save("slot6",state,"Test district","First Breath"),"Excluded backup belongs to another campaign")
	w.pilot.health=0.
	w.recover("Hard landing")
	verify(shell.menu.page=="incident" and shell.menu.incident.fatal and not w.live and paused,"Fatal modal pauses the run")
	verify(shell.menu.incident.stored and Run.retired(run_id),"Durable retirement marker")
	verify(shell.menu.world_seed==state.seed and shell.menu.district==state.district,"Restart offers the actual landing")
	for slot in ["quick","slot1","auto1","auto2","auto3"]:
		verify(a.read(slot).is_empty() and a.error.contains("ended"),"Retired slot "+slot)
	verify(not a.save("slot3",state,"Test district","Retry"),"Cannot revive using a new slot")
	verify(not a.read("slot2").is_empty(),"Other expedition with identical terrain persists")
	verify(a.read("slot4").get("state",{}).get("career",{}).get("era")==1 and not a.used_backup,"Death in the earlier branch cannot invalidate proven progress")
	verify(a.read("slot5").get("state",{}).get("survival",{}).get("protected",false) and a.used_backup,"Recover a proven earlier generation of the same run")
	verify(a.read("slot6").is_empty() and a.error.contains("ended"),"Never surface a different campaign as a recovered run")
	verify(a.save("slot5",proven,"Test district","Foundations") and not a.read("slot5").is_empty() and not a.used_backup,"The proven run remains writable")
	verify(not a.save("slot3",state,"Test district","Retry"),"Saving the proven copy does not re-open retired slots")
	var path:String=a.path_for("quick")
	verify(DirAccess.rename_absolute(path,path+".occupied")==OK,"Isolate previous generation")
	verify(a.read("quick").is_empty() and a.error.contains("ended"),"Retired backup cannot revive the campaign")
	shell.menu.back()
	verify(shell.menu.page=="incident" and shell.menu.selected==1 and paused,"Back cannot resume a fatal incident")

func exercise()->void:
	RenderingServer.render_loop_enabled=images
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	rates()
	migration()
	station_fixture()
	retirement()
	await capture("incident-ended")
	finish()
