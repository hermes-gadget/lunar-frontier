extends RefCounted
## A linear diagram of the selected service. Its axis is distance along
## the recorded alignment. Room is the dispatcher's value after reserving
## space for vehicles already carrying cargo to the receiving stores.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const Links:=preload("res://scripts/frontier/ui/inspection_links.gd")
const Waybill:=preload("res://scripts/frontier/ui/return_sheet.gd")
const RoverSheet:=preload("res://scripts/frontier/ui/rover_sheet.gd")

static func picture(b,id:String)->Array:
	if id.begins_with("cap/"):return ["item",id.get_slice("/",1)]
	if id in ["mixed_new","waybill","agree"]:return ["mark","inventory"]
	if id.begins_with("pickup/"):
		var cargo:=id.get_slice("/",1)
		return ["item",cargo] if not cargo.is_empty() else ["mark","back"]
	if id=="return":
		var key:String=b.w.freight.transit.lines.get(b.context.get("line",0),{}).get("return_item","")
		return ["item",key] if not key.is_empty() else ["mark","back"]
	if id.begins_with("goods/"):
		var key:=id.get_slice("/",1)
		return ["item",key] if key!="" else ["mark","crew"]
	if id.begins_with("target/"):
		var stop:Dictionary=b.w.freight.transit.stops.get(int(id.get_slice("/",1)),{})
		if stop:return ["design",stop.kind]
	if b.context.has("stage"):return []
	var d=b.w.freight.transit
	var path:=id.get_slice("/",0)
	if path=="kitlist":return ["design",id.get_slice("/",1)]
	var uid:=int(id.get_slice("/",1))
	if path=="stop" and d.stops.has(uid):return ["design",d.stops[uid].kind]
	if path=="line" and d.lines.has(uid):
		var l:Dictionary=d.lines[uid]
		if l.has("mixed"):return ["mark","inventory"]
		return ["item",l.item] if l.item!="" else ["mark","crew"]
	var icons:={"car":"vehicles","add":"more","enabled":"switch","interval":"pace",
		"max_wait":"pace","return_wait":"pace","priority":"signal","return_minimum":"limits",
		"to_store":"pack","home_store":"pack","release":"back","meter":"pace",
		"charger":"battery","grid":"power","minimum":"limits","replace":"links","recall":"back",
		"retire":"dismantle","new":"more","kit":"craft","feed":"power","call":"signal","rename":"rename"}
	if path in icons:return ["mark",icons[path]]
	return []

static func draw(b,r:Rect2,e:Dictionary)->bool:
	if b.page=="vehicle":return RoverSheet.draw(b,r,e)
	if b.page!="dispatch" or b.context.has("confirm"):return false
	var d=b.w.freight.transit
	if b.context.get("stage")=="waybill":
		preload("res://scripts/frontier/ui/packing_plan.gd").draw(b,r,e)
		return true
	if e.id=="return" or e.id.begins_with("pickup/"):
		var order:Dictionary=d.lines.get(b.context.get("line",0),{})
		if order.is_empty():return false
		Waybill.draw(b,r,e,order)
		return true
	if b.context.get("stage") in ["goods","stops"] and e.get("details",{}).has("cargo") and r.size.y>=490.:
		_cargo(b,r,e)
		return true
	if b.context.has("stage"):return false
	if e.id=="rename" and d.stops.has(b.subject()):
		_stop(b,r,e,d.stops[b.subject()])
		return true
	var stop:bool=e.id.begins_with("stop/")
	var service:=Links.service(b,e)
	if not service or not service in d.lines:
		if stop and d.stops.has(int(e.id.get_slice("/",1))):
			_stop(b,r,e,d.stops[int(e.id.get_slice("/",1))])
			return true
		return false
	var line:Dictionary=d.lines[service]
	if not d.stops.has(line.a) or not d.stops.has(line.b):return false
	var selected:int=int(e.id.get_slice("/",1)) if e.id.begins_with("car/") else 0
	if not e.has("_route"):e._route=_snapshot(b,line,selected)
	var snapshot:Dictionary=e._route
	var ink:=D.NOTE
	if stop:ink=D.GREEN if b.w.works.power(int(e.id.get_slice("/",1))) else D.RED
	elif (selected or e.id.begins_with("line/")) and snapshot.blocked:ink=D.RED
	D.heading(b,r,e.note,e.name,e.readout,ink)
	var h:=clampf(r.size.y*.302,188.,266.)
	var rail:=Rect2(r.position+Vector2.DOWN*141.,Vector2(r.size.x,h))
	_trace(b,rail,line,snapshot,selected,e.id.begins_with("line/"))
	var counters:=Rect2(rail.position.x,rail.end.y+15.,rail.size.x,clampf(r.size.y*.106,69.,91.))
	_figures(b,counters,line,snapshot)
	var top:=counters.end.y+23.
	var info:=Rect2(r.position.x,top,r.size.x,r.end.y-top)
	var guidance:String=e.description
	if stop and snapshot.cars:
		var state:String=snapshot.hold if snapshot.hold!="" else snapshot.cars[0].status
		guidance="Line %03d   /   %s → %s   ·   %s\n"%[line.id,d.label(line.a),d.label(line.b),state]+guidance
	elif e.id.begins_with("line/") and snapshot.hold!="" and not guidance.contains(snapshot.hold):
		guidance=snapshot.hold+"\n"+guidance
	D.note(b,info,guidance,23,D.INK)
	return true

