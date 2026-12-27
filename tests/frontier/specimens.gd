extends "res://tests/frontier/first_light.gd"
## Controlled inventory fixtures. The analysis_bench and reclamation replays
## obtain the actual finds in a campaign and operate a press by hand.
const Manifest=preload("res://scripts/frontier/sim/manifest.gd")
const Specimens=preload("res://scripts/frontier/sim/specimens.gd")
const LEADS:=["crystal","instrument","inclusion","instrument","crystal",
	"inclusion","instrument","crystal","inclusion","instrument"]
const ALT:="method_compacted_beam"
var w:Node
var lab:RefCounted
var room:=Vector3(0,0,9)

func fixture(id:int,kind:String,pos:Vector3)->void:
	var entry:={"id":id,"kind":kind,"pos":pos,"yaw":0,"color":0}
	w.hab.place(entry)
	w.works.sites[id]=entry

func acquire(serial:String)->void:
	var k:String=w.geo.survey.catalog[serial].item
	verify(w.geo.take(serial)==1 and w.geo.take(serial)==0,"One find per location "+serial)
	verify(w.pilot.retain(k,1)==1,"Sample mass in the pack")
	w.ops.fragments[serial]=k

func damaged(s:Dictionary,change:Callable,why:String)->void:
	var bad:=s.duplicate(true)
	change.call(bad)
	verify(not Manifest.valid(bad),"Reject "+why)

func check_storage()->void:
	# Install two physically distinct rooms. The second has a bench too.
	w.hab.height_at=func(_v):return 0.
	fixture(5,"hearth",Vector3.ZERO)
	fixture(6,"room",room)
	fixture(7,"lab",room+Vector3(2,0,2))
	fixture(8,"observatory",room+Vector3(-2,0,2))
	fixture(9,"room",room+Vector3.BACK*8.)
	fixture(10,"lab",room+Vector3(2,0,10))
	w.hab.tick(15.,{5:true})
	w.hab.supply(5,"cartridge",2)
	w.hab.tick(60.,{5:true})
	w.actor.position=room
	verify(lab.benches(w)==[7],"Local lab activated")
	acquire("instrument_008")
	acquire("inclusion_033")
	var held:float=w.pilot.load_kg()
	verify(w.ops.drop("instrument",1).contains("Finds") and w.pilot.load_kg()==held,"No untracked crate")
	verify(lab.store(w,"instrument_008").begins_with("Stored") and w.pilot.load_kg()==held-1.,"Deposit and release one kilogram")
	if not verify(lab.drawers.has(7),"Drawer belongs to its physical bench"):return
	verify(w.ops.dismount(7).contains("drawer") and w.ops.dismount(10)=="","One bench locked")
	var saved:Dictionary=w.snapshot()
	verify(Manifest.valid(saved),"Stored and carried finds")
	damaged(saved,func(s):s.ops.collection.drawers[7]["inclusion_033"]="inclusion","duplication into storage")
	damaged(saved,func(s):s.ops.collection.drawers[7].clear(),"an inaccessible empty drawer")
	damaged(saved,func(s):s.construction.sites[7].kind="room","storage moved off a fixture")
	damaged(saved,func(s):s.construction.sites[7]=false,"invalid site type")
	damaged(saved,func(s):s.pilot.cargo.inclusion=2,"cargo without provenance")
	damaged(saved,func(s):s.geography.taken.erase("inclusion_033"),"find still extractable")
	damaged(saved,func(s):s.ops.collection.credits=1,"bad collection type")
	damaged(saved,func(s):s.ops.collection.surveys["crystal_100"]=true,"unpaid survey")
	w.actor.position=room+Vector3.BACK*8.
	verify(lab.benches(w)==[10] and lab.withdraw(w,7,"instrument_008").contains("Visit"),"Cannot withdraw from the other lab")
	verify(w.ops.analyse(ALT).contains("Bring") and not w.net.learned.has(ALT),"No remote consumption")
	w.actor.position=room
	w.hab._circuit(6).active=false
	verify(lab.benches(w).is_empty() and lab.locate_instrument(w).is_empty(),"Blackout isolates the bench")
	w.hab._circuit(6).active=true
	w.pilot.reserved_kg=w.pilot.load_limit-w.pilot.mass(w.pilot.cargo)
	verify(lab.withdraw(w,7,"instrument_008").contains("room") and lab.drawers.has(7),"No loss on a full pack")
	w.pilot.reserved_kg=0.
	verify(lab.withdraw(w,7,"instrument_008").begins_with("Collected") and lab.drawers.is_empty() and w.pilot.load_kg()==held,"Withdraw from the correct room")
	verify(lab.withdraw(w,7,"instrument_008").contains("no longer"),"No second withdrawal")
	verify(w.ops.analyse("press").contains("alternate") and w.pilot.load_kg()==held,"Do not spend on a standard recipe")
	verify(w.ops.analyse(ALT).begins_with("Learned") and w.pilot.load_kg()==held-1.,"Spend an instrument from the pack")
	verify(lab.studies.get("instrument_008")==ALT,"Study records serial")
	verify(w.ops.analyse(ALT).contains("known"),"Reopening a learned method never auto-spends")

