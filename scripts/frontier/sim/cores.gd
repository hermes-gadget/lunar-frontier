extends RefCounted
const Assays:=preload("res://scripts/frontier/industry/concentrates.gd")
const Grade:=preload("res://scripts/frontier/geo/provinces.gd")
const ENERGY:=.045
const REACH:=5.25

static func site(w,key:String)->Dictionary:
	if w.freight.riding or w.work.mast:return {}
	var nearest:={}
	var reach:=REACH
	for mark in w.geo.deposits:
		if mark.kind!="seam" or mark.item!=key:continue
		var d:float=w.actor.position.distance_to(mark.pos)
		if d>reach or w.geo.covers_ray(w.camera.position,mark.pos+Vector3.UP*.48,.32):continue
		nearest=mark
		reach=d
	return nearest

static func assay_ready(w,key:String)->bool:
	if w.get("expeditions") and w.expeditions.lab():return true
	var benches:Array=w.ops.collection.benches(w)
	if benches:return true
	# The first industrial ice is due before a laboratory can be built.
	return key=="ice" and not w.hab.stations_at(w.actor.position,"workbench").is_empty()

static func bench(key:String)->String:
	return "Work bench" if key=="ice" else "Analysis bench"

static func issue(w,key:String)->String:
	if key not in Assays.ASSAYS or w.era()<w.net.Catalog.PULSE_ERA[key]:return "Survey not unlocked"
	if w.net.learned.has("assay_"+key):return "Method already calibrated"
	if w.pilot.cargo.has("core_"+key):return "Core already in the pack"
	if w.pilot.room("core_"+key)<1:return "Free 3.5 kg in the pack"
	if w.pilot.charge<ENERGY:return "Charge the cutter to 5%"
	return ""

static func take(w,key:String,where:String)->String:
	var reason:=issue(w,key)
	if reason:return reason
	var match_site:=site(w,key)
	if not match_site or match_site.id!=where:return "Stand beside the exposed seam"
	if w.pilot.retain("core_"+key,1)!=1:return "Free 3.5 kg in the pack"
	w.pilot.charge=maxf(0.,w.pilot.charge-ENERGY)
	w.career.counts["sampled_"+key]=1
	w.ops.history.append("Core   ·   "+match_site.name)
	w.audio.one("latch")
	return "Core packed   ·   Research → Finds at a "+bench(key)

static func teach(w,key:String)->String:
	if key not in Assays.ASSAYS:return "Select a core"
	var record:Array=Assays.ASSAYS[key]
	var recipe:="assay_"+key
	if w.net.learned.has(recipe):return "Method already calibrated"
	if w.era()<record[2]:return "Opens in "+w.career.ERAS[record[2]]
	if not assay_ready(w,key):return "Return to a working "+bench(key)
	var hold:String=w.ops.collection.research_hold(w)
	if hold:return hold
	if w.pilot.take("core_"+key,1)!=1:return "Carry the core in your pack"
	if w.get("expeditions") and w.expeditions.lab():w.expeditions.car.energy-=.25
	w.net.learned[recipe]=true
	w.career.counts["assayed_"+key]=1
	w.ops.history.append("Assay   ·   "+record[0])
	w.audio.one("latch")
	return "Calibrated   ·   "+record[0]+"   /   "+w.net.cards[record[1]].name

static func describe(w,key:String)->String:
	var r:Dictionary=w.net.recipes["assay_"+key]
	return "%s   ·   %.1f kW   ·   %.0f s\n%s   →   %s"%[w.net.cards[r.maker].name,r.kw,r.seconds,w.goods(r.inputs),w.goods(r.outputs)]

static func add_row(b,key:String,m:Dictionary,science:=false)->void:
	var w=b.w
	if key not in Assays.ASSAYS or w.era()<w.net.Catalog.PULSE_ERA[key]:return
	var assay:Array=Assays.ASSAYS[key]
	var card:String=w.net.cards[assay[1]].name
	var name:String=w.item("core_"+key)
	var title:String=assay[0]
	var verb:="Scan seams"
	var note:="Alternative to remote extraction"
	var desc:String="At an exposed "+w.item(key).to_lower()+" seam, take a 3.5 kg core. Carry it to a "+bench(key)+" and open Research → Finds. Local refining needs more power and raw feed."
	var badge:="FIELD"
	if w.net.learned.has("assay_"+key):
		verb="Plan machine"
		note=card+"   ·   "+str(assay[3])+" s per batch"
		desc="The calibration is permanent. Clear the output before the next batch."
		if key=="ice":desc+=" Feed crushed polar basalt, then route the tailings to a store."
		else:desc+=" Route tailings to storage, a glass foundry or a reclaimer set to press tiles."
		badge="READY"
	elif w.pilot.cargo.get("core_"+key,0)>0:
		title=name
		note="In your pack   ·   3.5 kg"
		desc="Calibrate the local process once at a working "+bench(key)+". The test consumes the core. No boring plant is required."
		verb="Calibrate" if assay_ready(w,key) else "Plan bench"
		if w.era()<assay[2]:verb="See unlock"
		badge="1 CORE"
	elif m:
		title="Take "+name.to_lower()
		note=Grade.phrase(m.get("grade",100))+"   ·   %.1f m"%w.actor.position.distance_to(m.pos)
		verb="Cut core"
		var reason:=issue(w,key)
		if reason:note=reason
		desc="Spend 4.5% suit charge to cut a sample for local processing. The seam remains available."
	elif science:
		if not w.career.counts.has("sampled_"+key):return
		title="Replace "+name.to_lower()
	b.row("cores/"+key,title,note,desc+"\n\n"+describe(w,key),verb,"",badge,b.TEXT,{"lode":m.get("id","")})

static func action(b,key:String)->void:
	var row:Dictionary=b.current()
	if key not in Assays.ASSAYS or row.get("id")!="cores/"+key:return
	var w=b.w
	match row.verb:
		"Cut core":b.tip(take(w,key,row.details.lode))
		"Calibrate":b.tip(teach(w,key))
		"Plan machine":b.child("plan",{"design":Assays.ASSAYS[key][1]})
		"Plan bench":b.child("plan",{"design":"workbench" if key=="ice" else "lab"})
		"Scan seams":
			b.close()
			w.pilot.preferred=key
			w.wheel.seam=true
			w.scan()
		"See unlock":b.tip("Available in "+w.career.ERAS[Assays.ASSAYS[key][2]])