static func _snapshot(b,line:Dictionary,selected:=0)->Dictionary:
	var d=b.w.freight.transit
	var vehicle:Dictionary=d.fleet.get(selected,{})
	var load:int=vehicle.get("load",0)
	var back:bool=load>0 and d.Returns.receiver(line,vehicle)==line.a
	var item:String=d.Returns.item(line,vehicle)
	var recalled:bool=back and not vehicle.has("return_item")
	var hold:=""
	var cars:Array=d.vehicles(line.id)
	var waiting:=0
	var loading:=false
	var charging:=""
	var unpowered:=false
	var moving:=0
	var freight:=0
	var returning:=0
	var reserved:=0
	var source:int=line.b if vehicle.has("return_item") else line.a
	var receiver:int=line.a if back else line.b
	var target:int=d.Policy.target(line,vehicle) if load else line.get("to_store",0)
	var window:Dictionary=d.cargo_window(source,receiver,item,target)
	var assigned:Dictionary=window.get("assigned",{})
	for car in cars:
		var focused:bool=not selected or car.id==selected
		if focused and car.mode=="home" and not car.recall:
			if not car.load:loading=true
			elif line.kind=="terminal" and line.enabled and charging=="":
				var need:float=d._charge_needed(line,car)
				if need>.002:
					unpowered=not d.w.works.power(line.a)
					charging="Tern %d · needs +%d Wh at home"%[car.id,ceili(need/3.6)]
		freight+=car.load
		reserved+=assigned.get(car.id,0)
		if car.load and d.Returns.receiver(line,car)==line.a:returning+=car.load
		if car.blocked or car.has("road_hold"):
			waiting+=1
			if focused and hold=="":hold=car.status
		elif car.mode in ["out","return"]:moving+=1
	var room:int=window.get("free",0)
	var held:int=assigned.get(selected,0) if selected else reserved
	var aboard:int=load if selected else freight
	var required:=maxi(1,ceili(window.get("capacity",0)*float(line.minimum)*.01))
	var stock:int=window.get("available",0)
	var shortfall:bool=held<aboard
	# Only an empty outward departure needs the scheduled minimum. A
	# returning Tern can travel empty even when origin stores are dry.
	if line.has("mixed"):
		held=aboard
		shortfall=false
	elif line.kind in ["terminal","station"] and line.item!="" and line.enabled and loading:
		if line.get("max_wait",0)>0:
			for car:Dictionary in cars:
				if car.mode!="home" or car.load or (selected and car.id!=selected):continue
				if d.Policy.remaining(line,car,false)<=0.:required=1
				elif car.has("wait_ticks") and hold=="":hold=car.status
		if stock<required or room<required:
			shortfall=true
			if hold=="":
				if stock<required:hold="Need %d at origin · %d available"%[required,stock]
				else:hold="Need %d receiving slots · %d free"%[required,room]
	elif not aboard and line.kind!="terminal":shortfall=item!="" and room==0
	if hold=="" and held<aboard:hold="Storage short · %d unreserved aboard"%(aboard-held)
	# An active charging cycle is progress. Keep a lost feed, an occupied
	# road and a reservation shortfall visible as faults.
	var blocked:=hold!="" or shortfall or unpowered
	if hold=="":hold=charging
	var split:bool=not selected and freight>0 and (returning>0 or line.has("return_item"))
	var roles:=["Origin","Receiver"]
	if recalled:roles=["Home","Turnaround"]
	elif back:roles=["Receiver","Pickup"]
	elif split:roles=["Home","Far stop"]
	elif vehicle.get("mode")=="return":roles=["Home","Far stop"]
	return {"cars":cars,"moving":moving,"waiting":waiting,"stock":stock,"room":room,
			"roles":roles,"hold":hold,"required":required,"loading":loading,
			"blocked":blocked,"aboard":aboard,"back":back,"item":item,"held":held,
			"split":split,"returning":returning,"recalled":recalled}

