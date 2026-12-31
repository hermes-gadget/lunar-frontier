extends RefCounted
## Inspect the module or an individual fitting. Both point to the same
## equipment and go through the same pressure, crew and clearance checks.
const Cabin:=preload("res://scripts/frontier/hab/cabin.gd")
const Editions:=preload("res://scripts/frontier/hab/editions.gd")
const Galley:=preload("res://scripts/frontier/hab/galley.gd")
const Fittings:=preload("res://scripts/frontier/hab/fittings.gd")
const ROOMS:=["room","control","workshop","crew_wing","concourse","portico"]
const LOOSE:=["room","control","concourse","portico"]

static func populate(b,p:Dictionary,info:Dictionary)->void:
	var h=b.w.hab
	var room:int=h.owners.get(p.id,0)
	var deck:String=h.pieces.get(room,{}).get("kind","")
	var equipment:Dictionary=h.fittings.installed.get(room,{})
	if p.kind in ROOMS:
		_layout(b,room,info)
		if deck!="workshop":_tea(b,room,info)
		if deck in LOOSE:
			_lights(b,room,info)
			_prints(b,room,info)
		if deck=="workshop":
			for kind in ["workbench","lab","greenhouse"]:_fixture(b,room,p.id,kind,info)
		for item in h.fixtures.get(room,[]):
			var kind:String=h.pieces[item].kind
			if kind in Fittings.SERVICES and kind!="mess":_fixture(b,room,item,kind,info)
	elif p.kind in Fittings.SERVICES or p.kind in ["lamp","plant"]:
		if p.kind=="mess":_tea(b,room,info,p.id)
		elif p.kind in Fittings.SERVICES:_fixture(b,room,p.id,p.kind,info)
		if deck in ROOMS:
			if p.kind=="lamp" and deck in LOOSE:_lights(b,room,info)
			if p.kind in ["chair","recreation","greenhouse"] and equipment.has("mess"):_tea(b,room,info)
			_layout(b,room,info)

static func network(b,p:Dictionary)->void:
	var h=b.w.hab
	h._update()
	var room:int=h.owners.get(p.id,0)
	if not room or not h.zones.has(room):return
	var circuit:Dictionary=h._circuit(room)
	if circuit.is_empty() or circuit.sources.is_empty():return
	# Reserve and power are shared, but a full Hearth can feed a room
	# that is still in vacuum. Report the deck we are inspecting.
	var info:Dictionary=h.inspect(p.id)
	var reserve:="%.0f / %.0f units    ·    %.2f kWh backup"%[info.reserve,info.capacity,info.charge]
	var detail:String=info.status
	if room>0 and h.pieces[room].kind in ROOMS:
		detail="%s %03d   ·   %.0f%% air\n%s"%[b.w.works.site_name(room),room,info.pressure*100.,_air_advice(h,room,info)]
	var spaces:int=circuit.rooms.size()
	detail+="\n\nCircuit   /   %d space%s   ·   %d crew   ·   %.2f kW"%[spaces,"" if spaces==1 else "s",h.local_crew(room),info.kw]
	var trays:int=h.fittings.trays(circuit)
	if trays:detail+="\nCultivation saves %d W per person."%roundi(1000.*Fittings.TRAY_KW*trays)
	for id in circuit.sources:
		b.row("design/"+h.pieces[id].kind+"/"+str(id),b.w.works.site_name(id),reserve,detail,"Mark supply","","%03d"%id,b.OKAY if info.commissioned else b.WARN,{"supply":id})

static func _air_advice(h,room:int,info:Dictionary,on_plan:=false)->String:
	if info.commissioned:return "Breathable   ·   %.1f °C"%info.temperature
	if not h._source(room) or info.leak!=null:return info.status
	var mark:=" Mark the supply under Network." if on_plan else ""
	if not info.powered:return "Power offline. Check the supply connection or fit a backup cell."+mark
	if info.pressure>=.92:return info.status
	if not info.cartridges:return "Filling. Keep circulation powered."
	return "Circuit short by %d air units. Top up at Air reserve."%ceili(info.fill_gap-.001)+mark

static func _data(room:int,op:String,item:int,kind:String,stat:String,caption:String)->Dictionary:
	return {"room":room,"room_op":op,"item":item,"kind":kind,"stat":stat,"caption":caption}

