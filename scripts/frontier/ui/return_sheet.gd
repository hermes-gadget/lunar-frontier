extends RefCounted
## A two-leg waybill. Keep the home stop at the same end of both lines
## as on the fleet diagram. Counts describe a pickup made right now.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const COPPER:=Color("ffba80")

static func _track(b,r:Rect2,line:Dictionary,enabled:bool)->void:
	var d=b.w.freight.transit
	b.draw_rect(r,D.DARK)
	var span:=r.size.x*.36
	var centre:=r.get_center()
	for i in 2:
		var uid:int=line.a if not i else line.b
		var x:=r.position.x+23. if not i else r.end.x-23.
		var side:=Vector2(x,centre.y)
		var label:="HOME" if not i else "PICKUP"
		var ink:=D.MINT if b.w.works.power(uid) else COPPER
		D.fit(b,side-Vector2.DOWN*22.,label+"    /    %03d"%uid,20,span,ink,b.strong,float(i))
		D.fit(b,side+Vector2.DOWN*19.,d.label(uid),35,span,D.PAPER,D.TITLE,float(i))
	var half:=r.size.x*.09
	for i in 2:
		var ink:=D.SILVER if not i else COPPER if enabled else D.STEEL
		var dir:=Vector2.RIGHT if not i else Vector2.LEFT
		var a:=centre+Vector2.DOWN*(-16. if not i else 16.)
		var start:=a-dir*half
		var end:=a+dir*half
		b.draw_circle(start,5.,ink,true,-1.,true)
		b.line(start,end,ink,3.)
		b.chevron(end-dir*8.,dir,10.,ink,3.)

static func _field(b,p:Vector2,width:float,label:String,value:String,tint:Color)->void:
	D.fit(b,p,label,22,width*.61,D.NOTE)
	D.fit(b,p+Vector2.RIGHT*width,value,29,width*.38,tint,D.TITLE,1.)
	D.rule(b,p+Vector2.DOWN*22.,width,D.FAINT)

static func _advice(b,line:Dictionary,key:String,window:Dictionary,choosing:bool)->String:
	var d=b.w.freight.transit
	var aboard:={}
	var assigned:=0
	for v in d.vehicles(line.id):
		if v.has("return_item"):
			aboard[v.return_item]=int(aboard.get(v.return_item,0))+v.load
			if v.return_item==key:assigned+=window.assigned.get(v.id,0)
	window.aboard=aboard.get(key,0)
	window.reserved=assigned
	var note:=""
	if key=="":
		note="Stop future pickups at "+d.label(line.b)+". " if choosing else "Choose another product to collect at "+d.label(line.b)+". "
		note+="Outward deliveries keep their schedule."
	else:
		var store:="reservoir" if b.w.net.items[key].fluid else "depot"
		if window.destinations.is_empty():note="Power a %s within 22 m of home."%store
		elif window.aboard>assigned:note="Restore storage at home. Cargo that cannot unload stays aboard."
		elif window.aboard:
			note="Room for %d more on the next pickup."%window.free if window.free else "Home intake is fully reserved. Make space for the next pickup."
		elif not window.free:
			note="No room at home. Check intake limits and incoming cargo."
			if store=="depot":note+=" Limit the other goods at your home depot to leave space."
		elif not window.available:
			var site:int=d.offline_store(line.b,key,true)
			if site:
				var amount:int=b.w.net.machines[site].stock.get(key,0)
				note="Check power at %s %03d."%[store,site]
				if amount:note+=" %d stored there."%amount
			else:note="Stock a powered %s within 22 m of pickup."%store
		elif key==line.get("return_item","") and line.get("return_minimum",0)>0:
			note="Collect at least %d%% of a load."%line.return_minimum
			if line.get("return_wait",0)>0:note+=" Take what fits after %d s."%line.return_wait
			else:note+=" Return empty if short."
		else:note="Collect what fits on the way back. If stocks run out, the vehicle heads home empty."
		if line.kind=="terminal" and not window.aboard:note+=" The Tern charges for a full return before departure."
	if aboard and (choosing or not window.aboard):note+="\nAlready aboard   /   "+b.w.goods(aboard)+". This load stays with the vehicle."
	elif key!="" and not window.aboard:note+="\nChanges cancel pending pickups and apply from the next departure."
	return note

