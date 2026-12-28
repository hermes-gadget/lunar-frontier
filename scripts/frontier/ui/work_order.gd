extends RefCounted
## Tab is a live job sheet. The Field kit remains accessible from its tool rail.
const Plate:=preload("res://scripts/frontier/ui/mission_plate.gd")
const Job:=preload("res://scripts/frontier/sim/field_job.gd")
const FirstLine:=preload("res://scripts/frontier/sim/first_line.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Mark:=preload("res://scripts/frontier/ui/marks.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const PLATES:={
	"hearth":preload("res://assets/plates/hearth.png"),
	"digger":preload("res://assets/plates/digger.png"),
	"press":preload("res://assets/plates/press.png"),
	"depot":preload("res://assets/plates/depot.png"),
	"solar":preload("res://assets/plates/solar.png")
}
const TOOLS:={"craft":"Craft","build":"Build","inventory":"Pack","atlas":"Map","orders":"Programme","instruments":"Tools"}
const BUTTONS:={"craft":"craft","build":"build","inventory":"inventory","atlas":"atlas","orders":"orders","instruments":"tools"}
const DESK:=Color("172429")
const PAPER:=Color("edece3")
const INK:=Color("17252a")
const STEEL:=Color("4c6063")
const SIGNAL:=Color("ff8843")
const COPPER:=Color("bd8358")
const RULE:=Color("c7cdc4")
const GREEN:=Color("206453")
const MINT:=Color("89dfc9")

static func active(b)->bool:
	return b.page=="desk" and not b.context.get("directory",false)

static func _item(b,item:String,count:int,have:int)->void:
	var running:=Job.pending(b.w,item)
	var enough:=have>=count
	var text:="In kit" if enough else "%d remaining"%maxi(0,count-have)
	if running:text="%d in progress"%running
	b.row("part/"+item,b.w.item(item),text,"","Inspect" if enough else "Recipe","","%d / %d"%[have,count],b.OKAY if enough else b.WARN,{"part":item,"done":enough})

static func _line_state(w:Node,key:String,path:Dictionary)->Dictionary:
	# If two factories share a district, describe the press circuit on
	# the drawing even when an unrelated machine is running elsewhere.
	var preferred:int=path.get(key,0)
	var machines:int=0
	var running:int=0
	var status:=""
	var target:int=0
	for m in w.net.machines.values():
		if m.kind!=key or (key=="digger" and m.recipe!="ore"):continue
		machines+=1
		if key=="press" and m.recipe!="press":continue
		if preferred and m.id!=preferred:continue
		if key=="solar" and path.get("press",0):
			var bus:int=w.net.machines[path.press].bus
			if bus and m.bus==bus and preferred==0:
				target=0
				running=0
				preferred=m.id
		if target==0:target=m.id;status=m.status
		if FirstLine.active(m):
			running+=1
			target=m.id
			status=m.status
	if machines and not target:status="Select structural frame"
	if machines>1 and target:status="%03d   /   %s"%[target,status]
	return {"count":machines,"running":running,"status":status,"id":target}

