extends RefCounted
## Inspectors share one stable lower edge. Their action and amount controls
## remain available even when the operator pages through long diagnostics.
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const Research:=preload("res://scripts/frontier/ui/research_view.gd")
const Freight:=preload("res://scripts/frontier/ui/freight_view.gd")
const Links:=preload("res://scripts/frontier/ui/inspection_links.gd")
const Sheet:=preload("res://scripts/frontier/ui/order_sheet.gd")
const RailSurvey:=preload("res://scripts/frontier/ui/rail_survey.gd")
const Programme:=preload("res://scripts/frontier/ui/programme_view.gd")
const Process:=preload("res://scripts/frontier/ui/process_view.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")

static func desk(b,r:Rect2,e:Dictionary,map)->void:
	var w:Node=b.w
	var inside:=r.grow(-23.)
	var p:=inside.position
	var chart:=Rect2(p,Vector2(inside.size.x,roundf(inside.size.y*.335)))
	map.present(b,chart)
	var cell:=chart.size.x/3.
	var v:=[w.pilot.reserve/w.pilot.EVA_SECONDS,w.pilot.charge,w.pilot.load_kg()/w.pilot.load_limit]
	for i in 3:
		var anchor:=Vector2(p.x+i*cell,chart.end.y+34.)
		var col:Color=S.LACK if (v[i]>.92 if i==2 else v[i]<.3) else S.READY
		var key:String=["oxygen","battery","pack"][i]
		var value:String="%.1f kg"%w.pilot.load_kg() if i==2 else "%d%%"%roundi(v[i]*100)
		S.Marks.draw(b,key,Rect2(anchor-Vector2(0,18),Vector2.ONE*36),S.TEXT)
		b.copy(anchor+Vector2(49,0),value,22,S.TEXT,b.strong)
		S.band(b,Rect2(anchor.x,anchor.y+23,cell-16.,8.),v[i],col,10)
	var row:=Vector2(p.x,chart.end.y+114.)
	S.fit(b,row,"SANDBOX" if w.sandbox else w.career.name_for().to_upper(),19,inside.size.x,S.ACCENT,b.SMALL)
	var status:String=w.career.objective(w)
	if not w.pilot.pin.is_empty():status="Marked    "+w.pilot.pin.name
	elif w.sandbox:status="Unlimited materials" if w.unlimited else "Local supplies"
	S.fit(b,row+Vector2(0,34),status,23,inside.size.x,S.TEXT,b.strong)
	S.rule(b,row+Vector2(0,63),inside.size.x)
	var header:=row+Vector2(0,111)
	S.fit(b,header,e.name,30,inside.size.x,S.TEXT,b.strong)
	var button:=Rect2(inside.position.x,inside.end.y-61,inside.size.x,61.)
	var body:=Rect2(header.x,header.y+31,inside.size.x,button.position.y-header.y-41)
	notes(b,body,e.description)
	S.actions(b,button,e)

static func draw(b,outer:Rect2,e:Dictionary)->void:
	var r:=outer.grow(-23.)
	var key:String=e.id
	if key.begins_with("stack/") and b.page=="transfer":e=b.manifest.projected(b,e)
	var design:bool=b.page=="build" and key in b.w.works.cards
	var control:bool=b.page=="tools" and b.tab==0
	if e.verb!="":
		var controls:=Rect2(r.position.x,r.end.y-61,r.size.x,61.)
		if not Links.controls(b,controls,e):S.actions(b,controls,e,design)
		r=r.grow_individual(0,0,0,-79.)
	if b.has_amount():
		_amount(b,Rect2(r.position.x,r.end.y-58,r.size.x,58.))
		r=r.grow_individual(0,0,0,-76.)
	elif control:
		var p:=Vector2(r.position.x,r.end.y-52)
		S.button(b,Rect2(p,Vector2(112,52)),"−","prev")
		S.button(b,Rect2(p+Vector2(122,0),Vector2(112,52)),"+","next")
		b.copy(p+Vector2(254,25),"← →    Adjust",20,S.SECOND)
		r=r.grow_individual(0,0,0,-70.)
	if b.page=="dispatch" and b.context.has("survey") and key in ["confirm","obstacle"]:
		RailSurvey.draw(b,r,e,notes)
		return
	if design:
		_building(b,r,e)
		return
	if b.page=="craft" and b.tab!=2 and key in b.w.net.recipes:
		_fabricate(b,r,e)
		return
	if key.begins_with("stack/") and b.page in ["inventory","transfer"]:
		_stack(b,r,e)
		return
	if b.page=="transfer" and key in ["supply","supply_next","make_room"]:
		_queued(b,r,e)
		return
	if b.page=="loads" and b.power.equipment(b,r,e,notes):return
	if Research.draw(b,r,e,notes):return
	if Freight.draw(b,r,e,notes):return
	if Sheet.draw(b,r,e,pager):return
	if Programme.draw(b,r,e,notes,pager):return
	if Process.draw(b,r,e,notes):return
	_plain(b,r,e)

