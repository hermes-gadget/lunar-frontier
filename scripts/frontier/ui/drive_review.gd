extends RefCounted
## Kestrel's load and recorder are available from the cab and on foot.
const Profile:=preload("res://scripts/frontier/transit/profile.gd")
const Gauge:=preload("res://scripts/vehicles/load_gauge.gd")

static func charge(f)->String:
	return "%.2f / %.0f kWh"%[f.energy*f.PACK_KWH,f.PACK_KWH]

static func trip(b)->void:
	var w=b.w
	var f=w.freight
	var deck:float=w.pilot.mass(f.cargo)
	var label:="Deck + trailer" if f.carrier else "Cargo deck"
	var power:=charge(f)
	var free:=Gauge.kg_text(maxf(0.,f.capacity()-deck))
	var onboard:="%s   %s / %.0f kg   ·   %s kg free\nTraction   %s"%[label,Gauge.kg_text(deck),f.capacity(),free,power]
	b.heading("Trip cargo","Kestrel    /    "+power,[],true)
	b.row("trip_deck",label,"%s / %.0f kg"%[Gauge.kg_text(deck),f.capacity()],
		onboard+"\n\nOnly cargo aboard counts toward this load. The field pack is separate. Depot counts cover 22 m around Kestrel.","Transfer" if not f.driving else "")
	var nearby:={}
	for src:Dictionary in w.works.sources(f.rover.position):
		if src.id in [1,f.vehicle]:continue
		for key in src.stock:nearby[key]=nearby.get(key,0)+src.stock[key]
	var keys:Array=f.cargo.keys()
	for stock:Dictionary in [w.pilot.cargo,nearby]:
		for key in stock:
			if key not in keys:keys.append(key)
	for key in keys:
		var n:int=f.cargo.get(key,0)
		var pack:int=w.pilot.cargo.get(key,0)
		var depot:int=nearby.get(key,0)
		if n+pack+depot==0:continue
		var note:="%d aboard   ·   %d pack   ·   %d depot"%[n,pack,depot]
		var body:="Aboard   %d × %s   /   %s\nField pack   %d\nDepots within 22 m   %d\n\n%s"%[
			n,w.item(key),Gauge.kg_text(n*w.net.items[key].kg),pack,depot,onboard]
		if key=="cell":body+="\nEach pack cell adds %.2f kWh when fitted."%f.CELL_KWH
		var place:=""
		if not n:place="Off board" if pack and depot else "Pack only" if pack else "Depot only"
		var take:bool=not f.driving and n>0
		var store:bool=not f.driving and pack>0
		b.row("trip_item/"+key,w.item(key),note,body,"Take" if take else "Store" if store else "",
			"Store" if take and store else "",place,b.TEXT,{"vehicle":f.vehicle,"take":take,"store":store})

# The trip is a review. Opening a stack never commits a transfer or falls
# through to a different material when one end has emptied.
static func transfer(b,k:String,aux:bool)->void:
	var w=b.w
	var id:int=b.subject()
	if w.freight.driving:return
	if not id or id!=w.freight.vehicle or not w.ops.within_reach(id):
		b.tip("Move closer to the parked Kestrel")
		return
	if k=="trip_deck":
		if not aux:b.child("transfer",{"id":id})
		return
	var row:Dictionary=b.current()
	if not k.begins_with("trip_item/") or row.get("id","")!=k:return
	var key:=k.trim_prefix("trip_item/")
	var quote:Dictionary=row.details
	var take:bool=quote.take and not aux
	if quote.vehicle!=id or (not take and not quote.store) or w.ops.stock(id if take else 1).get(key,0)<=0:
		b.tip("Cargo changed   ·   Review the load")
		return
	b.child("transfer",{"id":id})
	if b.page!="transfer" or b.subject()!=id:return
	if not take:b.change_tab(1-b.tab)
	for i in b.rows.size():
		if b.rows[i].id=="stack/"+key:
			b.choose(i)
			b._reveal()
			return
	b.back()
	b.tip("Cargo changed   ·   Review the load")

