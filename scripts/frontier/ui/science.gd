extends RefCounted
## Operating data, sample provenance and physical storage share one desk.
## Quotes identify each source by ID. Actions check current stock and location.
const Editions:=preload("res://scripts/frontier/hab/editions.gd")
const Cores:=preload("res://scripts/frontier/sim/cores.gd")
const Investigations:=preload("res://scripts/frontier/sim/investigations.gd")
const USES:={
	"crystal":"Fit on a working machine under Service → Resonant calibration. Each step increases throughput, power and heat.",
	"inclusion":"Fit under Service → Refractory recovery. The machine can reclaim a fraction of its process waste. It needs extra cooling.",
	"instrument":"Analyse a method in the lab. The instrument is consumed. Stored instruments can be used from the same room.",
	"log":"Transcribe the survey record. You can refer back to the coordinates in Records."
}
var _regular:={}
var _shown:={}
var _bench:=0
var _review_query:=""

# The book refreshes rows independently of the draw pass. Keep the actual
# receipt alongside the visible action until the next frame replaces it.
func present(b,e:Dictionary)->Dictionary:
	_shown=e
	if not e.get("id","").begins_with("tech/") or e.verb!="Install":return {}
	if not e.details.has("bill"):
		var t:Array=b.w.career.TECH[e.id.get_slice("/",1)]
		e.details.bill=b.w.works.bill(b.w.actor.position,t[3])
	return e.details.bill

func select_tech(b,key:String,aux:bool)->void:
	var w:Node=b.w
	if w.career.has(key):return
	var entry:Dictionary=b.current()
	if _shown.get("id")!=entry.get("id") or entry.get("id")!="tech/"+key:
		b.tip("Review the selected upgrade first.")
		return
	if aux or _shown.verb=="Plan parts":
		b.child("plan",{"tech":key,"n":1})
		return
	var t:Array=w.career.TECH[key]
	var terms:Dictionary=w.career.research_terms(w,key,w.works.available(w.actor.position))
	if _shown.verb!="Install" or not terms.ready or _shown.details.get("bill")!=w.works.bill(w.actor.position,t[3]):
		b.tip("Installation changed. Check the station and parts.")
		return
	b.tip(w.career.research(w,key))

# Read a standard drive at full speed, with no process calibration.
# Duration includes the network's whole-tick rounding. Wh is per primary
# unit, assigning the full cycle cost to it even if there is a co-product.
static func performance(w:Node,r:Dictionary)->Dictionary:
	var drive:={"recipe":r.id,"boost":0,"recovery":0,"pace":100}
	var seconds:float=w.net.cycle_seconds(drive)
	var kw:float=w.net.process_kw(drive)
	var n:int=r.outputs.values()[0]
	return {"seconds":seconds,"kw":kw,"rate":60.*n/seconds,"wh":kw*seconds/(3.6*n)}

func _variants(w:Node)->void:
	if not _regular.is_empty():return
	for r in w.net.recipes.values():
		if r.alternate or r.maker=="field":continue
		var product:String=r.outputs.keys()[0]
		if not _regular.has(product) or _regular[product].era>r.era:_regular[product]=r

func _batch(w:Node,r:Dictionary)->String:
	var q:=performance(w,r)
	return "%s\n→  %s\n%.1f s    /    %.2f kW    /    %.2f per min"%[w.goods(r.inputs) if not r.inputs.is_empty() else "Seam",w.goods(r.outputs),q.seconds,q.kw,q.rate]

func methods(b)->void:
	var w:Node=b.w
	var lab=w.ops.collection
	var source:Dictionary=lab.locate_instrument(w)
	var stations:Array=lab.benches(w)
	if b.context.has("analyse") and (source.get("serial")!=b.context.get("sample") or _bench!=source.get("id") or _review_query!=b.query):
		b.context.erase("analyse")
		b.context.erase("sample")
	var room_for_repeat:bool=lab.credits.size()<lab.credit_limit(w)
	_variants(w)
	for r in w.net.recipes.values():
		if not r.alternate or r.get("expedition",false):continue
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
		var origin:String="your pack" if not source.get("id",0) else "bench %03d"%source.id
		var sample:String=source.get("serial","").replace("_"," ").capitalize()
		var action:="Plan output" if can_plan else ""
		var alternate:=""
		if known:
			info+="\n\nMethod known" if can_plan else "\n\nAvailable in "+w.career.ERAS[r.era]
			if repeat:
				info+=". Study "+sample+" from "+origin+" for one survey credit."
				alternate="Confirm repeat" if confirming else "Repeat study"
				if not can_plan:
					action=alternate
					alternate=""
		else:
			if stations.is_empty():info+="\n\nBring a scientific instrument to an Analysis bench in a powered, breathable room."
			elif source.is_empty():info+="\n\nAnalysis bench %03d needs a scientific instrument from your pack or this room."%stations[0]
			elif source.id:info+="\n\nStudy consumes "+sample+" from Analysis bench %03d."%source.id
			else:info+="\n\nAnalysis bench %03d consumes "%stations[0]+sample+" from your pack."
			action="Confirm study" if confirming else "Analyse" if not source.is_empty() else "Finds"
		b.row("method/"+r.id,r.name,note,info,action,alternate,"KNOWN" if known else "1 FIND",b.OKAY if known else b.TEXT,
			{"standard":_regular.get(product,{}).get("id",""),"guidance":info.trim_prefix(comparison).strip_edges(),
			"source":source})

