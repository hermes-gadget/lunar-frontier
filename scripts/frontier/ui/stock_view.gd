extends RefCounted
## A source is a place. The finder quotes loose stock and active jobs
## separately. A compass bearing is horizontal; the range includes height.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Locate:=preload("res://scripts/frontier/ui/locator.gd")
const Compass:=preload("res://scripts/frontier/geo/sounding.gd")

static func draw(b,r:Rect2,e:Dictionary)->bool:
	match b.page:
		"locator","inputs":
			if not e.details.has("stored"):return false
			_stock(b,r,e)
		"sources":_site(b,r,e)
		"trace":
			if not e.details.has("path"):return false
			_trace(b,r,e)
		_:return false
	return true

static func _stock(b,r:Rect2,e:Dictionary)->void:
	var data:Dictionary=e.details
	var queue:=data.has("required")
	var status:String=e.readout.capitalize() if queue else "%d in stores"%data.stored
	D.heading(b,r,"Outstanding ingredients" if queue else "Stock finder",e.name,status,F.S.lamps(b,e,true))
	var side:=minf(r.size.y*.34,r.size.x*.405)
	var box:=Rect2(r.position+Vector2.DOWN*148.,Vector2.ONE*side)
	Art.study(b,box,e.id)
	var text:=Vector2(box.end.x+33.,box.get_center().y)
	var qty:=int(data.stored)+int(data.carried)
	var caption:="1 unit" if qty==1 else "%d units"%qty
	if queue:caption="%d needed"%data.required
	var width:=r.end.x-text.x
	D.fit(b,text-Vector2(0,side*.202),caption,46,width,D.INK,D.TITLE)
	D.fit(b,text,"%s each"%("%.2f kg"%b.w.net.items[e.id].kg),24,width,D.NOTE)
	var context:="Stored at %d locations"%data.get("places",0)
	if data.get("places",0)==1:context="Stored at one location"
	if queue:context="%d still to supply"%data.short if data.short else "Available to collect"
	D.fit(b,text+Vector2(0,side*.178),context,24,width,D.RED if queue and data.short else D.NOTE,b.strong)
	var top:=box.end.y+24.
	var cells:=Rect2(r.position.x,top,r.size.x,92.)
	D.rule(b,cells.position,cells.size.x)
	var foot:=Vector2(cells.position.x,cells.end.y)
	D.rule(b,foot,cells.size.x)
	for i in 3:
		var name:String=["Carried","Free to collect" if queue else "In storage","Short" if queue else "Combined mass"][i]
		var value:String=[str(data.carried),str(data.stored),str(data.get("short",0)) if queue else "%.1f kg"%(qty*b.w.net.items[e.id].kg)][i]
		var ink:=D.RED if i==2 and queue and data.short else D.INK
		var p:=Vector2(cells.position.x+cells.size.x*(i+.5)/3.,top+26.)
		D.fit(b,p,name,21,cells.size.x*.31,D.NOTE,b.strong,.5)
		D.fit(b,p+Vector2(0,38.),value,32,cells.size.x*.31,ink,D.TITLE,.5)
	var area:=r.grow_individual(0,r.position.y-foot.y-26.,0,0)
	if queue:
		D.note(b,area,e.description,22,D.INK)
		return
	var nearest:int=data.nearest
	if Locate._present(b.w,nearest):
		var direction:Vector3=Locate._position(b.w,nearest)-b.w.actor.position
		D.fit(b,area.position+Vector2(0,16),"Nearest    /    %s %s"%[Locate._title(b.w,nearest),Locate.Readouts.source_number(b.w,nearest)],25,area.size.x,D.INK,b.strong)
		_bearing(b,area.grow_individual(0,-44.,0,0),direction)
	else:D.note(b,area,"The nearest source has moved. Refresh the list to get another bearing.")