static func _trace(b,r:Rect2,line:Dictionary,data:Dictionary,selected:int,summary:bool)->void:
	b.draw_rect(r,D.DARK)
	var d=b.w.freight.transit
	var mid:=r.get_center()
	var width:=r.size.x
	var x:=r.position.x+125.
	var start:=Vector2(x+10.,mid.y+3.)
	var end:=Vector2(r.end.x-135.,start.y)
	var axis:=end.x-start.x
	var kind:String=line.kind
	var cargo:String=b.w.item(data.item) if data.item!="" else "Passengers"
	if line.has("mixed"):cargo="Container" if line.mixed.box else "Mixed freight"
	var label:="Line %03d    /    "%line.id+cargo
	if summary:label="Line %03d · %d/%d moving"%[line.id,data.moving,data.cars.size()]
	S.fit(b,Vector2(mid.x,r.position.y+31.),label,22,width-319.,S.SHELL,b.strong,.5)
	var length:="%.0f m"%line.length if line.length<1000. else "%.2f km"%(line.length*.001)
	var schedule:="Paused" if not line.enabled else "%d s spacing"%line.interval
	S.fit(b,Vector2(mid.x,r.end.y-29.),length+"   ·   "+schedule,20,width-340.,S.SECOND,null,.5)
	# Every tenth of the line is a tick, independent of terrain grade.
	b.line(start,end,S.KEY,12.)
	b.line(start,end,S.SECOND if line.enabled else S.RIM,2.5)
	for j in range(1,10):
		var p:=start+Vector2.RIGHT*axis*j*.1
		b.line(p-Vector2(0.,5.),p+Vector2(0.,5.),S.SECOND,1.6)
	for i in 2:
		var id:int=line.a if i==0 else line.b
		var x2:=r.position.x+76. if not i else r.end.x-76.
		var side:=Vector2(x2,start.y)
		var lit:bool=b.w.works.power(id)
		var image:=minf(99.,r.size.y-74.)
		var box:=Rect2(side-Vector2.ONE*image*.5,Vector2.ONE*image)
		S.Prints.draw(b,kind,box)
		var name:String=data.roles[i]
		b.copy(Vector2(x2,r.position.y+30.),name,20,D.SILVER,b.strong,.5)
		var bottom:=Vector2(x2,r.end.y-29.)
		var title:String=d.w.works.sites.get(id,{}).get("label","%s %03d"%[d.CLASS[kind],id])
		S.fit(b,bottom,title,22,187.,S.READY if lit else S.LACK,D.TITLE,.5)
		var anchor:=start if i==0 else end
		b.draw_circle(anchor,6.,S.READY if lit else S.LACK,true,-1.,true)
	var groups:=[]
	for v in data.cars:
		var at:=start+Vector2.RIGHT*axis*clampf(v.s/maxf(1.,line.length),0.,1.)
		var group:Dictionary={}
		for existing in groups:
			if absf(existing.at.x-at.x)<42.:
				group=existing
				break
		if group.is_empty():
			group={"at":at,"id":v.id,"n":0,"blocked":false,"dir":v.mode=="return" or v.has("return_item")}
			groups.append(group)
		if v.id==selected:group.id=selected
		group.n+=1
		group.blocked=group.blocked or v.blocked or v.has("road_hold")
	for g in groups:
		var at:Vector2=g.at
		var colour:=S.LACK if g.blocked else (S.SHELL if line.enabled else S.MUTED)
		if selected==g.id:
			b.draw_circle(at,24.,S.ACCENT,true,-1.,true)
			if not g.blocked:colour=S.FOCUS
		b.draw_circle(at,20.,S.DEEP,true,-1.,true)
		b.draw_circle(at,16.,colour,true,-1.,true)
		if g.n>1:b.copy(at,str(g.n),19,S.DEEP,b.strong,.5)
		else:b.chevron(at,Vector2.LEFT if g.dir else Vector2.RIGHT,7.,S.DEEP,3.)

