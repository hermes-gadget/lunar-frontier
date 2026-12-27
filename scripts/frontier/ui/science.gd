extends RefCounted
## Operating data, sample provenance and physical storage share one desk.
## The page holds IDs only. Actions resolve the actual room and inventory.
const Editions:=preload("res://scripts/frontier/hab/editions.gd")
const USES:={
	"crystal":"Fit on a working machine under Service → Resonant calibration. Each step increases throughput, power and heat.",
	"inclusion":"Fit under Service → Refractory recovery. The machine can reclaim a fraction of its process waste. It needs extra cooling.",
	"instrument":"Analyse a method in the lab. The instrument is consumed. Stored instruments can be used from the same room.",
	"log":"Transcribe the survey record. You can refer back to the coordinates in Records."
}
var _regular:={}

func _variants(w:Node)->void:
	if not _regular.is_empty():return
	for r in w.net.recipes.values():
		if r.alternate or r.maker=="field":continue
		var product:String=r.outputs.keys()[0]
		if not _regular.has(product) or _regular[product].era>r.era:_regular[product]=r

func _batch(w:Node,r:Dictionary)->String:
	return "%s\n→  %s\n%.1f s    /    %.2f kW    /    %.2f per min"%[w.goods(r.inputs) if not r.inputs.is_empty() else "Seam",w.goods(r.outputs),r.seconds,r.kw,r.outputs.values()[0]*60./r.seconds]

func methods(b)->void:
	var w:Node=b.w
	var lab=w.ops.collection
	var source:Dictionary=lab.locate_instrument(w)
	var present:bool=not lab.benches(w).is_empty()
	var room_for_repeat:bool=lab.credits.size()<lab.credit_limit(w)
	_variants(w)
	for r in w.net.recipes.values():
		if not r.alternate:continue
		var product:String=r.outputs.keys()[0]
		var known:bool=w.net.learned.has(r.id) or w.sandbox
		var note:String=w.net.cards[r.maker].name+"    /    "+w.item(product)
		var info:String="Alternate   ·   "+w.career.ERAS[r.era]+"\n"+_batch(w,r)
		if product in _regular:
			var base:Dictionary=_regular[product]
			info+="\n\nStandard   ·   "+w.net.cards[base.maker].name+"\n"+_batch(w,base)
		var comparison:=info
		var repeat:bool=known and not w.sandbox and room_for_repeat and not source.is_empty()
		var can_plan:bool=known and r.era<=w.era()
		var confirming:bool=b.context.get("analyse")==r.id and b.context.get("sample")==source.get("serial")
		var action:="Plan output" if can_plan else ""
		var alternate:=""
		if known:
			info+="\n\nMethod known" if can_plan else "\n\nAvailable in "+w.career.ERAS[r.era]
			if repeat:
				info+=". Repeat with one instrument for a survey credit."
				alternate="Confirm repeat" if confirming else "Repeat study"
				if not can_plan:
					action=alternate
					alternate=""
		else:
			if not present:info+="\n\nBring a scientific instrument to a powered analysis bench."
			elif source.is_empty():info+="\n\nNo instrument in your pack or in this room."
			else:info+="\n\nConsumes "+source.serial.replace("_"," ")+" from "+("your pack" if not source.id else "bench %03d"%source.id)+"."
			action="Confirm study" if confirming else "Analyse" if not source.is_empty() else "Finds"
		b.row("method/"+r.id,r.name,note,info,action,alternate,"KNOWN" if known else "1 FIND",b.OKAY if known else b.TEXT,
			{"standard":_regular.get(product,{}).get("id",""),"guidance":info.trim_prefix(comparison).strip_edges()})

func select_method(b,key:String,aux:bool)->void:
	var w:Node=b.w
	var r:Dictionary=w.net.recipes[key]
	var known:bool=w.net.learned.has(key) or w.sandbox
	if known and not aux and r.era<=w.era():
		var product:String=r.outputs.keys()[0]
		b.child("plan",{"item":product,"preferred":{product:key}})
		return
	var source:Dictionary=w.ops.collection.locate_instrument(w)
	if source.is_empty():
		b.change_tab(1)
		return
	if b.context.get("analyse")!=key or b.context.get("sample")!=source.serial:
		b.context.analyse=key
		b.context.sample=source.serial
		b.tip("Confirm to consume one instrument")
		return
	b.context.erase("analyse")
	b.context.erase("sample")
	b.tip(w.ops.collection.confirm_study(w,key) if known else w.ops.analyse(key))

func _origin(w:Node,serial:String)->String:
	var d:Dictionary=w.geo.survey.catalog.get(serial,{})
	if d.is_empty():return ""
	return "%s    /    %s\nE %+.0f   S %+.0f   height %+.0f m"%[serial.replace("_"," "),d.name,d.anchor.x,d.anchor.z,d.anchor.y]