static func _bearing(b,r:Rect2,delta:Vector3)->void:
	var yaw:=Compass.bearing(delta)
	var rad:=deg_to_rad(yaw)
	var step:=Vector2(sin(rad),-cos(rad))
	var dim:=minf(139.,r.size.y)
	var c:=Vector2(r.position.x+dim*.56,r.position.y+dim*.5)
	var radius:=dim*.416
	b.draw_arc(c,radius,0,TAU,90,D.RULE,2.,true)
	for i in 32:
		var axis:=Vector2.from_angle(i*TAU/32.)
		var length:=radius*(.19 if i%8==0 else .1 if i%4==0 else .05)
		b.draw_line(c+axis*(radius-length),c+axis*radius,D.INK if i%8==0 else D.NOTE,1.5,true)
	var horizontal:=Vector2(delta.x,delta.z).length()
	if horizontal>.25:
		var v:=step.orthogonal()*radius*.163
		var p:=c+step*radius*.84
		b.draw_colored_polygon(PackedVector2Array([p,c+v,c-step*radius*.25,c-v]),D.ORANGE)
		b.draw_colored_polygon(PackedVector2Array([c-step*radius*.76,c+v,c-step*radius*.21,c-v]),D.INK)
	else:b.draw_circle(c,7.,D.ORANGE)
	b.copy(c+Vector2(0,-radius-3.),"N",19,D.INK,b.strong,.5)
	var x:=c.x+radius+26.
	var width:=r.end.x-x
	var azimuth:="%03d°    /    "%yaw if horizontal>.25 else ""
	D.fit(b,Vector2(x,c.y-17.),azimuth+Compass.distance(delta.length()),32,width,D.INK,D.TITLE)
	var climb:="Same level" if absf(delta.y)<.6 else "%.1f m %s"%[absf(delta.y),"higher" if delta.y>0. else "lower"]
	D.fit(b,Vector2(x,c.y+22.),climb,22,width,D.NOTE)