static func _layout(b,room:int,info:Dictionary)->void:
	var h=b.w.hab
	var kind:String=h.pieces[room].kind
	var free:=kind in LOOSE
	var title:="Room plan" if free else "Installed equipment"
	if free and info.commissioned:
		var service:String=h.fittings.public_use(room)
		if service:title=service
	var status:="Ready" if info.commissioned else "Standby"
	var count:int=h.fittings.installed[room].size()
	var name:String=b.w.works.site_name(room)
	var note:="%.0f%% air    ·    %.1f °C    ·    %.2f kW"%[info.pressure*100.,info.temperature,info.kw]
	var line:="Choose a room name for the plate above the rear hatch. Inspect each piece of furniture to use it."
	if kind=="crew_wing":line="Three berths, a galley and a place to sit. Invite the crew for tea or a meal from the common table."
	if kind=="workshop":line="Use the bench to make parts, study finds in the lab or choose the next crop. The growing trays help filter cabin air."
	if not info.commissioned:line=_air_advice(h,room,info,true)
	var fitted:int=h.fixtures.get(room,[]).size()
	var caption:="%d fitting%s"%[fitted,"s" if fitted!=1 else ""] if free else "%d functions"%count
	var data:=_data(room,"floor",room,kind,name,caption)
	b.row("floor",title,note,line,"Name room","Crew",status,b.OKAY if info.commissioned else b.WARN,data)

static func _lights(b,room:int,info:Dictionary)->void:
	var i:=clampi(b.w.hab.state[room].get("lighting",0),0,Cabin.LIGHTS.size()-1)
	var light:String=Cabin.LIGHTS[i]
	var line:="Change the overhead lamps in this room. Task lights keep their warm beam."
	if not info.powered:line+=" This setting returns with power."
	b.row("light","Cabin lighting",light,line,"Next light","Previous","",b.TEXT,_data(room,"light",room,"lamp",light,"Overhead lamps"))

static func _prints(b,room:int,info:Dictionary)->void:
	var index:=clampi(b.w.hab.state[room].get("edition",0),0,Editions.TITLES.size()-1)
	var keys:=Editions.available(b.w)
	var next:=Editions.next_print(b.w,index,1)
	var title:String=Editions.TITLES[index]
	var line:="Choose a print for the wall beside the nameplate."
	if keys.size()==Editions.TITLES.size():line+=" The collection is complete."
	elif b.w.career.era==9 and not keys.has(Editions.YARD):
		line+=" Deliver six surface contracts for Freight yard."
	elif index>=Editions.FLEET or (b.w.port.flights>=3 and not keys.has(Editions.FLEET)):
		line+=" Earn flight prints in Lunar spaceport under Service trials."
	else:line+=" "+Editions.survey_hint(b.w.ops.collection.notes.size())
	var installed:="On the wall" if index else "Next print"
	var data:=_data(room,"print",room,"favourites",title if index else Editions.TITLES[next],installed)
	data.edition=index if index else next
	data.ready=info.commissioned
	b.row("favourites","Wall print",title,line,"Next print","Previous","%d / %d"%[keys.size()-1,Editions.TITLES.size()-1],b.TEXT,data)

static func _tea(b,room:int,info:Dictionary,selected:=0)->void:
	var w:Node=b.w
	var h=w.hab
	var tables:Array=h.fittings.installed.get(room,{}).get("mess",[])
	var table:int=selected
	if not table and room and h.zone_at(w.actor.position)==room:
		var local:Array=h.stations_at(w.actor.position,"mess")
		if local:table=local.front()
	if not table and tables:table=tables.front()
	if not table:
		for id in h.fixtures.get(room,[]):
			if h.pieces[id].kind=="mess":
				table=id
				break
	var blocked:String=w.crew.tea_requirements(room)
	if table in h.fittings.blocked:blocked=h.fittings.blocked[table]
	elif table and blocked.is_empty() and table not in h.stations_at(w.actor.position,"mess"):blocked="Clear a path to this table"
	var missing:=not table
	var food:int=w.crew.supper_source(room) if blocked.is_empty() and not h.galley.servings.has(table) else 0
	var dish:String=Galley.DISHES[h.galley.beds[food].crop] if food else ""
	var verb:="Share supper" if food else "Call for tea"
	var aux:="Tea only" if food else "Crew"
	var note:=dish if food else "Invite the watch for a break"
	var line:="Available crew walk here from connected rooms. They return to work after a short visit. No supplies needed."
	var stat:="Tea break"
	var caption:="45 s at the table"
	if food:
		stat=Galley.PLANTS[h.galley.beds[food].crop]
		caption="Ready to pick"
		line="Serve one ripe crop for the whole watch. The tray replants itself. Choose tea instead to save the harvest."
	elif not blocked.is_empty():
		note=blocked
		stat="Galley table" if missing else "Crew"
		caption="Needed" if missing else "Between watches"
		verb="Plan table" if missing else "Crew"
		aux="Crew" if missing else ""
		if blocked.contains("progress"):
			stat="Together"
			caption="Tea break"
			line="The crew will return to their stations after a short visit."
		elif not info.commissioned:line=info.status+". Restore circulation and pressure before calling the watch."
		elif missing:line="Fit a Galley table and keep a clear aisle beside its benches. Invite a specialist for tea or share a ripe crop."
		else:line=blocked+". Crew need an open path from their post to this table."
	var data:=_data(room,"meal",table,"mess",stat,caption)
	data.crop=food
	data.plan=missing
	b.row("crew","Common table",note,line,verb,aux,"",b.OKAY if blocked.is_empty() else b.TEXT,data)
	if table and table in h.stations_at(w.actor.position,"mess"):
		var n:int=w.pilot.cargo.get("produce",0)
		b.row("cook/"+str(table),"Pack a meal","Fresh produce   %d / 2"%n,
			"Cook two harvested crops for a portable meal. Eat indoors for a full heal. A crop served to the watch is shared immediately.",
			"Cook" if n>=2 else "Check stores","","",b.TEXT if n>=2 else b.WARN,
			_data(room,"cook",table,"mess","2 crops","Full health"))