func check_surveys()->void:
	verify(lab.credit_limit(w)==15,"45 methods, 15 instruments left for repeats")
	for i in range(10,26):
		var serial:="instrument_%03d"%i
		acquire(serial)
		var result:String=lab.confirm_study(w,ALT)
		if i==25:
			verify(result.contains("Reserve") and serial in w.ops.fragments,"Last 44 instruments protected")
		else:verify(result.contains("credit") and not serial in w.ops.fragments,"Intentional repeat")
	w.actor.position=room+Vector3.BACK*8.
	verify(lab.chart(w,"crystal").contains("terminal") and lab.remaining()==15,"Terminal required")
	w.actor.position=room
	for k in ["ore","unlisted"]:
		verify(lab.chart(w,k)!="" and lab.remaining()==15,"No survey charge on invalid selection")
	for k in ["crystal","inclusion","instrument","log"]:
		verify(lab.chart(w,k)=="" and w.pilot.pin.get("item")==k and w.pilot.pin.get("amount")==1,"Pin an actual remaining "+k)
	verify(lab.remaining()==11,"Spend exactly one credit per success")
	check_records()

func check_records()->void:
	if not verify(lab.RECORDS.size()==80 and lab.RECORDS.size()==lab.CATEGORIES.log,"One story per serial"):return
	var titles:={}
	var texts:={}
	var leads:={}
	# Recover out of order. The first entry the player opens can be the last
	# sheet the crew left, including when transcribed from the actual desk.
	var b=w.book
	for i in range(79,-1,-1):
		var serial:="log_%03d"%i
		acquire(serial)
		if i==79:
			b.open("research")
			b.change_tab(2-b.tab)
			b.query=serial
			b.rebuild()
			if not verify(b.current().get("verb")=="Transcribe","Find the final log in Finds"):return
			b.invoke(b.current().id,false)
			b.close()
		else:verify(lab.transcribe(w,serial).begins_with("Filed"),"Transcribe "+serial)
		if not verify(serial in lab.notes and not w.ops.fragments.has(serial),"Filed "+serial):return
		verify(lab.transcribe(w,serial).contains("unavailable"),"Only once per record")
		var note:Dictionary=lab.notes[serial]
		var title:String=note.title.substr(6).strip_edges().to_lower()
		var body:String=note.text.strip_edges().to_lower()
		verify(note.title.begins_with("%02d    "%(i+1)) and title and title.length()<=20 and title not in titles,"Distinct short title "+serial)
		verify(body and body.length()<=128 and body not in texts,"Distinct compact text "+serial)
		var target:Dictionary=w.geo.survey.catalog.get(note.target,{})
		verify(target.get("item")==LEADS[i%10] and target.amount==1 and note.target not in leads,"Distinct live lead of the original kind "+serial)
		titles[title]=true
		texts[body]=true
		leads[note.target]=true
	check_archive()
	var saved:Dictionary=w.snapshot()
	verify(Manifest.valid(saved),"Spent instruments and recovered logs survive validation")
	damaged(saved,func(s):s.ops.collection.studies["instrument_008"]="press","standard method study")
	damaged(saved,func(s):s.ops.collection.credits["instrument_025"]=ALT,"excess repeat credits")
	damaged(saved,func(s):s.ops.collection.notes["log_001"].target="crystal_150","out-of-range signal")
	damaged(saved,func(s):s.ops.collection.notes["log_001"].target="log_-01","negative serial")
	damaged(saved,func(s):s.ops.collection.notes.erase("log_004"),"lost field record")
	damaged(saved,func(s):s.industry.learned.clear(),"unknown method proof")
	damaged(saved,func(s):s.ops.collection.notes["log_006"]=false,"malformed field record")

