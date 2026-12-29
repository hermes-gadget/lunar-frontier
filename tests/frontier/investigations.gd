extends "res://tests/frontier/first_light.gd"
## Isolated investigation fixtures. Operate the real pack, case, research
## desk and snapshot validator. No campaign automation or desktop profile.
const Manifest:=preload("res://scripts/frontier/sim/manifest.gd")
const Collection:=preload("res://scripts/frontier/sim/specimens.gd")
const Specimen:=preload("res://scripts/frontier/geo/specimen.gd")
const Finds:=preload("res://scripts/frontier/geo/expedition_find.gd")
const ROOM:=Vector3(0,0,9)
var w:Node
var lab:Collection
var pin:={"name":"My camp","pos":Vector3(70.,1.,-42.)}
var route:={"design":"hearth","n":1}

func exercise()->void:
	await cold()
	if not await fresh():finish();return
	w=shell.world
	lab=w.ops.collection
	w.pilot.pin=pin.duplicate()
	w.pilot.checklist=route.duplicate()
	_surveys()
	if not failures:_relief()
	if not failures:_signal()
	if not failures:_collect("sable_probe")
	if not failures:_case()
	if not failures:_collect("morrow_probe")
	if not failures:_study()
	if not failures:_archive()
	finish()

func _kept(scope:String)->void:
	verify(w.pilot.pin==pin and w.pilot.checklist==route,scope+" preserves player's order and pin")

func _relief()->void:
	var cases:Array=w.map.Readouts.status(w,5)
	if not verify(cases.size()==5 and cases[0].pin.id<0,"Five marked supply cases, no prebuilt factories"):return
	var id:int=cases[0].pin.id
	var box:Dictionary=w.caches[id]
	var before:Vector3=w.actor.position
	var stock:int=w.pilot.cargo.ration
	w.actor.position=box.pos+Vector3.UP*.29
	verify(w._cache_nodes[id].has_node("Relief") and w._cache_nodes[id].collision_layer==w.actor.STEP_CARGO,"Relief equipment remains a low step")
	w.pilot.pin=cases[0].pin
	w.inspect(id)
	var book=w.book
	if not verify(book.page=="transfer" and book.subject()==id and book.current().id=="stack/ration","Inspect a live supply marker"):return
	book.invoke(book.current().id,false)
	if w.caches.has(id):
		verify(w.caches[id].stock.ration==1 and w.pilot.pin.id==id,"A partial handoff retains the map pin")
		# Refresh the displayed quantity before asking for another handoff.
		# The transfer desk deliberately rejects the stale two-unit quote.
		book.rebuild()
		book.invoke("stack/ration",false)
	if book.visible:book.close()
	verify(not w.caches.has(id) and w.pilot.cargo.ration==stock+2,"Only the finite ration stock enters the pack")
	verify(w.pilot.pin.is_empty() and w.map.Readouts.status(w,5).size()==4,"Empty case clears the right map marker")
	var state:Dictionary=w.snapshot()
	verify(not state.caches.has(id) and Manifest.valid(state),"A consumed case remains absent in the snapshot")
	w.actor.position=before
	w.pilot.pin=pin.duplicate()

func _surveys()->void:
	var legacy:Dictionary=w.snapshot().duplicate(true)
	legacy.ops.collection.erase("echoes")
	legacy.ops.collection.erase("evidence")
	verify(Manifest.valid(legacy),"Original archive lacks optional fields")
	var before:=Collection.new()
	before.restore(legacy.ops.collection)
	verify(before.echoes.is_empty() and before.evidence.is_empty(),"Legacy archive starts with a clean receiver")
	verify(lab.credit_limit(w)==15,"Preserve all 45 ordinary methods and 15 repeat credits")
	var group:Array=w.geo.deposits.filter(func(d):return d.kind=="expedition")
	verify(group.size()==2,"Exactly two new probes")
	var props:=Specimen.new()
	for key in Finds.SITES:
		var rule:Dictionary=Finds.SITES[key]
		var d:Dictionary=w.geo.survey.catalog[rule.id]
		verify(d.item==key and d.amount==1 and d.depth>5.,rule.title+" seated below the rim")
		verify(w.geo.solid(d.pos-Vector3.UP*.08) and not w.geo.solid(d.pos+Vector3.UP*1.8),rule.title+" clear walkable floor")
		verify(w.geo.nearest(key,d.pos,1,"rare").is_empty(),"Not an ordinary regional survey target")
		var model:=props.probe(key)
		verify(model.get_child_count()>=5 and model.name==rule.title,"Distinct field instrument")
		model.free()
		var r:Dictionary=w.net.recipes[rule.recipe]
		verify(r.expedition and r.alternate and not w.net.processes_for(r.maker,"",8,false).has(rule.recipe),"Method gated by evidence")