static func _amount(b,r:Rect2)->void:
	b.amount_area=r
	var all:bool=b.page in ["inventory","transfer"]
	var name:="Runs" if b.page in ["configure","craft"] else "Quantity"
	if b.page=="intake":name="Limit"
	var cap:=clampf(r.size.x*.206,107.,167.)
	if all and r.size.x<658.:cap=0.
	if cap>0.:
		S.fit(b,Vector2(r.position.x,r.get_center().y),name,22,cap-12.,S.SECOND,b.strong)
	var step_count:=7.9 if all else 6.55
	var cell:=(r.size.x-cap)/step_count
	var x:=r.position.x+cap
	for k in ["ten_less","prev","amount","next","ten_more","all"]:
		if k=="all" and not all:break
		var width:float=cell*({"amount":2.05,"all":1.35,"ten_more":1.25,"ten_less":1.25}.get(k,1.))
		var box:=Rect2(x,r.position.y,width-6.,r.size.y)
		if k=="amount":
			b.area(box,k)
			S.window(b,box)
			if b.amount_edit or b.hovered==k:b.draw_rect(box,S.ACCENT,false,2.)
			var text:="ALL" if b.quantity()==99999 else str(b.quantity())
			if b.amount_edit:text=(b._digits+"▏") if b._digits!="" else "▏"
			S.fit(b,box.get_center(),text,26,box.size.x-9.,S.ACCENT if b.amount_edit else S.TEXT,b.strong,.5)
		else:
			var labels:={"ten_less":"−10","prev":"−","next":"+","ten_more":"+10","all":"One" if b.quantity()==99999 else "All"}
			S.button(b,box,labels[k],k)
		x+=width

static func _title(b,p:Vector2,width:float,e:Dictionary)->void:
	var tag:String=e.readout
	var tag_width:float=minf(width*.39,b.measure(tag,21,b.strong)+20.) if tag else 0.
	S.fit(b,p+Vector2(0,18),e.name,30,width-tag_width,S.TEXT,b.strong)
	if tag:S.fit(b,p+Vector2(width,19),tag,21,tag_width-12.,S.lamps(b,e,false),b.strong,1.)
	S.fit(b,p+Vector2(0,58),e.note,21,width,S.lamps(b,e,false) if e.tint==b.WARN else S.SECOND)

static func _plain(b,r:Rect2,e:Dictionary)->void:
	var p:=r.position
	var design:String=b.w.works.sites.get(b.subject(),{}).get("kind","") if b.page in ["station","vehicle"] else ""
	if design!="":
		S.Prints.draw(b,design,Rect2(p+Vector2(0,-7),Vector2.ONE*91.))
		_title(b,p+Vector2(107,0),r.size.x-107.,e)
	else:_title(b,p,r.size.x,e)
	S.rule(b,p+Vector2(0,91),r.size.x)
	notes(b,r.grow_individual(0,-114,0,0),e.description)