func check_archive()->void:
	var old:Dictionary=w.snapshot().duplicate(true)
	var data:Dictionary=old.ops.collection
	for i in range(10,80):
		var first:Dictionary=data.notes["log_%03d"%(i%10)]
		var repeat:Dictionary=data.notes["log_%03d"%i]
		repeat.title="%02d    %s"%[i+1,first.title.substr(6)]
		repeat.text=first.text
	verify(Manifest.valid(old),"Legacy archive still loads")
	var restored:=Specimens.new()
	restored.restore(data)
	verify(restored.notes==lab.notes,"Refresh repeated text and retain all coordinates")
	verify(data.notes.log_079.title=="80    A way home","Do not modify the incoming save")
	restored.restore(restored.snapshot())
	verify(restored.notes==lab.notes,"Current archive is stable")
	data.notes.log_079.text="Extra writing on the back"
	restored.restore(data)
	verify(restored.notes.log_079==data.notes.log_079,"Leave nonstandard text intact")

	var b=w.book
	var last:Dictionary=lab.notes.log_079
	b.open("research")
	b.change_tab(3-b.tab)
	b.query=last.title.substr(6)
	b.rebuild()
	if not verify(b.rows.size()==1 and b.current().id=="note/log_079" and last.text in b.current().description,"Search a filed title in Records"):return
	b.invoke(b.current().id,false)
	verify(not b.visible and w.pilot.pin.get("id")==last.target,"Mark the actual scientific instrument")
	for i in lab.CATEGORIES.instrument:
		var serial:="instrument_%03d"%i
		if serial!=last.target and w.geo.survey.catalog[serial].amount:acquire(serial)
	var origin:Vector3=w.geo.survey.catalog.log_079.anchor
	verify(lab._lead(w,origin,"instrument")==last.target,"Reuse a lead only when no other instrument is left")
	acquire(last.target)
	var resolved:Dictionary=w.geo.survey.catalog[lab._lead(w,origin,"instrument")]
	verify(resolved.item=="instrument" and resolved.amount==0,"Exhausted instrument leads still match the story")
	b.open("research")
	b.change_tab(3-b.tab)
	b.query=last.title.substr(6)
	b.rebuild()
	verify(b.current().get("readout")=="RECOVERED" and b.current().verb=="","Recovered leads no longer offer to mark")
	b.close()

func check_installation()->void:
	var p:=room+Vector3(5,0,0)
	verify(w.net.add(15,"press",p,0.),"Test press")
	var m:Dictionary=w.net.machines[15]
	m.recipe="press"
	verify(w.ops.calibrate(15,"inclusion").begins_with("Calibrated") and m.recovery==1,"Install by serial")
	var saved:Dictionary=w.snapshot()
	verify(Manifest.valid(saved),"Machine holds inclusion")
	damaged(saved,func(s):s.ops.collection.drawers[7]={"inclusion_033":"inclusion"},"one sample on press and in drawer")
	damaged(saved,func(s):s.ops.part_ids.erase(15),"machine with a free upgrade")
	damaged(saved,func(s):s.industry.machines[15].recovery=2,"incorrect calibration count")
	damaged(saved,func(s):s.industry.machines[15].recovered_share=.5,"free residue from an idle machine")
	damaged(saved,func(s):s.industry.machines[15]=42,"invalid machine")
	damaged(saved,func(s):s.ops.part_ids[15].inclusion=["inclusion_040"],"invalid identity")
	verify(w.ops.calibrate(15,"inclusion",true).begins_with("Recovered") and w.ops.fragments.has("inclusion_033"),"The exact sample returns")
	verify(Manifest.valid(w.snapshot()),"Cleared socket")

func exercise()->void:
	await cold()
	if not await fresh():finish();return
	w=shell.world
	lab=w.ops.collection
	check_storage()
	if not failures:check_surveys()
	if not failures:check_installation()
	finish()
