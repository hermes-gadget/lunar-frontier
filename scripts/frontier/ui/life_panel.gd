extends RefCounted
## The life panel is the same instrument at a field valve and at home.
## A remote view can explain the current readings, never operate the valve.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const COPPER:=Color("f6b17b")
const ICE:=Color("96d0e2")

static func power_note(w:Node,id:int)->String:
	var m:Dictionary=w.net.machines[id]
	var net:Dictionary=w.net.grid.networks.get(m.get("bus",0),{})
	if not net.has("request"):return "Connect both buildings, a sunlit array and a charged reserve bank."
	var text:="This grid   ·   %.2f kW generated   /   %.2f kW requested"%[net.generation,net.request]
	text+="\nReserve   ·   %.2f / %.2f kWh"%[net.charge,net.capacity] if net.capacity>0. else "\nConnect a reserve bank to this grid."
	var hold:String=w.net.grid.reserve_tests.get(id,{}).get("hold","")
	if hold!="":
		text+="\n"+hold+". Each bank delivers up to %.0f kW."%w.net.grid.STORAGE.battery[2]
	elif net.generation+.0001<net.request:
		text+="\nAdd sunlight or reduce demand for the live test. Battery power counts in the second test only."
	else:text+="\nThe live test needs 60 seconds on generation. A charged bank then takes over for 60 seconds."
	return text

static func populate(b)->void:
	var w:Node=b.w
	var id:int=b.subject()
	var site:Dictionary=w.works.sites.get(id,{})
	var station:bool=site.get("kind","")=="oxy_station"
	b.heading("Oxygen station" if station else "Life support","Field systems    /    %03d"%id,[],false)
	if id not in w.net.machines:return
	var r:Dictionary=w.net.life_reading(id)
	var local:bool=w.ops.within_reach(id)
	if station:
		var text:="Shallow ice tapped. Connect at the valve for a 20 second hand fill. Stay within reach. Disconnect early to keep the air transferred."
		if r.online:text="Shallow ice tapped. Connect for a five second fill. Water melts every 30 seconds and travels to Hearth automatically through a connected hose."
		elif w.survival.station==id:text="Stay by the valve while the hand generator runs. Move away to disconnect. Your tank keeps the oxygen already transferred."
		var verb:="Disconnect" if w.survival.station==id else "Connect" if w.survival.at_valve(id) else "Mark valve"
		var state:="Filling" if w.survival.station==id else "Tank" if w.survival.at_valve(id) else "Out of reach"
		b.row("couple","Suit valve",state+"   ·   %d%% full"%w.pilot.oxygen_percent(),text,verb)
	else:
		var text:="Keep a sealed cabin with a working water line on generation for 60 s. Then run life support from a charged bank for 60 s. The test starts automatically."
		var status:String="Proven" if r.proven else "Awaiting utilities"
		if w.hab.seal_stage(id)<4:
			status="Pressure test required"
			text="Go to the striped ramp. Fit the liner and regulator, then admit the cartridge and hold pressure. Cabin gas cannot fill the suit tank."
		elif r.proven:
			status="Working home" if w.survival.usable(id) else "Emergency berth"
			text="Visit a working, proven Hearth to set your preferred home. Your pack stays in a marked case at the incident site if you need recovery."
		elif r.stage==2:
			status="Generation passed"
			text="Keep your water feed powered. The bank must support the life-support load for 60 continuous seconds. Charge it from the grid or use an emergency cell at the bank."
			if r.note!="Testing reserve bank":
				status="Bank test paused"
				text=r.note+". The cabin and water feed need 60 seconds on reserve power. Each charged bank delivers up to %.0f kW."%w.net.grid.STORAGE.battery[2]
		elif r.stage==1:status="Generation under test"
		var designated:bool=w.survival.home==id and r.proven
		var at_home:bool=w.hab.zone_at(w.actor.position)==id
		var verb:="Designated home" if designated else "Set home" if at_home and w.survival.usable(id) else "Mark entrance"
		b.row("home","Respawn test",status,text,verb,"","",b.OKAY if r.proven else b.WARN,{"designated":designated,"set":verb=="Set home"})
		var available:float=r.oxygen
		b.row("gas","Suit dock","%d%% full   ·   %s stored"%[w.pilot.oxygen_percent(),w.return_walk.duration(ceili(available))],
			"Enter the cabin to connect automatically. Electrolysis consumes water and power. The compressor draws extra power only while the tank fills. Stored time is measured at walking pace before scrubber upgrades.","Equipment")
	var connection:="Ice tapped. Power melts one unit every 30 s. Connect the outlet to Hearth. No cargo needed." if station else "Connect the oxygen station outlet to this inlet. Powered ice melts every 30 s."
	connection+="\n\nEach 24 m of hose costs one insulated harness. Keep the rise under 12 m. Watch the direction arrows."
	var inventory:="%.2f held   ·   %.1f / min"%[r.water,r.flow]
	if station and r.water==0. and r.flow==0.:inventory=r.melt
	b.row("water","Water supply",inventory,connection,"Run hose","Craft harness")
	b.row("power","Power input","%.2f kW   ·   %s"%[r.kw,r.phase],power_note(w,id),"Run cable","Craft wire")
	valves(b,id)
	if w.era()>=3 and not station:
		b.row("district","District watch",w.districts.note(id),b.DistrictPanel.RACK,"Open watch","","",b.WARN if w.districts.paused(id) else b.TEXT)
		b.row("cargo","Supply rack","%d / 12 kits"%w.net.machines[id].stock.get("life_kit",0),"Supply the intake with a belt or carry life-support kits to Hearth. Each kit covers 30 minutes for one resident.","Transfer" if local else "Mark entrance")
	b.row("service","Equipment service","Terminals and settings","Inspect this installation, manage its connections and review removal.","Inspect" if local else "Mark site")