func _signal()->void:
	w.actor.position=w.geo.survey.catalog.sable_000.entrance
	lab.receiver.tick(w,1.,lab.echoes)
	lab.receiver.tick(w,2.65,lab.echoes)
	verify(lab.echoes.is_empty(),"No instantaneous reply")
	lab.receiver.tick(w,.17,lab.echoes)
	verify(lab.echoes=={"sable_probe":true},"Sable responds first on an early visit")
	var pages:Array=w.pilot.journal.pages(w,"Sable Survey")
	if not verify(pages[0].size()==1 and pages[2].size()==1,"Echo in Leads and Radio"):return
	var row:Dictionary=pages[0][0]
	verify(row.pin.pos.distance_to(w.geo.survey.catalog.sable_000.pos)>35. and row.text.contains("Silver Lung"),"Portal clue, not precise coordinates")
	_kept("Echo")
	var copy:=Collection.new()
	copy.restore(lab.snapshot())
	verify(copy.echoes==lab.echoes and copy.receiver._pending=="","Received only once after load")
	verify(Manifest.valid(w.snapshot()),"Echo alone can be saved")
	w.actor.position=w.geo.spawn
	w.pulse=15.
	w.career.era=2
	var remote:=Collection.new()
	remote.receiver.tick(w,1.,remote.echoes)
	remote.receiver.tick(w,1.,remote.echoes)
	_pending_reply(remote)
	remote.receiver.tick(w,3.,remote.echoes)
	verify(remote.echoes=={"morrow_probe":true},"From the landing bench a pulse hears Morrow first")
	remote.receiver.tick(w,1.,remote.echoes)
	remote.receiver.tick(w,3.,remote.echoes)
	verify(remote.echoes.size()==1,"One remote reply per survey")
	w.readings={}
	remote.receiver.tick(w,1.,remote.echoes)
	remote.receiver.tick(w,3.,remote.echoes)
	verify(remote.echoes.size()==2,"A second pulse can receive the other expedition")
	w.pulse=0.
	w.career.era=0
	_kept("Distant survey")

func _pending_reply(remote:Collection)->void:
	var state:Dictionary=w.snapshot().duplicate(true)
	state.ops.collection=remote.snapshot().duplicate(true)
	var data:Dictionary=state.ops.collection
	if not verify(Manifest.valid(state) and data.has("pending_echo"),"Save an unanswered remote survey"):return
	var loaded:=Collection.new()
	loaded.restore(bytes_to_var(var_to_bytes(data)))
	verify(loaded.snapshot()==data and loaded.echoes.is_empty() and loaded.evidence.is_empty(),"Restore the exact delay without issuing a lead or evidence")
	verify(w.elapsed==state.seconds and w.pilot.snapshot()==state.pilot and w.net.snapshot()==state.industry,"No time, oxygen, charge or unlocks spent on load")
	w.pulse=0.
	loaded.receiver.tick(w,1.79,loaded.echoes)
	verify(loaded.echoes.is_empty(),"The remaining 1.8 seconds must still elapse")
	loaded.receiver.tick(w,.02,loaded.echoes)
	verify(loaded.echoes=={"morrow_probe":true} and not loaded.snapshot().has("pending_echo"),"One delayed reply without a new pulse")
	w.pulse=15.
	for left in [0.,-1.,2.81,INF,NAN,1]:
		data.pending_echo.left=left
		verify(not Manifest.valid(state),"Reject invalid echo delay")
	data.pending_echo={"item":"unknown","left":1.}
	verify(not Manifest.valid(state),"Reject unknown pending signal")
	data.pending_echo={"item":"morrow_probe","left":1.}
	data.echoes["morrow_probe"]=true
	verify(not Manifest.valid(state),"Never replay a filed signal")

