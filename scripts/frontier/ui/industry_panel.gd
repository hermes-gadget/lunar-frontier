extends RefCounted
## Local meter and process controller. All edits go through the production
## network, exactly like a finite workshop order. Nothing is simulated here.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Seq:=preload("res://scripts/frontier/industry/sequencer.gd")
const SignalDesk:=preload("res://scripts/frontier/ui/signal_desk.gd")
const Meter:=preload("res://scripts/frontier/industry/meters.gd")
const Heat:=preload("res://scripts/frontier/industry/heat_flow.gd")
const Trace:=preload("res://scripts/frontier/industry/input_trace.gd")
const INKS:=[D.STEEL,D.MINT,Color("efbb6a"),Color("ed764c"),Color("84b9e5"),Color("ef6659"),Color("baa1e6")]


static func _site(w:Node,id:int)->String:
	if not w.works.sites.has(id):return "Removed site"
	return w.works.site_name(id)+"   /   %03d"%id


static func _guard(b,m:Dictionary)->String:
	if not b.w.ops.within_reach(m.id):return "Move within reach of the machine"
	if b.w.net.held.has(m.id):return "District in refuge · restore supplies"
	return ""


static func populate(b,id:int)->void:
	var w:Node=b.w
	var m:Dictionary=w.net.machines.get(id,{})
	if m.get("recipe","")=="":return
	if b.context.has("signal_row"):
		SignalDesk.editor(b,m)
		return
	if b.context.has("edit_rule"):
		b.heading("Stock rule",_site(w,id),[],false)
		_editor(b,m,b.context.edit_rule)
		return
	if b.context.get("picker",false):
		b.heading("Add process",_site(w,id),[],true)
		_picker(b,m)
		return
	var tabs:=["Live","Rules","Trials","History"]
	if (w.sandbox or w.era()>=3) and SignalDesk.Relay.supported(m):tabs.append("Signals")
	b.heading("Production meter",_site(w,id),tabs,false)
	match b.tab:
		0:_live(b,m)
		1:_rules(b,m)
		2:_trial(b,m)
		3:SignalDesk.history(b,m)
		4:SignalDesk.contacts(b,m)


static func _live(b,m:Dictionary)->void:
	var w:Node=b.w
	var s:Dictionary=w.net.meter_reading(m.id)
	var r:Dictionary=w.net.recipes[m.recipe]
	var pace:="%.2f / min   ·   rated %.2f"%[s.rate,s.rated]
	var report:="%.1f s per batch   /   %d%% drive"%[w.net.cycle_seconds(m),m.pace]
	var hint:=_hint(s,m)
	b.row("orders",w.item(s.product),pace,hint+"\n"+report,"Recipes and orders","","%d IN TRAY"%m.stock.get(s.product,0),b.OKAY if m.running else b.TEXT,{"hint":hint,"cycle":report})
	var matter:="Seam extraction has no weighed input."
	if not r.inputs.is_empty():
		matter="%.2f kg in       %.2f kg out\n%.2f kg discarded\n\nMass counts every product and recovered byproduct from completed batches."%[s.input_kg,s.output_kg,s.loss_kg] if s.input_kg>0. else "Finish a batch to measure material yield."
		if not is_zero_approx(s.retained_kg):
			var balance:="%.2f kg retained for later"%s.retained_kg if s.retained_kg>0. else "%.2f kg from earlier batches"%(-s.retained_kg)
			matter="%.2f kg in       %.2f kg out\n%s\n%.2f kg discarded\n\nYield counts newly recovered material once."%[s.input_kg,s.output_kg,balance,s.loss_kg]
	var yield_label:="%.1f%% recovered"%s.yield_pct if s.input_kg>0. else "No weighed batches"
	b.row("stock","Material yield",yield_label,matter,"Open buffer")
	var pwr:="%.2f Wh per unit"%s.unit_wh if s.units else "Awaiting first output"
	var report_kw:="%.2f kW served now. %.2f kJ supplied for this product, including idle time. Cable losses are outside the drive meter.\n\nTemperature   %.1f °C       Peak   %.1f °C\nHeat to reject   %.2f kW"%[s.power,s.kj,s.heat,s.peak,s.cooling]
	b.row("power","Power and heat",pwr,report_kw,"Grid outlook","","%.1f °C"%s.heat,b.WARN if s.heat>=75. else b.TEXT)
	if w.sandbox or w.era()>=3:_water(b,m,s)
	for key:String in r.inputs:
		var trace:=Trace.find(w.net,m.id,key)
		var route:=PackedStringArray()
		for uid:int in trace.path:route.append("%03d"%uid)
		var desc:="Stock   %d / %d per run\n"%[m.stock.get(key,0),r.inputs[key]]
		if not route.is_empty():desc+="Lines   "+" → ".join(route)+"\n"
		if trace.focus>0:desc+=_site(w,trace.focus)+"\n"
		desc+=trace.why
		if trace.eta>0.:desc+="   ·   %.1f s remaining"%trace.eta
		var note:String=trace.why
		if m.stock.get(key,0)>=r.inputs[key]:note="Ready for next batch"
		b.row("input/"+key,w.item(key),note,desc,"Trace input","Mark site" if trace.focus>0 else "","%d / %d"%[m.stock.get(key,0),r.inputs[key]],b.TEXT,{"focus":trace.focus})
	# The ledger refreshes twice a second. A draw can be a dispatch tick
	# later than populate(), so the chart must use this same reading.
	for entry:Dictionary in b.rows:entry.details.sample=s


