extends RefCounted
## Local controller. The selector previews the energy the drive could draw
## above each bank's own floor. It never dispatches the real circuit.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Rules:=preload("res://scripts/frontier/industry/load_rules.gd")
const COBALT:=Color("215d82")
const GOLD:=Color("875b0c")
const BRASS:=Color("d89447")
const HELD:=Color("65a1c7")

static func label(m:Dictionary)->String:
	var line:=Rules.name_for(m.get("power_floor",0))
	if m.get("heat_watch",false):line+="    /    Heat guard"
	return line

static func populate(b,id:int)->void:
	var w:Node=b.w
	var m:Dictionary=w.net.machines.get(id,{})
	if m.get("kind","") not in Rules.APPLIES:return
	var active:int=m.get("power_floor",0)
	var watch:bool=m.get("heat_watch",false)
	b.heading("Automatic loads",w.works.site_name(id),[],false)
	for pct:int in Rules.LEVELS:
		var note:="Protect each connected bank"
		var body:="Priority loads go first. This drive can use spare generation and each bank’s charge above %d%%. It leaves fuel cells alone. After a pause it restarts on direct power or a bank above %d%%."%[pct,pct+Rules.MARGIN]
		if pct==0:
			note="All sources by grid priority"
			body="Use connected generation, banks and fuel cells in priority order. If demand exceeds supply this drive can lose power. Heat guard works independently."
		elif pct==100:
			note="Direct generation after priority loads"
			body="Run only when spare generation can supply the entire drive and its cable losses. This machine draws no stored power or fuel. In shade, it keeps the batch and waits."
		var chosen:=active==pct
		b.row("floor/"+str(pct),Rules.name_for(pct),note,body,"" if chosen else "Use this setting","","IN USE" if chosen else "",b.OKAY if chosen else b.TEXT,{"floor":pct})
	var thermal:="Pause before a thermal trip. The drive rests from %d °C to %d °C and resumes automatically. A radiator or coolant can keep it running longer. Materials already in the machine stay there."%[int(Rules.WARM),int(Rules.COOL)]
	b.row("heat","Heat guard","Rest at %d °C    /    Resume at %d °C"%[int(Rules.WARM),int(Rules.COOL)],thermal,"Turn off" if watch else "Turn on","","ON" if watch else "OFF",b.OKAY if watch else b.TEXT)
	b.row("forecast","Power outlook","Check the whole circuit","Inspect supply, demand and stored energy across this grid.","Inspect grid")

static func forecast(b,id:int,timeline:=false)->void:
	var target:int=b.w.net.machines.get(id,{}).get("bus",-1)
	b.child("grid")
	# The machine's own terminal first; another terminal on the same bus only
	# when the grid list does not include this machine.
	for pass_own in [true,false]:
		for i in b.rows.size():
			var uid:=int(b.rows[i].id)
			if pass_own and uid!=id:continue
			if not pass_own and b.w.net.machines.get(uid,{}).get("bus",0)!=target:continue
			b.selected=i
			b._reveal()
			# Keep “Inspect grid” on equipment. “Forecast” leads to the
			# same time cursor in both compact and wide instruments.
			b.powerinst._record(b)
			b.powerinst._switch=1 if timeline else 0
			b.powerinst._focus_id="p/cursor" if timeline else "p/terminals"
			b.powerinst._focus=maxi(0,b.powerinst._stops.find(b.powerinst._focus_id))
			return

static func invoke(b,key:String,id:int)->void:
	if key=="forecast":
		forecast(b,id)
		return
	var m:Dictionary=b.w.net.machines.get(id,{})
	if m.get("kind","") not in Rules.APPLIES:return
	var level:int=m.get("power_floor",0)
	var watch:bool=m.get("heat_watch",false)
	if key=="heat":watch=not watch
	elif key.begins_with("floor/"):level=int(key.get_slice("/",1))
	else:return
	if Rules.set_rule(m,level,watch):
		b.power.invalidate()
		b.tip(label(m))

static func ledger(w:Node,m:Dictionary,pct:int)->Dictionary:
	var bus:Dictionary=w.net.grid.networks.get(m.bus,{})
	# Match the restart margin on this controller. Selecting a different
	# reserve clears the hold, so its preview uses the ordinary floor.
	var restarting:bool=pct==m.get("power_floor",0) and m.get("hold_reason","")=="reserve" and pct>0 and pct<100
	var threshold:int=pct+Rules.MARGIN if restarting else pct
	var storage:=0.
	var capacity:=0.
	var free:=0.
	var levels:Array=[]
	for id in bus.get("stores",[]):
		var bank:Dictionary=w.net.machines[id]
		if not bank.enabled or not bank.commissioned or bank.tripped:continue
		var size:float=w.net.Grid.STORAGE[bank.kind][0]
		storage+=bank.charge
		capacity+=size
		free+=maxf(0.,bank.charge-size*threshold*.01)
		levels.append({"id":id,"fraction":bank.charge/size})
	return {"stored":storage,"capacity":capacity,"free":free,"banks":levels.size(),"levels":levels,"threshold":threshold}