static func _figures(b,r:Rect2,line:Dictionary,data:Dictionary)->void:
	var labels:=["At origin","Aboard","Free at receiver"]
	if not data.aboard and data.roles[0]=="Home":labels=["Stock at home","Aboard","Free at far stop"]
	var values:=[str(data.stock),str(data.aboard),str(data.room)]
	var inks:=[D.INK if data.stock else D.RED,D.INK,D.GREEN if data.room else D.RED]
	if data.aboard:
		if data.split:
			labels=["Outward load","Homeward load","Reserved slots"]
			values[0]=str(data.aboard-data.returning)
			values[1]=str(data.returning)
		elif data.recalled:labels=["Left at origin","Recalled load","Reserved at home"]
		elif data.back:labels=["Left at pickup","Aboard","Reserved at home"]
		else:labels=["Left at origin","Aboard","Reserved at receiver"]
		inks[0]=D.INK
		values[2]="%d / %d"%[data.held,data.aboard]
		inks[2]=D.GREEN if data.held>=data.aboard else D.RED
	elif line.kind=="terminal" and line.enabled and data.loading:
		labels[1]="Aboard / minimum"
		values[1]="0 / %d"%data.required
		inks[0]=D.RED if data.stock<data.required else D.INK
		inks[2]=D.RED if data.room<data.required else D.GREEN
	if line.has("mixed"):
		labels=["Freight aboard","Delivered","Returned"]
		values=[str(data.aboard),str(line.delivered),str(b.w.net.total(line.get("returned",{})))]
		inks=[D.INK,D.GREEN,D.GREEN]
	elif line.item=="":
		labels=["Trains","Moving","Rides"]
		values=[str(data.cars.size()),str(data.moving),str(line.get("passengers",0))]
		inks=[D.INK,D.INK,D.GREEN]
	var width:=r.size.x/3.
	for i in 3:
		var mid:=Vector2(r.position.x+width*(i+.5),r.get_center().y)
		var p:=mid-Vector2(0.,16.)
		D.fit(b,p,labels[i],20,width-14.,D.NOTE,null,.5)
		D.fit(b,p+Vector2.DOWN*33.,values[i],31,width-14.,inks[i],D.TITLE,.5)
		if i:
			var a:=Vector2(mid.x-width*.5,r.position.y+6.)
			b.line(a,a+Vector2.DOWN*(r.size.y-12.),D.RULE,1.7)
	D.rule(b,Vector2(r.position.x,r.end.y+2.),r.size.x,D.RULE)