func finds(b)->void:
	var w:Node=b.w
	var lab=w.ops.collection
	var local:Array=lab.benches(w)
	var offer:bool=false
	for serial in w.ops.fragments:
		var key:String=w.ops.fragments[serial]
		var info:=_origin(w,serial)+"\n\n"+str(USES[key])
		if key=="log":info+="\n\n"+Editions.survey_hint(lab.notes.size())+" Transcribing frees 1 kg in your pack."
		elif not local.is_empty():info+="\n\nStore at bench %03d. Only this room can issue it again."%local.front()
		else:info+="\n\nVisit a powered lab to store this find."
		b.row("carry/"+serial,w.item(key),serial.replace("_"," "),info,"Transcribe" if key=="log" else "Store" if not local.is_empty() else "Find lab","","PACK",b.OKAY)
		offer=true
	for id in lab.drawers:
		for serial in lab.drawers[id]:
			var key:String=lab.drawers[id][serial]
			var info:=_origin(w,serial)+"\n\n"+str(USES[key])+"\n\nStored at bench %03d. Return to this room to collect it."%id
			b.row("drawer/%d/%s"%[id,serial],w.item(key),"Analysis bench %03d    /    "%id+serial.replace("_"," "),info,"Collect" if id in local else "Mark on visor","","STORED")
			offer=true
	for id in w.ops._part_ids:
		for key in w.ops._part_ids[id]:
			for serial in w.ops._part_ids[id][key]:
				var details:=_origin(w,serial)+"\n\n"+str(USES[key])+"\n\nReturn to this machine and select Recover under Service."
				b.row("fitted/%d/%s"%[id,serial],w.item(key),w.works.site_name(id)+"   /   %03d"%id,details,"Mark on visor","","FITTED")
				offer=true
	if not offer:b.row("search","Look for instruments","Resonant crystals and field records","Fitting Geology at the workbench adds a 350 m sweep for scientific finds to each mineral scan. Check cave entrances and the slopes beyond camp. Store your finds at a powered analysis bench.","Technology")

func _pin(b,id:int)->void:
	var w:Node=b.w
	if id not in w.works.sites:
		b.tip("Build a lab or a Research wing first")
		return
	w.pilot.pin={"site":id,"pos":w.works.sites[id].pos,"name":w.works.site_name(id)}
	b.close()

func select_find(b,id:String)->void:
	var w:Node=b.w
	var lab=w.ops.collection
	var parts:=id.split("/")
	match parts[0]:
		"search":b.change_tab(-2)
		"carry":
			var key:String=parts[1]
			if w.ops.fragments.get(key)=="log":
				var before:int=lab.notes.size()
				var result:String=lab.transcribe(w,key)
				var index:=Editions.MILESTONES.find(lab.notes.size())
				if lab.notes.size()>before and index>=0:
					result+="    ·    New wall print    "+Editions.TITLES[Editions.SERIES+index]
				b.tip(result)
			elif lab.benches(w).is_empty():_pin(b,w.career.rooms.get("lab",0))
			else:b.tip(lab.store(w,key))
		"drawer","fitted":
			var site:=int(parts[1])
			if parts[0]=="drawer" and site in lab.benches(w):b.tip(lab.withdraw(w,site,parts[2]))
			else:_pin(b,site)

func records(b)->void:
	var w:Node=b.w
	var lab=w.ops.collection
	if lab.notes.is_empty() and lab.studies.is_empty() and lab.credits.is_empty():
		b.row("blank","Research log","No entries yet","Transcribe field records in Finds. Studying an instrument at a powered analysis bench also records its serial number here.","")
	for serial in lab.notes:
		var result:Dictionary=lab.notes[serial]
		var target:Dictionary=w.geo.survey.catalog[result.target]
		var detail:=_origin(w,serial)+"\n\n"+str(result.text)+"\n\n"+str(target.name)+"    /    E %+.0f   S %+.0f"%[target.pos.x,target.pos.z]
		b.row("note/"+serial,result.title,"Field record   /   "+target.name,detail,"Mark signal" if target.amount else "","","LOCATED" if target.amount else "RECOVERED")
	for pair in [[lab.studies,"Method learned"],[lab.credits,"Repeat study"]]:
		for serial in pair[0]:
			var r:Dictionary=w.net.recipes[pair[0][serial]]
			b.row("proof/"+serial,r.name,pair[1],_origin(w,serial)+"\n\n"+_batch(w,r),"")

func surveys(b)->void:
	var w:Node=b.w
	var lab=w.ops.collection
	var remaining:int=lab.remaining()
	var ready:bool=w.career.room_here(w,"observatory")
	var description:="Repeat a known study at the analysis bench for one survey credit. Only the %d spare instruments qualify. The rest are reserved for unknown methods.\n\nFit a Survey terminal in a powered room. Redeem a credit to locate the nearest uncharted find of your choice, anywhere in the region."%lab.credit_limit(w)
	b.row("terminal","Survey terminal","%d credits available   /   %d spent"%[remaining,lab.surveys.size()],description,"Plan terminal","","ONLINE" if ready else "OFFLINE")
	for key in lab.CATEGORIES:
		b.row("survey/"+key,w.item(key),"Nearest uncharted signal",USES[key]+"\n\nA successful regional survey costs one credit. The coordinates stay here until collected.","Locate" if ready and remaining else "","","1 CREDIT")
	for serial in lab.surveys:
		var d:Dictionary=w.geo.survey.catalog[serial]
		if d.amount:b.row("chart/"+serial,d.name,"E %+.0f    S %+.0f"%[d.pos.x,d.pos.z],_origin(w,serial),"Mark on visor","","CHARTED")

func select_record(b,id:String)->void:
	var w:Node=b.w
	var lab=w.ops.collection
	var key:=id.get_slice("/",1)
	match id.get_slice("/",0):
		"terminal":b.child("plan",{"design":"observatory","n":1})
		"survey":
			var reason:String=lab.chart(w,key)
			if reason.is_empty():b.close()
			else:b.tip(reason)
		"note","chart":
			var serial:String=lab.notes[key].target if id.begins_with("note/") else key
			var d:Dictionary=w.geo.survey.catalog[serial]
			if d.amount:
				w.pilot.pin=d.duplicate()
				w.pilot.visited[serial]=true
				b.close()