static func _contact(b,p:Vector2,colour:Color)->void:
	b.draw_circle(p,16.,D.INK,true,-1.,true)
	b.draw_circle(p,11.,colour,true,-1.,true)
	b.draw_circle(p,6.,D.LIGHT,true,-1.,true)

static func _circuit(b,r:Rect2,m:Dictionary)->void:
	# An open manual contact, a controller hold and an unpowered closed
	# contact have different symptoms. Show the actual switch on the wire.
	var guarded:bool=m.get("hold_reason","")!=""
	var closed:bool=m.enabled and m.commissioned and not m.tripped and not guarded
	var on:bool=m.powered and closed
	var lamp:=D.MINT if on else HELD if guarded else Color("ffbf78")
	var reason:String=Rules.status(m) if guarded else m.status
	if not m.enabled:reason="Breaker open"
	elif not m.commissioned:reason="Commissioning"
	elif m.tripped:reason="Thermal trip"
	b.draw_rect(r,D.DARK)
	var y:=r.position.y+r.size.y*.47
	var center:=r.get_center().x
	var a:=Vector2(center-r.size.x*.096,y)
	var c:=Vector2(center+r.size.x*.096,y)
	var left:=Vector2(r.position.x+r.size.x*.106,y)
	var right:=Vector2(r.end.x-r.size.x*.106,y)
	var link:=D.MINT if on else D.SILVER
	b.line(left+Vector2(47.,0.),a,D.SILVER,5.)
	b.line(c,right-Vector2(47.,0.),link,5.)
	var end:=c if closed else c-Vector2(11.,minf(59.,r.size.y*.27))
	b.line(a,end,BRASS,11.)
	b.line(a-Vector2(0.,3.),end-Vector2(0.,3.),Color("ffd48e"),3.)
	_contact(b,a,BRASS)
	_contact(b,c,link)
	D.Marks.draw(b,"grid",Rect2(left-Vector2.ONE*33.,Vector2.ONE*66.),D.LIGHT)
	D.Marks.draw(b,"production",Rect2(right-Vector2.ONE*33.,Vector2.ONE*66.),lamp)
	var caption:=r.end.y-33.
	D.fit(b,Vector2(left.x,caption),"Grid %03d"%m.bus,22,r.size.x*.194,D.SILVER,null,.5)
	D.fit(b,Vector2(center,caption),reason,25,r.size.x*.53,lamp,b.strong,.5)
	D.fit(b,Vector2(right.x,caption),"%.2f kW"%(m.kw if on else 0.),22,r.size.x*.19,D.LIGHT,null,.5)

static func _storage_bar(b,bar:Rect2,pct:int,amount:float)->void:
	var width:=bar.size.x
	b.draw_rect(bar,D.FAINT)
	if amount>0.:
		b.draw_rect(Rect2(bar.position,Vector2(width*amount,bar.size.y)),COBALT)
	var x:=bar.position.x+width*pct*.01
	if amount>pct*.01:b.draw_rect(Rect2(x,bar.position.y,width*(amount-pct*.01),bar.size.y),D.GREEN)
	if pct>0:
		var limit:=bar.position.x
		while limit<x-4.:
			var reach:=minf(15.,x-limit)
			b.line(Vector2(limit,bar.end.y-2.),Vector2(limit+reach,bar.end.y-2.-reach*1.6),Color("faf9ef88"),2.2)
			limit+=17.
		b.line(Vector2(x,bar.position.y-10.),Vector2(x,bar.end.y+8.),D.ORANGE,4.)