# Values belong to the row's snapshot. Background production must not
# change the quantities on the right before the list itself updates.
static func _cargo(b,r:Rect2,e:Dictionary)->void:
	var job:Dictionary=e.details
	var target:=job.has("to_id")
	var dispatch=b.w.freight.transit
	var origin:String=dispatch.label(job.from_id)
	var header:String="Pickup   /   "+origin
	var title:String=e.name
	var state:String=e.note
	var active:bool=job.available>0
	if target:
		active=job.ready>0
		header=origin+"   to   "+e.name+"    ·    "+e.note
		title=b.w.item(job.cargo)
		state="Cargo available" if active else job.issue
	var tint:=D.GREEN if active else D.RED
	D.heading(b,r,header,title,state,tint)
	var area:=r.grow_individual(0,-139.,0,0)
	var height:=clampf(area.size.y*.56,184.,356.)
	var image:=Rect2(area.position,Vector2(area.size.x*.44,height))
	Art.study(b,image,job.cargo)
	var base:=Vector2(image.end.x+23.,image.position.y)
	var width:=area.end.x-base.x
	var step:=minf(83.,height*.267)
	base.y+=(height-2.*step)*.5
	Waybill._field(b,base,width,"At pickup" if target else "Available",str(job.available),D.INK if job.available else D.RED)
	var detail:String=e.description
	if target:
		Waybill._field(b,base+Vector2.DOWN*step,width,"Free at delivery",str(job.free),D.INK if job.free else D.RED)
		Waybill._field(b,base+Vector2.DOWN*step*2.,width,"Can load","%d / %d"%[job.ready,job.capacity],tint)
		detail=job.path if job.note=="" else job.note+"\n\n"+job.path
	else:
		Waybill._field(b,base+Vector2.DOWN*step,width,"Offline",str(job.offline),D.RED if job.offline else D.NOTE)
		Waybill._field(b,base+Vector2.DOWN*step*2.,width,"Vehicle limit",str(job.capacity),D.INK)
	var text:=area.grow_individual(0,-height-9.,0,0)
	D.rule(b,text.position,text.size.x)
	D.note(b,text.grow_individual(0,-20.,0,0),detail,24,D.INK)


static func _stop(b,r:Rect2,e:Dictionary,site:Dictionary)->void:
	var w:Node=b.w
	var interlock:bool=site.kind=="signal"
	var live:bool=w.freight.transit.signal_owner(site.id)==0 if interlock else w.works.power(site.id)
	D.heading(b,r,e.note,e.name,e.readout,D.GREEN if live else D.RED)
	var side:=minf(325.,r.size.y*.38)
	var image:=Rect2(r.position+Vector2.DOWN*143.,Vector2.ONE*side)
	D.Prints.draw(b,site.kind,image)
	var p:=Vector2(image.end.x+32.,image.position.y+side*.27)
	var width:=r.end.x-p.x
	var position:Vector3=site.pos
	var status:="Clear" if live else "Reserved"
	if not interlock:status="Powered" if live else "Offline"
	D.fit(b,p,status,39,width,D.GREEN if live else D.RED,D.TITLE)
	D.fit(b,p+Vector2(0,side*.23),"East  %+.0f m     /     North  %+.0f m"%[position.x,-position.z],24,width,D.INK)
	D.fit(b,p+Vector2(0,side*.423),"Elevation  %+.0f m"%position.y,23,width,D.NOTE)
	var area:=r.grow_individual(0,-side-171.,0,0)
	D.rule(b,area.position,area.size.x)
	D.note(b,area.grow_individual(0,-25.,0,0),e.description,23,D.INK)

