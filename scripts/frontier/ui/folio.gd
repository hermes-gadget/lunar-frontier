extends RefCounted
## Controls shared by the bound field manuals. Content owns its drawing area,
## and input still goes through the field book so the visible row wins.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")

static func leaves(b,ratio:=.367)->Array[Rect2]:
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color(.01,.015,.02,.65))
	var size:=Vector2(minf(1812.,b.span.x-48.),minf(1010.,b.span.y-54.)).floor()
	var cover:=Rect2((b.center-size*.5).round(),size)
	var split:=floorf(size.x*ratio)
	var index:=Rect2(cover.position,Vector2(split,size.y))
	var sheet:=cover.grow_individual(-split,0,0,0)
	b.draw_rect(index,D.DARK)
	D.face(b,sheet)
	return [index.grow_individual(-26.,0,-26.,0),sheet.grow_individual(-41.,-31.,-40.,-34.)]

static func search(b,r:Rect2)->void:
	b.area(r,"search")
	var focus:bool=b.searching or b.hovered=="search"
	if focus:b.draw_rect(r,D.LIFT)
	D.rule(b,Vector2(r.position.x,r.end.y-2.),r.size.x,D.ORANGE if focus else D.STEEL,2.)
	var mid:=r.get_center().y
	S.Marks.draw(b,"search",Rect2(r.position.x+7,mid-15,31,31),D.SILVER)
	var live:bool=not b.query.is_empty() or b.searching
	var value:String=b.query+("▏" if b.searching else "") if live else "Search"
	var width:=r.size.x-96.
	while live and b.measure(value,23)>width and value.length()>1:value=value.substr(1)
	D.fit(b,Vector2(r.position.x+46.,mid),value,23,width,D.LIGHT if live else D.SILVER)
	if not b.query.is_empty():
		var box:=Rect2(r.end.x-50.,r.position.y,50.,r.size.y)
		b.area(box,"clear_search")
		S.Marks.draw(b,"close",Rect2(box.get_center()-Vector2.ONE*15,Vector2.ONE*30),D.ORANGE if b.hovered=="clear_search" else D.PAPER)
	elif not live:D.key(b,Vector2(r.end.x-36.,mid),"Y" if b.inputs.pad else "/",true)

static func tabs(b,r:Rect2)->void:
	b.tab_area=r
	var count:int=b.tabs.size()
	if count<=1:return
	# A process index can have as many tabs as the workshop has stations.
	# Keep both page directions reachable with the mouse at every width.
	var many:=count>5
	var cap:=3 if many else count
	var first:=clampi(b.tab-cap/2,0,count-cap)
	var width:=r.size.x
	var start:=r.position.x
	if many:
		for direction in [-1,1]:
			var box:=Rect2(start if direction<0 else r.end.x-54.,r.position.y,54.,r.size.y-4.)
			var id:="prev_tab" if direction<0 else "next_tab"
			b.area(box,id)
			if b.hovered==id:b.draw_rect(box,D.LIFT)
			b.chevron(box.get_center(),Vector2.RIGHT*direction,8.,D.LIGHT,2.8)
		start+=56.
		width-=112.
	var titles:=[]
	var widths:=PackedFloat32Array()
	var sum:=0.
	var px:=26 if r.size.x>548. else 23
	for i in range(first,first+cap):
		var label:String=b.tabs[i]
		if label=="Current batch":label="Batch"
		if label=="Basic parts" and width<514.:label="Parts"
		if label=="On site" and width<570.:label="Local"
		if label=="Components" and width<570.:label="Parts"
		if label=="Processes" and width<570.:label="Recipes"
		titles.append(label)
		var w:=maxf(50.,b.measure(label,px,D.TITLE))
		widths.append(w)
		sum+=w
	D.rule(b,Vector2(r.position.x,r.end.y-2.),r.size.x,D.STEEL)
	var spare:=maxf(0.,width-sum)
	for i in cap:
		var ratio:float=widths[i]/sum
		var span:=widths[i]+spare/cap if spare else (width-40.*cap)*ratio+40.
		var inset:=4./pixel_scale(b) if b.page=="loads" and b.context.has("table") else 0.
		var tab:=Rect2(start+inset,r.position.y,span-inset*2.,r.size.y)
		var id:="tab/"+str(i+first)
		b.area(tab,id)
		var selected:bool=i+first==b.tab
		if b.hovered==id:b.draw_rect(tab,D.LIFT)
		D.fit(b,tab.get_center()-Vector2.DOWN*3.,titles[i],px,span-10.,D.LIGHT if selected else D.SILVER,D.TITLE,.5)
		if selected:D.rule(b,Vector2(start,r.end.y-5.),span,D.ORANGE,5.)
		start+=span