static func _hint(s:Dictionary,m:Dictionary)->String:
	if s.history.is_empty():return "Waiting for the first meter reading"
	match s.history[-1]:
		Meter.RUN:return "Working    /    %d%% of this batch complete"%floori(100.*m.progress)
		Meter.STARVED:return "Waiting for input    /    Select an ingredient to trace its supply"
		Meter.BLOCKED:return "Output blocked    /    Check the tray and outgoing route"
		Meter.SHED:return "Power cut    /    Open Power and heat to check the grid"
		Meter.HOT:return "Thermal trip    /    Check cooling in Power and heat"
		Meter.HELD:return m.get("stock_hold","") if m.get("stock_hold","")!="" else "On hold    /    Check local rules and district service"
	if not m.enabled:return "Breaker open    /    Restore power at the station"
	if m.limited and m.jobs.is_empty():return "Orders complete    /    Queue another batch"
	return "Idle    /    Check the selected recipe"


static func _water(b,m:Dictionary,s:Dictionary)->void:
	if m.kind in Heat.SOURCES:
		var j:Dictionary=m.get("jacket",{})
		var on:bool=j.get("enabled",false)
		var text:="Pipe water in and return water out. A radiator closes the loop. A heat exchanger spends stored heat on distillation.\n\nAbove 4 kW, the pump draws 0.20 kW. One parcel moves after 20 working seconds.\n\nWater   %d    Return   %d\n%.1f / 20 s    %.1f kJ captured so far"%[m.stock.get("water",0),m.stock.get(Heat.WATER,0),j.get("seconds",0.),j.get("total",0.)]
		var note:="%.2f kW captured"%s.jacket_kw if on else "Water and return pipe"
		if on and not m.stock.has("water"):note="Supply water"
		elif on and m.stock.get(Heat.WATER,0)>=2:note="Clear return outlet"
		elif on and b.w.net.nominal_kw(m)<=4.:note="Below 4 kW • pump idle"
		b.row("jacket","Cooling jacket",note,text,"Stop pump" if on else "Start pump","","ON" if on else "OFF",b.OKAY if on else b.TEXT)
	if m.kind in Heat.TRAYS:
		var active:bool=m.get("sieve",false)
		var waste:float=b.w.net.recipes[m.recipe].waste_kg*maxf(0.,1.-m.recovery*.25)
		var text:="Fit the recovery tray to collect a kilogram of mineral fines from a batch with enough residue and a free output slot. Adds 0.15 kW during eligible runs.\n\nAvailable after inclusions   %.2f kg\nCollected this cycle   %.2f kg"%[waste,m.get("fines",0.)]
		b.row("sieve","Recovery tray","%d fines in buffer"%m.stock.get("mineral_fines",0),text,"Disengage" if active else "Engage","","ON" if active else "OFF",b.OKAY if active else b.TEXT)
	if m.kind in ["heat_exchanger","radiator"]:
		var text:="Stored heat   %.1f kJ\nCurrent batch   %.1f kJ\nUsed   %.1f kJ       Rejected   %.1f kJ\n\nAn insulated reservoir slows losses. Use short pipes to conserve heat."%[m.get("water_kj",0.),m.get("batch_kj",0.),m.get("used_kj",0.),m.get("rejected_kj",0.)]
		b.row("return","Return circuit","%.1f kJ per parcel"%Heat.per_unit(m),text,"Inspect port")


