extends RefCounted
## Shared plate for the live atmosphere, a refit estimate and a construction
## outline. The survey never claims a projected seal is breathable.
const Geometry:=preload("res://scripts/frontier/ui/pressure_geometry.gd")
const Cut:=preload("res://scripts/frontier/ui/pressure_cutaway.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Recovery:=preload("res://scripts/frontier/hab/reclamation.gd")

static func section(b,mode:String,id:=0,scan:Dictionary={})->Geometry:
	var cache:Dictionary=b.context
	var stamp:=[mode,id,b.w.hab.revision]
	if mode=="refit":stamp.append(b.w.net.revision)
	if cache.get("section_stamp")!=stamp:
		var g:=Geometry.new()
		match mode:
			"live":g.live(b.w.hab,id)
			"refit":g.refit(b.w,scan)
			"plan":g.planned(b.w,cache)
		cache.section_stamp=stamp
		cache.section_cut=g
	return cache.section_cut

static func _count(n:int,noun:String)->String:
	return "%d %s%s"%[n,noun,"" if n==1 else "s"]

static func _size(g:Geometry)->String:
	var dims:=g.hall_size if g.hall_size!=Vector3.ZERO else g.bounds.size
	if dims.y==0.:return "%.0f × %.0f m"%[dims.x,dims.z]
	return "%.0f × %.0f × %.0f m"%[dims.x,dims.z,dims.y]

static func projected(b,r:Rect2)->bool:
	if b.context.mode!="air":return false
	var q:Dictionary=b.context.report
	if not q.rooms and not q.unmatched:return false
	var g:=section(b,"plan")
	var status:="Rated shell" if q.rated else "Vacuum"
	if g.gaps or g.crossings:status=_count(g.gaps.size(),"opening")+"    /    "+_count(g.crossings.size(),"crossing")
	elif not q.sealed:status="Open shell"
	b.draw_rect(r,Cut.FIELD)
	Cut.new().draw(b,r,g,false,false,_size(g)+"    /    "+status)
	return true

static func _state(h,id:int,info:Dictionary)->String:
	if info.leak!=null:return "Venting" if info.air>.001 else "Open shell"
	if not info.volume:return "No enclosure"
	if Recovery.selected(h,h._circuit(id)):return "Recovering" if info.air>.001 else "Vacuum hold"
	if not h._source(id):return "No supply" if info.air>.001 else "Vacuum"
	if not info.powered:return "No power"
	if info.commissioned:return "Breathable"
	if info.air<=.001:return "Vacuum"
	if info.pressure>=.92:return "Conditioning"
	if info.reserve<=info.lock_air+.001:return "Low air"
	return "Filling"

static func _readout(b,r:Rect2,title:String,value:String,detail:String,tint:Color)->void:
	var p:=r.position+Vector2.DOWN*r.size.y*.105
	D.fit(b,p,title,24,r.size.x,D.SILVER,b.strong)
	D.fit(b,r.position+Vector2.DOWN*r.size.y*.258,value,60,r.size.x,tint,D.TITLE)
	D.fit(b,r.position+Vector2.DOWN*r.size.y*.414,detail,24,r.size.x,D.LIGHT,b.strong)
	D.rule(b,r.position+Vector2.DOWN*r.size.y*.515,r.size.x,D.STEEL,2.)

static func _pairs(b,r:Rect2,rows:Array)->void:
	for i in rows.size():
		var y:=r.position.y+r.size.y*(.61+i*.144)
		var width:float=b.measure(rows[i][0],23,b.strong)
		b.copy(Vector2(r.position.x,y),rows[i][0],23,D.SILVER,b.strong)
		D.fit(b,Vector2(r.end.x,y),rows[i][1],26,r.size.x-width-9.,D.LIGHT,D.TITLE,1.)

static func _metrics(b,r:Rect2,readings:Array,detail:String,note:String)->void:
	var step:=r.size.x/3.
	for i in readings.size():
		var at:=r.position+Vector2(i*step,34.)
		var row:Array=readings[i]
		D.fit(b,at,row[0],23,step-12.,D.NOTE,b.strong)
		D.fit(b,at+Vector2.DOWN*43.,row[1],36,step-12.,row[2] if row.size()>2 else D.INK,D.TITLE)
	D.rule(b,r.position+Vector2.DOWN*110.,r.size.x,D.RULE,2.)
	D.fit(b,r.position+Vector2.DOWN*142.,detail,24,r.size.x,D.INK,b.strong)
	D.note(b,r.grow_individual(0,-172.,0,0),note,24,D.NOTE)

static func _live(b,r:Rect2,g:Geometry,id:int,info:Dictionary)->void:
	var h=b.w.hab
	var c:Dictionary=h._circuit(id)
	var served:bool=not c.get("sources",[]).is_empty()
	var pressure:="%.0f%%"%(info.pressure*100.) if info.volume else "—"
	var amount:="%.1f / %.0f u"%[info.air,info.volume] if info.volume else "No air volume"
	_readout(b,r,"Room pressure",pressure,amount,D.MINT if info.commissioned else Cut.COPPER)
	if info.leak!=null:
		var label:="Target" if g.gaps.size()>1 else "Wall"
		_pairs(b,r,[["Gaps",str(g.gaps.size())],[label,g.side],["Height","+%.0f m"%(info.leak.y-g.bounds.position.y)]])
	elif info.air>.001:
		_pairs(b,r,[["O₂","%.1f%%"%(info.oxygen*100.)],["CO₂","%.0f ppm"%(info.co2*1000000.)],["Temp","%.1f °C"%info.temperature]])
	elif g.module:
		_pairs(b,r,[["Supply","Linked" if served else "None"],["Power","On" if info.powered else "Off"],["Rooms",str(c.rooms.size())]])
	else:
		_pairs(b,r,[["Plants",str(g.plants.size())],["Ports",str(g.ports.size())],["Locks",str(c.get("locks",[]).size())]])

static func _advice(h,g:Geometry,id:int,info:Dictionary)->String:
	if info.leak!=null:
		return "Track leak marks the ringed gap. Seal every opening before filling." if g.gaps.size()>1 else "Fit a pressure wall at the cross before filling."
	var c:Dictionary=h._circuit(id)
	if Recovery.selected(h,c):return info.status+". Resume filling at the air plant when the hall is ready."
	if not c.sources:
		if not g.module:return "Install an Air plant inside the sealed hall. Connect power and supply breathing air."
		if info.has("pending_home"):return "The collars already meet. Finish the pressure test at Hearth’s ramp console to share air."
		return "Snap facing collars at the same floor height. Bridge aligned gaps with Pressure corridors."
	if not info.powered:return "Restore power to circulate air. Stored gas alone cannot run the filters."
	if info.cartridges and info.pressure<.92:
		return "Pump air or use %s at %s to finish filling."%[_count(info.cartridges,"cartridge"),"the supply" if g.module else "the air plant"]
	if not info.commissioned:return info.status
	if h.pieces[id].kind in ["hearth","airlock"]:
		var lock:Dictionary=h.state[id]
		return "Lock %.0f%%    /    Outer hatch %s    /    Inner hatch %s"%[lock.chamber*100./h.LOCK_VOLUME,_gate(lock.outer),_gate(lock.inner)]
	if g.module:
		var open:=0
		var total:=0
		for door in g.hatches:
			if door.kind!="collar":continue
			total+=1
			if Cut.aperture(h,door)>.95:open+=1
		return "%d of %d collars open. Closed collars isolate this space."%[open,total]
	var details:="%s    /    %s    /    %s"%[_count(g.plants.size(),"air plant"),_count(g.ports.size(),"sealed port"),_count(c.locks.size(),"airlock")]
	if not c.locks:details+="\n"+("Fit a lock at the amber dock for EVA access." if g.hatches else "Entry needs a docking wall and an auxiliary lock.")
	return details

static func _gate(fraction:float)->String:
	return "open" if fraction>.95 else "moving" if fraction>.001 else "closed"

static func _live_cost(b,r:Rect2,g:Geometry,id:int,info:Dictionary)->void:
	var h=b.w.hab
	var c:Dictionary=h._circuit(id)
	if not info.volume:
		var piece:Dictionary=h.pieces[id]
		var action:="Match a floor and roof on the same grid, then close the walls."
		if h.shape(piece)=="floor":action="Add a matching pressure canopy above this deck."
		if h.shape(piece)=="roof":action="Match this canopy to a pressure deck below."
		if piece.kind=="airlock":action="Attach the rear collar to a room or a docking wall."
		D.note(b,r.grow_individual(0,-32.,0,0),action,29,D.INK)
		return
	var stored:="%.0f / %.0f u"%[info.reserve,info.capacity] if c.sources else "No supply"
	var gap:="%.0f u"%ceilf(maxf(0.,info.fill_gap-.001))
	var load:=["Circuit demand","%.2f kW"%info.kw] if c.sources else ["Circulation","%.2f kW"%h.circulation(c.volume,c.rooms.size())]
	var locks:bool=info.lock_air>c.volume*.25
	var budget:="Lock reserve met" if locks else "25% reserve met"
	if info.deficit>.001:budget="%.0f u short with "%ceilf(info.deficit-.001)+("lock reserve" if locks else "25% reserve")
	var detail:="%s    /    %.2f kWh backup    /    %s"%[_count(c.rooms.size(),"space"),info.charge,budget]
	if not c.sources and g.module and info.leak==null:
		detail="Hearth %03d   /   Pressure test pending"%info.pending_home if info.has("pending_home") else "Pipes can’t fill this room. Start opposite Hearth’s ramp."
	_metrics(b,r,[["Air reserve",stored],["Fill shortfall",gap,D.RED if info.fill_gap>.001 else D.GREEN],load],detail,_advice(h,g,id,info))

static func _estimate(b,r:Rect2,g:Geometry,scan:Dictionary)->void:
	var state:="Closed shell"
	if g.gaps:state=_count(g.gaps.size(),"opening")
	elif g.crossings:state="Line crossing"
	_readout(b,r,"Volume","%.0f m³"%scan.volume,state,Cut.COPPER if scan.leak!=null else D.LIGHT)
	for i in 2:
		var pos:=r.position+Vector2.DOWN*r.size.y*(.601+.222*i)
		var demand:float=scan.load if i==0 else scan.peak
		D.fit(b,pos,"Circulation" if i==0 else "During fill",23,r.size.x,D.SILVER,b.strong)
		D.fit(b,pos+Vector2.DOWN*r.size.y*.105,"%.2f kW"%demand,32,r.size.x,D.LIGHT,D.TITLE)

static func _estimate_cost(b,r:Rect2,e:Dictionary,scan:Dictionary)->void:
	var fill:="%.1f s with "%scan.seconds+_count(maxi(1,scan.plants),"plant")
	var door:="Dock %03d"%scan.dock if scan.dock else "No entrance"
	var details:=door+"    /    "+_count(scan.ports,"feed-through")+"    /    "+fill
	var note:String=e.description
	if not scan.plants and not scan.issue and e.id=="room":note="Fit an air plant inside and connect power. Add an auxiliary lock at the amber dock."
	_metrics(b,r,[["Air to fill","%.0f u"%scan.fill],["Reserve","%.0f u"%scan.reserve],["Shortfall","%.0f u"%scan.gap,D.RED if scan.gap>.001 else D.GREEN]],details,note)

static func _commission(b,r:Rect2,below:Rect2,id:int,info:Dictionary)->void:
	var w:Node=b.w
	var unit:Dictionary=w.hab.state[id]
	var stage:int=w.hab.seal_stage(id)
	var hint:Dictionary=w.commission.hint(id)
	_readout(b,r,"Room pressure","%.0f%%"%(info.pressure*100.),"%.1f / %.0f u"%[info.air,info.volume],Cut.COPPER)
	var status:=[]
	for step in [1,2]:
		var state:="Fitted" if stage>=step else "Pending"
		if stage==step and unit.fit_left>0.:state="Fitting"
		status.append(["Liner" if step==1 else "Regulator",state])
	status.append(["Hold","%.1f / %.0f s"%[unit.test_hold,w.commission.HOLD]])
	_pairs(b,r,status)
	var launch:="%.2f kWh"%(w.commission.flight_kj/3600.)
	var backup:="%.2f kWh"%(unit.charge/3600.)
	_metrics(b,below,[["Launch reserve",launch],["Backup",backup],["Test demand","%.2f kW"%info.kw]],hint.message,hint.detail)

static func draw(b,r:Rect2,e:Dictionary)->bool:
	var live:bool=b.page=="station" and e.id in ["hull","pressure"]
	var estimate:bool=b.page=="retrofit" and e.id in ["room","seam"] and e.details.get("scan",{}).get("volume",0.)>0.
	if not live and not estimate:return false
	var id:int=b.subject()
	var h=b.w.hab
	if id not in h.pieces:return false
	var pending:bool=live and e.id=="pressure" and id in b.w.commission.pending
	var info:Dictionary=h.inspect(id) if live else e.details.scan
	var g:=section(b,"live" if live else "refit",id,info)
	if g.bounds.size==Vector3.ZERO:return false
	var name:String=b.w.works.site_name(id)
	var status:String=_state(h,id,info) if live else e.readout
	if pending:status="Testing" if h.seal_stage(id)==3 and info.powered else "Pending"
	var colour:=D.GREEN if status in ["Breathable","READY"] else D.NOTE if status in ["Filling","Recovering","Vacuum hold",""] else D.RED
	D.heading(b,r,name if live else "Refit estimate    /    "+name,e.name,status,colour)
	var footer:=211. if live and info.leak!=null else 240.
	var stage:=r.grow_individual(0,-133.,0,-footer)
	var figure:=Rect2(stage.position,Vector2(stage.size.x*.66,stage.size.y))
	var right:=stage.grow_individual(-figure.size.x-16.,0,-23.,0)
	var below:=r.grow_individual(0,-r.size.y+footer,0,0)
	var label:=_size(g)
	if g.module:label=h.catalog[h.pieces[g.module].kind].name
	if live:
		if info.volume:label+="    /    %.0f m³"%info.volume
		else:label=info.name+"    /    Unpaired"
	else:label+="    /    "+_count(info.plants,"plant")+" fitted"
	b.draw_rect(stage,Cut.FIELD)
	Cut.new().draw(b,figure,g,live,live and info.commissioned,label)
	if pending:_commission(b,right,below,id,info)
	elif live:
		_live(b,right,g,id,info)
		_live_cost(b,below,g,id,info)
	else:
		_estimate(b,right,g,info)
		_estimate_cost(b,below,e,info)
	return true