static func page_controls(b,r:Rect2)->void:
	if b.message!="" or b.searching:return
	var is_pad:bool=b.inputs.pad
	var x:=r.position.x
	var y:=r.get_center().y
	var px:=D.key_pixels(b)
	var labels:=[["D-pad" if is_pad else "↑ ↓","Select"]]
	var tabs_present:bool=b.tabs.size()>1
	if tabs_present:labels.append_array([["LB" if is_pad else "Q",""],["RB" if is_pad else "E","Tab"]])
	if b.has_amount():labels.append(["← →","Quantity"])
	elif b.rows.size()>b.capacity:labels.append(["LT RT" if is_pad else "PgUp Dn","Page"])
	elif not is_pad:labels.append(["2× click","Use"])
	for i in labels.size():
		var label:Array=labels[i]
		var button:bool=tabs_present and i in [1,2]
		var side:=clampf(44./pixel_scale(b),66.,70.)
		var size:float=side+8./pixel_scale(b) if button else D.key_width(b,label[0])+10.
		var extent:float=b.measure(label[1],px)+size
		if x+extent>r.end.x:break
		if button:
			var id:="prev_tab" if i==1 else "next_tab"
			var box:=Rect2(x,y-side*.5,side,side)
			b.area(box,id)
			b.draw_rect(box,D.STEEL if b.hovered==id else D.LIFT)
			b.draw_rect(box,D.LIGHT if b.hovered==id else D.STEEL,false,1.5)
			b.copy(box.get_center(),label[0],maxi(22,px),D.LIGHT,b.strong,.5)
			x+=size
		else:x+=D.key(b,Vector2(x,y),label[0],true)+10.
		if label[1]!="":
			b.copy(Vector2(x,y),label[1],px,D.SILVER)
			x+=b.measure(label[1],px)+18.

static func footer(b,r:Rect2)->void:
	var point:=Vector2(r.position.x,r.end.y-37.)
	if b.searching:
		var label:String="Type to search    Enter   Done    Esc   Clear"
		if b.inputs.pad:label="["+b.LETTERS[b._pad_keys]+"]     A   Add     X   Delete     Y   Done"
		D.fit(b,point,label,22,r.size.x,D.LIGHT)
	elif b.message!="":
		var msg:=Rect2(r.position.x,point.y-30.,r.size.x,62.)
		b.draw_rect(msg,D.LIFT)
		b.draw_rect(Rect2(msg.position,Vector2(5.,msg.size.y)),D.ORANGE)
		var lines:PackedStringArray=b.wrap_text(b.message,20,r.size.x-26.)
		for i in mini(2,lines.size()):
			D.fit(b,point+Vector2(16.,i*25.-(12. if lines.size()>1 else 0.)),lines[i],20,r.size.x-26.,D.LIGHT)
	else:page_controls(b,Rect2(point.x,point.y-26.,r.size.x,52.))

static func actions(b,r:Rect2,e:Dictionary,label:="")->Rect2:
	if e.verb=="" and e.aux=="":return r
	if label=="":label=e.verb
	var axis:=r.end.y-66.
	if e.id=="pace" and e.details.get("minimum",false):
		var up:=Rect2(r.end.x-218.,axis,218.,66.)
		D.button(b,up,"aux",e.aux,"X",true)
		D.fit(b,Vector2(r.position.x,up.get_center().y),"Minimum speed",23,r.size.x-246.,D.NOTE,b.strong)
		return Rect2()
	var primary:=clampf(b.measure(label,24,b.strong)+119.,223.,r.size.x*(.484 if e.aux!="" else .735)) if label!="" else 0.
	var button:=Rect2(r.end.x-primary,axis,primary,66.)
	if primary>0.:
		var blocked:bool=e.get("disabled",false)
		var danger:bool=e.verb.begins_with("Confirm ")
		if blocked:D.fit(b,button.get_center(),label,23,button.size.x,D.RED,b.strong,.5)
		else:D.button(b,button,"apply",label,"A" if b.inputs.pad else "Enter",true,danger)
	if e.aux!="":
		var span:=clampf(b.measure(e.aux,24,b.strong)+99.,184.,r.size.x-primary-26.)
		button=Rect2(button.position.x-(14. if primary else 0.)-span,axis,span,66.)
		D.button(b,button,"aux",e.aux,"X",primary==0.)
	return Rect2(r.position.x,axis,button.position.x-r.position.x-20.,66.)