static func _rules(b,m:Dictionary)->void:
	var w:Node=b.w
	var rows:Array=m.get("program",[])
	var manual:=rows.is_empty()
	var desc:="Start at the low mark and finish the last whole batch at the high mark. The first rule with stock and ingredients available runs next. Finite orders finish first."
	desc+="\n\nUse the local tray or a connected depot or tank. Stored and incoming parts count once."
	b.row("add","Add stock rule","Manual operation" if manual else "%d of 8 rules"%rows.size(),desc,"Choose process" if rows.size()<Seq.LIMIT else "")
	for i in rows.size():
		var row:Dictionary=rows[i]
		var reading:=Seq.read(w.net,m,row)
		var state:String=reading.reason if not reading.ready else "Calling" if row.calling else "Waiting"
		var sensor:="Local tray" if row.sensor==m.id else _site(w,row.sensor)
		var info:="%s\n%s   ·   %d counted, including %d in transit.\n\nRestart at %d. Stop at %d.\nChanges wait for the current batch to finish."%[sensor,state,reading.count,reading.pending,row.low,row.high]
		b.row("edit/"+row.recipe,"%d   %s"%[i+1,w.net.recipes[row.recipe].name],state,info,"Edit rule","Raise priority" if i else "","%d – %d"%[row.low,row.high],b.WARN if not reading.ready else b.TEXT,{"rule":row})
	if not manual:
		b.row("disable","Manual operation","Remove all stock rules","Continue the current recipe. Paid materials and queued orders stay on the machine.","Clear rules")
	b.row("loads","Power priority","Level %d"%m.priority,"Lower numbers get power first. Life-support equipment should stay ahead of ordinary drives.","Next level","Previous")


static func _picker(b,m:Dictionary)->void:
	var w:Node=b.w
	var filtered:={}
	for row:Dictionary in m.get("program",[]):filtered[row.recipe]=true
	for key:String in w.net.options(m.id,w.era(),w.sandbox):
		if filtered.has(key):continue
		var r:Dictionary=w.net.recipes[key]
		var rate:float=60.*r.outputs.values()[0]/w.net.cycle_seconds(m,key)
		var feed:String=w.goods(r.inputs) if not r.inputs.is_empty() else "Geological seam"
		var desc:="%s\n\nMakes   %s\nRated   %.2f / min\nDrive   %.2f kW"%[feed,w.goods(r.outputs),rate,w.net.process_kw(m,0,key)]
		b.row("new/"+key,r.name,feed,desc,"Set thresholds")
	if b.rows.is_empty() and b.query=="":b.row("back","All processes assigned","One rule per recipe","Change thresholds on an existing rule.","Back")


static func _editor(b,m:Dictionary,row:Dictionary)->void:
	var w:Node=b.w
	var site:="Local tray" if row.sensor==m.id else _site(w,row.sensor)
	var reading:=Seq.read(w.net,m,row)
	var details:String="%d counted, %d in transit. The line carries one physical reservation per parcel."%[reading.count,reading.pending] if reading.ready else reading.reason
	var choices:=Seq.sensors(w.net,m,Seq.product(w.net,row))
	b.row("sensor","Measure stock",site,details+"\n\nConnect a storage unit or tank directly to watch it instead of the tray.","Next sensor" if choices.size()>1 or row.sensor not in choices else "")
	b.row("low","Restart at","%d or fewer"%row.low,"The drive requests a batch when stock falls to this mark.","Add one","Subtract one")
	b.row("high","Stop at","%d or more"%row.high,"Finish whole batches. A multi-part batch can pass this mark.","Add one","Subtract one")
	b.row("save",w.net.recipes[row.recipe].name,"Check and apply","A queued order or paid batch finishes before the new rule can change recipes.","Apply rule")
	if b.context.get("existing",false):b.row("remove","Remove rule","Keep the current batch","Removing the last rule leaves the mounted recipe in manual operation.","Remove")


