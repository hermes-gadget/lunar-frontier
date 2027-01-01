extends RefCounted
## The same entry point serves the atlas, the haul estimate and a survey
## in the field. Opening it never moves stock or awards a discovery.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const Cores:=preload("res://scripts/frontier/sim/cores.gd")
const Kit:=preload("res://scripts/frontier/sim/mining_kit.gd")

static func method(w:Node,key:String,compact:=false)->String:
	if key=="frost":return "Oxygen station"
	if w.net.hand_mineable(key):return "Hand mining"
	var kind:String=w.net.extractor_for(key)
	if not kind:return ""
	var name:String=w.works.cards[kind].name
	if compact:name="Borer" if kind=="bore" else "Miner"
	var level:int=w.net.extraction_era(key)
	if w.era()<level:name+="   /   Era %02d"%(level+1)
	return name

static func unlock(b,era:int)->void:
	b.child("orders")
	b.change_tab(2)
	for i in b.rows.size():
		if b.rows[i].id==str(era):
			b.choose(i)
			b._reveal()
			return

static func populate(b)->void:
	var w:Node=b.w
	var key:String=b.context.item
	if key=="frost":
		b.heading("Shallow ice","Field equipment   /   Permanent supply",[],false)
		b.row("intake","Oxygen station","Hand crank    /    0.35 kW on the grid",
			"Place over a shallow ice patch. Connect your suit at the orange socket and turn the crank to refill. For continuous service, add power and run a water hose to Hearth.",
			"Build","View bill","",b.TEXT,{"frost":true})
		b.row("pulse","Scan free patches","Shallow ice","Use the nearest free patch for a new station. Full-scale mining requires a separate industrial water ice seam.","Scan ice")
		return
	var nearby:=Cores.site(w,key)
	var unit:Dictionary=w.net.extraction(key,100,nearby.get("grade",100))
	if not unit:return
	b.heading(w.item(key),"Mining kit   /   "+(Cores.Grade.phrase(nearby.get("grade",100)) if nearby else "Permanent seam"),[],false)
	var supply:Dictionary=w.works.available(w.actor.position)
	for kit in Kit.options(w.net,key):
		var price:=Kit.estimate(w,key,kit,supply,nearby.get("grade",100))
		var needed:int=w.net.total(price.gap)
		var flag:="LISTED" if price.listed else "%d SHORT"%needed if needed else "READY"
		var action:="Open list" if price.listed else "Add to list"
		if not price.ready:
			flag="ERA %02d"%(unit.era+1)
			action="See unlock"
		var source:String={"mine":"Solar and storage","portable":"Cell and bank","gallery":"Two banks at 75% drive","grid":"Power lead"}[kit]
		b.row("kit/"+kit,Kit.NAMES[kit],"%s    /    %.1f kg"%[source,price.kg],"",action,"Price kit",flag,
			b.OKAY if price.ready and not needed else b.WARN,{"quote":price})
	Cores.add_row(b,key,nearby)
	var accessible:bool=unit.era<=w.era()
	b.row("install",unit.name,"%.2f kW    /    %.2f per min"%[unit.kw,unit.rate],"",
		"Equip" if accessible else "See unlock","Plan machine","" if accessible else "ERA %02d"%(unit.era+1),
		b.TEXT if accessible else b.WARN,{"unit":unit})
	if w.era()>=unit.scan:
		b.row("pulse","Survey open seams","Refresh unoccupied deposits","Scan for the nearest unoccupied seams. Open the atlas after a pulse to select a bearing. A pulse will replace your previous survey results.","Scan seams")
	b.row("stock","Stored material",w.item(key),"Look for loose material in machine drawers, depots, parked vehicles and cases before driving to a new seam.","Find stock")

static func invoke(b,id:String,aux:bool)->void:
	var w:Node=b.w
	var key:String=b.context.item
	if id.begins_with("cores/"):
		Cores.action(b,key)
		return
	if id=="intake":
		if aux:b.child("plan",{"design":"oxy_station"})
		elif w.freight.riding:b.tip("Dismount before building")
		else:
			b.close()
			if not w.sandbox and w.career.era==0:w.survival.select_project("oxy_station")
			w.work.select("place","oxy_station")
	elif id.begins_with("kit/"):
		var offer:Dictionary=b.current().details.quote
		if aux:
			b.child("plan",{"seam_kit":key,"kit":offer.kit})
		elif not offer.ready:unlock(b,offer.unit.era)
		else:
			var reason:=Kit.add(w,key,offer.kit)
			if reason:b.tip(reason)
			else:b.child("packing")
	elif id=="install":
		var unit:Dictionary=w.net.extraction(key)
		if aux:b.child("plan",{"design":unit.machine})
		elif unit.era>w.era():unlock(b,unit.era)
		elif w.freight.riding:b.tip("Dismount before building")
		else:
			b.close()
			w.work.select("place",unit.machine)
	elif id=="pulse":
		b.close()
		w.pilot.preferred=key
		w.wheel.seam=key!="frost"
		w.scan()
	elif id=="stock":b.child("sources",{"item":key,"exclude":0})