static func guidance(b,r:Rect2,e:Dictionary,text:String,label:="")->void:
	var slot:=actions(b,r,e,label)
	if text=="":return
	if e.verb=="":slot=Rect2(r.position.x,r.end.y-66.,r.size.x,66.)
	if slot.size.x<370.:
		D.fit(b,Vector2(r.position.x,r.end.y-91.),text,21,r.size.x,D.NOTE)
		return
	var lines:PackedStringArray=b.wrap_text(text,22,slot.size.x)
	var mid:=slot.get_center().y
	if lines.size()<=3:
		mid=minf(mid,r.end.y-14.*lines.size())
		for i in lines.size():
			D.fit(b,Vector2(slot.position.x,mid+28.*(i-(lines.size()-1)*.5)),lines[i],22,slot.size.x,D.NOTE)
	else:
		D.note(b,Rect2(slot.position.x,r.end.y-101.,slot.size.x,101.),text,21,D.NOTE)

static func counter(b,r:Rect2,name:String,everything:=false)->void:
	# Quantity, digit entry and wheel input all share one physical control.
	b.amount_area=r
	var legend:=minf(b.measure(name,24,D.TITLE)+34.,r.size.x*.21)
	if r.size.x<547.:legend=0.
	if legend>0.:D.fit(b,Vector2(r.position.x,r.get_center().y),name,24,legend-10.,D.INK,D.TITLE)
	var gaps:=5 if everything else 4
	var unit:=(r.size.x-legend-6.*gaps)/(7.9 if everything else 6.55)
	var x:=r.position.x+legend
	for key in ["ten_less","prev","amount","next","ten_more","all"]:
		if key=="all" and not everything:break
		var width:float=unit*{"amount":2.05,"all":1.35,"ten_more":1.25,"ten_less":1.25}.get(key,1.)
		var cell:=Rect2(x,r.position.y,width,r.size.y)
		b.area(cell,key)
		var hot:bool=b.hovered==key
		var edit:bool=key=="amount" and b.amount_edit
		if key=="amount":
			var count:="All" if b.quantity()==99999 else str(b.quantity())
			if b.amount_edit:count=b._digits+"▏" if b._digits!="" else "▏"
			b.draw_rect(cell,D.LIGHT)
			b.draw_rect(cell,D.ORANGE if hot or edit else D.RULE,false,2.)
			D.fit(b,cell.get_center(),count,29,width-9.,D.INK,D.TITLE,.5)
		else:
			b.draw_rect(cell,D.INK if hot else D.FAINT)
			var text:String={"ten_less":"−10","prev":"−","next":"+","ten_more":"+10","all":"One" if b.quantity()==99999 else "All"}[key]
			D.fit(b,cell.get_center(),text,24,width-7.,D.LIGHT if hot else D.INK,b.strong,.5)
		x+=width+6.

static func heading(b,r:Rect2,icon:String,caption:="")->Rect2:
	var name:String=b.title if not caption else caption
	var at:=r.position+Vector2(0,54.)
	S.stamp(b,Rect2(at-Vector2(0,28),Vector2.ONE*56),icon,D.PAPER)
	D.rule(b,at+Vector2(2.,34.),51.,D.ORANGE,4.)
	var width:=minf(r.size.x*.417,320.) if b.searchable else 0.
	if b.searchable:search(b,Rect2(r.end.x-width,at.y-30.,width,60.))
	D.fit(b,at+Vector2(77.,-2.),name,42,r.size.x-width-98.,D.LIGHT,D.TITLE)
	D.rule(b,r.position+Vector2.DOWN*100.,r.size.x,D.STEEL)
	if b.tabs.size()>1:
		var height:=maxf(60.,44./pixel_scale(b)) if b.page=="loads" and b.context.has("table") else 60.
		tabs(b,Rect2(r.position.x,r.position.y+108.,r.size.x,height))
		return r.grow_individual(0,-124.-height,0,-73.)
	return r.grow_individual(0,-119.,0,-73.)