static func _trial(b,m:Dictionary)->void:
	var w:Node=b.w
	var part:String=w.net.recipes[m.recipe].outputs.keys()[0]
	var t:Dictionary=m.get("trial",{})
	var active:bool=t.get("state","") in ["armed","active"]
	var target:int=b.context.get("target",t.get("target",0))
	var label:="Open target" if target==0 else "%d in five minutes"%target
	var metric:="Five minutes from the next full batch. Idle power counts. Spare material from before the trial must be replaced before a bonus part counts."
	if not active:b.row("target","Output target",label,metric,"Add one","Subtract one")
	var status:={"armed":"Waiting for next batch","active":"Recording","complete":"Trial complete","missed":"Target missed","changed":"Product changed"}
	if t:
		var detail:="%.1f kJ supplied"%t.kj
		if t.units:detail+="   ·   %.2f Wh per unit"%[t.kj/3.6/t.units]
		if t.feed>0.:detail+="\n%.1f%% material recovery"%(100.*t.mass/t.feed)
		b.row("trial","Five-minute trial",status.get(t.state,""),detail+"\n\n"+metric,"Stop trial" if active else "Start again","","%d / 300 s"%int(t.seconds))
	else:b.row("trial","Five-minute trial",label,metric,"Start trial")
	var best:Dictionary=m.get("bests",{}).get(Meter.trial_key(part,target),{})
	var record:="Complete the trial to post a result."
	if best:
		record="%.2f / min    ·    %.2f Wh per unit"%[best.units/5.,best.unit_wh]
		if best.yield_pct:record+="\nBest recovery    %.1f%%"%best.yield_pct
	b.row("records","Personal bests",w.item(part),record+"\n\nEach record compares this product, machine and five-minute target. Power covers this drive only. Changing the product ends the trial.","")
	if t:
		var score:=t.duplicate()
		for entry:Dictionary in b.rows:entry.details.score=score


static func invoke(b,id:int,k:String,aux:bool)->void:
	var w:Node=b.w
	var m:Dictionary=w.net.machines.get(id,{})
	if m.get("recipe","")=="":return
	var name:=k.get_slice("/",0)
	var key:=k.get_slice("/",1)
	match name:
		"orders":b.child("configure",{"id":id});return
		"power":preload("res://scripts/frontier/ui/load_control.gd").forecast(b,id);return
		"stock":b.child("transfer",{"id":id});return
		"return":b.child("trace",{"id":id});return
		"input":
			var focus:int=b.current().details.get("focus",0)
			if aux and focus in w.works.sites:
				w.pilot.pin=w.works.site_pin(focus)
				b.close()
			else:b.child("trace",{"id":id,"item":key})
			return
		"back":b.back();return
		"add":b.child("industry_panel",{"id":id,"picker":true});return
	var guard:=_guard(b,m)
	if guard:
		b.tip(guard)
		return
	if name=="relay":
		SignalDesk.invoke(b,m,k,aux)
		return
	var era:int=8 if w.sandbox else w.era()
	var rules:Array=m.get("program",[]).duplicate(true)
	var step:=-1 if aux else 1
	var target:int=b.context.get("target",m.get("trial",{}).get("target",0))
	var err:=""
	match name:
		"jacket":w.net.set_jacket(id,not m.get("jacket",{}).get("enabled",false),era)
		"sieve":w.net.set_sieve(id,not m.get("sieve",false),era)
		"loads":
			m.priority=posmod(m.priority+step,4)
			w.net.revision+=1
		"target":b.context.target=clampi(target+step,0,9999)
		"trial":
			if m.get("trial",{}).get("state","") in ["active","armed"]:m.erase("trial")
			else:err=w.net.start_trial(id,target)
		"new":
			if key not in w.net.options(id,era,w.sandbox):return
			var qty:int=w.net.recipes[key].outputs.values()[0]
			var next:={"recipe":key,"sensor":id,"low":0,"high":mini(m.capacity,qty*2),"calling":false}
			b.child("industry_panel",{"id":id,"edit_rule":next})
			return
		"edit":
			var idx:=_index(rules,key)
			if idx<0:return
			if aux and idx>0:
				rules.insert(idx-1,rules.pop_at(idx))
				err=w.net.set_program(id,rules,era,w.sandbox)
			else:
				b.child("industry_panel",{"id":id,"edit_rule":rules[idx],"existing":true})
				return
		"disable":err=w.net.set_program(id,[],era,w.sandbox)
		"low","high","sensor","save","remove":
			var edit:Dictionary=b.context.edit_rule
			if k=="low":edit.low=clampi(edit.low+step,0,edit.high-1)
			elif k=="high":edit.high=clampi(edit.high+step,edit.low+1,9999)
			elif k=="sensor":
				var sensors:=Seq.sensors(w.net,m,Seq.product(w.net,edit))
				edit.sensor=sensors[(sensors.find(edit.sensor)+1)%sensors.size()]
			else:
				var index:=_index(rules,edit.recipe)
				if k=="remove":
					if index>=0:rules.remove_at(index)
				elif index>=0:rules[index]=edit
				else:rules.append(edit)
				err=w.net.set_program(id,rules,era,w.sandbox)
				if err=="":
					b.back()
					if b.context.get("picker",false):b.back()
					b.tip("Stock rules updated")
					return
	if err:b.tip(err)