static func valves(b,id:int)->void:
	var w:Node=b.w
	var branches:Array=w.net._water_outlets(id)
	for link in branches:
		var initial:int=link.get("water_share",-1)
		var percent:int=initial if initial>=0 else roundi(100./branches.size())
		var pending:String=w.net.Life.water_note(w.net,link)
		var note:="%.1f water / min   ·   %s"%[link.rate,pending if pending!="" else link.status]
		var single:=branches.size()==1
		var verb:="Close" if percent else "Open"
		var name:String=w.works.site_name(link.b) if link.b in w.works.sites else "Outlet"
		b.row("valve/"+str(link.id),name+"   ·   %d%%"%percent,note,
			"Adjust this branch at the source. The other outlets share what remains. A low split can starve the cabin. Closing a valve leaves parcels already in the hose in transit.",
			verb if single else "Increase 10%", "" if single else "Reduce 10%","%03d"%link.id,b.TEXT,
			{"percent":percent,"initial":initial,"single":single,"out":link.b,"ids":branches.map(func(x):return x.id)})

static func valve(b,key:String,aux:bool)->void:
	var w:Node=b.w
	var id:int=b.subject()
	var line:int=key.get_slice("/",1).to_int()
	var d:Dictionary=b.current().get("details",{})
	var live:Dictionary=w.net.links.get(line,{})
	if b.current().get("id")!=key or live.get("a",0)!=id or d.get("out")!=live.get("b") or live.get("water_share",-1)!=d.get("initial") or d.get("ids")!=w.net._water_outlets(id).map(func(x):return x.id):
		b.tip("Water network changed   ·   Check outlets")
		return
	if not w.ops.within_reach(id):
		b.tip("Stand at the outlet to turn this valve")
		return
	var changed:=clampi(d.percent+(-10 if aux else 10),0,100)
	if d.single:changed=0 if d.percent else 100
	if w.net.water_split(line,changed):b.tip("Valve %03d    /    %d%%"%[line,changed])
	else:b.tip("Check the water connection")

static func invoke(b,key:String,aux:bool)->void:
	var w:Node=b.w
	var id:int=b.subject()
	if id not in w.works.sites or b.current().get("id")!=key:return
	if key.begins_with("valve/"):
		valve(b,key,aux)
		return
	match key:
		"district":
			b.child("district",{"id":id})
			return
		"water","power":
			if aux:
				w.open_recipe("field_cable" if key=="water" else "field_wire",true)
			else:
				b.close()
				w.work.select("link","pipe" if key=="water" else "power")
				if key=="water":w.work.filter="water"
			return
		"home":
			if b.current().details.get("set",false):
				b.tip(w.survival.set_home(id))
				return
			if b.current().details.get("designated",false):
				b.tip("Already your designated home")
				return
		"couple":
			if b.current().verb!="Mark valve":
				var msg:String=w.survival.connect_suit(id)
				if w.survival.station or msg=="Suit hose released":b.finish(msg)
				else:b.tip(msg)
				return
		"gas":
			b.child("inventory")
			b.change_tab(1-b.tab)
			return
		"cargo","service":
			if w.ops.within_reach(id):
				b.child("transfer" if key=="cargo" else "station",{"id":id})
				return
	w.pilot.pin=w.works.site_pin(id)
	b.close()

