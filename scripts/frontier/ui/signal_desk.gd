extends RefCounted
## One drive, one local relay with up to four independent contacts. A
## draft is owned by the open tool until the operator explicitly applies it.
const Relay:=preload("res://scripts/frontier/industry/interlock.gd")
const Meter:=preload("res://scripts/frontier/industry/meters.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const LABEL:=["Idle","Working","Inputs","Outlet","Power","Heat","On hold"]

static func history(b,m:Dictionary)->void:
	for minutes in [5,15,30]:
		var data:=Meter.Recorder.summary(m,minutes)
		var text:="The meter records a column after each full minute. A column includes every recipe run by this drive."
		var headline:="Recording first minute"
		var tag:="—"
		if data.minutes:
			var lost:int=data.reason
			headline="%.0f%% working   ·   %d min logged"%[data.working,data.minutes]
			tag="Uninterrupted" if lost<0 else LABEL[lost]
			text="%.1f Wh used     /     %.1f °C peak\n"%[data.wh,data.peak]
			if lost>=0:text+="Most time lost    %s  ·  %.1f s\n"%[Meter.LABELS[lost],data.states[lost]*.5]
			text+="\nOutput     "+(b.w.goods(data.units) if data.units else "No completed output")
		b.row("log/"+str(minutes),"Last %d minutes"%minutes,headline,text,"","","",b.TEXT,{"chart":data})
	b.row("input/","Trace supply","Follow this drive upstream","Trace a slow input through each connected conveyor, pipe and store.","Open trace")

static func _label(w,r:Dictionary)->String:
	var text:=Relay.describe(r)
	if r.signal=="stock" and r.part!="":text=text.replace("Stored units",w.item(r.part))
	return text

static func _site(w,id:int)->String:
	return w.works.site_name(id)+"   /   %03d"%id if id in w.works.sites else "Missing site %03d"%id

static func _value(row:Dictionary,read:Dictionary)->String:
	if read.has("error"):return read.error
	var index:=Relay.KIND.find(row.signal)
	if Relay.BOUNDS[index]==1:return "Yes" if read.value>0. else "No"
	return String.num(read.value,1).trim_suffix(".0")+Relay.UNITS[index]

static func contacts(b,m:Dictionary)->void:
	var w=b.w
	if not Relay.supported(m) or (not w.sandbox and w.era()<3):
		b.row("back","No signal input","Process drives only","Remote start conditions become available at Water and Air. Safety and life-support equipment keep their own control circuits.","Back")
		return
	var plan:Dictionary=m.get("interlock",{"active":false,"mode":"All","rules":[]})
	var reading:=Relay.report(w.net,m,plan)
	var status:="Bypassed" if not plan.active else "Ready" if reading.ok else "Finish batch" if m.progress>0 else "Waiting"
	if plan.rules:
		b.row("relay/bypass",status,"Use "+plan.mode.to_lower()+" conditions",
			"Controls the start of the next batch. A drive already working finishes its paid inputs. A missing sensor blocks automatic starts.\n\n"+reading.error,
			"Bypass" if plan.active else "Enable","","",b.OKAY if reading.ok else b.WARN)
		b.row("relay/mode","Combine contacts",plan.mode,
			"All requires every condition. Any requires one. Both wait for every sensor to report. Power, safety and district controls still apply.",
			"Use any" if plan.mode=="All" else "Use all")
		for i in plan.rules.size():
			var row:Dictionary=plan.rules[i]
			var probe:Dictionary=reading.readings[i]
			b.row("relay/edit/"+str(i),_label(w,row),_site(w,row.source),
				"Input %d    /    %s\n\nCurrent    %s\n%s"%[i+1,_site(w,row.source),_value(row,probe),_label(w,row)],
				"Edit contact","","PASS" if probe.ok else "OPEN",b.OKAY if probe.ok else b.WARN)
	if plan.rules.size()<Relay.LIMIT:
		b.row("relay/add","Add a condition","%d / %d contacts"%[plan.rules.size(),Relay.LIMIT],
			"Watch a machine or storage unit within 250 m. For example, allow new batches while a nearby warehouse has at least three free slots.","Choose sensor")
	for entry in b.rows:entry.details.contacts={"plan":plan,"result":reading}

static func editor(b,m:Dictionary)->void:
	var w=b.w
	var r:Dictionary=b.context.signal_row
	var trial:=Relay.read(w.net,m,r)
	var index:=Relay.KIND.find(r.signal)
	var names:=Relay.sources(w.net,m)
	var label:=_site(w,r.source)
	var now:="Current    "+_value(r,trial)+"\n\nStart when    "+_label(w,r)
	b.heading("Start condition",_site(w,m.id),[],false)
	b.row("relay/site","Sensor location",label,"The closest sites come first. Signal range is 250 m. A sensor reads stock without moving or reserving it.",
		"Next site","Previous site","%d / %d"%[names.find(r.source)+1,names.size()])
	b.row("relay/kind","Measurement",Relay.TITLES[index],now,"Next measure","Previous")
	if r.signal=="stock":
		b.row("relay/part","Material",w.item(r.part) if r.part else "All stored units",
			"Count current stock. Select a material already present, produced, required or configured at the sensor. Cargo en route is excluded.","Next part","Previous")
	b.row("relay/above","Permit a start",_label(w,r),now,"Reverse test")
	if Relay.BOUNDS[index]>1:
		var step:int=b.context.get("stride",1)
		b.row("relay/level","Threshold",str(r.threshold)+Relay.UNITS[index],now,"Add %d"%step,"Subtract %d"%step)
		b.row("relay/step","Change by",str(step),"Choose fine adjustment or a larger step.","Change step")
	b.row("relay/save","Apply condition",label,now+"\n\nSaving enables this set of conditions.","Apply","","PASS" if trial.ok else "OPEN",b.OKAY if trial.ok else b.WARN)
	if b.context.contact>=0:b.row("relay/remove","Remove condition",label,"Removing the last contact restores normal operation.","Remove")
	for entry in b.rows:entry.details.contacts={"plan":{"active":true,"mode":"All","rules":[r]},"result":{"ok":trial.ok,"readings":[trial]}}

static func _goods(net,source:int)->Array:
	var options:=[""]
	if source not in net.machines:return options
	var s:Dictionary=net.machines[source]
	for pool in [s.stock,s.get("limits",{}),s.made]:
		for key in pool:
			if key not in options:options.append(key)
	if s.recipe:
		var recipe:Dictionary=net.recipes[s.recipe]
		for pool in [recipe.inputs,recipe.outputs]:
			for key in pool:
				if key not in options:options.append(key)
	for link in net.links.values():
		if link.b==source and link.get("filter","") not in options:options.append(link.filter)
	return options

static func invoke(b,m:Dictionary,key:String,aux:bool)->void:
	var w=b.w
	var plan:Dictionary=m.get("interlock",{"active":false,"mode":"All","rules":[]}).duplicate(true)
	var r:Dictionary=b.context.get("signal_row",{})
	var sign_i:=-1 if aux else 1
	var cmd:=key.get_slice("/",1)
	if cmd in ["add","edit"]:
		var i:=-1 if cmd=="add" else int(key.get_slice("/",2))
		if i>=plan.rules.size():return
		b.child("industry_panel",{"id":m.id,"contact":i,"signal_row":Relay.default_rule(m) if i<0 else plan.rules[i]})
		return
	var update:=false
	match cmd:
		"site":
			var slots:=Relay.sources(w.net,m)
			r.source=slots[posmod(slots.find(r.source)+sign_i,slots.size())]
			r.part=""
		"kind":
			var next:=posmod(Relay.KIND.find(r.signal)+sign_i,Relay.KIND.size())
			r.signal=Relay.KIND[next]
			r.threshold=75 if r.signal=="temperature" else 30 if r.signal=="charge" else 1
			r.above=r.signal!="temperature"
			r.part=""
		"above":r.above=not r.above
		"part":
			var keys:=_goods(w.net,r.source)
			r.part=keys[posmod(keys.find(r.part)+sign_i,keys.size())]
		"step":
			var steps:=[1,5,10,100]
			b.context.stride=steps[posmod(steps.find(b.context.get("stride",1))+sign_i,steps.size())]
		"level":r.threshold=clampi(r.threshold+sign_i*b.context.get("stride",1),1,Relay.BOUNDS[Relay.KIND.find(r.signal)])
		"bypass":plan.active=not plan.active;update=true
		"mode":plan.mode="Any" if plan.mode=="All" else "All";update=true
		"save","remove":
			var i:int=b.context.contact
			if i>=plan.rules.size():return
			if cmd=="remove":
				if i<0:return
				plan.rules.remove_at(i)
				if not plan.rules:plan.clear()
			else:
				if i>=0:plan.rules[i]=r
				else:plan.rules.append(r)
				plan.active=true
			update=true
	if update:
		var error:=Relay.apply(w.net,m.id,plan,8 if w.sandbox else w.era())
		if error:b.tip(error)
		elif cmd in ["save","remove"]:
			b.back()
			b.tip("Condition applied" if cmd=="save" else "Condition removed")

static func diagram(b,r:Rect2,data:Dictionary)->void:
	var count:int=data.plan.rules.size()
	if count==0:
		D.fit(b,r.get_center()+Vector2.DOWN*8.,"Direct control   ·   no conditions",25,r.size.x,D.PAPER,b.strong,.5)
		return
	var centre:=r.get_center().y
	var join:=r.position.x+r.size.x*.65
	var pitch:=minf(38.,r.size.y/count)
	var start:=centre-pitch*(count-1)*.5
	var tone:=D.MINT if data.result.ok else D.ORANGE
	if not data.plan.active:tone=D.SILVER
	b.draw_rect(Rect2(join-2.,start,4.,maxf(2.,pitch*(count-1))),D.STEEL)
	for i in count:
		var y:=start+pitch*i
		var row:Dictionary=data.plan.rules[i]
		var reading:Dictionary=data.result.readings[i]
		var ink:=D.MINT if reading.ok else D.ORANGE
		var name:="%03d   %s"%[row.source,_label(b.w,row)]
		D.fit(b,Vector2(r.position.x,y+8.),name,22,r.size.x*.39,D.PAPER,b.strong)
		var val:=_value(row,reading)
		D.fit(b,Vector2(r.position.x+r.size.x*.53,y+8.),val,21,r.size.x*.13,ink,b.strong,1.)
		var x:float=r.position.x+r.size.x*.56
		b.draw_circle(Vector2(x,y),5.,ink)
		b.draw_line(Vector2(x,y),Vector2(join,y),ink,3.)
		b.draw_circle(Vector2(join,y),4.,ink)
	var gate:=Rect2(join+23.,centre-25.,r.size.x*.1,50.)
	b.draw_line(Vector2(join,centre),Vector2(gate.position.x,centre),tone,3.)
	b.draw_rect(gate,D.LIFT)
	D.fit(b,gate.get_center()+Vector2.DOWN*8.,data.plan.mode.to_upper(),24,gate.size.x-12.,D.PAPER,b.strong,.5)
	var tag:="DIRECT" if not data.plan.active else "RUN" if data.result.ok else "WAIT"
	b.draw_line(Vector2(gate.end.x,centre),Vector2(gate.end.x+23.,centre),tone,3.)
	b.draw_circle(Vector2(gate.end.x+25.,centre),5.,tone)
	D.fit(b,Vector2(gate.end.x+42.,centre+9.),tag,26,r.end.x-gate.end.x-44.,tone,b.strong)

static func chart(b,r:Rect2,data:Dictionary,inks:Array)->void:
	if not data.minutes:
		D.fit(b,r.position+Vector2(6.,r.size.y*.5),"Recording first minute",25,r.size.x-16.,D.PAPER,b.strong)
		return
	var width:=r.size.x*.66
	var pitch:float=width/data.minutes
	var height:=maxf(2.,r.size.y-38.)
	for n in 3:D.rule(b,r.position+Vector2.DOWN*n*height*.5,width,D.STEEL,2.)
	for i in data.minutes:
		var y:=r.position.y+height
		for j in Meter.LABELS.size():
			var bar:float=data.bars[i][j]*height/Meter.WINDOW
			if bar<=0.:continue
			y-=bar
			b.draw_rect(Rect2(r.position.x+pitch*i,y,maxf(1.,pitch-5.),bar),inks[j])
	var caption:="1 minute" if data.minutes==1 else "%d minutes ago"%data.minutes
	D.fit(b,Vector2(r.position.x,r.end.y-4.),caption,21,width*.62,D.SILVER,b.strong)
	D.fit(b,Vector2(r.position.x+width-5.,r.end.y-4.),"Latest",21,width*.38,D.SILVER,b.strong,1.)
	var x:=r.position.x+width+26.
	var legend:=[1]
	var lost:=[]
	for j in Meter.LABELS.size():
		if j!=1 and data.states[j]>0:lost.append(j)
	lost.sort_custom(func(a,c):return data.states[a]>data.states[c])
	legend.append_array(lost.slice(0,3))
	for i in legend.size():
		var j:int=legend[i]
		var y:=r.position.y+(i+.5)*minf(40.,r.size.y/float(legend.size()))
		var colour:Color=inks[j].lightened(.12)
		b.draw_rect(Rect2(x,y-7.,14.,14.),colour)
		D.fit(b,Vector2(x+26.,y+8.),LABEL[j],22,r.end.x-x-106.,D.PAPER,b.strong)
		D.fit(b,Vector2(r.end.x,y+8.),"%.0f%%"%(100.*data.states[j]/float(data.minutes*Meter.WINDOW)),22,76.,colour,b.strong,1.)