static func populate(b)->void:
	var w:Node=b.w
	b.heading("Orders",w.career.name_for(),[],false)
	b.capacity=16
	if not w.sandbox and w.career.era==0:
		if not w.works.count("hearth"):
			var bill:=Job.hearth(w)
			var stock:=Job.stock(w)
			for k in Job.SHELL:
				if k in ["regulator","cartridge","liner"] and stock.get(k,0)>=bill[k]:continue
				_item(b,k,bill[k],stock.get(k,0))
			if Job.ready(w):
				b.row("install","Hearth H01","Kit complete","","Place")
			b.row("mark","Landing site","Preview for free" if w.home_site.is_empty() else "Site marked","","Preview" if w.home_site.is_empty() else "Move site")
		else:
			var home:int=w.works.nearest("hearth",w.actor.position)
			b.row("ramp","Hearth H01",w.career.advice(w),"","Mark ramp","","",b.TEXT,{"site":home})
			b.row("seal_guide","First air","Liner, regulator and pressure test","","Guide")
	elif not w.sandbox and w.career.era==1:
		var path:=FirstLine.trace(w.net)
		var fault:=FirstLine.outage(w.net,path)
		if fault:
			var caption:String="Shift clock" if fault.panel else fault.name+"   /   No power"
			b.row("supply",caption,fault.label,"","Forecast" if fault.panel else "Wire" if fault.cable else "Inspect","","",b.WARN,{"outage":fault})
		else:b.row("iron","Iron seam","Survey an industrial deposit","","Scan")
		for key in Job.LINE:
			var state:=_line_state(w,key,path)
			var names:={"digger":"1 iron / 9 s","press":"1 frame / 18 s","depot":"Receive frames by belt","solar":"4.6 kW peak"}
			b.row("line/"+key,w.works.cards[key].name,names[key] if not state.count else state.status,"","Build","","",b.OKAY,{"machine":key,"state":state})
		b.row("links","Connect the line","Power and directional belts","","Connect")
		b.row("basalt","Sintered tiles","Suit uses basalt. Press takes basalt or iron.","","Suit recipe","","%d / 8"%w.career.deliveries.get("tiles",0))
		b.row("handover","Foundations shipment","Hearth or construction depot","","Review")
		if not fault or not fault.panel:
			b.row("shift","Shift clock","View sunlight and advance time","","Forecast")
	else:
		if not w.sandbox:
			b.row("current",w.career.objective(w),w.career.advice(w),"","Details")
			if w.career.era in [7,8]:
				var flight:Dictionary=w.port.flight_status()
				b.row("flight","Flight %02d   /   %s"%[flight.number,flight.title],"Ready to review" if flight.ready else flight.hold,"","Checklist","","",b.OKAY if flight.ready else b.WARN,{"pad":flight.pad})
			elif not w.career.outstanding().is_empty():
				b.row("plan_due","Parts plan",w.goods(w.career.outstanding()),"","Trace")
				b.row("handover","Shipment","Hearth or construction depot","","Review")
		for key in ["grid","dispatch","research","port"]:
			if key=="port" and not w.sandbox and w.career.era in [7,8]:continue
			if w.era()>=int({"grid":1,"dispatch":2,"research":2,"port":7}[key]):
				b.row(key,b.DESK[key][0],b.DESK[key][1],"","Open")
		b.row("journal","Journal","Radio, logs and leads","","Read")
	if not w.pilot.packing.is_empty():
		b.row("packing","Packing list","Prepare an expedition","","Open")
	if not w.pilot.checklist.is_empty():b.row("pinned",w.works.target_name(w.pilot.checklist),"Tracked parts","","View","Unpin")
	for key in TOOLS:b.row(key,TOOLS[key],"","","Open")

static func focus_job(b)->void:
	var w:Node=b.w
	var want:=""
	if not w.sandbox and w.career.era==0 and not w.works.count("hearth"):
		want="install" if Job.ready(w) else "part/"+Job.next_part(w)
	elif not w.sandbox and w.career.era==1:
		if w.job_design in Job.LINE:want="line/"+w.job_design
		elif not b.rows.is_empty() and b.rows[0].id=="supply":want="supply"
		elif w.career.outstanding().is_empty():want="orders"
		elif w.career.counts.get("stored",0)>0:
			want="basalt" if w.career.outstanding().get("tiles",0)>w.works.available(w.actor.position).get("tiles",0) else "handover"
	for i in b.rows.size():
		if b.rows[i].id==want:b.choose(i);break

static func _build(b,key:String)->void:
	if b.w.job_design!=key:
		b.w.job_part=""
		b.w.resume_recipe=""
		b.w._recipe_path.clear()
	b.w.job_design=key if key!="hearth" else ""
	b.child("build",{"design":key})
	b.query=""
	b.tab=0
	b.rebuild(false)
	for i in b.rows.size():
		if b.rows[i].id==key:
			b.choose(i)
			b._reveal()
			return