static func box_supports_note(r:Rect2)->bool:
	return (r.size.y-220.)*.54>=266.

static func draw(b,r:Rect2,e:Dictionary)->void:
	var id:int=b.subject()
	var w:Node=b.w
	var data:Dictionary=w.net.life_reading(id)
	var field:bool=w.works.sites.get(id,{}).get("kind")=="oxy_station"
	var status:String=w.survival.home_status(id) if not field else "Powered valve" if data.online else "Hand generator"
	if field and w.survival.station==id:status+="   ·   Filling suit"
	elif not field and box_supports_note(r):
		status="Respawn available" if w.survival.usable(id) else "Emergency berth" if data.proven else "Reserve test" if data.stage==2 else "Generation test" if data.stage==1 else "Respawn unavailable"
	D.heading(b,r,"Service    /    %03d"%id,e.name)
	F.actions(b,r,e)
	var work:=r.grow_individual(0,-126.,0,-94.)
	var box:=Rect2(work.position,Vector2(work.size.x,clampf(work.size.y*.54,210.,352.)))
	b.draw_rect(box,D.DARK)
	b.draw_rect(Rect2(box.position,Vector2(7.,box.size.y)),D.ORANGE)
	var margin:=box.grow(-24.)
	var x:=margin.position.x
	var y:=margin.position.y
	D.fit(b,Vector2(x,y+15.),status,31,margin.size.x,D.MINT if (data.online if field else w.survival.usable(id)) else COPPER,D.TITLE)
	D.rule(b,Vector2(x,y+46.),margin.size.x,D.STEEL)
	var col:=margin.size.x/3.
	var values:=[["WATER","%.2f"%data.water,clampf(data.water/2.,0.,1.),ICE],
		["POWER","%.2f kW"%data.kw,clampf(data.kw/4.6,0.,1.),COPPER],
		["SUIT O₂",w.return_walk.duration(w.return_walk.walking_seconds(w)),w.pilot.oxygen_fraction(),D.MINT]]
	var labels:=minf(94.,margin.size.y*.39)
	for i in 3:
		var p:=Vector2(x+col*i,y+labels)
		var v:Array=values[i]
		D.fit(b,p,v[0],21,col-10.,D.SILVER,b.strong)
		D.fit(b,p+Vector2.DOWN*38.,v[1],35,col-9.,D.LIGHT,D.TITLE)
		F.band(b,Rect2(p+Vector2.DOWN*65.,Vector2(col-19.,9.)),v[2],v[3],16)
	if box.size.y>=266.:
		var note:String=data.note
		if field:
			note=data.melt
			if data.online:
				if w.net._water_outlets(id).is_empty():note+="   ·   No hose"
				elif data.flow>0.:note+="   ·   %.1f / min out"%data.flow
				else:
					for branch in w.net._water_outlets(id):
						var pending:String=w.net.Life.water_note(w.net,branch)
						if pending.begins_with("Water arriving"):
							note=pending
							break
		elif w.hab.seal_stage(id)<4:note="Commission the airlock at the ramp"
		elif data.proven and w.survival.usable(id):note="Cabin reserve   ·   "+w.return_walk.duration(ceili(data.oxygen))
		elif data.stage in [1,2] and data.note.begins_with("Testing"):note="Automatic test in progress"
		D.fit(b,Vector2(x,margin.end.y-15.),note,25,margin.size.x,D.LIGHT,b.strong)
	if not field and box.size.y>=312.:
		var t:float=data.seconds
		for i in 2:
			var p:=Vector2(x+i*margin.size.x*.5,margin.end.y-72.)
			var progress:=clampf(t-i*60.,0.,60.)
			D.fit(b,p,("Generation" if i==0 else "Reserve bank")+"    %d / 60 s"%floori(progress),20,margin.size.x*.5-22.,D.LIGHT,b.strong)
			F.band(b,Rect2(p+Vector2.DOWN*19.,Vector2(margin.size.x*.5-18.,6.)),progress/60.,D.MINT,12)
	var text:=work.grow_individual(0,-box.size.y-22.,0,0)
	D.fit(b,text.position+Vector2.DOWN*16.,e.note,26,text.size.x,D.INK,b.strong)
	D.note(b,text.grow_individual(0,-49.,0,0),e.description,24)