static func _section(b,r:Rect2,unit:Dictionary,kit:="")->void:
	# Read the drawing from its power inlet to the output stock.
	var w:Node=b.w
	var source:String="solar" if kit=="mine" else "battery" if kit in ["portable","gallery"] else "power"
	var diameter:=minf(r.size.y-48.,r.size.x*.245)
	var x:=r.position.x
	var y:=r.position.y+diameter*.5
	var step:=r.size.x/3.
	var points:=[Vector2(x+step*.5,y),Vector2(x+step*1.5,y),Vector2(x+step*2.5,y)]
	for i in 2:
		var start:Vector2=points[i]+Vector2.RIGHT*diameter*.44
		var end:Vector2=points[i+1]-Vector2.RIGHT*diameter*.44
		var ink:=D.ORANGE if i==0 else D.GREEN
		b.draw_line(start,end,ink,3.,true)
		b.draw_circle(start,5.,ink,true,-1,true)
		b.draw_polyline(PackedVector2Array([end+Vector2(-9,-8),end,end+Vector2(-9,8)]),ink,3.,true)
	var labels:=["%.2f kW"%unit.kw,unit.name,"%.2f / min"%unit.rate]
	if source=="battery":labels[0]="2 banks" if kit=="gallery" else "Reserve bank"
	elif source=="solar":labels[0]="Array + bank"
	for i in 3:
		var p:Vector2=points[i]
		var box:=Rect2(p-Vector2.ONE*diameter*.5,Vector2.ONE*diameter)
		if i==2:D.Parts.draw(b,unit.key,box.grow(-diameter*.12))
		elif i==1:D.Prints.draw(b,unit.machine,box)
		elif source=="power":D.Marks.draw(b,"power",box.grow(-diameter*.24),D.INK)
		else:D.Prints.draw(b,source,box)
		D.fit(b,Vector2(p.x,r.end.y-22.),labels[i],24,step-13.,D.INK,b.strong,.5)

static func _rule(b,unit:Dictionary)->String:
	var w:Node=b.w
	if unit.hand and unit.era>w.era():return "Mine by hand. Powered extraction opens in "+str(w.career.ERAS[unit.era])+"."
	if unit.hand:return "Gather by hand or install a powered "+unit.name.to_lower()+"."
	if unit.era>w.era():return "Requires a %s. Extraction opens in %s."%[unit.name.to_lower(),w.career.ERAS[unit.era]]
	return "Machine only. Install a %s on the seam."%unit.name.to_lower()

static func _target(b,r:Rect2,goal:Dictionary,hand:bool)->void:
	var ink:=D.RED if goal.left else D.GREEN
	var count:="Era %02d   /   Machine output %d   ·   Target %d"%[goal.stage+1,goal.made,goal.target]
	var status:="Extract %d more"%goal.left if goal.left else "Target met"
	var at:=r.position+Vector2.DOWN*22.
	D.fit(b,at,count,24,r.size.x*.68,D.INK,b.strong)
	D.fit(b,Vector2(r.end.x,at.y),status,26,r.size.x*.31,ink,b.strong,1.)
	F.band(b,Rect2(r.position+Vector2.DOWN*46.,Vector2(r.size.x,9.)),float(goal.made)/goal.target,ink,goal.target)
	var note:="Use this output for orders too. Moving stock does not count as extraction."
	if hand:note="Hand mining supplies orders. Only the powered miner counts for this target."
	D.fit(b,r.position+Vector2.DOWN*78.,note,21,r.size.x,D.NOTE)
	D.rule(b,r.position+Vector2.DOWN*102.,r.size.x)