static func alignment(b,r:Rect2)->void:
	# Use spare space below a short service list for the driven bends. A long
	# list always has priority and keeps the same row and scrollbar geometry.
	if r.size.y<245. or b.context.has("stage") or b.context.has("confirm"):return
	var e:Dictionary=b.current()
	var d=b.w.freight.transit
	var line:Dictionary=d.lines.get(Links.service(b,e),{})
	if line.is_empty() or line.path.size()<2:return
	if not e.has("_track"):
		var points:=PackedVector2Array()
		var stride:=maxi(1,ceili(line.path.size()/220.))
		for i in range(0,line.path.size()-1,stride):
			var p:Vector3=line.path[i]
			points.append(Vector2(p.x,p.z))
		var z:Vector3=line.path[line.path.size()-1]
		points.append(Vector2(z.x,z.z))
		var bounds:=Rect2(points[0],Vector2.ZERO)
		for v in points:bounds=bounds.expand(v)
		e._track={"points":points,"bounds":bounds}
	var bounds:Rect2=e._track.bounds
	var track:PackedVector2Array=e._track.points
	var tile:=r
	var plot:=tile.grow_individual(-29.,-62.,-29.,-31.)
	var scale:=minf((plot.size.x-76.)/maxf(1.,bounds.size.x),(plot.size.y-64.)/maxf(1.,bounds.size.y))
	var offset:=plot.get_center()-bounds.get_center()*scale
	var path:=Transform2D(0.,Vector2.ONE*scale,0.,offset)*track
	D.rule(b,tile.position,tile.size.x,D.STEEL)
	S.reticle(b,plot,38.)
	var label:String={"terminal":"Tern service road","station":"Rail alignment","hopper":"Flight path"}.get(line.kind,"Alignment")
	var cars:Array=d.vehicles(line.id)
	var paired:bool=d.Returns.paired(line,cars)
	D.fit(b,tile.position+Vector2(10.,29.),label,27,tile.size.x-180.,D.LIGHT,D.TITLE)
	var code:="LINE %03d"%line.id
	b.copy(Vector2(tile.end.x-22.,tile.position.y+29.),("↔   " if paired else "")+code,19,S.MUTED,b.SMALL,1.)
	var north:=Vector2(plot.end.x-13.,plot.position.y+29.)
	b.chevron(north-Vector2(0,11.),Vector2.UP,7.,S.SHELL,2.5)
	b.copy(north+Vector2.DOWN*11.,"N",17,S.SHELL,b.SMALL,.5)
	b.draw_polyline(path,S.DEEP,9.,true)
	b.draw_polyline(path,S.ACCENT,4.,true)
	if line.kind=="station" and not line.via.is_empty():
		var held:=0
		for id in line.via:
			if not d.stops.has(id):continue
			var location:Vector3=d.stops[id].pos
			var at:=offset+Vector2(location.x,location.z)*scale
			if not plot.has_point(at):continue
			b.draw_circle(at,13.,S.DEEP,true,-1.,true)
			if d.signal_owner(id):
				b.line(at-Vector2(7.,0.),at+Vector2(7.,0.),S.LACK,5.)
				held+=1
			else:b.chevron(at,Vector2.UP,7.,S.READY,2.8)
		var legend:="%d signal%s   ·   %d held"%[line.via.size(),"" if line.via.size()==1 else "s",held]
		b.copy(tile.end-Vector2(32.,19.),legend,18,S.SECOND,null,1.)
	elif path.size()>2:
		var i:=floori(path.size()*.5)
		var direction:=(path[i+1]-path[i-1]).normalized()
		if paired:
			for sign_dir in [-1.,1.]:
				var marker:Vector2=path[i]+direction*sign_dir*12.
				b.draw_circle(marker,14.,S.DEEP,true,-1.,true)
				b.chevron(marker,direction*sign_dir,8.,S.SHELL if sign_dir<0. else S.ACCENT,3.)
		else:
			b.draw_circle(path[i],14.,S.DEEP,true,-1.,true)
			b.chevron(path[i],direction,8.,S.ACCENT,3.)
	for car in cars:
		if car.mode not in ["out","return"]:continue
		var position:Vector3=d.pose(car.id).origin
		var dot:=offset+Vector2(position.x,position.z)*scale
		if not plot.has_point(dot):continue
		b.draw_circle(dot,10.,S.DEEP,true,-1.,true)
		b.draw_circle(dot,6.,S.LACK if car.blocked or car.has("road_hold") else S.READY,true,-1.,true)
	for i in 2:
		var at:=path[0] if i==0 else path[path.size()-1]
		var number:int=line.a if i==0 else line.b
		var source:bool=e.id=="stop/"+str(number)
		b.draw_circle(at,27.,S.DEEP,true,-1.,true)
		b.draw_circle(at,23.,S.ACCENT if source else S.SHELL,true,-1.,true)
		S.fit(b,at,str(number),19,40.,S.DEEP,b.strong,.5,15)
	for m in [2000,1000,500,200,100,50,20,10,5,2,1]:
		var extent:float=m*scale
		if extent>plot.size.x*.23:continue
		var anchor:=Vector2(plot.position.x+16.,tile.end.y-19.)
		b.line(anchor,anchor+Vector2.RIGHT*extent,S.SHELL,2.)
		for i in 2:
			var p:=anchor+Vector2.RIGHT*extent*i
			b.line(p-Vector2.DOWN*5.,p+Vector2.DOWN*5.,S.SHELL,2.)
		b.copy(anchor+Vector2(extent+12.,0.),"%d m"%m,18,S.SHELL)
		break