static func key_wrap(b,width:float,labels:Array)->int:
	var px:=D.key_pixels(b)
	var used:=0.
	for i in labels.size():
		var pair:Array=labels[i]
		var extent:float=D.key_width(b,pair[0])+b.measure(pair[1],px)+10.
		if used+extent>width:return i
		used+=extent+18.
	return 0

static func keys(b,r:Rect2,labels:Array,wrap:=0)->void:
	var tall:=wrap>0
	var height:=92. if tall else 66.
	D.rule(b,Vector2(r.position.x,r.end.y-height),r.size.x,D.STEEL)
	if b.searching or b.message!="":footer(b,r);return
	var px:=D.key_pixels(b)
	var point:=Vector2(r.position.x,r.end.y-height*.5-(20. if tall else 0.))
	for i in labels.size():
		var pair:Array=labels[i]
		if tall and i==wrap:
			point.x=r.position.x
			point.y+=40.
		var w:float=b.measure(pair[1],px)
		if point.x+D.key_width(b,pair[0])+w+10.>r.end.x:break
		point.x+=D.key(b,point,pair[0],true)+10.
		if pair[1]!="":b.copy(point,pair[1],px,D.SILVER)
		point.x+=w+18.

static func pager(b,r:Rect2,pages:int)->void:
	b.notes_area=r
	b.note_count=pages
	b.note_index=clampi(b.note_index,0,pages-1)
	var p:=Vector2(r.position.x,r.end.y-45.)
	for dir in 2:
		var button:=Rect2(p+Vector2.RIGHT*142.*dir,Vector2(56.,45.))
		var id:="note_next" if dir else "note_prev"
		b.area(button,id)
		b.draw_rect(button,D.LIGHT if b.hovered==id else D.FAINT)
		b.chevron(button.get_center(),Vector2.RIGHT if dir else Vector2.LEFT,7.,D.INK,3.)
	b.copy(p+Vector2(99.,22.),"%d / %d"%[b.note_index+1,pages],20,D.INK,b.strong,.5)
	D.fit(b,p+Vector2(220.,23.),"Right stick   ↑ ↓" if b.inputs.pad else "Wheel   or   ,  .",20,r.size.x-220.,D.NOTE)

static func band(b,area:Rect2,fraction:float,ink:Color,ticks:=0,recessed:=false)->void:
	b.draw_rect(area,D.NOTE if recessed else D.FAINT)
	var fill:=area.size.x*clampf(fraction,0.,1.)
	if fill>0.:b.draw_rect(Rect2(area.position,Vector2(fill,area.size.y)),ink)
	for i in range(1,mini(61,ticks)):
		b.draw_rect(Rect2(area.position.x+area.size.x*i/ticks,area.position.y,2.,area.size.y),D.DARK if recessed else D.PAPER)
	if recessed and fill>0. and fill<area.size.x:
		b.draw_rect(Rect2(area.position+Vector2(fill-1.5,-2.),Vector2(3.,area.size.y+4.)),D.LIGHT)

static func _compare(b,r:Rect2,ink:Color)->void:
	var m:=r.get_center()
	b.draw_rect(Rect2(r.position.x,m.y-1.5,r.size.x,3.),ink)
	b.line(m+Vector2(-9.,-6.),m+Vector2(7.,-6.),ink,2.4)
	b.draw_colored_polygon(PackedVector2Array([m+Vector2(7.,-10.),m+Vector2(14.,-6.),m+Vector2(7.,-2.)]),ink)
	b.line(m+Vector2(-7.,6.),m+Vector2(9.,6.),ink,2.4)
	b.draw_colored_polygon(PackedVector2Array([m+Vector2(-7.,2.),m+Vector2(-14.,6.),m+Vector2(-7.,10.)]),ink)