static func inspect(b)->void:
	var f=b.w.freight
	var stop:int=f.trail.size()-1
	if stop<1:return
	# The profile samples the interior but appends the last point directly.
	var road:Dictionary={}
	for sample:Vector3 in f.trail:
		if absf(sample.x)>8000. or absf(sample.z)>8000.:
			road={"error":"Outside the survey","road_fault":sample}
			break
	if road.is_empty():road=Profile.inspect_road(b.w,f.trail)
	var fault:String=road.get("error","")
	var point:Vector3=road.get("road_fault",Vector3.INF)
	if fault=="":
		var hit:Dictionary=f.transit.road_ahead(road,0.,false,road.length)
		if hit:
			fault="%s on road · park clear"%hit.name
			point=Profile.sample(road,hit.at)
	var index:=0
	var at:=-1.
	if point.is_finite():
		var nearest:Dictionary=f.trace._closest(point,0,stop,false)
		index=nearest.index
		at=nearest.s
	var span:=Vector2i(maxi(0,index-2),mini(stop,index+3))
	if f.stretch.active():span=Vector2i(f.stretch.first,f.stretch.last)
	var c:={"id":f.vehicle,"drive_review":true,"serial":f.trail_id,"span":span,"fault":fault,"point":point,"fault_at":at}
	if not f.stretch.trace.points.is_empty() and not f.recording:c.check=f.stretch.check(b.w,f.trail)
	b.child("vehicle",c)

static func _metres(f,i:int)->String:return "%.1f m"%f.trace.offsets[i]

static func _length(f,span:Vector2i)->String:
	return "%.1f m"%(f.trace.offsets[span.y]-f.trace.offsets[span.x])

static func _selector(b,f,span:Vector2i)->void:
	var end:bool=b.context.pick_end
	var start:int=span.x+1 if end else 0
	var limit:int=f.trail.size() if end else span.y
	b.heading("End marker" if end else "Start marker","Drive %02d    /    from recorded start"%f.trail_id,[],true)
	for i in range(start,limit):
		var p:Vector3=f.trail[i]
		var pair:=Vector2i(span.x,i) if end else Vector2i(i,span.y)
		var note:="E %+.0f   N %+.0f   H %+.1f m"%[p.x,-p.z,p.y]
		var detail:="Selected stretch   %s to %s\n%s"%[_metres(f,pair.x),_metres(f,pair.y),note]
		b.row("anchor/"+str(i),_metres(f,i),note,detail,"Set end" if end else "Set start","",_length(f,pair),b.TEXT,{"span":pair})