func _collect(key:String)->void:
	var rule:Dictionary=Finds.SITES[key]
	var d:Dictionary=w.geo.survey.catalog[rule.id]
	w.actor.position=d.pos+Vector3.RIGHT*8.
	var counterfeit:=d.duplicate()
	counterfeit.pos=w.actor.position
	verify(w.ops.collect(counterfeit).contains("location") and d.amount==1,"No recovery through a displaced contact")
	verify(w.ops.collect(d)=="Move closer","Remote recovery refused")
	w.actor.position=d.pos+Vector3.UP*.13
	w.pilot.reserved_kg=w.pilot.load_limit-w.pilot.load_kg()
	verify(w.ops.collect(d).begins_with("Pack full") and d.amount==1,"Full pack leaves probe on site")
	w.pilot.reserved_kg=0.
	if not lab.echoes.has(key):
		lab.receiver.tick(w,1.,lab.echoes)
		verify(lab.snapshot().get("pending_echo",{}).get("item")==key,"A local echo can be pending at pickup")
	var mass:float=w.pilot.load_kg()
	var response:String=w.ops.collect(d)
	if not verify(response.contains("Analyse") and w.ops.fragments.get(rule.id)==key,"Recover "+rule.title+" "+response):return
	verify(is_equal_approx(w.pilot.load_kg(),mass+1.),"Probe adds one kilogram")
	verify(w.ops.collect(d)=="Sample depleted" and d.amount==0,"Single physical instrument")
	verify(w.ops.drop(key,1).contains("Finds"),"No untracked drop")
	verify(lab.analyse_probe(w,rule.id).contains("lab"),"No field analysis")
	verify(lab.echoes.has(key) and Manifest.valid(w.snapshot()),"Out-of-order find completes signal archive")
	verify(not lab.snapshot().has("pending_echo"),"A probe picked up before the reply prevents a replay")
	_kept("Recovery")

func _case()->void:
	var item:="sable_probe"
	var serial:="sable_000"
	var incident:int=w.next_id
	w.make_cache({item:1},w.actor.position,true)
	if not verify(w.caches.has(incident),"Marked recovery case created"):return
	w.caches[incident].specimens={serial:item}
	w.pilot.take(item,1)
	w.ops.fragments.erase(serial)
	var saved:Dictionary=w.snapshot()
	verify(Manifest.valid(saved),"Save after incident")
	var recovered:Array=w.pilot.journal.pages(w,"Sable Survey")[0]
	verify(recovered.size()==1 and recovered[0].lost and not recovered[0].done and recovered[0].pin.id==incident and recovered[0].pin.pos==w.caches[incident].pos,"Journal tracks the pack instead of the empty gallery")
	_kept("Lost instrument lead")
	var corrupt:=saved.duplicate(true)
	corrupt.caches[incident].specimens[serial]="morrow_probe"
	verify(not Manifest.valid(corrupt),"Reject swapped serial")
	corrupt=saved.duplicate(true)
	corrupt.caches[incident].stock[item]=2
	verify(not Manifest.valid(corrupt),"Reject invented probe")
	corrupt=saved.duplicate(true)
	corrupt.caches[incident].rescue=false
	verify(not Manifest.valid(corrupt),"Reject unmarked cache")
	w.caches[incident].stock[item]=2
	verify(w.ops.transfer(incident,1,item,2).contains("count") and w.pilot.cargo.get(item,0)==0,"Atomic rejection of mismatched count")
	w.caches[incident].stock[item]=1
	w.actor.position=w.caches[incident].pos
	w.inspect(incident)
	var book=w.book
	if not verify(book.page=="transfer" and book.current().get("id")=="stack/"+item and book.current().verb.begins_with("Move"),"Case UI offers real probe transfer"):return
	book.invoke(book.current().id,false)
	if book.visible:book.close()
	verify(not w.caches.has(incident) and w.ops.fragments.get(serial)==item and w.pilot.cargo.get(item)==1,"Recover original serial, remove empty case")
	recovered=w.pilot.journal.pages(w,"Sable Survey")[0]
	verify(recovered.size()==1 and recovered[0].done and not recovered[0].lost and recovered[0].text.contains("lab"),"Return to lab instructions after recovery")
	verify(Manifest.valid(w.snapshot()),"Save restored probe")

func _fixture(id:int,kind:String,pos:Vector3)->void:
	var site:={"id":id,"kind":kind,"pos":pos,"yaw":0,"color":0}
	w.hab.place(site)
	w.works.sites[id]=site