static func _fixture(b,room:int,id:int,kind:String,info:Dictionary)->void:
	var w:Node=b.w
	var h=w.hab
	var local:bool=id in h.stations_at(w.actor.position,kind)
	var title:String=h.catalog[kind].name
	var name:String=w.works.site_name(id) if id!=room else title
	var verb:="Crew"
	var aux:=""
	var stat:=""
	var caption:=""
	var note:=""
	var line:String=h.catalog[kind].description
	var extra:={}
	match kind:
		"workbench":
			verb="Fabricate"
			aux="Research"
			stat="×%.1f"%Fittings.BENCH_RATE
			caption="Fabrication speed"
			note="50% faster in this room"
			line="The tool takes parts from your pack. Step outside and it continues at field speed. Parallel dies multiply both speeds."
		"lab":
			verb="Study finds"
			aux="Methods"
			stat="Assay"
			caption="Sample analysis"
			note="Study samples and instruments"
			line="Open Finds here to analyse recovered specimens. Methods lists additional ways to run the machines."
		"observatory":
			verb="Surveys"
			aux="Research"
			stat="Survey"
			caption="Long range"
			note="Survey records"
		"greenhouse":
			verb="Next crop"
			aux="Previous"
			var bed:Dictionary=h.galley.beds[id]
			stat=Galley.PLANTS[bed.crop]
			caption="Ready to pick" if h.galley.ripe(id) else "%d s to harvest"%ceili(Galley.GROW-bed.growth)
			note=stat+"   /   next "+Galley.PLANTS[bed.next]
			line="A harvest needs 120 powered seconds and 0.25 water from Hearth. Pick it for 35 health or serve the whole watch. The first two racks each save 120 W per person."
			if h.galley.dry.has(id):
				caption="Irrigation paused"
				note="Supply water to Hearth"
			extra.growth=bed.growth/Galley.GROW
		"clinic":
			var wait:=ceili((1.-w.pilot.charge)/.018/Fittings.CLINIC_RATE)
			stat="×%.0f"%Fittings.CLINIC_RATE
			caption="Battery recharge"
			verb="Rest %d s"%wait if wait>0 else "Equipment"
			aux="Equipment" if wait>0 else ""
			note="Battery full" if wait<=0 else "Full in %d s"%wait
			line="Charge your suit battery here. Use the oxygen dock at Hearth for air. One medical supply restores full health."
			extra.seconds=wait
		"bunk":
			var space:int=h.drawers.space(id)
			var limit:int=h.drawers.CAPACITY
			stat="%d / %d"%[limit-space,limit]
			caption="Drawer full" if not space else "Drawer empty" if space==limit else "Parcels stored"
			note=caption+"   ·   "+stat
			line="Personal supplies stay here until you collect them by hand. A connected Galley table and a clear path to Hearth make a home for crew."
			if h.drawers.accessible(h,id,w.actor.position):
				verb="Open drawer"
				aux="Crew"
				if not local:line="The drawer works without power. "+line
		"chair","recreation":
			stat="Two seats" if kind=="recreation" else "One seat"
			caption="Between watches"
			note="A place to rest"
	if not local and verb!="Open drawer":
		note=h.fittings.blocked.get(id,"Stand in this room" if info.commissioned else info.status)
		if info.commissioned and room and h.zone_at(w.actor.position)==room and not h.fittings.blocked.has(id):note="Clear a path to the fitting"
		line=note+". "+line
		# The portable tool, research notes and crew roster are always usable.
		if kind=="greenhouse":verb="Crew"
		if kind=="clinic":verb="Equipment"
		if kind in ["greenhouse","clinic"]:aux=""
		if kind in ["workbench","clinic"]:
			stat="Standby"
			caption="Room benefit"
	var data:=_data(room,kind,id,kind,stat,caption)
	data.merge(extra)
	data.local=local
	b.row("design/"+kind+"/"+str(id),name,note,line,verb,aux,"" if id==room or id==b.subject() else "%03d"%id,b.TEXT if local else b.WARN,data)
	if local and kind=="greenhouse" and h.galley.ripe(id):
		b.row("harvest/"+str(id),"Harvest "+stat,"One fresh crop",
			"Pack the harvest and replant this tray. Eat fresh produce indoors or prepare a meal at a galley table.",
			"Harvest","","",b.OKAY,_data(room,"harvest",id,kind,"35 health","Fresh produce"))
	if local and kind=="clinic" and w.pilot.health<100.:
		var kits:int=w.pilot.cargo.get("medical",0)
		var home:int=h._source(room)
		var help:bool=home and w.get("expeditions") and w.expeditions.clinic_help(home)
		if help or home and w.get("districts") and w.districts.town.enabled(1,home):
			b.row("treat/"+str(id),"Treat injury","Arun   /   Medical duty" if help else "Clinical watch on duty",
				"The treatment team can restore full health. Keep the medical supplies in your pack.",
				"Treat","","",b.OKAY,_data(room,"treat",id,kind,"%d / 100"%ceili(w.pilot.health),"Health"))
			return
		b.row("treat/"+str(id),"Treat injury",w.item("medical")+"   %d / 1"%kits,
			"Use one medical supply to return to full health. Food also heals you in any breathable room.",
			"Treat" if kits else "Check stores","","",b.TEXT if kits else b.WARN,_data(room,"treat",id,kind,"%d / 100"%ceili(w.pilot.health),"Health"))