static func invoke(b,id:String)->bool:
	var w:Node=b.w
	if id=="supply":
		var hint:Dictionary=b.current().details.get("outage",{})
		if not hint or hint!=FirstLine.outage(w.net):
			b.rebuild()
			b.tip("The power reading changed")
		elif hint.panel:
			b.child("shift",{"array":hint.panel})
			for i in b.rows.size():
				if b.rows[i].id=="sunrise":b.choose(i);break
		elif hint.cable:
			b.close()
			w.work.select("link","power")
			var point:Vector3=w.net.port(hint.id,"power",true)
			if point.distance_to(w.camera.position)<26.:w.work.start=hint.id
		else:b.child("loads",{"id":hint.id})
	elif id.begins_with("part/"):
		var item:=id.trim_prefix("part/")
		w.job_part=item
		w.resume_recipe=""
		w.open_recipe(Job.recipe(w,item),true)
	elif id.begins_with("line/"):_build(b,id.trim_prefix("line/"))
	elif id=="mark":
		b.close()
		w.work.select("place","hearth")
		w.marking_home=true
	elif id=="install":
		b.close()
		w.work.select("place","hearth")
		if not w.home_site.is_empty() and w.actor.position.distance_to(w.home_site.pos)<=26.:
			w.work.fixed=w.home_site.pos
			w.work.yaw=w.home_site.yaw
			w.work.locked=true
	elif id=="ramp":
		var site:int=b.current().details.site
		w.pilot.pin={"id":site,"name":"Hearth · airlock","pos":w.hab.entry(site)}
		b.close()
	elif id=="seal_guide":b.Manual.article(b,"seal")
	elif id=="iron":
		b.close()
		w.pilot.preferred="ore"
		w.wheel.seam=true
		w.focus={}
		w.scan()
	elif id=="basalt":
		w.job_design=""
		w.job_part="tiles"
		w.resume_recipe=""
		w.open_recipe("field_tiles",true)
	elif id=="current":b.child("orders")
	elif id=="plan_due":b.child("plan",{"shipment":w.career.era,"n":1})
	elif id=="flight":w.port.open_checklist(b,b.current().details.pad)
	elif id=="journal":
		b.close()
		w.map.open_journal()
	elif id=="handover":b.review_delivery()
	elif id=="instruments":b.child("desk",{"directory":true})
	elif id=="craft":w.open_recipe("",true)
	else:return false
	return true

static func step(b,dx:int)->void:
	var start:int=b.rows.size()-TOOLS.size()
	var i:int=b.selected
	if i<start:
		b.context.job_index=i
		b.choose(start if dx>0 else b.rows.size()-1)
	else:
		var to:=i+dx
		b.choose(clampi(b.context.get("job_index",0),0,maxi(0,start-1)) if to<start or to>=b.rows.size() else to)

static func button(b,r:Rect2,id:String,label:String,selected:=false,light:=false)->void:
	var hot:bool=b.hovered==id
	var ink:=INK if selected or light else PAPER
	b.draw_rect(r,SIGNAL if selected else Color("d7e1db") if light else Color("304349"))
	if hot:b.draw_rect(r.grow(-2.),INK if light or selected else PAPER,false,3.)
	b.copy(r.get_center(),label,24,ink,b.strong,.5)
	b.area(r,id)

static func machine(b,key:String,r:Rect2)->void:
	var texture:Texture2D=PLATES[key]
	var s:=texture.get_size()
	s*=minf(r.size.x/s.x,r.size.y/s.y)
	b.draw_texture_rect(texture,Rect2(r.get_center()-s*.5,s),false)