static func _index(rows:Array,key:String)->int:
	for i in rows.size():
		if rows[i].recipe==key:return i
	return -1


static func draw(b,r:Rect2,e:Dictionary)->void:
	D.heading(b,r,e.note,e.name,e.readout,e.tint if e.tint==b.WARN else D.GREEN)
	var body:=r.grow_individual(0,-137.,0,0)
	var m:Dictionary=b.w.net.machines.get(b.subject(),{})
	if not m.is_empty() and body.size.y>277.:
		var panel:=Rect2(body.position,Vector2(body.size.x,minf(190.,body.size.y*.46)))
		b.draw_rect(panel,D.DARK)
		b.draw_rect(Rect2(panel.position,Vector2(5.,panel.size.y)),D.ORANGE)
		var inner:=panel.grow_individual(-19.,-13.,-15.,-13.)
		var rule:Dictionary=b.context.get("edit_rule",e.details.get("rule",{}))
		if e.details.has("chart"):SignalDesk.chart(b,inner,e.details.chart,INKS)
		elif e.details.has("contacts"):SignalDesk.diagram(b,inner,e.details.contacts)
		elif not rule.is_empty():_sensor(b,inner,m,rule)
		elif e.details.has("score"):_score(b,inner,e.details.score)
		else:_strip(b,inner,e.details.sample if e.details.has("sample") else b.w.net.meter_reading(m.id))
		body=body.grow_individual(0,-panel.size.y-17.,0,0)
	if e.id=="orders" and e.details.has("sample") and body.size.y>=183.:
		_durations(b,body,e.details)
		return
	D.note(b,body,e.description,24,D.INK)


static func _durations(b,r:Rect2,details:Dictionary)->void:
	var s:Dictionary=details.sample
	var step:=minf(60.,(r.size.y-73.)*.25)
	var gap:=minf(53.,r.size.x*.065)
	var width:=(r.size.x-gap)*.5
	var rows:=[["Working",s.working,Meter.RUN],["No input",s.starved,Meter.STARVED],
		["Blocked",s.blocked,Meter.BLOCKED],["Idle",s.idle,Meter.IDLE],
		["Power cut",s.shed,Meter.SHED],["Too hot",s.hot,Meter.HOT],
		["On hold",s.held,Meter.HELD],["All states",s.seconds,-1]]
	D.fit(b,r.position+Vector2.DOWN*16.,details.hint,26,r.size.x,D.INK,b.strong)
	for i in rows.size():
		var p:=r.position+Vector2((width+gap)*floori(i*.25),39.+step*(i%4))
		var row:Array=rows[i]
		D.rule(b,p,width)
		p.y+=step*.5
		if row[2]>=0:
			b.draw_rect(Rect2(p-Vector2.DOWN*8.,Vector2(16.,16.)),INKS[row[2]])
			b.draw_rect(Rect2(p-Vector2.DOWN*8.,Vector2(16.,16.)),Color(D.INK,.34),false,1.)
		D.fit(b,p+Vector2.RIGHT*26.,row[0],22,width*.62-26.,D.NOTE,b.strong)
		D.fit(b,p+Vector2.RIGHT*width,"%.1f s"%row[1],23,width*.38,D.INK,b.strong,1.)
	var end:=r.position+Vector2.DOWN*(39.+4.*step)
	D.rule(b,end,r.size.x,D.INK)
	D.fit(b,end+Vector2.DOWN*21.,details.cycle,21,r.size.x*.60,D.NOTE,b.strong)
	D.fit(b,end+Vector2(r.size.x,21.),"%.2f kW now"%s.power,21,r.size.x*.38,D.INK,b.strong,1.)


