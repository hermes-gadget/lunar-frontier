extends RefCounted
## A working drawing at the selected order. Quantities belong to the place
## named above them (pack, recipe, receipt or one pad), never a colony total.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const A:=preload("res://scripts/frontier/ui/manual/figures.gd")
const Home:=preload("res://scripts/frontier/ui/manual/home.gd")
const Routes:=preload("res://scripts/frontier/ui/manual/routes.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const VESSELS:=preload("res://assets/identity/programme_flight.png")

static func _role(e:Dictionary)->String:
	if e.details.has("invitation"):return e.details.invitation.get("route","supply_kit")
	if e.details.get("watch",false):return "watch"
	if e.id.begins_with("crew/"):return "crew"
	if e.id=="design/mast":return "relay"
	if e.id.begins_with("cairn/") or e.id.begins_with("spaceway/"):return "orbit"
	return e.details.get("objective",e.id)

static func icon(w:Node,e:Dictionary)->Array:
	if e.readout=="DONE":return ["mark","checkmark"]
	match _role(e):
		"voyage","orbit":return ["mark","port"]
		"project":return ["design",e.details.subject]
		"services":return ["mark","pipe" if e.details.subject=="hose" else "oxygen"]
		"sample":return ["item","ore"]
		"mine":return ["item",e.details.subject]
		"process":return ["item",w.net.recipes[e.details.subject].outputs.keys()[0]]
		"lock":return ["design","airlock"]
		"hearth":return ["design","hearth"]
		"belt":return ["design","depot"]
		"rover":return ["design","kestrel"]
		"drive":return ["mark","pin"]
		"shipment":return ["mark","deposit"]
		"relay":return ["design","mast"]
		"industry":return ["design","cold"]
		"freight":return ["design",e.details.kind]
		"supply_kit","restart":return ["item","life_kit"]
		"life":return ["design","hearth"]
		"crew":return ["design",{3:"crew_wing",4:"lab",5:"clinic"}.get(w.career.era,"mess")]
		"watch":return ["mark","crew"]
		"flight":
			if e.id=="flight/load":return ["item","tanker"]
			if e.id=="flight/turn":return ["mark","repeat"]
			return ["design","pad"] if e.id=="flight/field" else ["mark","port"]
	return ["mark","orders"]

static func draw(b,r:Rect2,e:Dictionary)->void:
	var role:=_role(e)
	var key:String=e.details.get("subject","")
	var brief:String=b.Objectives.instructions(b,e)
	var lines:int=b.wrap_text(brief,25,r.size.x).size()
	var h:=clampf(lines*32.+5.,69.,minf(138.,r.size.y*.32))
	var data:=r.grow_individual(0,h+64.-r.size.y,0,0)
	var drawing:=r.grow_individual(0,0,0,-data.size.y-12.)
	var status:String=e.details.get("reading",e.note)
	match role:
		"orbit":_orbit(b,drawing,e)
		"project":
			if key=="hearth":
				Home.draw(b,drawing,"seal",0)
			else:_load(b,drawing,key,"Available / needed",b.w.works.cards[key].cost,b.w.works.available(b.w.actor.position),true)
		"services":
			if key=="hose":
				A.sequence(b,drawing,[["piece","oxy_station","Ice probe"],["mark","pipe","Water hose"],["piece","hearth","Hearth"]])
			else:
				A.sequence(b,drawing,[["piece","solar","Grid   60 s"],["piece","battery","Bank   60 s"],["piece","hearth","Respawn"]])
		"sample":
			_sample(b,drawing)
			status="Hand samples collected   ·   %d"%b.w.career.counts.samples if e.readout=="DONE" else "Stand within 5 m of the deposit"
		"process":
			var recipe:Dictionary=b.w.net.recipes[key]
			_process(b,drawing,recipe)
			if recipe.maker=="field" and e.readout!="DONE":
				var missing:Dictionary=b.Supply.shortfall(recipe.inputs,b.w.pilot.cargo)
				status="Gather   ·   "+b.w.goods(missing) if missing else "Ready to fabricate"
				if b.w.ops.forge:status="Fabricator running"
		"hearth":Home.draw(b,drawing,"seal",mini(2,int(key)))
		"lock":Home.draw(b,drawing,"lock",2 if e.readout=="DONE" else 0)
		"mine":
			_mine(b,drawing,b.w.net.extraction(key))
			status="%s   ·   %d extracted"%[b.w.item(key),b.w.net.produced.get(key,0)]
		"belt":_belt(b,drawing)
		"rover":
			var cost:Dictionary=b.w.works.cards.kestrel.cost
			if e.readout=="DONE":_load(b,drawing,"kestrel","Assembly",cost)
			else:_load(b,drawing,"kestrel","Local / required",cost,b.w.works.available(b.w.actor.position),true)
		"drive":_drive(b,drawing)
		"shipment":status=_shipment(b,drawing)
		"relay":_relay(b,drawing)
		"crew":_crew(b,drawing)
		"life":
			A.sequence(b,drawing,[["piece","oxy_station","Water feed"],["piece","battery","Reserve bank"],["piece","hearth","Life support"]])
		"restart":
			A.sequence(b,drawing,[["item","life_kit","Sealed kits"],["piece","hearth","Supply rack"],["mark","crew","Restart"]])
		"supply_kit":
			var home:int=e.details.invitation.home
			var stock:Dictionary=b.w.net.machines.get(home,{}).get("stock",{})
			_load(b,drawing,"hearth","Sealed kits in rack",{"life_kit":1+b.w.districts.outstanding(home)},stock,true)
		"watch":_watch(b,drawing)
		"industry":_industry(b,drawing)
		"voyage":
			var v=b.w.orbit.voyage
			preload("res://scripts/frontier/orbit/voyage_print.gd").draw(b,drawing,v.sections,v.fills(),b.w.elapsed,not v.departed)
		"flight":status=_flight(b,drawing,int(key),e)
	var ink:=D.GREEN if e.readout=="DONE" else D.RED if e.readout=="OPEN" else D.NOTE
	var p:=data.position+Vector2.DOWN*29.
	D.rule(b,data.position,data.size.x)
	D.fit(b,p,status,29,data.size.x-130.,D.INK,D.TITLE)
	D.fit(b,Vector2(data.end.x,p.y),e.readout.capitalize(),25,120.,ink,b.strong,1.)
	D.note(b,data.grow_individual(0,-60.,0,0),brief,25,D.INK)

# These orders use orbital stock or a booked flight. A pad construction
# bill would count nearby lunar goods again after the pad is complete.
static func _orbit(b,r:Rect2,e:Dictionary)->void:
	match e.id:
		"spaceway/core":
			A.sequence(b,r,[["piece","shipworks","Spacecraft hall"],["item","oriole","Fit Oriole"],["item","station_core","Deploy Cairn"]])
		"spaceway/cargo":
			A.sequence(b,r,[["piece","cargo_bay","Load hold"],["mark","repeat","Regular service"],["piece","pad","Return to pad"]])
		"spaceway/seat":
			A.sequence(b,r,[["piece","pad","Stand 6–38 m away"],["mark","crew","Pack ≤ 45 kg"],["mark","port","Board Oriole"]])
		"cairn/production":
			A.sequence(b,r,[["item","glass","Float glass"],["item","resin","Draw fibre"],["item","spindle","True spindle"]])
		"cairn/watch":
			A.sequence(b,r,[["item","meal","3 meals"],["item","life_kit","1 life-support kit"],["mark","crew","Invite three"]],false)
		_:
			var o=b.w.orbit
			if not o.online():
				A.sequence(b,r,[["piece","shipworks","Make the core"],["item","oriole","Fit Oriole"],["item","station_core","Deploy Cairn"]])
				return
			var kind:String=e.details.primary.key.get_slice("/",1)
			var selected:int=o.station.first(kind)
			var here:Vector3=o.room.at if o.where=="orbit" else Vector3.ZERO
			preload("res://scripts/frontier/orbit/deck_chart.gd").draw(b,r,o.station.modules,selected,here,Vector3i.ZERO,"","")

static func _sample(b,r:Rect2)->void:
	var scene:=r.grow_individual(0,0,-r.size.x*.447,0)
	var foot:=A.at(scene,.222,.762)
	var size:=minf(scene.size.y*.655,scene.size.x*.45)
	var ore:=A.at(scene,.767,.627)
	A.Ground.shale(b,scene,foot.y,ore.y+size*.08,Vector2(foot.x,ore.x))
	for shift in [Vector2(-.17,.03),Vector2(.13,.05),Vector2(.075,-.07),Vector2(-.035,.012)]:
		Art.specimen(b,"ore",ore+shift*size,size*.33)
	b.draw_dashed_line(foot+Vector2(.406,-.469)*size,ore,D.RED,3.,10.,true,true)
	A.Ground.suit_figure(b,foot,size,true)
	A.target(b,ore,size*.106)
	A.elbow(b,ore+Vector2.UP*size*.157,A.at(scene,.68,.252),A.at(scene,.966,0).x)
	A.caption(b,A.at(scene,.776,.252)-Vector2.DOWN*24.,"Outcrop",scene.size.x*.39,D.RED)
	var stock:={}
	for mineral in ["ore","basalt","silica"]:stock[mineral]=b.w.pilot.cargo.get(mineral,0)
	_goods(b,r.grow_individual(-r.size.x*.589,0,0,0),"In your pack",stock)

static func _goods(b,r:Rect2,label:String,contents:Dictionary,stock:Dictionary={},show_count:=false)->void:
	D.fit(b,r.position+Vector2.DOWN*19.,label,27,r.size.x,D.NOTE,b.strong)
	# Mars cargo floor: rows are 82 U when there is room, never squeezed below
	# what their contents need (no overlap between names, counts and rails).
	var avail:float=maxf(1.,r.size.y-42.)
	var h:float=82.
	for i in contents.size():
		var key:String=contents.keys()[i]
		var line:=Rect2(r.position+Vector2.DOWN*(42.+h*i),Vector2(r.size.x,h))
		D.rule(b,line.position,r.size.x)
		var side:=minf(128.,minf(h-9.,r.size.x*.253))
		var p:=Vector2(line.position.x+side*.5,line.get_center().y)
		Art.specimen(b,key,p,side)
		var n:int=stock.get(key,0)
		var target:int=contents[key]
		var at:=p+Vector2(side*.5+12.,-8. if show_count else 0.)
		var span:=line.end.x-at.x
		var tone:=D.INK
		var count:="%d / %d"%[n,target] if show_count else "× %d"%target
		var figure:float=minf(span*.37,b.measure(count,26,D.TITLE)+7.)
		var width:=span-figure-8.
		var name:String=b.w.item(key)
		if b.measure(name,19,b.strong)<=width:
			D.fit(b,at,name,25,width,D.INK,b.strong)
		else:
			var lines:PackedStringArray=b.wrap_text(name,22,width,b.strong)
			for j in lines.size():
				D.fit(b,at+Vector2.DOWN*24.*(j-(lines.size()-1)*.5),lines[j],22,width,D.INK,b.strong)
		D.fit(b,Vector2(line.end.x,at.y),count,26,figure,tone,D.TITLE,1.)
		if show_count:F.band(b,Rect2(at+Vector2.DOWN*(h*.5-14.),Vector2(span,8.)),float(n)/target,D.INK)

static func _load(b,r:Rect2,design:String,label:String,parts:Dictionary,stock:Dictionary={},show_count:=false)->void:
	var side:=minf(r.size.y-41.,r.size.x*.4)
	A.machine(b,design,A.at(r,.205,.437),side)
	A.caption(b,A.at(r,.205,.923),b.w.works.cards[design].name,r.size.x*.405,D.INK,29)
	_goods(b,r.grow_individual(-r.size.x*.458,0,0,0),label,parts,stock,show_count)

static func _flow(b,r:Rect2,parts:Dictionary)->void:
	var span:=r.size.x/parts.size()
	for i in parts.size():
		var key:String=parts.keys()[i]
		var x:=r.position.x+span*(i+.5)
		var side:=minf(r.size.y*.598,span*.768)
		var p:=Vector2(x,A.at(r,0,.413).y)
		Art.specimen(b,key,p,side)
		var amount:String="× %d"%parts[key]
		A.caption(b,A.at(r,(i+.5)/parts.size(),.78),amount,span,D.RED)
		A.caption(b,A.at(r,(i+.5)/parts.size(),.917),b.w.item(key),span-8.,D.INK)

static func _process(b,r:Rect2,recipe:Dictionary)->void:
	var portable:bool=recipe.maker=="field"
	var maker:String="Field fabricator" if portable else b.w.works.cards[recipe.maker].name
	var left:=.31 if recipe.inputs.size()==1 else .387
	var right:=.31 if recipe.outputs.size()==1 else .387
	var center:=(1.+left-right)*.5
	_flow(b,r.grow_individual(0,0,-r.size.x*(1.-left),0),recipe.inputs)
	_flow(b,r.grow_individual(-r.size.x*(1.-right),0,0,0),recipe.outputs)
	var p:=A.at(r,center,.458)
	var side:=minf(r.size.y*.585,r.size.x*(1.-left-right)*.61)
	if portable:
		A.Ground.suit_figure(b,p+Vector2(-side*.068,side*.482),side,true)
	else:A.machine(b,recipe.maker,p,side)
	for x in [left,1.-right]:
		A.arrow(b,A.at(r,x-.034,.417),A.at(r,x+.034,.417),D.GREEN,4.)
	A.caption(b,A.at(r,center,.915),maker,r.size.x*(1.-left-right),D.INK)
	var length:float=recipe.seconds/b.w.ops.craft_rate() if portable else recipe.seconds
	A.caption(b,A.at(r,center,.076),"%.1f s per batch"%length,r.size.x*(1.-left-right),D.NOTE)

static func _mine(b,r:Rect2,unit:Dictionary)->void:
	var ground:=A.at(r,0,.609).y
	var side:=minf(r.size.x*.289,r.size.y*.768)
	var p:=A.at(r,.5,.352)
	var rock:=r.grow_individual(0,0,0,-r.size.y*.155)
	A.Ground.shale(b,rock,ground,ground)
	for i in 7:
		A.item(b,unit.key,A.at(r,.345+i*.052,.732+sin(i*8.)*.024),side*.244)
	A.machine(b,unit.machine,p,side)
	A.symbol(b,"power",A.at(r,.139,.337),side*.424,D.STEEL)
	A.arrow(b,A.at(r,.229,.337),A.at(r,.344,.337),D.RED,4.)
	A.arrow(b,A.at(r,.656,.337),A.at(r,.771,.337),D.GREEN,4.)
	Art.specimen(b,unit.key,A.at(r,.861,.337),side*.59)
	A.caption(b,A.at(r,.139,.931),"%.2f kW"%unit.kw,r.size.x*.267,D.RED)
	A.caption(b,A.at(r,.5,.931),unit.name,r.size.x*.41)
	A.caption(b,A.at(r,.861,.931),"%.2f / min"%unit.rate,r.size.x*.267,D.GREEN)

static func _belt(b,r:Rect2)->void:
	var side:=minf(r.size.y*.8,r.size.x*.287)
	var left:=A.at(r,.159,.411)
	var right:=A.at(r,.841,.411)
	A.machine(b,"press",left,side)
	A.machine(b,"depot",right,side)
	var from:=A.at(r,.29,.515)
	var end:=A.at(r,.71,.515)
	var rail:=Rect2(from-Vector2.DOWN*10.,Vector2(end.x-from.x,20.))
	b.draw_rect(rail,D.STEEL)
	for i in 12:b.draw_circle(A.at(rail,(i+.5)/12.,.5),5.,D.SILVER,true,-1.,true)
	A.terminus(b,from,D.GREEN)
	A.terminus(b,end,D.GREEN,false)
	for x in [.386,.5,.614]:
		var size:=minf(side*.399,r.size.x*.113)
		Art.specimen(b,"frame",Vector2(A.at(r,x,0).x,from.y-9.-size*.369),size)
	A.arrow(b,A.at(r,.362,.645),A.at(r,.638,.645),D.GREEN,4.)
	for item in [[.159,"Press output"],[.5,"Belt"],[.841,"Depot input"]]:
		A.caption(b,A.at(r,item[0],.906),item[1],r.size.x*.309)

static func _drive(b,r:Rect2)->void:
	var fleet=b.w.freight
	var travelled:float=b.w.career.counts.get("drive",0.)
	var remaining:=ceili(maxf(0.,350.-travelled))
	var side:=minf(r.size.x*.428,r.size.y*.819)
	A.machine(b,"kestrel",A.at(r,.22,.43),side)
	var caption:="Kestrel S6"
	if fleet.vehicle:caption+="   ·   %.0f m away"%fleet.rover.position.distance_to(b.w.actor.position)
	A.caption(b,A.at(r,.22,.915),caption,r.size.x*.43)
	var width:=r.size.x*.50
	var p:=A.at(r,.479,.284)
	D.fit(b,p,"%d m to go"%remaining,49,width,D.INK,D.TITLE)
	var progress:=Rect2(A.at(r,.479,.476),Vector2(width,23.))
	F.band(b,progress,travelled/350.,D.GREEN,7)
	for i in 8:
		var x:=i/7.
		A.caption(b,A.at(progress,x,2.45),str(i*50),width/7.,D.NOTE,24)
	var status:="Assemble a rover"
	if fleet.vehicle:status="%.0f%% charge"%roundi(fleet.energy*100.)
	D.fit(b,A.at(r,.479,.811),status,27,width,D.STEEL,b.strong)

static func _shipment(b,r:Rect2)->String:
	var duty=b.w.career
	var desk:Dictionary=duty.handover(b.w)
	var design:String=desk.site.get("kind","hearth")
	_load(b,r,design,"Delivered",duty.demand(),duty.deliveries,true)
	if desk.due.is_empty():return "All programme goods received"
	if not desk.id:return "Build Hearth or a construction depot"
	return "%s   /   %03d   ·   %.0f m"%[b.w.works.site_name(desk.id),desk.id,desk.distance]

static func _relay(b,r:Rect2)->void:
	var base:=A.at(r,0,.689).y
	var side:=minf(r.size.y*.8,r.size.x*.357)
	A.Ground.shale(b,r.grow_individual(0,0,0,-r.size.y*.155),base,base)
	for x in [.196,.804]:
		A.machine(b,"mast",A.at(r,x,.386),side)
	A.Ground.measure(b,A.at(r,.31,.285),A.at(r,.69,.285),"At least %d m"%b.w.career.RELAY_SPAN,true)
	A.caption(b,A.at(r,.5,.937),"Horizontal distance",r.size.x*.7,D.NOTE)

static func freight(b,r:Rect2,info:Dictionary)->Rect2:
	# Leave room for the existing dispatcher's diagnosis, stops and route.
	var height:=clampf(r.size.y-392.,0.,214.)
	if height<91.:return r
	var modes:=["tern","rail"]
	if info.line:modes=[{"terminal":"tern","station":"rail","hopper":"hopper"}[info.kind]]
	for i in modes.size():
		var p:=A.at(r,(i+.5)/modes.size(),0.)+Vector2.DOWN*height*.5
		var side:=minf(r.size.x*.347,height*(.95 if modes[i]=="hopper" else 1.47))
		Routes.vehicle(b,modes[i],p,side)
	return r.grow_individual(0,-height,0,0)

static func _crew(b,r:Rect2)->void:
	var duty=b.w.career
	var parts:=["hearth","bunk","mess"]
	if duty.era==4:parts=["hearth","lab","greenhouse"]
	if duty.era==5:parts=["hearth","clinic","mast"]
	var side:=minf(r.size.x/parts.size()*.911,r.size.y*.741)
	for i in parts.size():
		var key:String=parts[i]
		var x:float=(i+.5)/parts.size()
		var ok:bool=duty.safe_home!=0 if key=="hearth" else duty.powered_sites>=2 if key=="mast" else duty.rooms.has(key)
		var width:=r.size.x/parts.size()-10.
		A.machine(b,key,A.at(r,x,.367),side)
		A.caption(b,A.at(r,x,.783),b.w.works.cards[key].name,width)
		var label:="Online" if ok else "Required"
		if key=="mast":label="%d / 2 powered"%duty.powered_sites
		A.caption(b,A.at(r,x,.909),label,width,D.GREEN if ok else D.RED,25)

static func _watch(b,r:Rect2)->void:
	var duty=b.w.career
	var goal:=300 if duty.era==8 else 120
	var elapsed:=clampf(duty.stable,0.,goal)
	var center:=A.at(r,.205,.444)
	var radius:=minf(r.size.x*.177,r.size.y*.364)
	var districts=b.w.get("districts")
	var supplied:bool=duty.staff_ok and duty.crew>0 and (not districts or districts.watch_ready())
	var ink:=D.GREEN if supplied else D.NOTE
	b.draw_circle(center,radius,D.LIGHT,true,-1.,true)
	b.draw_circle(center,radius,D.RULE,false,4.,true)
	for i in 60:
		var axis:=Vector2.UP.rotated(TAU*i/60.)
		var length:=.109 if i%5==0 else .041
		b.line(center+axis*radius*(.934-length),center+axis*radius*.934,ink,3. if i%5==0 else 1.5)
	if elapsed>0.:b.draw_arc(center,radius,-PI*.5,-PI*.5+TAU*elapsed/goal,128,D.GREEN,9.,true)
	var left:=ceili(goal-elapsed)
	A.caption(b,center-Vector2.DOWN*radius*.083,"%d:%02d"%[left/60,left%60],radius*1.38,ink,72)
	A.caption(b,center+Vector2.DOWN*radius*.345,"remaining",radius*1.27,D.NOTE,24)
	A.caption(b,A.at(r,.205,.924),"Crew   %d / %d"%[duty.crew,3 if duty.era==8 else 1],r.size.x*.391)
	if districts and duty.crew:
		# Different postings may rely on different pressure circuits. Label
		# the services and supply on each actual posting.
		var count:=3 if duty.era==8 else 1
		var pitch:=r.size.y/count
		for i in count:
			var home:int=districts.roster.get(i,0)
			var reason:String=districts.posting_issue(i)
			var detail:String=reason if reason!="" else districts.note(home)
			var origin:=A.at(r,.43,(i+.5)/count)
			var width:=r.size.x*.57
			var offset:=minf(19.,pitch*.195)
			var address:String=b.w.crew.NAMES[i]+"   /   "+districts.name(home)
			D.fit(b,origin-Vector2.DOWN*offset,address,27,width,D.INK,b.strong)
			D.fit(b,origin+Vector2.DOWN*offset,detail,24,width,D.RED if reason else D.GREEN,b.strong)
			if i<count-1:D.rule(b,origin+Vector2.DOWN*pitch*.5,width)
		return
	var keys:=["hearth","bunk","mess"]
	if duty.era==8:keys.append("greenhouse")
	var h:=r.size.y/keys.size()
	for i in keys.size():
		var key:String=keys[i]
		var ok:bool=duty.safe_home!=0 if key=="hearth" else key in duty.rooms
		var at:=A.at(r,.43,(i+.5)/keys.size())
		var size:=minf(h*.96,r.size.x*.128)
		A.machine(b,key,at+Vector2.RIGHT*size*.5,size)
		D.fit(b,at+Vector2.RIGHT*(size+14.),b.w.works.cards[key].name,26,r.size.x*.296,D.INK,b.strong)
		D.fit(b,Vector2(r.end.x,at.y),"Online" if ok else "Required",25,r.size.x*.127,D.GREEN if ok else D.RED,D.TITLE,1.)
		if i<keys.size()-1:D.rule(b,at+Vector2.DOWN*h*.5,r.size.x*.57)

static func _industry(b,r:Rect2)->void:
	var plant:Dictionary=b.w.career.industrial
	var side:=minf(r.size.x*.388,r.size.y*.824)
	A.machine(b,"cold",A.at(r,.206,.393),side)
	var label:="Plant %03d   /   Grid %03d"%[plant.id,plant.grid] if plant else "Cryogenic plant"
	A.caption(b,A.at(r,.207,.885),label,r.size.x*.412)
	for row in [["Generating now",.218,"kw",b.w.net.INDUSTRIAL_KW,"kW"],["Continuous run",.691,"seconds",b.w.net.INDUSTRIAL_HOLD,"s"]]:
		var value:float=plant.get(row[2],0.)
		var width:=r.size.x*.524
		var p:=A.at(r,.458,row[1])
		var ink:=D.GREEN if value>=row[3] else D.RED
		D.fit(b,p,row[0],27,width*.536,D.INK,D.TITLE)
		D.fit(b,p+Vector2.RIGHT*width,"%.1f / %d %s"%[value,row[3],row[4]],27,width*.44,ink,D.TITLE,1.)
		F.band(b,Rect2(p+Vector2.DOWN*34.,Vector2(width,16.)),value/row[3],ink)
		if row[2]=="kw" and plant.has("peak"):
			var cap:=A.at(r,.458,.474)
			D.fit(b,cap,"Connected peak",24,width*.65,D.NOTE,D.TITLE)
			D.fit(b,cap+Vector2.RIGHT*width,"%.1f kW"%plant.peak,24,width*.34,D.INK,D.TITLE,1.)

static func _turnaround(b,r:Rect2,pad:int)->String:
	var port=b.w.port
	var reserve:={}
	for source:Dictionary in port._sources(pad):
		for key in port.PARTS:reserve[key]=reserve.get(key,0)+source.stock.get(key,0)
	var ready:bool=port.loaded(pad) if pad else false
	var mode:="Loaded" if ready else "Automatic" if pad and port.manifests[pad].automatic else "Manual"
	var fuel:="LOX   %d    /    LH2   %d"%[reserve.get("oxygen_liquid",0),reserve.get("hydrogen_liquid",0)]
	var entries:=[
		["depot","Local depot","Tanker sets   %d"%reserve.get("tanker",0) if pad else "Tanker set"],
		["pad","Pad %03d"%pad if pad else "Launch pad",mode if pad else "Automatic service"],
		["tank","Local reservoirs",fuel if pad else "Liquid O2 and H2"]]
	for i in entries.size():
		var x:float=[.14,.5,.86][i]
		A.machine(b,entries[i][0],A.at(r,x,.382),minf(r.size.y*.741,r.size.x*.269))
		A.caption(b,A.at(r,x,.752),entries[i][1],r.size.x*.274)
		A.caption(b,A.at(r,x,.905),entries[i][2],r.size.x*.274,D.GREEN if ready and i==1 else D.NOTE,25)
	A.arrow(b,A.at(r,.276,.39),A.at(r,.359,.39),D.GREEN,4.)
	A.arrow(b,A.at(r,.724,.39),A.at(r,.641,.39),D.GREEN,4.)
	if not pad:return "Build a launch pad"
	return "Automatic turnaround   ·   "+("Enabled" if port.manifests[pad].automatic else "Disabled")

static func _flight(b,r:Rect2,pad:int,e:Dictionary)->String:
	var port=b.w.port
	if pad not in port.manifests:pad=0
	var stock:Dictionary=port.manifests.get(pad,{}).get("stock",{})
	if e.id=="flight/turn":return _turnaround(b,r,pad)
	if e.id=="flight/field":
		var keys:=["assembly_hall","pad","telemetry"]
		for i in keys.size():
			var x:=(i+.5)/keys.size()
			var id:int=port._support(pad,keys[i]) if pad and i!=1 else pad
			var state:String="Online" if id and not port._utility(id) else "Check power" if id else "Required"
			A.machine(b,keys[i],A.at(r,x,.372),minf(r.size.x*.332,r.size.y*.714))
			A.caption(b,A.at(r,x,.776),port.cards[keys[i]].name,r.size.x*.31)
			A.caption(b,A.at(r,x,.921),state,r.size.x*.31,D.GREEN if state=="Online" else D.RED,25)
		if e.readout=="DONE":return e.note
		var issue:String=port._block(pad)
		return issue if issue else "Pad %03d   ·   Facilities online"%pad
	var title:="On pad %03d"%pad if pad else "Required per flight"
	var delivered:bool=e.id=="flight/mars" and e.readout=="DONE" and port.history.size()>=3
	if delivered:
		var receipt:Dictionary=port.history[2]
		stock=receipt.spent
		title="Sent from pad %03d"%receipt.pad
	if e.id=="flight/load":
		_load(b,r,"pad",title,port.PARTS,stock,pad!=0)
	else:
		# Orthographic prints of the working vessels. Keep the names in live
		# type because the hull lettering is very small at cabin resolution.
		var transfer:bool=e.id=="flight/mars"
		var side:=minf(r.size.x*.439,r.size.y*(1.18 if transfer else .826))
		var tile:=float(VESSELS.get_height())
		var print_rect:=Rect2(tile if transfer else 0.,0.,tile,tile)
		b.draw_texture_rect_region(VESSELS,A.square(A.at(r,.221,.411),side),print_rect)
		A.caption(b,A.at(r,.221,.919),"Halcyon" if transfer else "Harrier %02d"%(port.flights+1),r.size.x*.425,D.INK,31)
		_goods(b,r.grow_individual(-r.size.x*.458,0,0,0),title,port.PARTS,stock,delivered or pad!=0)
	return flight_status(port,pad,e)

# The first failed check belongs on the work order even when the full
# vessel drawing is hidden. Ask the same port that authorises departure.
static func flight_status(port,pad:int,e:Dictionary)->String:
	if e.id!="orbital" and e.readout=="DONE":return e.note
	if not pad or pad not in port.manifests:return "Build a launch pad"
	if e.id=="flight/mars" and port.flights<2:return "Flight 02 must dock first"
	var issue:String=port._launch_hold(pad)
	return issue if issue else "Cleared for flight %02d"%(port.flights+1)