func _visit(b,tab:int,want:String)->void:
	# A search in Methods should not filter the destination. Back restores
	# that query, selected recipe and scroll offset through the book's stack.
	b.child("research")
	b.change_tab(tab-b.tab)
	for i in b.rows.size():
		if b.rows[i].id==want or b.rows[i].name==want or (tab==2 and b.rows[i].id=="search"):
			b.choose(i)
			b._reveal()
			break

func select_method(b,key:String,aux:bool)->void:
	var w:Node=b.w
	if _shown.get("id")!="method/"+key:
		b.tip("Review the selected method first.")
		return
	var verb:String=_shown.aux if aux else _shown.verb
	var r:Dictionary=w.net.recipes[key]
	var known:bool=w.net.learned.has(key) or w.sandbox
	if verb=="Plan output" and known and r.era<=w.era():
		var product:String=r.outputs.keys()[0]
		b.child("plan",{"item":product,"preferred":{product:key}})
		return
	if verb=="Finds":
		_visit(b,2,w.item("instrument"))
		return
	var source:Dictionary=w.ops.collection.locate_instrument(w)
	if source.is_empty() or source!=_shown.details.source or known!=(_shown.readout=="KNOWN"):
		b.context.erase("analyse")
		b.context.erase("sample")
		b.tip("Study changed. Review the instrument first.")
		return
	if verb in ["Analyse","Repeat study"]:
		b.context.analyse=key
		b.context.sample=source.serial
		_bench=source.id
		_review_query=b.query
		b.tip("Confirm to consume one instrument")
		return
	if verb not in ["Confirm study","Confirm repeat"] or b.context.get("analyse")!=key or b.context.get("sample")!=source.serial or source.id!=_bench:return
	b.context.erase("analyse")
	b.context.erase("sample")
	b.tip(w.ops.collection.confirm_study(w,key) if known else w.ops.analyse(key))

func _origin(w:Node,serial:String)->String:
	var d:Dictionary=w.geo.survey.catalog.get(serial,{})
	if d.is_empty():return ""
	return "%s    /    %s\nE %+.0f   S %+.0f   height %+.0f m"%[serial.replace("_"," "),d.name,d.anchor.x,d.anchor.z,d.anchor.y]

func _probe(b,item:String,serial:String,available:bool,bench:=0)->void:
	var w:Node=b.w
	var rule:Dictionary=Investigations.SITES[item]
	var method:Dictionary=w.net.recipes[rule.recipe]
	var hold:String=w.ops.collection.research_hold(w)
	var text:String=rule.call+"\n\n"+method.name+"   /   "+w.net.cards[method.maker].name+"\n"+_batch(w,method)
	var verb:="Find lab"
	if available and not hold:
		verb="Analyse probe"
		text+="\n\nThe bench will retain the probe and archive its method."
	else:
		text+="\n\n"+(hold if hold else "Bring the original probe to a powered, breathable lab.")
		if hold:verb="In refuge"
		elif bench:verb="Mark on visor"
	var where:="Bench %03d"%bench if bench else "Field pack"
	b.row("probe/"+serial,w.item(item),rule.cave+"    /    "+where,text,verb,"","PROBE",b.OKAY,{"bench":bench,"item":item})