# The order counts finished parts. Explain the selected part in batches,
# crediting work already in the suit separately from usable supplies.
static func part_brief(w:Node,part:String)->Array:
	var key:=Job.recipe(w,part)
	var bill:=Job.hearth(w)
	if key=="" or not bill.has(part):return []
	var have:=Job.stock(w)
	var due:int=bill[part]-have.get(part,0)
	if due<=0:return [w.item(part),"You have enough for Hearth. Select another part to see its recipe."]
	var pending:=Job.pending(w,part)
	if due<=pending:return [w.item(part),"The suit is finishing this part. You can find materials for another one while it runs."]
	var recipe:Dictionary=w.net.recipes[key]
	var yield_count:int=recipe.outputs[part]
	var runs:=ceili(float(due-pending)/yield_count)
	var required:={}
	Job.Supply.add(required,recipe.inputs,runs)
	var shortage:=Job.Supply.shortfall(required,w.pilot.cargo)
	var title:String=w.item(part)
	if part=="frame" and not have.get("frame",0) and not pending:
		if w.pilot.cargo.get("ore",0)>=2:
			return ["You can craft a frame","Select Recipe to open Craft. Start with one frame and keep exploring while the suit works."]
		return ["Craft a frame","Select Recipe to open Craft. Scan for iron breccia there. Two pieces make one frame."]
	var action:="Open Recipe and scan for a missing mineral."
	if part in ["regulator","liner","cartridge"]:action="Open Recipe to find or craft the ingredients."
	if shortage.is_empty():action="Your pack has the materials. Open Recipe to craft."
	elif Job.Supply.shortfall(recipe.inputs,w.pilot.cargo).is_empty():action="Open Recipe to craft a batch now."
	elif Job.Supply.shortfall(recipe.inputs,have).is_empty():action="Open Recipe to collect nearby supplies."
	var text:="%d more from %s. %s"%[due-pending,w.goods(required),action]
	return [title,text]

static func _intro(b,r:Rect2)->void:
	var w:Node=b.w
	var x:=r.position.x+32.
	var y:=r.position.y+38.
	var usable:=r.size.x-64.
	b.copy(Vector2(x,y),"H01    /    HABITATION",23,STEEL,b.SMALL)
	var placed:bool=w.works.count("hearth")>0
	var ready:=not placed and Job.ready(w)
	var title:="Enter your home" if placed else "Ready to place" if ready else "Assemble the kit"
	var advice:String=w.career.advice(w)
	if not placed and not ready:
		var part:String=b.current().get("details",{}).get("part","")
		var brief:=part_brief(w,part)
		advice="Select a part to open Craft. To change minerals, choose a different recipe."
		if brief:
			title=brief[0]
			advice=brief[1]
		elif b.current().id=="mark":
			title="Choose a site"
			advice="Preview Hearth for free. Aim at level ground and keep the ramp clear. You can move the site later."
	# Lay the kit count and all wrapped lines out from the bottom up.
	# The illustration can give up height, the instructions cannot.
	var bottom:=r.end.y-(22. if placed else 76.)
	var text_h:float=b.wrap_text(advice,26,usable).size()*26.*1.32
	var rule:=minf(bottom-text_h-81.,r.position.y+r.size.y*.66)
	var picture:=Rect2(x,y+28.,usable,maxf(1.,rule-y-45.))
	machine(b,"hearth",picture)
	b.line(Vector2(x,rule),Vector2(x+usable,rule),RULE,2.)
	D.fit(b,Vector2(x,rule+39.),title,36,usable,INK,b.strong)
	b.paragraph(Vector2(x,rule+89.),advice,26,usable,STEEL,null,1.32)
	if not placed:
		var stock:=Job.stock(w)
		var fitted:=0
		for part in ["liner","regulator","cartridge"]:
			if stock.get(part,0):fitted+=1
		b.copy(Vector2(x,r.end.y-40.),"Pressure kit    %d / 3 supplied"%fitted,23,GREEN if fitted==3 else INK,b.strong)

