extends RefCounted
## A linear diagram of the selected service. Its axis is distance along
## the recorded alignment. Room is the dispatcher's value after reserving
## space for vehicles already carrying cargo to the receiving stores.
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const Links:=preload("res://scripts/frontier/ui/inspection_links.gd")

static func picture(b,id:String)->Array:
	if b.context.has("stage"):return []
	var d=b.w.freight.transit
	var path:=id.get_slice("/",0)
	var uid:=int(id.get_slice("/",1))
	if path=="stop" and d.stops.has(uid):return ["design",d.stops[uid].kind]
	if path=="goods" and id.get_slice("/",1)!="":return ["item",id.get_slice("/",1)]
	if path=="line" and d.lines.has(uid):
		var l:Dictionary=d.lines[uid]
		return ["item",l.item] if l.item!="" else ["mark","crew"]
	var icons:={"car":"vehicles","add":"more","enabled":"switch","interval":"pace",
		"charger":"battery","minimum":"limits","replace":"links","recall":"back",
		"retire":"dismantle","new":"more","kit":"craft","feed":"power","call":"signal"}
	if path in icons:return ["mark",icons[path]]
	return []

static func draw(b,r:Rect2,e:Dictionary,notes:Callable)->bool:
	if b.page!="dispatch" or b.context.has("stage") or b.context.has("confirm"):return false
	var d=b.w.freight.transit
	var stop:bool=e.id.begins_with("stop/")
	var service:=Links.service(b,e)
	if not service or not service in d.lines:
		if stop and d.stops.has(int(e.id.get_slice("/",1))):
			_stop(b,r,e,d.stops[int(e.id.get_slice("/",1))],notes)
			return true
		return false
	var line:Dictionary=d.lines[service]
	if not d.stops.has(line.a) or not d.stops.has(line.b):return false
	if not e.has("_route"):e._route=_snapshot(b,line)
	var snapshot:Dictionary=e._route
	var selected:int=int(e.id.get_slice("/",1)) if e.id.begins_with("car/") else 0
	var header:=r.position
	var mark:=Rect2(header,Vector2(84.,84.))
	if stop:S.Prints.draw(b,line.kind,mark)
	elif line.item!="":S.Parts.draw(b,line.item,mark)
	else:S.Marks.draw(b,"crew",mark.grow(-10.),S.SHELL)
	var ink:=S.SECOND
	if stop:ink=S.READY if b.w.works.power(int(e.id.get_slice("/",1))) else S.LACK
	elif (selected or e.id.begins_with("line/")) and snapshot.blocked:ink=S.LACK
	var tag_width:float=minf(r.size.x*.31,b.measure(e.readout,21,b.strong)+12.) if e.readout!="" else 0.
	var text:=header+Vector2(103.,22.)
	S.fit(b,text,e.name,31,r.size.x-105.-tag_width,S.TEXT,b.strong)
	S.fit(b,Vector2(r.end.x,text.y),e.readout,21,tag_width,S.SHELL,b.strong,1.)
	S.fit(b,text+Vector2(0.,42.),e.note,23,r.size.x-112.,ink)
	var h:=clampf(r.size.y*.355,172.,244.)
	var rail:=Rect2(header+Vector2.DOWN*102.,Vector2(r.size.x,h))
	_trace(b,rail,line,snapshot,selected,e.id.begins_with("line/"))
	var counters:=Rect2(rail.position.x,rail.end.y+14.,rail.size.x,clampf(r.size.y*.127,61.,85.))
	_figures(b,counters,line,snapshot)
	var top:=counters.end.y+19.
	var info:=Rect2(r.position.x,top,r.size.x,r.end.y-top)
	var guidance:String=e.description
	if stop and snapshot.cars:
		var state:String=snapshot.cars[0].status
		guidance="%s    /    %s"%[d.label(line.a)+" → "+d.label(line.b),state]+"\n"+guidance
	notes.call(b,info,guidance)
	return true

static func _snapshot(b,line:Dictionary)->Dictionary:
	var d=b.w.freight.transit
	var cars:Array=d.vehicles(line.id)
	var waiting:=0
	var moving:=0
	var freight:=0
	for car in cars:
		freight+=car.load
		if car.blocked:waiting+=1
		elif car.mode in ["out","return"]:moving+=1
	var empty:bool=line.item==""
	var source:int=0 if empty else d.stock(line.a,line.item)
	var room:int=0 if empty else d.room(line.b,line.item)
	return {"cars":cars,"moving":moving,"waiting":waiting,"stock":source,"room":room,
			"blocked":waiting>0 or (not empty and room==0),"aboard":freight}