static func _scale(b,box:Rect2,pct:int,data:Dictionary)->void:
	var width:=box.size.x
	var heading:="No active banks on this grid"
	var next:="Direct generation only" if pct>0 else "No stored energy"
	if data.banks:
		heading="%d bank%s    /    %.2f of %.2f kWh"%[data.banks,"s" if data.banks!=1 else "",data.stored,data.capacity]
		next="%.3f kWh above floor"%data.free if pct>0 and pct<100 else "Storage excluded" if pct==100 else "No reserve limit"
		if data.threshold!=pct:
			pct=data.threshold
			next="Restart > %d%%   ·   %.3f kWh"%[pct,data.free]
	D.fit(b,box.position,heading,22,width*.57,D.INK,b.strong)
	D.fit(b,box.position+Vector2.RIGHT*width,next,22,width*.42,COBALT,b.strong,1.)
	var bar:=Rect2(box.position+Vector2.DOWN*30.,Vector2(width,31.))
	if data.banks>4:
		# Never draw a single threshold over a combined charge. Two banks
		# averaging 50% may still have useful power above the 50% floor.
		var covered:float=data.stored-data.free
		var protected:float=covered/data.capacity
		b.draw_rect(bar,D.FAINT)
		b.draw_rect(Rect2(bar.position,Vector2(width*protected,bar.size.y)),COBALT)
		b.draw_rect(Rect2(bar.position+Vector2.RIGHT*width*protected,Vector2(width*data.free/data.capacity,bar.size.y)),D.GREEN)
		var p:=bar.position+Vector2.DOWN*61.
		D.fit(b,p,"Protected    %.2f kWh"%covered,22,width*.48,COBALT,b.strong)
		D.fit(b,p+Vector2.RIGHT*width,"Available    %.2f kWh"%data.free,22,width*.48,D.GREEN,b.strong,1.)
		return
	if data.banks>=2:
		var span:float=(width+23.)/data.banks
		for i in data.banks:
			var entry:Dictionary=data.levels[i]
			var cell:=Rect2(bar.position+Vector2.RIGHT*span*i,Vector2(span-23.,bar.size.y))
			_storage_bar(b,cell,pct,entry.fraction)
			var text:="%03d    /    %.0f%%"%[entry.id,entry.fraction*100.]
			D.fit(b,cell.get_center()+Vector2.DOWN*44.,text,22,cell.size.x,D.GREEN if entry.fraction>pct*.01 else COBALT,b.strong,.5)
		return
	_storage_bar(b,bar,pct,data.levels[0].fraction if data.banks else 0.)
	for n in Rules.LEVELS:
		var pos:=Vector2(bar.position.x+width*float(n)*.01,bar.end.y+30.)
		D.fit(b,pos,"%d%%"%n,21,90.,D.RED if pct==n else D.NOTE,b.strong if pct==n else null,0. if n==0 else 1. if n==100 else .5)

static func _heat(b,box:Rect2,m:Dictionary)->void:
	var width:=box.size.x
	D.fit(b,box.position,"Drive temperature    /    %.1f °C"%m.heat,23,width*.58,D.INK,b.strong)
	D.fit(b,box.position+Vector2.RIGHT*width,"Trip at 90 °C",22,width*.39,D.RED,b.strong,1.)
	var bar:=Rect2(box.position+Vector2.DOWN*30.,Vector2(width,31.))
	var marks:=[20.,Rules.COOL,Rules.WARM,90.,100.]
	var labels:=["20 °C","Resume","Rest","Trip",""]
	var tones:=[COBALT,D.GREEN,GOLD,D.RED]
	for i in 4:
		var x:float=bar.position.x+width*(marks[i]-20.)/80.
		var extent:float=width*(marks[i+1]-marks[i])/80.
		b.draw_rect(Rect2(x,bar.position.y,extent-3.,bar.size.y),tones[i])
		D.fit(b,Vector2(x,bar.end.y+29.),labels[i],21,120.,tones[i],b.strong,0. if i==0 else .5)
	var needle:=Vector2(bar.position.x+width*clampf((m.heat-20.)/80.,0.,1.),bar.position.y-8.)
	b.line(needle,needle+Vector2.DOWN*47.,D.INK,9.)
	b.line(needle,needle+Vector2.DOWN*47.,D.LIGHT,3.)

static func draw(b,r:Rect2,e:Dictionary)->bool:
	if b.page!="rules" and (b.page!="station" or e.id not in ["rules","toggle","priority"]):return false
	var w:Node=b.w
	var m:Dictionary=w.net.machines.get(b.subject(),{})
	if m.is_empty() or m.kind not in Rules.APPLIES:return false
	var current:int=m.get("power_floor",0)
	var pct:int=e.details.get("floor",current)
	var preview:=pct!=current
	var header:String=("Preview    /    " if preview else "")+w.works.site_name(m.id)
	var status:String="P%d    /    %.1f °C"%[m.priority,m.heat]
	D.heading(b,r,header,e.name,status)
	var area:=r.grow_individual(0,-145.,0,0)
	var diagram:=Rect2(area.position,Vector2(r.size.x,clampf(area.size.y*.355,148.,254.)))
	_circuit(b,diagram,m)
	var rail:=Rect2(area.position.x,diagram.end.y+45.,area.size.x,106.)
	if e.id=="heat":_heat(b,rail,m)
	else:_scale(b,rail,pct,ledger(w,m,pct))
	var p:=Vector2(area.position.x,rail.end.y+14.)
	D.rule(b,p,area.size.x)
	var choice:="Now    /    "+label(m)
	var extra:="Requested    %.2f kW"%m.kw
	D.fit(b,p+Vector2.DOWN*34.,choice,22,r.size.x*.66,D.INK,b.strong)
	D.fit(b,p+Vector2(r.size.x,34.),extra,22,r.size.x*.33,D.NOTE,null,1.)
	var detail:String=e.description
	if m.kind=="cold" and (e.id in ["rules","heat"] or e.details.has("floor")):
		detail+=" Unpowered cryogens boil faster."
	var top:=p.y+66.
	D.note(b,Rect2(p.x,top,r.size.x,r.end.y-top),detail,24,D.INK)
	return true