static func _line(b,r:Rect2)->void:
	var w:Node=b.w
	var x:=r.position.x+24.
	var width:=r.size.x-48.
	var y:=r.position.y+38.
	b.copy(Vector2(x,y),"IRON    /    FIRST LINE",23,STEEL,b.SMALL)
	var slot:=width/3.
	y+=34.
	var trace:=FirstLine.trace(w.net)
	for i in 3:
		var key:String=Job.LINE[i]
		var state:=_line_state(w,key,trace)
		var rr:=Rect2(x+i*slot,y,slot-5.,r.size.y*.25)
		var id:="diagram/"+key
		if b.hovered==id or b.current().id=="line/"+key:b.draw_rect(rr,Color("d8ded5"))
		b.area(rr,id)
		machine(b,key,rr.grow_individual(-3.,-4.,-3.,-54.))
		var lamp:=Vector2(rr.get_center().x,rr.end.y-15.)
		if i<2:
			var connected:bool=trace.get("digger" if i==0 else "depot",0)!=0
			var a:=lamp+Vector2.RIGHT*11.
			var z:=lamp+Vector2.RIGHT*(slot-12.)
			if connected:
				b.line(a,z,GREEN,5.)
				b.chevron(a.lerp(z,.55),Vector2.RIGHT,7.,GREEN,4.)
			else:b.draw_dashed_line(a,z,Color("a5aba6"),2.,8.)
		var actual:Dictionary=w.net.machines.get(trace.get(key,0),{})
		var live:=FirstLine.active(actual)
		b.draw_circle(lamp,9.,GREEN if live else COPPER if state.count else Color("a5aba6"))
		if live:b.draw_circle(lamp,4.,PAPER)
		b.copy(lamp-Vector2(0,28),["Miner","Press","Depot"][i],24,INK,b.strong,.5)
	y+=r.size.y*.25+22.
	var made:int=w.net.produced.get("frame",0)
	var delivered:Dictionary=w.career.deliveries
	var counts:=[["Mined iron",mini(1,w.net.produced.get("ore",0)),1],["Pressed frames",mini(made,12),12],["Belt arrival",mini(1,w.career.counts.get("stored",0)),1],["Shipped frames",delivered.get("frame",0),12],["Shipped tiles",delivered.get("tiles",0),8]]
	for entry in counts:
		b.copy(Vector2(x,y),entry[0],24,INK)
		b.copy(Vector2(x+width,y),"%d / %d"%[entry[1],entry[2]],24,GREEN if entry[1]==entry[2] else INK,b.strong,1.)
		y+=24.
		b.draw_rect(Rect2(x,y,width,5.),RULE)
		b.draw_rect(Rect2(x,y,width*entry[1]/entry[2],5.),GREEN)
		y+=minf(r.size.y*.05,(r.size.y*.75-300.)/5.+5.)
	var info:="Connect power, then belt iron into the press and frames into the depot."
	if trace.get("digger",0) and not trace.get("depot",0):info="Iron feed connected. Run a belt from the press output to a depot input."
	if made>0 and w.career.counts.get("stored",0)>0:info="One basalt makes two tiles in your suit or press. A press can also use iron."
	var fault:=FirstLine.outage(w.net,trace)
	if fault and b.current().id in ["supply","links","line/solar","line/"+fault.machine]:
		info=fault.info
	var remaining:=r.end.y-y-17.
	var lines:PackedStringArray=b.wrap_text(info,23,width)
	if lines.size()*28.>remaining:
		var compact:="Power first. Belt iron to the press and frames to storage."
		if made>0 and w.career.counts.get("stored",0)>0:compact="Use basalt in either tool, or iron in a press."
		if fault:compact="Use a power lead to join the separate grids." if fault.cable else fault.label
		info=compact
	b.paragraph(Vector2(x,y+11.),info,23,width,STEEL,null,1.2)

