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

static func draw(b,outer:Rect2,e:Dictionary)->void:
	var r:=outer.grow(-23.)
	var key:String=e.id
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
	if b.page=="loads" and b.power.equipment(b,r,e,notes):return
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