static func _crew(b)->void:
	b.child("orders")
	b.change_tab(4-b.tab)

static func invoke(b,data:Dictionary,aux:bool)->void:
	var w:Node=b.w
	if data.has("supply"):
		var id:int=data.supply
		if not w.hab.pieces.has(id):return
		w.pilot.pin=w.works.site_pin(id)
		b.close()
		return
	var room:int=data.room
	var h=w.hab
	var item:int=data.item
	var step:=-1 if aux else 1
	match data.room_op:
		"harvest","cook","treat":
			if b.current().verb=="Check stores":b.child("inventory")
			else:b.finish(w.survival.kitchen(data.room_op,item))
		"floor":
			if aux:_crew(b)
			elif w.works.sites.has(room):b.lettering.begin(b,"Room name",w.works.site_name(room),24,w.works.rename.bind(room))
		"light","print":
			if not h.state.has(room):return
			var unit:Dictionary=h.state[room]
			if data.room_op=="light":unit.lighting=posmod(unit.get("lighting",0)+step,Cabin.LIGHTS.size())
			else:unit.edition=Editions.next_print(w,unit.get("edition",0),step)
			w.hab_view.sync()
		"meal":
			if aux and not data.crop or b.current().verb=="Crew":_crew(b)
			elif data.plan:b.child("plan",{"design":"mess","n":1})
			else:b.finish(w.crew.invite(room,item,0 if aux else data.crop))
		"workbench":
			if aux:b.child("research")
			else:b.child("craft")
		"bunk":
			if aux or b.current().verb=="Crew":_crew(b)
			elif not h.drawers.accessible(h,item,w.actor.position):b.tip("Return to the berth")
			else:
				b.child("transfer",{"id":item})
				if h.drawers.holds[item].is_empty():b.change_tab(1-b.tab)
		"lab","observatory":
			b.child("research")
			var tab:=(1 if aux else 2) if data.room_op=="lab" else (0 if aux else 4)
			b.change_tab(tab-b.tab)
		"greenhouse":
			if item in h.stations_at(w.actor.position,"greenhouse"):h.galley.choose(item,step)
			else:_crew(b)
		"clinic":
			if not aux and data.seconds>0 and item in h.stations_at(w.actor.position,"clinic"):
				b.close()
				w.advance(data.seconds)
			else:
				b.child("inventory")
				b.change_tab(1-b.tab)
		_:_crew(b)