func finds(b)->void:
	var w:Node=b.w
	var lab=w.ops.collection
	var local:Array=lab.benches(w)
	var instrument:=false
	for serial in w.ops.fragments:
		var key:String=w.ops.fragments[serial]
		if key in Investigations.SITES:
			_probe(b,key,serial,not local.is_empty())
			continue
		var info:=_origin(w,serial)+"\n\n"+str(USES[key])
		if key=="log":info+="\n\n"+Editions.survey_hint(lab.notes.size())+" Transcribing frees 1 kg in your pack."
		elif not local.is_empty():info+="\n\nStore at bench %03d. Only this room can issue it again."%local.front()
		else:info+="\n\nVisit a powered lab to store this find."
		b.row("carry/"+serial,w.item(key),serial.replace("_"," "),info,"Transcribe" if key=="log" else "Store" if not local.is_empty() else "Find lab","","PACK",b.OKAY)
		if key=="instrument":instrument=true
	for id in lab.drawers:
		for serial in lab.drawers[id]:
			var key:String=lab.drawers[id][serial]
			if key in Investigations.SITES:
				_probe(b,key,serial,id in local,id)
				continue
			var info:=_origin(w,serial)+"\n\n"+str(USES[key])+"\n\nStored at bench %03d. Return to this room to collect it."%id
			b.row("drawer/%d/%s"%[id,serial],w.item(key),"Analysis bench %03d    /    "%id+serial.replace("_"," "),info,"Collect" if id in local else "Mark on visor","","STORED")
			if key=="instrument":instrument=true
	for id in w.ops._part_ids:
		for key in w.ops._part_ids[id]:
			for serial in w.ops._part_ids[id][key]:
				var details:=_origin(w,serial)+"\n\n"+str(USES[key])+"\n\nReturn to this machine and select Recover under Service."
				b.row("fitted/%d/%s"%[id,serial],w.item(key),w.works.site_name(id)+"   /   %03d"%id,details,"Mark on visor","","FITTED")
	for mineral in Cores.Assays.ASSAYS:Cores.add_row(b,mineral,{},true)
	if not instrument:
		var lead:="Install Geology at a Work bench. "
		if w.career.has("geology"):lead="Geology is installed. "
		var hint:String="Use Survey (%s) in the field to mark up to two scientific finds within 350 m. Check cave entrances and the slopes beyond camp."%w.controls.hint("survey")
		b.row("search","Look for instruments","No instruments in storage or pack",lead+hint,"View Geology")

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
	var verb:String=_shown.verb if _shown.get("id")==id else b.current().get("verb","")
	match parts[0]:
		"cores":Cores.action(b,parts[1])
		"search":_visit(b,0,"tech/geology")
		"probe":
			if verb=="Analyse probe":b.tip(lab.analyse_probe(w,parts[1]))
			elif verb=="In refuge":b.tip(lab.research_hold(w))
			elif verb=="Mark on visor":_pin(b,b.current().details.bench)
			else:_pin(b,w.career.rooms.get("lab",0))
		"carry":
			var key:String=parts[1]
			if w.ops.fragments.get(key)=="log":
				var before:int=lab.notes.size()
				var result:String=lab.transcribe(w,key)
				var index:=Editions.MILESTONES.find(lab.notes.size())
				if lab.notes.size()>before and index>=0:
					result+="    ·    New wall print    "+Editions.TITLES[Editions.SERIES+index]
				b.tip(result)
			elif verb=="Find lab":_pin(b,w.career.rooms.get("lab",0))
			else:b.tip(lab.store(w,key))
		"drawer","fitted":
			var site:=int(parts[1])
			if parts[0]=="drawer" and verb=="Collect":b.tip(lab.withdraw(w,site,parts[2]))
			else:_pin(b,site)

func records(b)->void:
	var w:Node=b.w
	var lab=w.ops.collection
	if lab.notes.is_empty() and lab.studies.is_empty() and lab.credits.is_empty() and lab.evidence.is_empty():
		b.row("blank","Research log","No entries yet","Transcribe field records in Finds. Studying an instrument at a powered analysis bench also records its serial number here.","")
	for serial in lab.evidence:
		var item:=Investigations.item_for(serial)
		var rule:Dictionary=Investigations.SITES[item]
		var recipe:Dictionary=w.net.recipes[lab.evidence[serial]]
		var detail:String=rule.evidence+"\n\n"+w.career.ERAS[recipe.era]+"    /    "+w.net.cards[recipe.maker].name+"\n"+_batch(w,recipe)
		if lab.evidence.size()==2:detail+="\n\nBoth signals carried the same delay. The two receivers had been relaying each other's last records."
		b.row("evidence/"+serial,recipe.name,rule.title+"    /    "+rule.cave,detail,"","","ARCHIVED",b.OKAY,{"item":item})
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