static func populate(b)->void:
	var f=b.w.freight
	var c:Dictionary=b.context
	var span:Vector2i=c.span
	if c.serial!=f.trail_id or span.y>=f.trail.size():
		b.heading("Drive changed","Kestrel",[],false)
		b.row("review_back","Return to Kestrel","","Reopen the current drive.","Back")
		return
	if c.has("pick_end"):
		_selector(b,f,span)
		return
	var cut=f.stretch
	var info:="Drive %02d    /    %s – %s"%[f.trail_id,_metres(f,span.x),_metres(f,span.y)]
	b.heading("Review stretch",info,[],false)
	if not cut.trace.points.is_empty():
		var hold:String=c.get("check","")
		var msg:="Original   %s   /   Re-drive   %s"%[_length(f,span),cut.trace.measure()]
		if f.recording:
			b.row("stretch_stop","Recording stretch",msg,"Stop within 3 m of the end marker. Review the joins before accepting.","Stop","Mark end","REC",b.WARN)
			return
		var desc:="Copper shows the re-drive. Accept to replace only the marked stretch. Services keep their roads."
		if hold!="":desc=hold+". The original drive is unchanged."
		b.row("stretch_apply","Replace stretch",msg,desc,"Accept" if hold=="" else "","Mark end","JOINED" if hold=="" else "ON HOLD",b.OKAY if hold=="" else b.WARN)
		var retry:String=cut.start_reason(f)
		b.row("stretch_again","Re-drive again",retry if retry!="" else "At the start","Record over the draft and mark the end. The original drive stays in place.","Re-drive" if retry=="" else "","Mark start")
	else:
		var issue:String=c.fault
		var detail:="Recorded ground and parked vehicles checked. Freight checks terminal approaches."
		if issue!="":
			detail=issue
			var at:float=c.get("fault_at",-1.)
			if at>=0.:
				var inside:bool=at>=f.trace.offsets[span.x] and at<=f.trace.offsets[span.y]
				detail+="\nNear %.1f m from start · %s selected stretch."%[at,"inside" if inside else "outside"]
		detail+="\nEditing Drive %02d leaves Tern roads unchanged."%f.trail_id
		b.row("stretch_check","Road inspection",issue if issue!="" else "Grade and road clear",
			detail,
			"Mark problem" if c.point.is_finite() else "Recheck","Recheck" if c.point.is_finite() else "","CHECK" if issue!="" else "",b.WARN if issue!="" else b.TEXT)
		b.row("stretch_first","Start marker",_metres(f,span.x),"Choose the first sample to keep at the join.","Choose","Mark start")
		b.row("stretch_last","End marker",_metres(f,span.y),"Choose where the new drive rejoins the original road.","Choose","Mark end")
		var reason:String=cut.start_reason(f,span.x)
		b.row("stretch_go","Re-drive stretch",_length(f,span),
			reason if reason!="" else "Record from here and mark the end. Stop within 3 m of that marker to review.",
			"Record" if reason=="" else "","Mark start","READY" if reason=="" else "ON HOLD",b.OKAY if reason=="" else b.WARN)
	b.row("stretch_drop","Keep original","Discard selection and draft","Leave the original drive and all Tern services unchanged.","Discard" if cut.active() else "Back")

static func _pin(b,index:int,end:bool)->void:
	b.w.pilot.pin={"name":"Re-drive end" if end else "Re-drive start","pos":b.w.freight.trail[index],"stretch":true}
	b.tip("Marked   /   "+b.w.pilot.pin.name)

static func invoke(b,k:String,aux:bool)->void:
	var f=b.w.freight
	var cut=f.stretch
	var c:Dictionary=b.context
	if c.serial!=f.trail_id or k=="review_back":
		b.back()
		return
	var span:Vector2i=c.span
	if k=="stretch_check":
		if aux or not c.point.is_finite():
			b.back()
			inspect(b)
		else:
			b.w.pilot.pin={"name":"Road inspection","pos":c.point}
			b.tip("Marked   /   road problem")
		return
	if k.begins_with("anchor/"):
		var pair:Vector2i=b.current().details.span
		c.review.span=pair
		cut.first=pair.x
		cut.last=pair.y
		b.query=""
		b.searching=false
		b.back()
		return
	if not aux and k in ["stretch_first","stretch_last"]:
		var selector:=c.duplicate()
		selector.pick_end=k=="stretch_last"
		selector.review=c
		b.child("vehicle",selector)
		b.choose((span.y-span.x-1) if selector.pick_end else span.x)
		return
	if aux or k in ["stretch_go","stretch_again"]:
		if not cut.active():
			cut.first=span.x
			cut.last=span.y
		if aux:
			var end:=k in ["stretch_last","stretch_stop","stretch_apply"]
			_pin(b,span.y if end else span.x,end)
			return
		var reason:String=cut.begin(f)
		if reason!="":
			b.tip(reason)
			return
		_pin(b,span.y,true)
		b.close()
		b.w.report("Recording stretch","Stop within 3 m of the end marker")
		return
	match k:
		"stretch_stop":
			f.record()
			c.check=cut.check(b.w,f.trail)
			b.rebuild()
			return
		"stretch_apply":
			var reason:String=cut.apply(f)
			if reason!="":
				c.check=reason
				b.tip(reason)
				b.rebuild()
				return
		"stretch_drop":cut.clear()
		_:return
	if b.w.pilot.pin.has("stretch"):b.w.pilot.pin={}
	b.back()
	b.tip("Drive updated · services unchanged" if k=="stretch_apply" else "Kept original drive")