func _study()->void:
	w.hab.height_at=func(_v):return 0.
	_fixture(5,"hearth",Vector3.ZERO)
	_fixture(6,"room",ROOM)
	_fixture(7,"lab",ROOM+Vector3(2,0,2))
	w.hab.tick(15.,{5:true})
	w.hab.supply(5,"cartridge",2)
	w.hab.tick(60.,{5:true})
	w.actor.position=ROOM
	if not verify(lab.benches(w)==[7],"Powered lab"):return
	var b=w.book
	b.open("research")
	b.change_tab(1-b.tab)
	b.query=""
	b.rebuild()
	verify(b.rows.size()==45,"45 baseline study choices")
	b.close()
	var spare:="instrument_008"
	verify(w.geo.take(spare)==1 and w.pilot.retain("instrument",1)==1,"Ordinary instrument fixture")
	w.ops.fragments[spare]="instrument"
	for item in Finds.SITES:
		var rule:Dictionary=Finds.SITES[item]
		verify(lab.study(w,rule.recipe).contains("probe") and w.ops.fragments.has(spare),"Ordinary instrument cannot purchase field evidence")
	w.hab._circuit(6).active=false
	verify(lab.analyse_probe(w,"sable_000").contains("lab") and w.ops.fragments.has("sable_000"),"Blackout blocks analysis")
	w.hab._circuit(6).active=true
	w.districts.homes[5]={"refuge":true}
	w.districts._last_hold[5]=true
	verify(lab.analyse_probe(w,"sable_000").contains("Refuge") and w.ops.fragments.has("sable_000"),"Refuge blocks analysis")
	verify(lab.study(w,"method_compacted_beam").contains("Refuge") and w.ops.fragments.has(spare),"Refuge blocks general research")
	verify(lab.store(w,"sable_000").begins_with("Stored"),"Storage still available in refuge")
	w.districts._last_hold.clear()
	w.districts.homes.erase(5)
	w.next_id=8
	verify(Manifest.valid(w.snapshot()),"Bench-persisted probe")
	for item in ["sable_probe","morrow_probe"]:
		var rule:Dictionary=Finds.SITES[item]
		b.open("research")
		b.change_tab(2-b.tab)
		b.query=rule.title
		b.rebuild()
		if not verify(b.current().get("id")=="probe/"+rule.id and b.current().verb=="Analyse probe","Finds action for "+item):return
		b.invoke(b.current().id,false)
		b.close()
		verify(lab.evidence.get(rule.id)==rule.recipe and w.net.learned.get(rule.recipe)==true,"Archive correct method")
		verify(not w.ops.fragments.has(rule.id) and not w.pilot.cargo.has(item),"Consumed original probe exactly once")
		verify(lab.analyse_probe(w,rule.id).contains("already") and lab.confirm_study(w,rule.recipe).contains("twice"),"No repeat credits")
		var r:Dictionary=w.net.recipes[rule.recipe]
		verify(not w.net.processes_for(r.maker,"",r.era-1,false).has(rule.recipe) and w.net.processes_for(r.maker,"",r.era,false).has(rule.recipe),"Research does not skip production eras")
		verify(Manifest.valid(w.snapshot()),"Save studied "+rule.title)
	verify(w.ops.fragments.has(spare) and lab.credit_limit(w)==15,"Ordinary research pool untouched")
	_kept("Analysis")

func _archive()->void:
	var record:Dictionary=w.snapshot().duplicate(true)
	var bad:=record.duplicate(true)
	bad.ops.collection.evidence["sable_000"]="fluxed_nickel"
	verify(not Manifest.valid(bad),"Evidence must match the original expedition")
	bad=record.duplicate(true)
	bad.ops.collection.evidence.erase("morrow_000")
	verify(not Manifest.valid(bad),"Unlock without proof")
	bad=record.duplicate(true)
	bad.industry.learned.erase("recovered_silica")
	verify(not Manifest.valid(bad),"Proof without unlock")
	bad=record.duplicate(true)
	bad.ops.fragments.sable_000="sable_probe"
	bad.pilot.cargo.sable_probe=1
	verify(not Manifest.valid(bad),"Reject analysed instrument reappearing in cargo")
	bad=record.duplicate(true)
	bad.ops.collection.echoes["ghost"]=true
	verify(not Manifest.valid(bad),"Reject invented lead")
	bad=record.duplicate(true)
	bad.ops.erase("collection")
	verify(not Manifest.valid(bad),"Missing collection cannot bypass evidence validation")
	bad=record.duplicate(true)
	bad.freight.cargo.morrow_probe=1
	verify(not Manifest.valid(bad),"Reject untracked copy in a parked rover")
	bad=record.duplicate(true)
	bad.industry.machines[9]={"stock":{"sable_probe":1}}
	verify(not Manifest.valid(bad),"Reject untracked copy in a machine")
	var loaded:=Collection.new()
	loaded.restore(record.ops.collection)
	verify(loaded.evidence==lab.evidence and loaded.echoes==lab.echoes,"Both investigations restored")
	var archived:Array=w.pilot.journal.pages(w,"Sable Survey")
	verify(archived[0][0].analysed and archived[0][0].done,"Archive accessible after completing both studies")
	var b=w.book
	b.open("research")
	b.change_tab(3-b.tab)
	b.query="Sable Survey"
	b.rebuild()
	verify(b.current().get("id")=="evidence/sable_000" and b.current().description.contains("Both signals"),"Paired evidence concludes in Records")
	b.close()