static func _trace(b,r:Rect2,line:Dictionary,data:Dictionary,selected:int,summary:bool)->void:
	S.window(b,r)
	var d=b.w.freight.transit
	var mid:=r.get_center()
	var width:=r.size.x
	var x:=r.position.x+125.
	var start:=Vector2(x+10.,mid.y+3.)
	var end:=Vector2(r.end.x-135.,start.y)
	var axis:=end.x-start.x
	var kind:String=line.kind
	var cargo:String=b.w.item(line.item) if line.item!="" else "Passengers"
	var label:="Line %03d    /    "%line.id+cargo
	if summary:label="%d of %d en route"%[data.moving,data.cars.size()]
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
		b.draw_rect(box,S.DEEP)
		S.Prints.draw(b,kind,box)
		b.copy(Vector2(x2,r.position.y+30.),"FROM" if i==0 else "TO",19,S.SECOND,b.SMALL,.5)
		var bottom:=Vector2(x2,r.end.y-29.)
		S.fit(b,bottom,d.label(id),22,141.,S.READY if lit else S.LACK,b.strong,.5)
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
			group={"at":at,"id":v.id,"n":0,"blocked":false,"dir":v.mode=="return"}
			groups.append(group)
		if v.id==selected:group.id=selected
		group.n+=1
		group.blocked=group.blocked or v.blocked
	for g in groups:
		var at:Vector2=g.at
		var colour:=S.LACK if g.blocked else (S.SHELL if line.enabled else S.MUTED)
		if selected==g.id:
			b.draw_circle(at,24.,S.ACCENT,true,-1.,true)
			colour=S.FOCUS
		b.draw_circle(at,20.,S.DEEP,true,-1.,true)
		b.draw_circle(at,16.,colour,true,-1.,true)
		if g.n>1:b.copy(at,str(g.n),19,S.DEEP,b.strong,.5)
		else:b.chevron(at,Vector2.LEFT if g.dir else Vector2.RIGHT,7.,S.DEEP,3.)

static func _figures(b,r:Rect2,line:Dictionary,data:Dictionary)->void:
	var labels:=["At origin","Aboard","Free at receiver"]
	var values:=[str(data.stock),str(data.aboard),str(data.room)]
	var inks:=[S.SHELL if data.stock else S.LACK,S.SHELL,S.READY if data.room else S.LACK]
	if line.item=="":
		labels=["Trains","Moving","Rides"]
		values=[str(data.cars.size()),str(data.moving),str(line.get("passengers",0))]
		inks=[S.SHELL,S.SHELL,S.READY]
	var width:=r.size.x/3.
	for i in 3:
		var mid:=Vector2(r.position.x+width*(i+.5),r.get_center().y)
		var p:=mid-Vector2(0.,16.)
		S.fit(b,p,labels[i],20,width-14.,S.SECOND,null,.5)
		S.fit(b,p+Vector2.DOWN*33.,values[i],27,width-14.,inks[i],b.strong,.5)
		if i:
			var a:=Vector2(mid.x-width*.5,r.position.y+6.)
			b.line(a,a+Vector2.DOWN*(r.size.y-12.),S.RIM,1.7)
	S.rule(b,Vector2(r.position.x,r.end.y+2.),r.size.x,S.RIM)

static func _stop(b,r:Rect2,e:Dictionary,site:Dictionary,notes:Callable)->void:
	var side:=minf(202.,r.size.y*.33)
	var box:=Rect2(r.position,Vector2.ONE*side)
	S.window(b,box)
	S.reticle(b,box,32.)
	S.Prints.draw(b,site.kind,box.grow(-4.))
	var p:=Vector2(box.end.x+27.,box.get_center().y)
	var w:=r.end.x-p.x
	S.fit(b,p-Vector2(0.,45.),e.name,31,w,S.TEXT,b.strong)
	S.fit(b,p,e.note,23,w,S.SECOND)
	S.fit(b,p+Vector2(0.,42.),e.readout,20,w,S.MUTED,b.SMALL)
	S.rule(b,r.position+Vector2.DOWN*(side+25.),r.size.x)
	notes.call(b,r.grow_individual(0,-side-53.,0,0),e.description)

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
	S.window(b,tile,S.BODY)
	S.reticle(b,plot,38.)
	var label:String={"terminal":"Recorded drive","station":"Rail alignment","hopper":"Flight path"}.get(line.kind,"Alignment")
	b.copy(tile.position+Vector2(22.,29.),label,23,S.SHELL,b.strong)
	b.copy(Vector2(tile.end.x-22.,tile.position.y+29.),"LINE %03d"%line.id,19,S.MUTED,b.SMALL,1.)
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
		b.draw_circle(path[i],14.,S.DEEP,true,-1.,true)
		b.chevron(path[i],direction,8.,S.ACCENT,3.)
	for car in d.vehicles(line.id):
		if car.mode not in ["out","return"]:continue
		var position:Vector3=d.pose(car.id).origin
		var dot:=offset+Vector2(position.x,position.z)*scale
		if not plot.has_point(dot):continue
		b.draw_circle(dot,10.,S.DEEP,true,-1.,true)
		b.draw_circle(dot,6.,S.READY,true,-1.,true)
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