static func _rates(b,p:Vector2,width:float,line:Dictionary,cost:Dictionary,enabled:bool)->void:
	# Forecast a single vehicle. Average actual receipts across the entire
	# service, including all past manifests and pauses in the schedule.
	var d=b.w.freight.transit
	var minutes:float=maxf(1.,d.time-line.created)/60.
	var energy:float=cost.energy/3600. if line.kind=="terminal" else cost.energy
	var outward:float=line.delivered/minutes
	var home:float=b.w.net.total(line.get("returned",{}))/minutes
	var rows:=[
		["PER VEHICLE   /   FULL TRIP","OUTWARD","HOME"],
		["~%.3f kWh"%energy,"Up to %.1f/min"%cost.rate,"Up to %.1f/min"%cost.return_rate if enabled else "Empty"],
		["Line average since opening","%.1f/min"%outward,"%.1f/min"%home]]
	for i in rows.size():
		var base:=p+Vector2.DOWN*(24.+34.*i)
		var ink:=D.NOTE if i==0 else D.INK
		var size:=20 if i==0 else 23
		D.fit(b,base,rows[i][0],size,width*.43,ink,b.strong)
		for column in [1,2]:
			var edge:=base+Vector2.RIGHT*width*(.72 if column==1 else 1.)
			D.fit(b,edge,rows[i][column],size,width*.27,ink,b.strong,1.)
	D.rule(b,p+Vector2.DOWN*116.,width)

static func draw(b,r:Rect2,e:Dictionary,line:Dictionary)->void:
	var d=b.w.freight.transit
	var choosing:bool=e.id.begins_with("pickup/")
	var current:String=line.get("return_item","")
	var key:String=e.id.get_slice("/",1) if choosing else current
	var enabled:=key!=""
	var status:="Current" if key==current else "Preview"
	if not choosing:status=("Scheduled" if line.enabled else "Paused") if enabled else "Return empty"
	var header:String=d.CLASS[line.kind]+"   /   Line %03d"%line.id
	var title:String="Next pickup" if choosing and enabled else e.name
	D.heading(b,r,header,title,status,D.GREEN if enabled and line.enabled else D.NOTE)
	var body:=r.grow_individual(0,-138.,0,0)
	var lane:=Rect2(body.position,Vector2(body.size.x,clampf(body.size.y*.169,98.,132.)))
	_track(b,lane,line,enabled)
	var h:=clampf(body.size.y*.415,190.,346.)
	var image:=Rect2(lane.position+Vector2.DOWN*(lane.size.y+13.),Vector2(body.size.x*.435,h))
	var info:=Vector2(image.end.x+27.,image.position.y)
	var width:=body.end.x-info.x
	if not e.has("_pickup"):
		e._pickup=d.cargo_window(line.b,line.a,key,line.get("home_store",0) if key==current else 0) if enabled else {}
		e._advice=_advice(b,line,key,e._pickup,choosing)
		e._cost=d.running_cost(line,line.item,key) if line.kind=="terminal" else d.rail_cost(line,line.item,key)
	var window:Dictionary=e._pickup
	var label:String=b.w.item(key if enabled else line.item)
	D.fit(b,info+Vector2.DOWN*h*.143,label,42,width,D.INK,D.TITLE)
	if enabled:
		Art.study(b,image,key)
		_field(b,info+Vector2.DOWN*h*.37,width,"At pickup",str(window.available),D.INK)
		if window.aboard:
			_field(b,info+Vector2.DOWN*h*.59,width,"Travelling home",str(window.aboard),D.INK)
			_field(b,info+Vector2.DOWN*h*.81,width,"Reserved at home","%d / %d"%[window.reserved,window.aboard],D.GREEN if window.reserved>=window.aboard else D.RED)
		else:
			_field(b,info+Vector2.DOWN*h*.59,width,"Free at home",str(window.free),D.INK)
			_field(b,info+Vector2.DOWN*h*.81,width,"Ready to load","%d / %d"%[window.ready,window.capacity],D.GREEN if window.ready else D.RED)
	else:
		D.Prints.draw(b,line.kind,image.grow(-9.))
		_field(b,info+Vector2.DOWN*h*.37,width,"Outward capacity",str(d.capacity(line.kind,line.item)),D.INK)
		_field(b,info+Vector2.DOWN*h*.59,width,"Delivered out",str(line.delivered),D.INK)
		_field(b,info+Vector2.DOWN*h*.81,width,"Brought home",str(b.w.net.total(line.get("returned",{}))),D.INK)
	var band:=Vector2(body.position.x,image.end.y+7.)
	D.rule(b,band,body.size.x,D.INK,2.)
	_rates(b,band,body.size.x,line,e._cost,enabled)
	var notes:=band+Vector2.DOWN*137.
	D.note(b,Rect2(notes,body.end-notes),e._advice,23,D.INK)