static func pixel_scale(b)->float:
	# The window stretches the logical canvas a second time on small PCs.
	return maxf(.45,b.units*b.get_viewport().get_final_transform().y.length())

static func index(b,r:Rect2,picture:Callable,spacing:=83.)->Rect2:
	if b.page=="orders" and not b.rows.is_empty() and b.rows.back().details.get("tool",false):
		_orders_index(b,r,picture)
		return r
	var scale:=pixel_scale(b)
	var table:bool=b.page=="loads" and b.context.has("table")
	var row_gap:=8./scale if table else 2.
	if table:spacing=maxf(spacing,52./scale)
	b.capacity=maxi(3,floori(r.size.y/spacing))
	b._reveal()
	var bar:bool=b.rows.size()>b.capacity
	var step:float=r.size.y/b.capacity
	# A narrow rail can still have a full-size button and drag target.
	var rail:=clampf(44./scale,38.,88.)
	var width:=r.size.x-(rail+maxf(row_gap,9.) if bar else 0.)
	var used:=0.
	for i in range(b.top,mini(b.rows.size(),b.top+b.capacity)):
		var e:Dictionary=b.rows[i]
		var whole:=Rect2(r.position.x,r.position.y+used,width,step-row_gap)
		used+=step
		var is_tool:bool=e.details.get("tool",false)
		# Planning tools heading gets its own strip above the tool row, outside
		# the hit box and the focus ring.
		var box:=whole
		if is_tool:
			b.draw_rect(Rect2(whole.position.x+4.,whole.position.y+7.,whole.size.x-8.,1.4),Color(D.STEEL,.85))
			b.copy(Vector2(whole.position.x+10.,whole.position.y+22.),"Planning tools",17,D.LIGHT,b.strong)
			b.copy(Vector2(whole.position.x+150.,whole.position.y+22.),"Not counted in objectives",14,D.SILVER)
			box=Rect2(whole.position.x,whole.position.y+29.,whole.size.x,whole.size.y-29.)
		var id:String="row/"+e.id
		b.area(box,id,i)
		var selected:bool=i==b.selected
		var inside:bool=b.hovered==id
		if selected:
			b.draw_rect(box,Color("9ad9ec").darkened(.74))
			b.draw_rect(Rect2(box.position,Vector2(5.,box.size.y)),Color("9ad9ec"))
		elif inside:b.draw_rect(box,Color("24373d"))
		else:D.rule(b,box.end-Vector2.RIGHT*(box.size.x-15.),box.size.x-26.,Color(D.STEEL,.44))
		var lane_focus:bool=b.page=="orders" and int(b.get("detail_focus"))>=0
		if selected and not lane_focus:
			b.draw_rect(box.grow(2.),Color("0b1316"),false,3.5)
			b.draw_rect(box,D.FOCUS,false,2.)
		elif inside and not lane_focus:b.draw_rect(box,D.FOCUS,false,2.)
		var at:=Vector2(box.position.x+16.,box.get_center().y)
		if is_tool:
			var cy:=box.get_center().y
			var cx:=box.position.x+16.
			var vend:=box.end.x-13.
			var vw:float=b.measure("Compare",20,b.strong)+8.
			b.area(Rect2(vend-vw-4.,box.position.y,vw+10.,box.size.y),"compare/"+e.id,i)
			_compare(b,Rect2(cx,cy-13.,28.,26.),D.LIGHT if selected else D.SILVER)
			cx+=38.
			D.fit(b,Vector2(vend,cy),e.verb,20,vw,D.SILVER,b.strong,1.)
			var tspan:=vend-vw-16.-cx
			D.fit(b,Vector2(cx,cy-13.),e.name,26,tspan,D.LIGHT,D.TITLE)
			D.fit(b,Vector2(cx,cy+12.),e.note,17,tspan,D.SILVER)
			continue
		var icon:Array=picture.call(b,e.id) if picture.is_valid() else []
		if b.page=="orbit":
			var module:String=e.details.get("plan",e.details.get("module",""))
			if module in preload("res://scripts/frontier/orbit/module_prints.gd").KEYS:icon=["module",module]
		if icon:
			var h:=minf(step-13.,78.) if icon[0]!="mark" else 42.
			var tile:=Rect2(at-Vector2.DOWN*h*.5,Vector2.ONE*h)
			if icon[0]=="module":preload("res://scripts/frontier/orbit/module_prints.gd").draw(b,icon[1],tile)
			elif icon[0]=="item":D.Parts.draw(b,icon[1],tile)
			elif icon[0]=="design":D.Prints.draw(b,icon[1],tile)
			elif icon[0]=="patch":b.draw_texture_rect_region(icon[1],tile,icon[2])
			else:D.Marks.draw(b,icon[1],tile,D.ORANGE if selected else D.SILVER)
			at.x+=h+17.
		var end:=box.end.x-13.
		var span:=end-at.x
		var big:=29 if span>442. else 27
		var status:String=e.readout
		if status.length()>=4 and status.to_upper()==status and status.is_valid_identifier():status=status.capitalize()
		var reserve:float=minf(span*.41,b.measure(status,22,b.strong)+17.) if status else 0.
		var note:bool=not e.note.is_empty()
		var axis:=at-Vector2.DOWN*(14. if note else 0.)
		var below:bool=reserve>0. and note and b.measure(e.name,big,D.TITLE)>span-reserve
		D.fit(b,axis,e.name,big,span if below else span-reserve,D.LIGHT,D.TITLE)
		if status:D.fit(b,Vector2(end,at.y+17. if below else axis.y),status,20 if below else 21,reserve-10.,S.lamps(b,e,false),b.strong,1.)
		if note:D.fit(b,at+Vector2.DOWN*17.,e.note,20,span-reserve if below else span,D.SILVER)
	if bar:b.scrollbar(Rect2(r.end.x-rail,r.position.y,rail,r.size.y),b.top,b.capacity,b.rows.size())
	if b.rows.is_empty():D.fit(b,r.position+Vector2(14.,27.),"No entries",23,r.size.x-30.,D.SILVER)
	return r.grow_individual(0,-used,0,0)