static func notes(b,r:Rect2,text:String)->void:
	if text=="" or r.size.y<22.:return
	var px:=22
	text=text.strip_edges()
	var lines:PackedStringArray=b.wrap_text(text,px,r.size.x)
	if lines.size()*px*1.32>r.size.y:
		px=20
		lines=b.wrap_text(text,px,r.size.x)
		if lines.size()*px*1.32>r.size.y:
			while lines.has(""):lines.remove_at(lines.find(""))
	var height:=px*1.31
	var limit:=maxi(1,floori(r.size.y/height))
	if lines.size()>limit:
		limit=maxi(1,floori((r.size.y-53.)/height))
		var pages:=ceili(float(lines.size())/limit)
		pager(b,r,pages)
	var begin:int=b.note_index*limit if lines.size()>limit else 0
	var y:=r.position.y+px*.62
	for i in range(begin,mini(begin+limit,lines.size())):
		S.fit(b,Vector2(r.position.x,y),lines[i],px,r.size.x,S.TEXT)
		y+=height

static func pager(b,r:Rect2,pages:int)->void:
	b.notes_area=r
	b.note_count=pages
	b.note_index=clampi(b.note_index,0,pages-1)
	var base:=Vector2(r.position.x,r.end.y-45)
	var page:="%d / %d"%[b.note_index+1,pages]
	S.button(b,Rect2(base,Vector2(53,45)),"","note_prev","",false,"back")
	b.copy(base+Vector2(113,23),page,18,S.TEXT,b.strong,.5)
	S.button(b,Rect2(base+Vector2(172,0),Vector2(53,45)),"","note_next","",false,"forward")
	var hint:="Right stick    ↑ ↓" if b.inputs.pad else "Wheel    or    ,  ."
	S.fit(b,base+Vector2(250,23),hint,18,r.size.x-250,S.SECOND)