static func _heads(b,r:Rect2,left:String,right:String)->void:
	D.fit(b,r.position+Vector2(0.,16.),left,23,r.size.x*.58,D.MINT,b.strong)
	D.fit(b,Vector2(r.end.x,r.position.y+16.),right,22,r.size.x*.40,D.LIGHT,b.strong,1.)


static func _rail(b,r:Rect2,pos:float,ink:Color)->void:
	b.draw_rect(Rect2(r.position,Vector2(r.size.x*clampf(pos,0.,1.),r.size.y)),ink)


static func _sensor(b,r:Rect2,m:Dictionary,rule:Dictionary)->void:
	var reading:=Seq.read(b.w.net,m,rule)
	_heads(b,r,b.w.item(Seq.product(b.w.net,rule)),"%d counted"%reading.count)
	var width:=maxi(1,maxi(reading.count,rule.high)+1)
	var gauge:=Rect2(r.position.x,r.get_center().y-9.,r.size.x,18.)
	b.draw_rect(gauge,D.STEEL)
	_rail(b,gauge,reading.count/float(width),D.MINT if reading.ready else D.SILVER)
	for n:int in [rule.low,rule.high]:
		var x:=gauge.position.x+gauge.size.x*n/width
		b.draw_rect(Rect2(x-2.,gauge.position.y-6.,4.,30.),D.ORANGE)
	D.fit(b,Vector2(r.position.x,r.end.y-10.),"Restart   %d      /      Stop   %d"%[rule.low,rule.high],21,r.size.x,D.LIGHT,b.strong)


static func _score(b,r:Rect2,t:Dictionary)->void:
	_heads(b,r,b.w.item(t.product),"%d / 300 s"%int(t.seconds))
	var gauge:=Rect2(r.position.x,r.get_center().y-8.,r.size.x,16.)
	b.draw_rect(gauge,D.STEEL)
	_rail(b,gauge,t.seconds/Meter.DURATION,D.MINT)
	for i in range(1,5):b.draw_rect(Rect2(gauge.position.x+gauge.size.x*i/5.,gauge.position.y-5.,2.,26.),D.DARK)
	var label:="%d finished"%t.units
	if t.target:label+="    /    Target   %d"%t.target
	D.fit(b,Vector2(r.position.x,r.end.y-10.),label,21,r.size.x,D.LIGHT,b.strong)


static func _strip(b,r:Rect2,s:Dictionary)->void:
	if s.is_empty():return
	_heads(b,r,"Last minute" if s.seconds>=60. else "Recording   ·   %.1f s"%s.seconds,"%d finished"%s.units)
	var band:=Rect2(r.position.x,r.position.y+38.,r.size.x,maxf(15.,r.size.y-75.))
	b.draw_rect(band,D.LIFT)
	var unit:=band.size.x/Meter.WINDOW
	var x:float=band.end.x-s.history.size()*unit
	for i in s.history.size():
		var state:int=s.history[i]
		var h:=band.size.y if state==Meter.RUN else band.size.y*.56
		b.draw_rect(Rect2(x+i*unit,band.end.y-h,unit+.05,h),INKS[state])
	for i:int in s.events:b.draw_rect(Rect2(x+i*unit,band.position.y-3.,maxf(2.,unit),band.size.y+6.),D.LIGHT)
	for i in range(1,6):
		var pos:=band.position.x+i*band.size.x/6.
		b.draw_rect(Rect2(pos,band.position.y,1.,band.size.y),Color(D.DARK,.6))
	var states:=[Meter.RUN,Meter.STARVED,Meter.BLOCKED]
	var labels:=["Working","No input","Blocked"]
	if s.history.size()>0 and s.history[-1] not in states:
		var last:int=s.history[-1]
		states[2]=last
		labels[2]=Meter.LABELS[last]
	for i in states.size():
		var p:=Vector2(r.position.x+i*r.size.x/3.,r.end.y-11.)
		b.draw_rect(Rect2(p-Vector2(0.,6.),Vector2(11.,12.)),INKS[states[i]])
		D.fit(b,p+Vector2.RIGHT*19.,labels[i],20,r.size.x/3.-23.,D.SILVER,b.strong)