static func _orders_index(b,r:Rect2,picture:Callable)->void:
	# 26-spec §3 index: 144-U measured rows on a 156 pitch, plus the Planning
	# tools heading/note/tool as one unbreakable footer block (260 U).
	var tool_idx:int=b.rows.size()-1
	var objs:int=tool_idx
	var tool_h:=260.
	var list_h:float=maxf(156.,r.size.y-tool_h)
	b.capacity=maxi(1,int(list_h/156.))
	b._reveal()
	var bar:bool=objs>b.capacity
	# A narrow rail can still have a full-size button and drag target.
	var rail:=clampf(44./pixel_scale(b),38.,88.)
	var width:=r.size.x-(rail+9. if bar else 0.)
	var top:=clampi(b.top,0,maxi(0,objs-b.capacity))
	for i in range(top,mini(objs,top+b.capacity)):
		var e:Dictionary=b.rows[i]
		var box:=Rect2(r.position.x,r.position.y+float(i-top)*156.,width,144.)
		var id:String="row/"+str(e.id)
		b.area(box,id,i)
		var selected:bool=i==b.selected
		var inside:bool=b.hovered==id
		var lane_focus:bool=int(b.get("detail_focus"))>=0
		if selected:
			b.draw_rect(box,Color("9ad9ec").darkened(.74))
			b.draw_rect(Rect2(box.position,Vector2(6.,box.size.y)),Color("9ad9ec"))
		elif inside:b.draw_rect(box,Color("24373d"))
		else:D.rule(b,box.end-Vector2.RIGHT*(box.size.x-15.),box.size.x-26.,Color(D.STEEL,.44))
		if selected and not lane_focus:
			b.draw_rect(box.grow(2.),Color("0b1316"),false,3.5)
			b.draw_rect(box,D.FOCUS,false,2.)
		elif inside and not lane_focus:b.draw_rect(box,D.FOCUS,false,2.)
		var gx:=Vector2(box.position.x+48.,box.get_center().y)
		var icon:Array=picture.call(b,e.id) if picture.is_valid() else []
		if b.page=="orbit":
			var module:String=e.details.get("plan",e.details.get("module",""))
			if module in preload("res://scripts/frontier/orbit/module_prints.gd").KEYS:icon=["module",module]
		var at:=Vector2(box.position.x+90.,box.get_center().y)
		if icon:
			var tile:=Rect2(gx-Vector2(30.,30.),Vector2(60.,60.))
			if icon[0]=="module":preload("res://scripts/frontier/orbit/module_prints.gd").draw(b,icon[1],tile)
			elif icon[0]=="item":D.Parts.draw(b,icon[1],tile)
			elif icon[0]=="design":D.Prints.draw(b,icon[1],tile)
			elif icon[0]=="patch":b.draw_texture_rect_region(icon[1],tile,icon[2])
			else:D.Marks.draw(b,icon[1],tile,D.ORANGE if selected else D.SILVER)
		var end:=box.end.x-14.
		var status:String=str(e.readout)
		if status.length()>=4 and status.to_upper()==status and status.is_valid_identifier():status=status.capitalize()
		var reserve:float=minf(168.,b.measure(status,24,b.strong)+12.) if status else 0.
		var span:=end-at.x
		D.fit(b,Vector2(at.x,box.get_center().y-22.),e.name,33,span-reserve,D.LIGHT,D.TITLE,0.,26.)
		if status:D.fit(b,Vector2(end,box.get_center().y-22.),status,24,reserve-8.,S.lamps(b,e,false),b.strong,1.,20.)
		if not str(e.note).is_empty():
			var lines:PackedStringArray=b.wrap_text(str(e.note),21,span,b.strong)
			for j in mini(lines.size(),2):
				D.fit(b,Vector2(at.x,box.get_center().y+16.+float(j)*27.),lines[j],21,span,D.SILVER, null,0.,18.)
	# --- unbreakable Planning tools footer
	var te:Dictionary=b.rows[tool_idx]
	var fy:=r.end.y-tool_h
	b.draw_rect(Rect2(r.position.x+4.,fy+4.,width-8.,1.4),Color(D.STEEL,.85))
	D.fit(b,Vector2(r.position.x+14.,fy+34.),"Planning tools",33,420.,D.LIGHT,b.strong,0.,26.)
	D.fit(b,Vector2(r.position.x+14.,fy+70.),"Not counted in objectives",21,420.,D.SILVER, null,0.,18.)
	var tbox:=Rect2(r.position.x,fy+94.,width,144.)
	var tid:String="row/"+str(te.id)
	b.area(tbox,tid,tool_idx)
	var tsel:bool=b.selected==tool_idx
	var tin:bool=b.hovered==tid
	var tlane:bool=int(b.get("detail_focus"))>=0
	if tsel:
		b.draw_rect(tbox,Color("9ad9ec").darkened(.74))
		b.draw_rect(Rect2(tbox.position,Vector2(6.,tbox.size.y)),Color("9ad9ec"))
	elif tin:b.draw_rect(tbox,Color("24373d"))
	else:D.rule(b,tbox.end-Vector2.RIGHT*(tbox.size.x-15.),tbox.size.x-26.,Color(D.STEEL,.44))
	if tsel and not tlane:
		b.draw_rect(tbox.grow(2.),Color("0b1316"),false,3.5)
		b.draw_rect(tbox,D.FOCUS,false,2.)
	elif tin and not tlane:b.draw_rect(tbox,D.FOCUS,false,2.)
	var cy:=tbox.get_center().y
	var cx:=tbox.position.x+24.
	var vend:=tbox.end.x-20.
	var vw:float=b.measure("Compare",27,b.strong)+16.
	_compare(b,Rect2(cx,cy-16.,36.,32.),D.LIGHT if tsel else D.SILVER)
	cx+=52.
	D.fit(b,Vector2(vend,cy),str(te.verb),27,vw,D.SILVER,b.strong,1.)
	var tspan:=vend-vw-24.-cx
	D.fit(b,Vector2(cx,cy-22.),str(te.name),33,tspan,D.LIGHT,D.TITLE,0.,26.)
	D.fit(b,Vector2(cx,cy+18.),str(te.note),21,tspan,D.SILVER, null,0.,18.)
	if bar:b.scrollbar(Rect2(r.end.x-rail,r.position.y,rail,list_h),top,b.capacity,objs)