static func draw(b)->void:
	var w:Node=b.w
	var frame:=Rect2(Vector2.ZERO,Vector2(minf(1700.,b.span.x-60.),minf(980.,b.span.y-56.)))
	frame.position=b.center-frame.size*.5
	var x:=frame.position.x
	var y:=frame.position.y
	var right:=frame.end.x
	var width:=frame.size.x
	var title:String="First Breath" if w.career.era==0 and not w.sandbox else w.career.name_for()
	if w.sandbox:title="Sandbox"
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color(.015,.025,.03,.61))
	b.draw_rect(frame,DESK)
	b.draw_rect(Rect2(x,y,9.,94.),SIGNAL)
	b.copy(Vector2(x+34.,y+48.),"Orders",45,PAPER,b.strong)
	b.copy(Vector2(x+230.,y+51.),title,29,MINT)
	button(b,Rect2(right-168.,y+18.,148.,58.),"back","B    Back" if b.inputs.pad else "Esc   Back")
	var top:=y+100.
	var bottom:=frame.end.y-162.
	var pane:=Rect2(x+width*.585,top,width*.415-20.,bottom-top)
	b.draw_rect(pane,PAPER)
	if not w.sandbox and w.career.era==0:_intro(b,pane)
	elif not w.sandbox and w.career.era==1:_line(b,pane)
	else:Plate.draw(b,pane)
	var start:int=b.rows.size()-TOOLS.size()
	var pitch:=minf(116.,(bottom-top)/maxi(1,start))
	var left:=x+24.
	var span:=pane.position.x-left-26.
	for i in start:
		var e:Dictionary=b.rows[i]
		var line:=Rect2(left,top+i*pitch,span,pitch-4.)
		var point:=Vector2(left,line.get_center().y)
		var chosen:bool=b.selected==i
		var id:String="row/"+e.id
		b.area(line,id,i)
		b.draw_rect(line,Color("30464b") if chosen else Color("233339"))
		if b.hovered==id:b.draw_rect(line.grow(-1.),PAPER,false,2.)
		if chosen:b.draw_rect(Rect2(line.position,Vector2(6.,line.size.y)),SIGNAL)
		var size:=minf(94.,line.size.y*.9)
		var pic:=Rect2(point+Vector2(16.,-size*.5),Vector2.ONE*size)
		if e.details.has("part"):Art.specimen(b,e.details.part,pic.get_center(),size)
		elif e.details.has("machine"):machine(b,e.details.machine,pic)
		elif e.id in ["mark","install","ramp"]:machine(b,"hearth",pic)
		elif e.id=="basalt":Art.specimen(b,"tiles",pic.get_center(),size)
		else:Mark.draw(b,{"supply":"power","iron":"scanner","handover":"deposit","seal_guide":"reference","current":"orders","plan_due":"packing","flight":"port","journal":"reference","pinned":"pin"}.get(e.id,e.id),pic.grow(-size*.22),MINT)
		var name_x:=left+size+29.
		var available:=span-(name_x-left)-(252. if e.readout!="" else 184.)
		var compact:=line.size.y<62.
		D.fit(b,Vector2(name_x,point.y-(12. if compact else 15.)),e.name,23 if compact else 28,available,PAPER,b.strong)
		D.fit(b,Vector2(name_x,point.y+(12. if compact else 16.)),e.note,19 if compact else 22,available,Color("c3d2d1"))
		var complete:bool=e.details.get("done",false) or e.details.get("state",{}).get("running",0)>0
		b.copy(point+Vector2(span-177.,0),e.readout,25,MINT if complete else PAPER,b.strong,1.)
		var height:=minf(52.,line.size.y-6.)
		var action:=Rect2(line.end.x-162.,point.y-height*.5,148.,height)
		b.draw_rect(action,SIGNAL if chosen else Color("3a5055"))
		b.copy(action.get_center(),e.verb,23,INK if chosen else PAPER,b.strong,.5)
	var stride:=(width-40.)/TOOLS.size()
	for i in TOOLS.size():
		var e:Dictionary=b.rows[start+i]
		var rect:=Rect2(x+20.+i*stride,bottom+19.,stride-8.,74.)
		var id:String="row/"+e.id
		var chosen:bool=b.selected==start+i
		b.area(rect,id,start+i)
		b.draw_rect(rect,SIGNAL if chosen else Color("3c5558") if b.hovered==id else Color("2b3e43"))
		var colour:=INK if chosen else PAPER
		Mark.draw(b,BUTTONS[e.id],Rect2(rect.position+Vector2(16,17),Vector2(40,40)),colour)
		b.copy(rect.get_center()+Vector2(20,0),e.name,25,colour,b.strong,.5)
	var help:="↑ ↓   Select       ← →   Tools       Enter   Open" if not b.inputs.pad else "D-pad   Select      A   Open      B   Back"
	if b.message!="":help=b.message
	D.fit(b,Vector2(left,frame.end.y-33.),help,22,width-70.,Color("c4d2d0"))
