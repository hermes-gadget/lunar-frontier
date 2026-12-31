extends RefCounted
## Shipping manifest. The open pack on the left and the specimen slip on
## the right both refer to the live order, including its reserved parts.
const Holds:=preload("res://scripts/frontier/industry/holds.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const Face:=preload("res://scripts/frontier/ui/press_face.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")

static func draw(b)->void:
	var leaves:=F.leaves(b,.518)
	var left:=leaves[0]
	var sheet:=leaves[1]
	var transfer:bool=b.page=="transfer"
	var pad:bool=b.inputs.pad
	var frame:=F.heading(b,left,"swap" if transfer else "pack","" if transfer else "Pack")
	if not b.manifest.active(b):
		_companions(b,left,frame,sheet)
		return
	var selected:String=b.current().get("id","")
	var food:bool=not transfer and selected.begins_with("stack/") and selected.trim_prefix("stack/") in b.w.pilot.FOOD
	var amount_label:="Drop qty" if food else "Quantity"
	var keys:=[["D-pad" if pad else "WASD","Select"],["LB RB" if pad else "Q E","Tab"],
		["RS ↔" if pad else "F","Filter"],["RS ↕" if pad else "Z","Sort"]]
	if b.has_amount():
		keys.append(["LT RT" if pad else "← →",amount_label])
		keys.append(["RS" if pad else "Ctrl A","All"])
	if b.amount_edit:keys=[["0–9",amount_label],["Enter","Set amount"],["Esc","Undo"]]
	var wrap:=F.key_wrap(b,left.size.x,keys)
	if wrap:frame=frame.grow_individual(0,0,0,-26.)
	b.manifest.draw(b,frame)
	F.keys(b,left,keys,wrap)
	var e:Dictionary=b.current()
	if e.is_empty():
		var filtered:bool=b.query!="" or b.context.get("family",0)>0
		var pack:bool=not transfer or b.tab==1
		if not filtered and not pack and b.subject() in b.w.net.machines:
			_station(b,sheet)
			return
		var phrase:="Try another search or show all materials." if filtered else "Gather samples or take finished parts from a machine." if pack else "Use Store to move parts here from your pack."
		var title:="No matches" if filtered else "Pack empty" if pack else "Hold empty"
		if not filtered and not pack and b.subject() in b.w.hab.drawers.holds:
			title="Drawer empty"
			phrase="Switch to Store to leave up to %d parcels under this bunk. Only you can move them."%b.w.hab.drawers.CAPACITY
		D.heading(b,sheet,"Inventory",title)
		D.note(b,sheet.grow_individual(0,-158.,0,0),phrase)
		return
	if transfer and e.id.begins_with("stack/"):
		e=b.manifest.projected(b,e)
		if e.get("disabled",false) and e.has("blocked"):
			# The explanation is on the sheet. Keep the usable Plan action.
			e.verb=""
	var area:=sheet
	if e.verb!="" or e.aux!="":
		# The sheet already names this part. Keep the full output label
		# when the selected stack is an input to another tracked item.
		var action:String="Eat ×1" if food and e.verb=="Eat" else e.verb
		if action=="Craft "+e.name.to_lower() and b.measure(action,20,b.strong)+119.>sheet.size.x*.484:action="Craft"
		F.actions(b,sheet,e,action)
		area=area.grow_individual(0,0,0,-83.)
	if b.has_amount():
		F.counter(b,Rect2(area.position.x,area.end.y-60.,area.size.x,60.),amount_label,true)
		area=area.grow_individual(0,0,0,-76.)
	if e.id.begins_with("stack/"):
		if transfer and Holds.owns(b.w.net.machines.get(b.subject(),{})):
			_cells(b,area,e)
			return
		_stack(b,area,e,transfer)
		return
	if e.id in ["supply","supply_next","make_room"]:
		_queued(b,area,e)
		return
	D.heading(b,sheet,b.title,e.name)
	D.note(b,area.grow_individual(0,-145.,0,0),e.description)

# The left manifest selects a material. Its physical stacks light up here.
# Never draw the scheduled shipment as available stock.
static func _cells(b,r:Rect2,e:Dictionary)->void:
	var net=b.w.net
	var m:Dictionary=net.machines[b.subject()]
	var gauge:=Holds.ledger(net,m.id)
	var key:String=e.get("id","").trim_prefix("stack/")
	var label:String=Holds.status(net.items,m) if key=="" else b.w.item(key)
	if gauge.capacity==0:label="Container travelling"
	var title:String="Box %03d"%m.box_id if m.kind=="cradle" else b.title
	if b.page=="station":title=b.w.works.site_name(m.id)
	D.heading(b,r,title,label)
	var top:=r.position+Vector2.DOWN*132.
	D.fit(b,top,Holds.payload(gauge),24,r.size.x,D.INK,b.strong)
	if not gauge.capacity:
		D.note(b,r.grow_individual(0,-175.,0,0),"The belts open again when a container returns.")
		return
	var cells:=Holds.cells(net.items,m.stock)
	top.y+=33.
	var cols:=4 if gauge.capacity<=16 else 8
	var rows:=ceili(float(gauge.capacity)/cols)
	var step:=minf(104.,minf(r.size.x/cols,(r.end.y-top.y-86.)/rows))
	var count:int=m.stock.get(key,0)
	if step>=22.:
		for i:int in gauge.capacity:
			var cell:=Rect2(top+Vector2(i%cols,floori(float(i)/cols))*step,Vector2.ONE*step).grow(-2.)
			var full:=i<cells.size()
			var on_way:bool=not full and i<gauge.stored+gauge.incoming
			var sel:bool=full and cells[i].key==key
			b.draw_rect(cell,D.FAINT if full else D.LIFT)
			if on_way:
				b.draw_line(cell.position+Vector2(2,2),cell.end-Vector2(2,2),D.ORANGE,2.,true)
			if not full:continue
			var cargo:Dictionary=cells[i]
			Art.specimen(b,cargo.key,cell.get_center()-Vector2.DOWN*step*.07,step*.68)
			D.rule(b,Vector2(cell.position.x,cell.end.y-4.),cell.size.x*float(cargo.count)/cargo.max,D.GREEN,4.)
			if sel:b.draw_rect(cell,D.ORANGE,false,4.)
			if step>=52.:
				var ink:=Rect2(cell.end-Vector2(34,29),Vector2(32,23))
				b.draw_rect(ink,D.PAPER)
				b.copy(ink.get_center(),str(cargo.count),20,D.INK,D.TITLE,.5)
		top.y+=rows*step+22.
	if key=="":
		var code:="Open Transfer to take or store cargo." if b.page=="station" else "Use Store to load from your pack."
		D.fit(b,top,code,23,r.size.x,D.NOTE)
		return
	var note:="%d stored   ·   %d per stack   ·   %.2f kg each"%[count,Holds.size_for(net.items[key]),net.items[key].kg]
	D.fit(b,top,note,22,r.size.x,D.INK,b.strong)
	var free:int=net.manual_space(m.id,key)
	var next:="Room for %d more"%free
	if e.get("move",0)>0:next="%s ×%d   ·   %.1f kg"%["Take" if b.tab==0 else "Store",e.move,e.move*net.items[key].kg]
	if "blocked" in e:next=e.blocked
	elif e.get("intake",0)>0 or (b.tab==1 and not free):next=e.get("note","Check the intake limit and payload.")
	elif gauge.units.get(key,0)>0:next+="   ·   %d incoming"%gauge.units[key]
	D.fit(b,top+Vector2.DOWN*34.,next,22,r.size.x,D.RED if "blocked" in e else D.GREEN,b.strong)

# The slot ledger is separate from the stacks that can actually be taken.
# Keep the material already charged into a tool and cargo still on a line
# visible through a power cut, even when nothing remains on the shelf.
static func pending(w:Node,id:int)->String:
	var m:Dictionary=w.net.machines[id]
	var slots:Dictionary=w.net.manual_buffer(id)
	var notes:PackedStringArray=[]
	if slots.processing and m.recipe in w.net.recipes:
		var count:="1 slot" if slots.processing==1 else "%d slots"%slots.processing
		var output:String=w.goods(w.net.recipes[m.recipe].outputs)
		if m.batch.is_empty():notes.append("The current run reserves %s for %s."%[count,output])
		else:
			notes.append("The batch holds %s for its inputs or output, whichever needs more room."%count)
			notes.append("In process    /    "+w.goods(m.batch))
			notes.append("Output    /    "+output)
	if slots.incoming:
		notes.append("Incoming cargo reserves space until it arrives.\n"+w.goods(w.net.incoming(id)))
	return "\n\n".join(notes)

# Read the same line and packet ledger as Operation. This is a note only.
# A stopped cutter may retain its slot, and a finished run can leave
# running set for one tick. Neither is a promise of another parcel.
static func extraction(w:Node,m:Dictionary)->Dictionary:
	if m.kind not in ["digger","bore"] or not m.stock.is_empty():return {}
	var key:String=F.S.product(w,m.recipe)
	var held:bool=w.net.held.has(m.id)
	var stopped:bool=held or m.has("stock_hold") or m.get("hold_reason","")!="" or (m.limited and m.jobs.is_empty())
	var active:bool=(not stopped and key!="" and m.reserved>0 and m.progress>0.
		and m.running and m.powered and m.commissioned and m.enabled and not m.tripped)
	var state:="District in refuge" if held else Face.state_line(w,m)
	var lines:=PackedStringArray(Face._line_readings(w,m,false,key))
	if active:
		# Count only the dispatch ticks still required at the present pace.
		# This is work on the cutter, independent of any belt travel time.
		var interval:float=w.net._interval(m,w.net.recipes[m.recipe])
		var ticks:=maxi(1,ceili((.9999999-m.progress)*interval/w.net.TICK))
		lines.insert(0,"%.1f s of powered work left at this speed."%(ticks*w.net.TICK))
		state=m.status
	return {"material":key,"active":active,"state":state,"note":"\n".join(lines)}

static func _station(b,r:Rect2)->void:
	var w:Node=b.w
	var id:int=b.subject()
	var m:Dictionary=w.net.machines[id]
	if Holds.owns(m):
		_cells(b,r,{})
		return
	var inbound:Dictionary=w.net.incoming(id)
	var batch:bool=m.reserved>0 and m.recipe in w.net.recipes
	var product:String=F.S.product(w,m.recipe) if batch else inbound.keys().front() if inbound else ""
	var tap:bool=m.kind=="oxy_station"
	var heading:="Shallow ice tapped" if tap else "Next output" if batch else "On the way" if inbound else "No cargo"
	var mine:=extraction(w,m)
	if mine:
		product=mine.material
		if not batch:heading="Tray empty"
		elif not mine.active:heading="Batch on hold"
	D.heading(b,r,b.title,heading)
	var span:=clampf(r.size.y*.33,195.,291.)
	var box:=Rect2(r.position+Vector2.DOWN*135.,Vector2.ONE*span)
	if product!="":Art.study(b,box,product)
	else:F.S.Prints.draw(b,m.kind,box.grow(-10.))
	var point:=Vector2(box.end.x+23.,box.get_center().y)
	var width:=r.end.x-point.x
	var label:String="Water outlet" if tap else w.item(product) if product!="" else "No stored stacks"
	D.fit(b,point-Vector2.DOWN*56.,label,45,width,D.INK,D.TITLE)
	var status:String=w.net.Life.melt_note(m) if tap else mine.get("state",m.status)
	var running:bool=mine.get("active",m.running)
	D.fit(b,point,status,25,width,D.GREEN if running else D.NOTE,b.strong)
	if batch:
		D.fit(b,point+Vector2.DOWN*48.,"Batch   %d%%"%floori(m.progress*100.),24,width,D.INK)
		F.band(b,Rect2(point+Vector2.DOWN*78.,Vector2(width,12.)),m.progress,D.GREEN if running else D.ORANGE,10)
	D.rule(b,r.position+Vector2.DOWN*(164.+span),r.size.x)
	var note:=pending(w,id)
	if tap:
		note="No cargo needed. Grid power melts one unit of water every 30 seconds. Connect a hose to Hearth for automatic delivery. Suit filling uses the valve."
	elif mine:
		note=mine.note+("\n"+note if note!="" else "")
	elif m.kind in ["digger","bore"]:
		if note!="":note+="\n\n"
		note+="Collect ore here after a run finishes, or send it along a belt. This extractor takes no cargo from your pack."
	elif note=="":
		if m.kind in ["depot","junction"]:note="Use Store to move dry cargo here from your pack."
		elif m.kind in w.net.STORAGE or m.kind in ["radiator","fuel_cell"]:note="Supply this station by pipe."
		elif m.recipe in w.net.recipes:note="Inputs for the next run\n"+w.goods(w.net.recipes[m.recipe].inputs)
		else:note="Check Operation before delivering materials."
	D.note(b,r.grow_individual(0,-191.-span,0,0),note)

static func _health_readout(b,r:Rect2,key:String,verb:String)->Rect2:
	if r.size.y<38.:return r
	var pilot=b.w.pilot
	var current:int=pilot.health_points()
	var healed:int=pilot.health_points(key)
	var p:=r.position+Vector2.DOWN*20.
	var width:=r.size.x
	var status:="Health   %d / 100"%current
	D.fit(b,p,status,29,width*.45,D.RED if current<=50 else D.INK,D.TITLE)
	if healed>current:
		var label:="After one" if verb=="Eat" else "Indoors"
		D.fit(b,p+Vector2.RIGHT*width,"%s   %d / 100"%[label,healed],29,width*.55,D.GREEN,D.TITLE,1.)
	if r.size.y<64.:return r.grow_individual(0,-42.,0,0)
	var bar:=r.position+Vector2.DOWN*45.
	D.rule(b,bar,width,D.FAINT,14.)
	if healed>current:D.rule(b,bar,width*healed/100.,D.GREEN,14.)
	if current>0:D.rule(b,bar,width*current/100.,D.INK,14.)
	if current>0 and healed>current:
		D.rule(b,bar+Vector2.RIGHT*(width*current/100.-1.),2.,D.PAPER,14.)
	return r.grow_individual(0,-88.,0,0)

static func _stack(b,r:Rect2,e:Dictionary,transfer:bool)->void:
	var key:String=e.id.trim_prefix("stack/")
	var info:Dictionary=b.w.net.items[key]
	var take:bool=transfer and b.tab==0
	var stock:Dictionary=b.w.ops.stock(b.subject() if take else 1)
	var count:int=stock.get(key,0)
	var measure:float=info.kg*count
	var goal:int=e.details.get("goal",0)
	var category:String=b.manifest.family_label(b.w,key)
	if goal>0:category="Tracked   /   "+e.details.get("job","Current job")
	D.heading(b,r,category,e.name,"In storage" if take else "In pack")
	var h:=clampf(r.size.y*.398,205.,318.) if transfer else clampf(r.size.y*.34,156.,270.)
	var face:=Rect2(r.position+Vector2.DOWN*125.,Vector2(r.size.x,h))
	var part_space:=face.size.x*.515
	var plate:=Rect2(face.position,Vector2(part_space,h))
	Art.study(b,plate,key)
	var w:=face.size.x-part_space-25.
	var point:=Vector2(plate.end.x+25.,plate.get_center().y)
	var limit:=30. if w<305. else 36.
	var total:="× "+str(count)
	D.fit(b,point-Vector2.DOWN*limit*1.65,total,74,w,D.INK,D.TITLE)
	D.rule(b,point-Vector2.DOWN*9.,w)
	for i in 2:
		var at:=point+Vector2.DOWN*(limit*(i+1)-6.)
		var width:=w*.38
		if i==0 and goal>0:
			D.fit(b,at,"%d / %d for this job"%[count,goal],24,w,D.GREEN if count>=goal else D.INK,b.strong)
			continue
		D.fit(b,at,"Stack" if i else "Unit",23,width,D.NOTE)
		D.fit(b,at+Vector2.RIGHT*w,"%.2f kg"%(measure if i else info.kg),25,w-width,D.INK,D.TITLE,1.)
	var body:String=e.description.get_slice("\n\n",0)
	body=e.description.substr(body.length()+2).strip_edges()
	var area:=r.grow_individual(0,-(125.+h+13.),0,0)
	if not transfer:
		var armed:bool=e.aux.begins_with("Confirm")
		var purpose:String="Confirm to leave these parts in a case at your feet." if armed else b.manifest.purpose(b.w,key)
		D.fit(b,area.position+Vector2.DOWN*16.,purpose,23,area.size.x,D.RED if armed else D.INK,b.strong)
		area=area.grow_individual(0,-51.,0,0)
		if not armed and key in b.w.pilot.FOOD:
			area=_health_readout(b,area,key,e.verb)
		b.manifest.recipes(b,area,key)
		return
	var batch:String=e.details.get("batch","")
	if batch!="" and batch in b.w.net.recipes:
		_idle_batch(b,area,batch)
		return
	if "room" in e:
		body=body.substr(body.find("\n")+1).strip_edges()
		area=_reserved(b,area,e,count,info.fluid)
	elif "move" in e and e.move>0:
		var axis:=area.position+Vector2(0,28.)
		var cap:=area.size.x*.366
		D.rule(b,area.position,area.size.x)
		D.fit(b,axis,b.title if take else "Pack",24,cap,D.INK,D.TITLE)
		D.fit(b,axis+Vector2.RIGHT*area.size.x,"Pack" if take else b.title,24,cap,D.INK,D.TITLE,1.)
		var mid:=axis+Vector2.RIGHT*area.size.x*.5
		b.copy(mid-Vector2(18.,0.),str(e.move),26,D.GREEN,D.TITLE,.5)
		D.Marks.draw(b,"forward",Rect2(mid+Vector2(17.,-17.),Vector2.ONE*34.),D.GREEN)
		area=area.grow_individual(0,-59.,0,0)
	if "blocked" in e:
		D.fit(b,area.position+Vector2.DOWN*13.,e.blocked,22,area.size.x,D.RED,b.strong)
		area=area.grow_individual(0,-37.,0,0)
		if not take and e.blocked=="Drawer full":
			body="Switch to Take to free space. Parcels stay in your pack until you move them."
		elif take and e.blocked=="Pack full":
			body="Free at least %.2f kg in your pack to take one unit."%maxf(.01,info.kg-(b.w.pilot.load_limit-b.w.pilot.load_kg()))
		elif e.blocked=="Out of reach":
			body="Return to this hold before moving cargo."
		elif e.blocked=="Kits only":
			body="Store life-support kits here. Use Orders to deliver a shipment or a depot to store spare parts."
		elif e.blocked=="Kit rack full":
			body="Sealed kits, kits in use and incoming deliveries all need a bay. Wait for a kit to run out or take a sealed one."
		elif e.blocked=="Wrong input":
			body="This machine cannot use that part with its current settings. Check its recipe or store the part in a depot."
		elif e.blocked=="Not in queue":
			body="None of the queued recipes needs this part. Review the orders on the machine before loading."
		elif e.blocked=="No more needed":
			body="The queue already has enough of this ingredient, including items on the way."
		elif e.blocked=="Pipes only":
			body="Connect a pipe to supply this machine. Sealed cargo stays in your pack."
		elif e.blocked=="No active order":
			body="Choose a batch at the machine before loading ingredients."
		elif e.blocked=="Intake limit":
			body="Space is reserved for other ingredients or incoming cargo. Wait for the next batch."
		elif e.blocked in ["Free storage first","Storage full"]:
			body="Collect finished parts or clear the outgoing belt to make room."
		elif e.blocked=="Output only":
			body="Use Take to collect a finished batch. An extractor accepts no cargo from your pack."
	if e.get("spare",0)>0:
		var label:="Move %d spare"%e.spare if "room" in e else "Move stack   ×%d"%e.spare
		var shortcut:="LS" if b.inputs.pad else "Shift Enter"
		var button:=Rect2(area.position.x,area.end.y-55.,minf(411.,area.size.x),55.)
		D.button(b,button,"quick",label,shortcut)
		area=area.grow_individual(0,0,0,-62.)
	if transfer and b.subject() in b.w.net.machines and not info.fluid and not "room" in e and not "blocked" in e:
		var note:=pending(b.w,b.subject())
		if note!="":body=note
	D.note(b,area,body,21)

# This is a possible batch, never an order or a transfer. Keep the output
# and one-batch bill together, even when the input has several uses.
static func _idle_batch(b,r:Rect2,key:String)->void:
	var w:Node=b.w
	var rule:Dictionary=w.net.recipes[key]
	var count:int=rule.outputs.size()
	var product:String=rule.outputs.keys()[0]
	var goods:Dictionary=rule.outputs
	var result:String=w.goods(goods) if count==1 else rule.name
	var seconds:String=("%.1f"%rule.seconds).trim_suffix(".0")
	var timing:=seconds+" s at 100%"
	var box:=Rect2(r.position,Vector2(r.size.x,clampf(r.size.y*.46,87.,137.)))
	b.draw_rect(box,D.DARK)
	b.draw_rect(Rect2(box.position,Vector2(5.,box.size.y)),D.ORANGE)
	var inset:=box.size.y-16.
	Art.study(b,Rect2(box.position+Vector2(12.,8.),Vector2.ONE*inset),product)
	var at:=box.position+Vector2(inset+24.,box.size.y*.30)
	var width:=box.size.x-inset-43.
	D.fit(b,at,"One batch   /   "+timing,20,width,D.SILVER,b.strong)
	D.fit(b,at+Vector2.DOWN*box.size.y*.39,result,33,width,D.PAPER,D.TITLE)
	var lines:String="Needs "+w.goods(rule.inputs)
	if count>1:lines+="\nMakes "+w.goods(goods)
	lines+="\n\nChoose a batch size and queue it first. Then return here to load the ingredients."
	D.note(b,r.grow_individual(0,-box.size.y-13.,0,0),lines,21,D.INK)

static func _reserved(b,r:Rect2,e:Dictionary,count:int,fluid:bool)->Rect2:
	var slots:=[e.room.next,e.room.later,e.room.free]
	var names:=["Next run","Later runs","Unreserved" if fluid else "Free to take"]
	var cell:=r.size.x/3.
	var x:=r.position.x
	for i in 3:
		var point:=r.position+Vector2(i*cell,15.)
		var ink:Color=[D.RED,D.NOTE,D.GREEN][i]
		D.fit(b,point,names[i],21,cell-64.,D.INK,b.strong)
		b.copy(point+Vector2(cell-16.,0.),str(slots[i]),25,ink,D.TITLE,1.)
		var width:float=r.size.x*slots[i]/maxi(count,1)
		if width>0.:b.draw_rect(Rect2(x,point.y+26.,maxf(1.,width-3.),10.),ink)
		x+=width
	r=r.grow_individual(0,-71.,0,0)
	var deficit:int=e.get("move",mini(count,b.quantity()))-e.room.free
	if deficit>0 and not fluid:
		var warning:="This move takes %d reserved part%s."%[deficit,"s" if deficit>1 else ""]
		D.fit(b,r.position+Vector2.DOWN*13.,warning,22,r.size.x,D.RED,b.strong)
		r=r.grow_individual(0,-37.,0,0)
	return r

static func _queued(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var queue:Dictionary=w.net.queue_window(b.subject())
	var release:bool=e.id=="make_room"
	var one:bool=e.id=="supply_next"
	var title:="Make room" if release else "Next order" if one else "Load orders"
	D.heading(b,r,b.title,title,e.readout)
	r=r.grow_individual(0,-137.,0,0)
	if queue.is_empty() or (release and not e.has("quote")):
		D.note(b,r,e.description)
		return
	var plan:Dictionary=w.ops.queue_load(b.subject(),one)
	var buffer:Dictionary=plan.buffer
	var stock:Dictionary=w.ops.stock(b.subject())
	var parts:Dictionary=e.quote.parts if release else plan.ready
	var n:int=w.net.total(parts)
	var product:String=w.net.recipes[queue.recipe].name if queue.order else "Workshop"
	var view:=clampf(r.size.y*.32,155.,222.)
	var rect:=Rect2(r.position,Vector2(view,view))
	if queue.order:Art.study(b,rect,F.S.product(w,queue.recipe))
	else:D.Marks.draw(b,"production",rect.grow(-26.),D.NOTE)
	var axis:=Vector2(rect.end.x+23.,rect.get_center().y)
	var span:=r.end.x-axis.x
	D.fit(b,axis-Vector2.DOWN*52.,product,36,span,D.INK,D.TITLE)
	var status:=("1 run left" if queue.runs==1 else "%d runs left"%queue.runs) if queue.order else "Idle"
	D.fit(b,axis-Vector2.DOWN*10.,status,23,span,D.NOTE)
	var goal:="Unload %d parts   /   %.2f kg"%[n,e.quote.kg] if release else "Load %d of %d parts"%[n,w.net.total(plan.due)]
	if not release and not n:goal=plan.reason
	D.fit(b,axis+Vector2.DOWN*42.,goal,26,span,D.RED if release or (not n and not plan.due.is_empty()) else D.GREEN,b.strong)
	var p:=r.position+Vector2.DOWN*(view+27.)
	var names:=["Stored","In use","On way","Free"] if r.size.x<735. else ["Stored","In process","Incoming","Free"]
	var figures:=[buffer.stored,buffer.processing,buffer.incoming,buffer.free]
	var cell:=r.size.x*.25
	for i in names.size():
		var point:=p+Vector2.RIGHT*i*cell
		D.fit(b,point,names[i],20,cell-b.measure(str(figures[i]),24,D.TITLE)-21.,D.NOTE)
		b.copy(point+Vector2.RIGHT*(cell-13.),str(figures[i]),24,D.RED if i==3 and queue.blocked else D.INK,D.TITLE,1.)
	var rail:=Rect2(p+Vector2.DOWN*28.,Vector2(r.size.x,12.))
	F.band(b,rail,1.-float(buffer.free)/buffer.capacity,D.RED if queue.blocked else D.GREEN,buffer.capacity)
	var guidance:="Other orders stay in your pack." if one else "Inputs for the next run have priority."
	if release:guidance="Keep the next run’s inputs. Bring the missing parts, then use Store → Next order."
	elif queue.blocked:guidance="Free %d more slots to start %s."%[queue.blocked,product]
	elif plan.due.is_empty():guidance="All requested inputs are covered."
	var area:=r.grow_individual(0,-view-99.,0,-74.)
	var foot:=Vector2(area.position.x,area.end.y+16.)
	var lines:PackedStringArray=b.wrap_text(guidance,21,r.size.x)
	for i in mini(2,lines.size()):
		D.fit(b,foot+Vector2.DOWN*27.*i,lines[i],21,r.size.x,D.RED if queue.blocked and not release else D.NOTE)
	var order:Array=parts.keys() if release else queue.gap.keys()
	if not release:
		for source in [parts,plan.due]:
			for k in source:
				if k not in order:order.append(k)
	if order.is_empty():return
	var at:=area.position+Vector2.DOWN*13.
	var cols:=[r.size.x*.629,r.size.x*.81,r.size.x]
	var labels:=["Stored","Leave","Take"] if release else ["Next run","Order" if one else "Queue","Load"]
	b.copy(at,"Parts to unload" if release else "Missing inputs",22,D.INK,b.strong)
	for i in 3:b.copy(at+Vector2.RIGHT*cols[i],labels[i],20,D.NOTE,b.strong,1.)
	D.rule(b,at+Vector2.DOWN*24.,r.size.x,D.INK,2.)
	var limit:=maxi(1,floori((area.size.y-38.)/58.))
	var start:=0
	if limit<order.size():
		limit=maxi(1,floori((area.size.y-95.)/58.))
		F.pager(b,area,ceili(float(order.size())/limit))
		start=b.note_index*limit
	for k in order.slice(start,start+limit):
		at.y+=58.
		Art.specimen(b,k,at+Vector2.RIGHT*25.,52.)
		D.fit(b,at+Vector2.RIGHT*64.,w.item(k),22,cols[0]-153.,D.INK,b.strong)
		var qty:int=parts.get(k,0)
		var figures_row:=[stock[k],stock[k]-qty,qty] if release else [queue.gap.get(k,0),plan.due.get(k,0),qty]
		for j in 3:
			var ink:=D.GREEN if j==2 and qty else D.RED if j==0 and figures_row[0] and not release else D.INK
			b.copy(at+Vector2.RIGHT*cols[j],str(figures_row[j]) if figures_row[j] or release else "–",24,ink,D.TITLE,1.)
		D.rule(b,at+Vector2.DOWN*28.,r.size.x)

static func _emblem(b,id:String)->Array:
	if id.begins_with("near/"):
		var site:Dictionary=b.w.works.sites.get(int(id.get_slice("/",1)),{})
		return ["design",site.kind] if site else ["mark","inventory"]
	var art:={"cell":"cell","gas":"oxygen_pack","health":"ration","thrust":"suit_pack","craft":"toolkit","walk":"dust_boot"}
	if art.has(id):return ["item",art[id]]
	return ["mark","locator" if id=="locator" else "pack"]

static func _companions(b,left:Rect2,frame:Rect2,r:Rect2)->void:
	b.manifest.mass(b,Rect2(frame.position,Vector2(frame.size.x,77.)))
	F.index(b,frame.grow_individual(0,-79.,0,0),_emblem,106. if b.tab==1 else 85.)
	F.footer(b,left)
	var e:Dictionary=b.current()
	if e.is_empty():
		D.heading(b,r,"Inventory","No matches")
		D.note(b,r.grow_individual(0,-144.,0,0),"Clear the search to see all entries.")
		return
	# The equipment list carries the full readout. Use the narrow slip for
	# one complete status, including when the text scale is high.
	var status:String=e.readout
	if b.tab==1 and status=="":
		match e.id:
			"gas":status="Reserve loaded" if b.w.pilot.emergency else "No reserve"
			"health":status="%d rations"%b.w.pilot.cargo.get("ration",0)
			"cell","thrust","craft":status=e.note
	D.heading(b,r,b.tabs[b.tab],e.name,status)
	F.actions(b,r,e)
	r=r.grow_individual(0,-127.,0,-88. if e.verb!="" or e.aux!="" else 0.)
	if e.id.begins_with("near/"):
		var stock:Dictionary=b.w.ops.stock(int(e.id.get_slice("/",1)))
		_nearby(b,r,stock)
		return
	var key:=_emblem(b,e.id)
	if key[0]=="item":
		var side:=minf(r.size.x*.57,r.size.y*.519)
		var box:=Rect2(r.get_center().x-side*.5,r.position.y+12.,side,side)
		Art.study(b,box,key[1])
		r=r.grow_individual(0,-side-49.,0,0)
		var pilot=b.w.pilot
		var slot:Dictionary={
			"cell":["Suit charge",pilot.charge],
			"gas":["Oxygen",pilot.oxygen_fraction()],
			"health":["Health",pilot.health*.01],
			"thrust":["Propellant",pilot.propellant/180.],
			"craft":["Pack mass",pilot.load_kg()/pilot.load_limit],
			"walk":["Oxygen",pilot.oxygen_fraction()],
		}
		var reading:Array=slot[e.id]
		b.copy(r.position,reading[0],29,D.INK,D.TITLE)
		b.copy(Vector2(r.end.x,r.position.y),"%d%%"%roundi(reading[1]*100.),29,D.INK,D.TITLE,1.)
		F.band(b,Rect2(r.position+Vector2.DOWN*33.,Vector2(r.size.x,11.)),reading[1],D.GREEN,20)
		r=r.grow_individual(0,-77.,0,0)
	D.note(b,r,e.description,24)

static func _nearby(b,r:Rect2,stock:Dictionary)->void:
	var mass:float=b.w.pilot.mass(stock)
	D.fit(b,r.position+Vector2.DOWN*31.,"%.2f kg"%mass if stock else "Empty",36,r.size.x,D.INK,D.TITLE)
	r=r.grow_individual(0,-81.,0,0)
	var limit:=maxi(1,floori(r.size.y/66.))
	var offset:=0
	if stock.size()>limit:
		limit=maxi(1,floori((r.size.y-64.)/66.))
		F.pager(b,r,ceili(float(stock.size())/limit))
		offset=b.note_index*limit
	var at:=r.position+Vector2.DOWN*32.
	for k in b.manifest.sorted_keys(b,stock).slice(offset,offset+limit):
		Art.specimen(b,k,at+Vector2.RIGHT*32.,60.)
		D.fit(b,at+Vector2.RIGHT*86.,b.w.item(k),25,r.size.x-301.,D.INK,b.strong)
		D.fit(b,at+Vector2.RIGHT*(r.size.x-138.),"× %d"%stock[k],25,70.,D.INK,D.TITLE,1.)
		b.copy(at+Vector2.RIGHT*r.size.x,"%.2f kg"%(stock[k]*b.w.net.items[k].kg),21,D.NOTE,b.strong,1.)
		D.rule(b,at+Vector2.DOWN*32.,r.size.x)
		at.y+=66.