static func _building(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var card:Dictionary=w.works.cards[e.id]
	var stock:Dictionary=w.works.available(w.actor.position)
	var missing:Dictionary={} if w.unlimited else Supply.shortfall(card.cost,stock)
	var width:=r.size.x
	var p:=r.position
	var locked:bool=e.readout.begins_with("ERA")
	var label:="Ready to build" if not missing else "%d short"%w.net.total(missing)
	if locked:label=e.readout
	var ink:Color=S.READY if not locked and missing.is_empty() else S.LACK
	S.fit(b,p+Vector2(0,17),e.name,32,width-159,S.TEXT,b.strong)
	S.fit(b,p+Vector2(width,17),label,20,152.,ink,b.strong,1.)
	var size:Vector3=card.size
	var sizes:="%.1f × %.1f m    ·    %.1f m high"%[size.x,size.z,size.y]
	if card.get("kw",0.)>0.:sizes+="    ·    %.2f kW"%card.kw
	if locked:sizes+="    ·    "+e.note
	S.fit(b,p+Vector2(0,59),sizes,21,width,S.SECOND)
	var px:=21
	var description:PackedStringArray=b.wrap_text(e.description,px,width)
	if description.size()>3:
		px=19
		description=b.wrap_text(e.description,px,width)
	var n:=description.size()
	var block:=r.grow_individual(0,-91.,0,-(n*px*1.29+28.))
	var y:=block.end.y+30.
	for note in description:
		b.clipped(Vector2(p.x,y),note,px,width,S.TEXT)
		y+=px*1.29
	var split:=roundf(block.size.x*.5)
	var projection:=Rect2(block.position,Vector2(split-7.,block.size.y-57.))
	S.window(b,projection)
	S.reticle(b,projection)
	var area:=projection.grow(-9.)
	var model:Texture2D=b.thumbnail(e.id)
	if model:
		var factor:=minf(area.size.x/model.get_width(),area.size.y/model.get_height())
		var shape:=model.get_size()*factor
		b.draw_texture_rect(model,Rect2(area.get_center()-shape*.5,shape),false)
	else:S.Prints.draw(b,e.id,area)
	S.button(b,Rect2(projection.position.x,block.end.y-47.,60.,47.),"","turn_left","",false,"back")
	S.button(b,Rect2(projection.end.x-60.,block.end.y-47.,60.,47.),"","turn_right","",false,"forward")
	b.copy(Vector2(projection.get_center().x,block.end.y-25.),"Rotate",19,S.SECOND,b.strong,.5)
	var list:=block.grow_individual(-split-10,0,0,0)
	_materials(b,list,card.cost,stock,w.unlimited)

static func _materials(b,r:Rect2,cost:Dictionary,stock:Dictionary,unlimited:=false,head:="Materials",label:="Have / Need")->void:
	var p:=r.position+Vector2(0,16)
	S.fit(b,p,head,20,r.size.x-111.,S.TEXT,b.strong)
	b.copy(Vector2(r.end.x,p.y),label,18,S.SECOND,b.typeface,1.)
	S.rule(b,p+Vector2(0,22),r.size.x)
	var rh:=minf(65.,(r.size.y-39.)/maxi(1,cost.size()))
	for k in cost:
		var have:int=stock.get(k,0)
		var need:int=cost[k]
		var ready:bool=unlimited or have>=need
		var ink:Color=S.READY if ready else S.LACK
		var at:=Vector2(r.position.x,p.y+22.+rh*.5)
		var side:=clampf(rh-7.,20.,50.)
		S.Parts.draw(b,k,Rect2(at.x,at.y-side*.5,side,side))
		at.x+=side+8.
		var amount:="∞ / %d"%need if unlimited else "%d / %d"%[have,need]
		var amount_w:float=b.measure(amount,19,b.strong)
		var name_w:=r.end.x-at.x-amount_w-10.
		S.fit(b,at,b.w.item(k),20,name_w,S.TEXT,b.typeface,0.,17)
		b.copy(Vector2(r.end.x,at.y),amount,19,ink,b.strong,1.)
		p.y+=rh
		S.rule(b,Vector2(r.position.x,p.y+22.),r.size.x,Color(S.RIM,.69))

static func _product(b,r:Rect2,key:String,amount:int,title:String,subtitle:String,ink:Color)->void:
	var side:=minf(r.size.y,r.size.x*.34)
	var window:=Rect2(r.position,Vector2.ONE*side)
	S.window(b,window)
	S.reticle(b,window)
	S.Parts.draw(b,key,window.grow(-10.))
	var p:=Vector2(window.end.x+27.,r.get_center().y)
	var width:=r.end.x-p.x
	S.fit(b,p-Vector2(0,53.),title.to_upper(),18,width,S.SECOND,b.SMALL)
	var qty:="× %d"%amount
	var right:=minf(width*.4,b.measure(qty,29,b.strong))
	S.fit(b,p-Vector2(0,7.),b.w.item(key),33,width-right-13.,S.TEXT,b.strong)
	S.fit(b,Vector2(r.end.x,p.y-7.),qty,29,right,S.TEXT,b.strong,1.)
	S.rule(b,p+Vector2(0,22.),width,S.RIM)
	S.fit(b,p+Vector2(0,53.),subtitle,22,width,ink,b.strong)

static func _fabricate(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var recipe:Dictionary=w.net.recipes[e.id]
	var forge:Dictionary=w.ops.forge
	var crafting:bool=forge.get("key")==e.id
	var key:=S.product(w,e.id)
	var count:int=forge.get("total",forge.remaining) if crafting else b.quantity()
	var cost:={}
	Supply.add(cost,recipe.inputs,count)
	var pack:Dictionary=w.pilot.cargo
	var short:=Supply.shortfall(cost,pack)
	var need:int=w.works.cards.hearth.cost.get(key,0) if not w.works.count("hearth") else 0
	var category:="Portable fabricator"
	var text:="%d run%s    /    %s"%[count,"s" if count>1 else "",e.readout]
	var ink:=S.LACK if not short.is_empty() else S.READY
	var progress:=0.
	if crafting:
		var cycles:float=forge.remaining-forge.time/recipe.seconds
		var seconds:float=cycles*recipe.seconds*(.5 if w.career.has("processing") else 1.)
		progress=1.-cycles/count
		text="%d of %d runs finished    /    %d s left"%[count-forge.remaining,count,ceili(seconds)]
		ink=S.READY
		category="In production"
	elif not short.is_empty():text+="    /    %d missing"%w.net.total(short)
	else:text+="    /    Ready"
	var size:=clampf(r.size.y*.38,149.,216.)
	_product(b,Rect2(r.position,Vector2(r.size.x,size)),key,count*recipe.outputs[key],category,text,ink)
	var area:=r.grow_individual(0,-size-25.,0,-70. if need else 0.)
	if crafting:
		S.band(b,Rect2(area.position,Vector2(area.size.x,8.)),progress,ink,count if count<=30 else 0)
		area=area.grow_individual(0,-21.,0,-39.)
		b.copy(Vector2(r.position.x,area.end.y+20.),"Pack space reserved for finished parts.",20,S.SECOND)
		_materials(b,area,cost,forge.escrow,false,"In tool","Held / Started")
	else:_materials(b,area,cost,pack,false,"Ingredients")
	if need:
		var amount:int=pack.get(key,0)
		var colour:=S.READY if amount>=need else S.ACCENT
		var row:=Vector2(r.position.x,r.end.y-44.)
		S.Marks.draw(b,"home",Rect2(row-Vector2(0,19),Vector2.ONE*38.),S.TEXT)
		b.copy(row+Vector2(52,0),"First Hearth",22,S.TEXT,b.strong)
		b.copy(Vector2(r.end.x,row.y),"%d / %d carried"%[amount,need],21,colour,b.strong,1.)
		S.band(b,Rect2(r.position.x,r.end.y-12.,r.size.x,10.),float(amount)/need,colour,need if need<40 else 0)

static func _stack(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var key:String=e.id.trim_prefix("stack/")
	var info:Dictionary=w.net.items[key]
	var take:bool=b.page=="transfer" and b.tab==0
	var stock:Dictionary=w.ops.stock(b.subject() if take else 1)
	var count:int=stock.get(key,0)
	var heading:String=info.group+"    /    "+("Hold" if take else "Pack")
	var measure:="%.2f kg each    /    %.2f kg total"%[info.kg,info.kg*count]
	var height:=clampf(r.size.y*.345,145.,218.)
	_product(b,Rect2(r.position,Vector2(r.size.x,height)),key,count,heading,measure,S.SECOND)
	var area:=r.grow_individual(0,-height-25.,0,0)
	# The source row starts with a mass summary. It has been set as type
	# above. Preserve its transactional warnings and live intake details.
	var body:String=e.description.substr(e.description.find("\n\n")+2) if "\n\n" in e.description else ""
	if b.page=="inventory":
		var footer:=clampf(area.size.y*.68,115.,229.)
		b.manifest.recipes(b,Rect2(area.position,Vector2(area.size.x,footer)),key)
		area=area.grow_individual(0,-footer-9.,0,0)
	elif "room" in e:
		var room:Dictionary=e.room
		body=body.substr(body.find("\n")+1)
		var amount:int=e.get("move",mini(count,b.quantity()))
		var slots:=[room.next,room.later,room.free]
		var labels:=["Next run","Later runs","Free to take"]
		var width:=area.size.x/3.
		var x:=area.position.x
		for i in 3:
			var p:=area.position+Vector2(width*i,17)
			var ink:Color=[S.LACK,S.SECOND,S.READY][i]
			S.fit(b,p,labels[i],20,width-74.,S.TEXT,b.strong)
			b.copy(p+Vector2(width-21,0),str(slots[i]),23,ink,b.strong,1.)
			var len:float=area.size.x*slots[i]/maxi(1,count)
			if len>0.:b.draw_rect(Rect2(x,p.y+27,maxf(1.,len-2.),11.),ink)
			x+=len
		area=area.grow_individual(0,-80,0,0)
		if amount>room.free and not info.fluid:
			S.fit(b,area.position+Vector2(0,13),"This move takes %d reserved part%s."%[amount-room.free,"s" if amount-room.free>1 else ""],22,area.size.x,S.LACK,b.strong)
			area=area.grow_individual(0,-41,0,0)
	elif b.page=="transfer" and "move" in e:
		_route(b,area,e.move,take)
		area=area.grow_individual(0,-72.,0,0)
	if "blocked" in e:
		S.fit(b,area.position+Vector2(0,13),e.blocked,22,area.size.x,S.LACK,b.strong)
		area=area.grow_individual(0,-41,0,0)
	if e.get("spare",0)>0 and area.size.y>212.:
		var shortcut:="LS" if b.inputs.pad else "Shift Enter"
		var spare:="Move %d spare"%e.spare if "room" in e else "Move stack   ×%d"%e.spare
		S.button(b,Rect2(area.position.x,area.end.y-49.,minf(area.size.x,388.),49.),spare,"quick",shortcut)
		area=area.grow_individual(0,0,0,-63.)
	notes(b,area,body)

static func _route(b,r:Rect2,amount:int,take:bool)->void:
	var station:String=b.title
	var cap:=minf(r.size.x*.34,265.)
	var row:=r.position+Vector2(0,27)
	S.fit(b,row,station if take else "Field pack",23,cap,S.TEXT,b.strong)
	S.fit(b,Vector2(r.end.x,row.y),"Field pack" if take else station,23,cap,S.TEXT,b.strong,1.)
	var p:=row+Vector2(r.size.x*.5,0)
	b.copy(p-Vector2(15,0),str(amount),24,S.ACCENT,b.strong,.5)
	S.Marks.draw(b,"forward",Rect2(p+Vector2(24,-16),Vector2(32,32)),S.ACCENT)
	S.rule(b,row+Vector2(0,26),r.size.x)

static func _queued(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var id:int=b.subject()
	var queue:Dictionary=w.net.queue_window(id)
	if queue.is_empty() or (e.id=="make_room" and not e.has("quote")):
		_plain(b,r,e)
		return
	if e.id=="make_room":
		_release(b,r,e,queue)
		return
	var one:bool=e.id=="supply_next"
	var proposal:Dictionary=w.ops.queue_load(id,one)
	var buffer:Dictionary=proposal.buffer
	var ready:Dictionary=proposal.ready
	var due:Dictionary=proposal.due
	var full:bool=queue.blocked>0
	var p:=r.position
	var count:int=w.net.total(ready)
	var name:String=w.net.recipes[queue.recipe].name if queue.order else "Current order"
	var header:String=("%s    ·    %d runs left"%[name,queue.runs]) if one else "Station buffer"
	S.fit(b,p+Vector2(0,18),header,26,r.size.x-162.,S.TEXT,b.strong)
	b.copy(Vector2(r.end.x,p.y+18),"%d / %d slots"%[buffer.capacity-buffer.free,buffer.capacity],20,S.LACK if full else S.TEXT,b.strong,1.)
	S.band(b,Rect2(p+Vector2(0,52),Vector2(r.size.x,13.)),1.-float(buffer.free)/buffer.capacity,S.ACCENT if full else S.READY,20)
	S.fit(b,p+Vector2(0,92),"%d stored    ·    %d in process    ·    %d inbound    ·    %d free"%[buffer.stored,buffer.processing,buffer.incoming,buffer.free],20,r.size.x,S.SECOND)
	var note:String=proposal.reason if not count else "Load %d from your pack"%count
	if count and one:note+="    ·    Other orders stay in your pack"
	if full:note="Free %d more slot%s for %s."%[queue.blocked,"s" if queue.blocked!=1 else "",name]
	S.fit(b,p+Vector2(0,137),note,22,r.size.x,S.LACK if full or (not count and due) else S.READY,b.strong)
	var table:=r.grow_individual(0,-177.,0,0)
	if due.is_empty():
		notes(b,table,"All requested inputs are covered.")
		return
	var order:Array=queue.gap.keys()
	for source in [ready,due]:
		for key in source:
			if key not in order:order.append(key)
	var row:=table.position+Vector2(0,12.)
	var x:=table.size.x
	var cols:=[x-221.,x-106.,x-1.]
	var titles:=["Next run","Order" if one else "Queue","Load"]
	b.copy(row,"Missing inputs",19,S.TEXT,b.strong)
	for i in 3:b.copy(row+Vector2(cols[i],0),titles[i],19,S.SECOND,b.strong,1.)
	S.rule(b,row+Vector2(0,22),x)
	var n:=maxi(1,floori((table.size.y-36.)/53.))
	if order.size()>n:
		n=maxi(1,floori((table.size.y-91.)/53.))
		pager(b,table,ceili(float(order.size())/n))
	var start:int=b.note_index*n if order.size()>n else 0
	for i in range(start,mini(start+n,order.size())):
		var item:String=order[i]
		row.y+=53.
		S.Parts.draw(b,item,Rect2(row-Vector2(0,23),Vector2.ONE*46.))
		S.fit(b,row+Vector2(58,0),w.item(item),20,cols[0]-110.,S.TEXT)
		var values:=[queue.gap.get(item,0),due.get(item,0),ready.get(item,0)]
		for j in 3:
			var ink:Color=[S.LACK,S.TEXT,S.READY][j] if values[j] else S.MUTED
			b.copy(row+Vector2(cols[j],0),str(values[j]) if values[j] else "–",21,ink,b.strong,1.)
		S.rule(b,row+Vector2(0,26),x,Color(S.RIM,.62))

static func _release(b,r:Rect2,e:Dictionary,queue:Dictionary)->void:
	var w:Node=b.w
	var quote:Dictionary=e.quote
	var stock:Dictionary=w.ops.stock(b.subject())
	var p:=r.position
	var width:=r.size.x
	var moved:int=w.net.total(quote.parts)
	var title:String=w.net.recipes[queue.recipe].name if queue.recipe!="" else e.name
	S.fit(b,p+Vector2(0,17),"Make room for "+title,28,width,S.TEXT,b.strong)
	S.fit(b,p+Vector2(0,63),"Free %d slot%s for %d run%s    /    %.2f kg to pack"%[moved,"s" if moved!=1 else "",quote.runs,"s" if quote.runs!=1 else "",quote.kg],21,width,S.LACK,b.strong)
	var buffer:Dictionary=w.net.manual_buffer(b.subject())
	var span:=width/maxi(1,buffer.capacity)
	var band:=Rect2(p+Vector2(0,96),Vector2(width,13))
	S.band(b,band,float(buffer.stored)/maxi(1,buffer.capacity),S.READY)
	b.draw_rect(Rect2(p.x+maxi(0,buffer.stored-moved)*span,band.position.y,span*moved,13.),S.ACCENT)
	if not queue.gap.is_empty():
		S.fit(b,p+Vector2(0,143),"Next run needs   "+w.goods(queue.gap),21,width,S.TEXT,b.strong)
	var list:=r.grow_individual(0,-181.,0,-82.)
	var origin:=list.position+Vector2(0,11)
	b.copy(origin,"Parts to unload",20,S.TEXT,b.strong)
	var columns:=[width*.62,width*.81,width]
	var labels:=["Stored","Leave","Take"]
	for i in 3:b.copy(origin+Vector2(columns[i],0),labels[i],19,S.SECOND,b.strong,1.)
	S.rule(b,origin+Vector2(0,22),width)
	var items:Array=quote.parts.keys()
	var limit:=maxi(1,floori((list.size.y-35.)/54.))
	var pages:=items.size()>limit
	if pages:
		limit=maxi(1,floori((list.size.y-91.)/54.))
		pager(b,list,ceili(float(items.size())/limit))
	var first:int=b.note_index*limit if pages else 0
	for key in items.slice(first,first+limit):
		origin.y+=54.
		var total:int=stock.get(key,0)
		var count:int=quote.parts[key]
		S.Parts.draw(b,key,Rect2(origin-Vector2(0,24),Vector2.ONE*48.))
		S.fit(b,origin+Vector2(60,0),w.item(key),20,columns[0]-111.,S.TEXT)
		for j in 3:
			var value:int=[total,maxi(0,total-count),count][j]
			b.copy(origin+Vector2(columns[j],0),str(value),21,S.LACK if j==2 else S.TEXT,b.strong,1.)
		S.rule(b,origin+Vector2(0,27),width,Color(S.RIM,.68))
	var note:=Vector2(p.x,r.end.y-51.)
	S.fit(b,note,"Parts held for the next run stay at the station.",21,width,S.TEXT,b.strong)
	S.fit(b,note+Vector2(0,32),"Bring the missing parts, then choose Store → Next order.",21,width,S.SECOND)