static func _site(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var data:Dictionary=e.details
	var key:String=b.context.item
	var job:bool=data.has("job")
	var stage:=r.grow_individual(0,-148.,0,0)
	if not data.has("site"):
		if data.has("alternative"):
			D.heading(b,r,e.note,e.name)
			var icon:=Rect2(stage.position,Vector2(stage.size.x,stage.size.y*.54))
			Art.study(b,icon,key)
			D.note(b,stage.grow_individual(0,-icon.size.y-32.,0,0),w.item(key)+"\n\n"+e.description,23,D.INK)
			return
		var pack:bool=data.has("carried")
		D.heading(b,r,"Field pack" if pack else "Stock finder",w.item(key),e.readout if pack else "No stock",D.GREEN if pack else D.RED)
		var h:=stage.size.y*.56
		Art.study(b,Rect2(stage.position,Vector2(stage.size.x,h)),key)
		var body:=stage.grow_individual(0,-h-32.,0,0)
		if pack:
			D.fit(b,body.position+Vector2(0,19),"%d carried    /    %d stored elsewhere"%[data.carried,data.loose],31,body.size.x,D.INK,D.TITLE)
			body=body.grow_individual(0,-65.,0,0)
		D.note(b,body,e.description,23,D.INK)
		return
	var delta:Vector3=data.pos-w.actor.position
	var info:=("Station " if job else "Location ")+Locate.Readouts.source_number(w,data.site)
	var distance:=Compass.distance(delta.length())
	D.heading(b,r,info,e.name,distance)
	var half:=r.size.x*.416
	var h:=minf(stage.size.y*.375,half)
	var device:=Rect2(stage.position,Vector2(half,h))
	if data.kind=="case":Art.study(b,device,key)
	else:D.Prints.draw(b,data.kind,device.grow(-5.))
	var x:=stage.position.x+half+28.
	var caption:=Vector2(x,device.get_center().y)
	var width:=r.end.x-x
	D.fit(b,caption-Vector2(0,h*.244),w.item(key),30,width,D.INK,D.TITLE)
	var qty:="%d per cycle"%data.job.units if job else "× %d"%data.qty
	D.fit(b,caption,qty,44,width,D.INK,D.TITLE)
	var notes:="Collect on site"
	if job:notes=data.job.status
	elif data.fluid:notes="Sealed case" if data.kind=="case" else "Pipe connection"
	elif e.verb=="Open cargo":
		var fit:int=w.pilot.room(key)
		notes="Within reach" if fit>=data.qty else "Pack full" if fit==0 else "Pack fits %d of %d"%[fit,data.qty]
	var caution:=false
	if not job:
		var source:Dictionary=data.source
		if source.secured:notes="Secured for flight"
		elif source.counted:notes="Already counted"
		elif source.held:notes="%d free   ·   %d committed"%[source.available,source.held]
		elif data.need:
			notes="%d needed   ·   %d here"%[data.need,data.qty]
			if not data.fluid and w.pilot.room(key)==0:notes="Pack full   ·   Free space first"
		if source.offline and not source.secured:notes="Offline   ·   "+notes
		caution=source.offline or source.secured or source.held>0 or source.counted
	D.fit(b,caption+Vector2(0,h*.23),notes,22,width,D.RED if caution else F.S.lamps(b,e,true),b.strong)
	var y:=device.end.y+26.
	var nav:=Rect2(stage.position.x,y,r.size.x,clampf(stage.size.y*.264,112.,177.))
	D.rule(b,nav.position,nav.size.x)
	_bearing(b,nav.grow_individual(0,-18.,-nav.size.x*.38,-10.),delta)
	var g:=Vector2(r.end.x,nav.get_center().y-20.)
	b.copy(g,"East  %+.0f m"%data.pos.x,24,D.NOTE,b.strong,1.)
	b.copy(g+Vector2(0,41.),"North  %+.0f m"%-data.pos.z,24,D.NOTE,b.strong,1.)
	var body:=stage.grow_individual(0,stage.position.y-nav.end.y,0,0)
	D.rule(b,body.position,body.size.x)
	var hint:String=e.description.substr(e.description.find("\n\n")+2)
	if not job:
		var summary:="%.1f kg here    /    %d across listed locations"%[w.net.items[key].kg*data.qty,data.loose]
		if data.need:
			var short:=maxi(0,data.need-data.free)
			summary="%d needed   ·   %d free across listed locations"%[data.need,data.free]
			if short:summary+="   ·   %d short"%short
			if data.source.available and not data.fluid:
				var fit:int=w.pilot.room(key)
				if fit<mini(data.need,data.source.available):hint="Pack fits %d now. Free space or make another trip.\n"%fit+hint
		hint=summary+"\n"+hint
	D.note(b,body.grow_individual(0,-20.,0,0),hint,23,D.INK)

static func _trace(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var data:Dictionary=e.details
	var net=w.net
	var target:int=data.focus
	var steps:Array=[data.start]
	var route:="%03d"%data.start
	for link in data.path:
		if link not in net.links:
			D.heading(b,r,e.note,e.name,"Route changed")
			D.note(b,r.grow_individual(0,-148.,0,0),"Reopen the supply trace to follow the current connections.")
			return
		var id:int=net.links[link].b
		steps.append(id)
		route+=" → %03d"%id
	var key:String=e.id
	var pipe:bool=net.items[key].fluid
	var ink:=F.S.lamps(b,e,true)
	D.heading(b,r,e.note,e.name,Compass.distance(data.length) if not data.path.is_empty() else "Local")
	var area:=r.grow_individual(0,-150.,0,0)
	var h:=minf(area.size.y*.451,257.)
	var chart:=Rect2(area.position,Vector2(area.size.x,h))
	var n:=steps.size()
	var selected:=steps.find(target)
	var first:=clampi(selected-1,0,maxi(0,n-4))
	var count:=mini(4,n)
	var width:=chart.size.x/count
	var axis:=chart.get_center().y-31.
	for i in count:
		var pos:int=first+i
		var uid:int=steps[pos]
		var m:Dictionary=net.machines[uid]
		var centre:=Vector2(chart.position.x+width*(i+.5),axis)
		var side:=minf(h-78.,width*.761)
		var box:=Rect2(centre-Vector2.ONE*side*.5,Vector2.ONE*side)
		D.Prints.draw(b,m.kind,box)
		var label:=Vector2(centre.x,box.end.y+19.)
		D.fit(b,label,Locate._title(w,uid),22,width-18.,D.INK,D.TITLE,.5,16)
		var colour:=ink if target==uid else D.NOTE
		b.copy(label+Vector2(0,30.),"%03d"%uid,22,colour,b.strong,.5)
		if target==uid:
			D.rule(b,Vector2(label.x-35.,label.y+48.),70.,ink,5.)
		if i<count-1:
			var at:=centre+Vector2(width*.5,0)
			D.Marks.draw(b,"forward",Rect2(at-Vector2(17.,17.),Vector2.ONE*34.),D.GREEN)
	var p:=Vector2(area.position.x,chart.end.y+24.)
	D.rule(b,p,area.size.x)
	var note:="%s    /    %03d"%[data.reason,target]
	D.fit(b,p+Vector2(0.,44.),note,34,area.size.x,ink,D.TITLE)
	var path:="" if data.path.is_empty() else ("\n\nPipe    /    " if pipe else "\n\nBelt    /    ")+route
	D.note(b,area.grow_individual(0,-h-112.,0,0),data.advice+path,23,D.INK)