static func _haul(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var data:Dictionary=e.details.haul
	var unit:Dictionary=data.unit
	D.heading(b,r,"Order inputs    /    %.1f kg"%data.mass,w.item(unit.key),data.parcels if data.qty else "None due")
	var area:=r.grow_individual(0,-134.,0,0)
	var h:=clampf(area.size.y*.34-(46. if data.extraction else 0.),144.,256.)
	_section(b,Rect2(area.position,Vector2(area.size.x,h)),unit)
	area=area.grow_individual(0,-h-9.,0,0)
	D.rule(b,area.position,area.size.x,D.INK,2.)
	var tint:=D.RED if not unit.hand and w.era()<unit.era else D.GREEN
	D.fit(b,area.position+Vector2.DOWN*34.,_rule(b,unit),25,area.size.x,tint,b.strong)
	area=area.grow_individual(0,-64.,0,0)
	if data.extraction:
		_target(b,area,data.extraction,unit.hand)
		area=area.grow_individual(0,-117.,0,0)
	var names:=["Pack","Nearby supply","Stored"]
	var values:=[data.packed,data.near,data.stored]
	for i in 3:
		var p:=area.position+Vector2.RIGHT*area.size.x*i/3.
		D.fit(b,p+Vector2.DOWN*15.,names[i],21,area.size.x*.31,D.NOTE,b.strong)
		D.fit(b,p+Vector2.DOWN*55.,str(values[i]),35,area.size.x*.31,D.INK,D.TITLE)
	area=area.grow_individual(0,-86.,0,0)
	D.rule(b,area.position,area.size.x,D.RULE)
	area=area.grow_individual(0,-16.,0,0)
	var note:String=data.stages
	if w.era()<unit.scan:note="Survey opens in "+str(w.career.ERAS[unit.scan])+".\n"+note
	D.note(b,area,note,22,D.INK)

static func _equipment(b,r:Rect2,price:Dictionary)->void:
	var w:Node=b.w
	var unit:Dictionary=price.unit
	D.heading(b,r,w.item(unit.key)+"    /    %.1f kg"%price.kg,Kit.NAMES[price.kit],"%.2f kW"%unit.kw)
	var area:=r.grow_individual(0,-134.,0,0)
	var rows:=ceili(price.spec.size()/2.)
	var h:=clampf(area.size.y-rows*56.-213.,132.,231.)
	_section(b,Rect2(area.position,Vector2(area.size.x,h)),unit,price.kit)
	area=area.grow_individual(0,-h-8.,0,0)
	D.rule(b,area.position,area.size.x,D.INK,2.)
	var i:=0
	for line in price.spec:
		var key:String=line.get_slice("/",1)
		var pos:=area.position+Vector2(area.size.x*.505*(i%2),i/2*56.+31.)
		var box:=Rect2(pos-Vector2(0,24),Vector2.ONE*48.)
		var name:String=w.item(key)
		if line.begins_with("design/"):
			D.Prints.draw(b,key,box)
			name=w.works.cards[key].name
		else:D.Parts.draw(b,key,box)
		D.fit(b,pos+Vector2.RIGHT*55.,"%d × %s"%[price.spec[line],name],22,area.size.x*.485-55.,D.INK,b.strong)
		i+=1
	area=area.grow_individual(0,-56.*rows-6.,0,0)
	D.rule(b,area.position,area.size.x,D.RULE)
	var facts:="In pack    %.1f / %.1f kg       Combined list    %.1f kg"%[price.packed,price.kg,price.total_mass]
	D.fit(b,area.position+Vector2.DOWN*30.,facts,23,area.size.x,D.INK,b.strong)
	var note:=""
	match price.kit:
		"portable":note="Connect the bank to the miner. Fit one cell for %.2f kWh. Collect %s through Cargo access."%[price.reserve,w.item(unit.key).to_lower()]
		"gallery":note="Charge both banks. Set Drive speed to 75%% for %.2f kW. Watch heat and empty the borer through Cargo access."%unit.kw
		"mine":note="Use the cell to start in shade. Run a belt to the depot. Long spans need extra plate and wire."
		"grid":note="Provide %.2f kW plus line losses at the seam. A longer lead can need extra wire."%unit.kw
	if not price.ready:note=_rule(b,unit)+" "+note
	elif price.gap:note+="\nShort here    /    "+w.goods(price.gap)
	area=area.grow_individual(0,-55.,0,0)
	D.note(b,area,note,22,D.NOTE)

static func draw(b,r:Rect2,e:Dictionary)->bool:
	if b.page=="haul" and e.details.has("orbital"):
		preload("res://scripts/frontier/ui/orbital_bill.gd").draw(b,r,e)
		return true
	if b.page=="haul" and e.details.has("haul"):
		_haul(b,r,e)
		return true
	if b.page!="seam":return false
	if e.details.has("frost"):
		D.heading(b,r,"Shallow ice    /    Life support","Oxygen station","0–0.85 kW")
		var area:=r.grow_individual(0,-149.,0,0)
		var h:=minf(300.,area.size.y*.5)
		D.Prints.draw(b,"oxy_station",Rect2(area.position,Vector2(area.size.x,h)))
		D.note(b,area.grow_individual(0,-h-20.,0,0),"Place on shallow ice. Connect at the orange socket. The hand crank works without power.\n\nPump water to Hearth at 0.35 kW. A powered suit refill raises demand to 0.85 kW.")
		return true
	if e.details.has("quote"):
		_equipment(b,r,e.details.quote)
		return true
	if e.details.has("unit"):
		var unit:Dictionary=e.details.unit
		D.heading(b,r,b.w.item(unit.key)+"    /    Extraction",unit.name,"%.2f kW"%unit.kw)
		var area:=r.grow_individual(0,-151.,0,0)
		var h:=minf(285.,area.size.y*.5)
		_section(b,Rect2(area.position,Vector2(area.size.x,h)),unit)
		area=area.grow_individual(0,-h-23.,0,0)
		D.rule(b,area.position,area.size.x,D.INK,2.)
		var note:="%s\n\n%d per %.1f s cycle at full speed. Point at the exposed seam. Connect power and collect output through Cargo access or a belt."%[_rule(b,unit),unit.batch,unit.seconds]
		if unit.machine=="bore":note+=" Check cave clearance and leave room for heat rejection."
		D.note(b,area.grow_individual(0,-22.,0,0),note)
		return true
	return false
