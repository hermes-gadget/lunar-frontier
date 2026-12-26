class_name FieldInstrument
extends "res://scripts/ui/navigator.gd"
## Shared frame and row navigation for the field desk and machine consoles.
## Data remain live while reading. A stale pointer event is validated against
## the current transaction key before it can change the field.
const Catalog:=preload("res://scripts/sim/catalog.gd")
const Yard:=preload("res://scripts/sim/yard.gd")
const Line:=preload("res://scripts/sim/production.gd")
const Grid:=preload("res://scripts/sim/grid.gd")
const Book:=preload("res://scripts/sim/process_book.gd")
const Orders:=preload("res://scripts/session/orders.gd")
const PAGE:=9
const PILE:=[1,5,10,25,9999]
var game: Node
var yard: Yard
var orders: Orders
var tab:=0
var first:=0
var heading:=""
var kicker:=""
var tabs:=[]
var rows: Array[Dictionary]=[]
var help:=""
var empty:=""
var action_word:=""
var footer:=""
var count:=4
var shell:=Rect2()
var left:=Rect2()
var right:=Rect2()
var main_width:=.42
var want_input:=true
var _paging:=Vector2.ZERO
var _layout_revision:=-1
var _linked_tools:={}


func setup(world: Node) -> void:
	preview_delay=.16
	game=world
	yard=game.yard
	orders=game.orders
	attach(world.inputs,world.audio)
	process_mode=Node.PROCESS_MODE_PAUSABLE
	hide()


func begin(at:=0) -> void:
	game.show_panel(self)
	show()
	tab=at
	_reset()
	refill()
	effect("submit")


func _reset() -> void:
	first=0
	message=""
	count=4
	clear_page()


func populate() -> void:
	pass


func refill() -> void:
	rows.clear()
	help=""
	empty=""
	footer=""
	action_word=""
	populate()
	selected=clampi(selected,0,maxi(0,rows.size()-1))
	first=clampi(first,0,maxi(0,rows.size()-PAGE))
	if selected<first: first=selected
	elif selected>=first+PAGE: first=selected-PAGE+1


func say(text: String) -> void:
	tip(text,4.)
	effect("select")


func workshop_status(depot_id:int) -> String:
	if yard.jobs.has(depot_id):return yard.jobs[depot_id].status
	# Both panels rebuild their rows every frame. The conveyor topology
	# changes only when the yard is rebuilt.
	if _layout_revision!=yard.revision:
		_linked_tools.clear()
		_layout_revision=yard.revision
	if not _linked_tools.has(depot_id):
		_linked_tools[depot_id]=Yard.Work.inspect(yard,depot_id).edges.size()
	var tools:int=_linked_tools[depot_id]
	return Catalog.counted(tools,"tool")+" connected" if tools else "Set up workshop"


func entry(key: String, label: String, value: String="", tint:=SUB, note: String="") -> void:
	rows.append({"id":key,"label":label,"value":value,"tint":tint,"note":note})


func move_focus(d: Vector2i) -> void:
	if d.y and not rows.is_empty(): choose(posmod(selected+d.y,rows.size()))
	elif d.x: shift(d.x)


func scroll_list(step:int) -> void:
	if not want_input or rows.is_empty():return
	if rows.size()<=PAGE:
		choose(clampi(selected+step,0,rows.size()-1))
		return
	var anchor:=selected-first
	var top:=right.position.y+_index_height()
	if right.has_point(pointer) and pointer.y>=top and pointer.y<right.end.y-95.:
		anchor=clampi(floori((pointer.y-top)/_row_height()),0,PAGE-1)
	pan_to(first+step,anchor)


func pan_to(start:int,anchor:int) -> void:
	if rows.is_empty():return
	first=clampi(start,0,maxi(0,rows.size()-PAGE))
	choose(clampi(first+anchor,0,rows.size()-1))


func page_button(direction:int) -> void:
	pan_to(first+direction*PAGE,selected-first)


func reset_navigation() -> void:
	super.reset_navigation()
	_paging=Vector2.ZERO


func feed(event:InputEvent) -> void:
	if visible and is_visible_in_tree() and want_input and rows.size()>PAGE:
		if event is InputEventKey and event.pressed:
			var key:Key=event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
			if key in [KEY_HOME,KEY_END]:
				_clear_pointer()
				choose(0 if key==KEY_HOME else rows.size()-1)
				return
			if event.shift_pressed and key in [KEY_UP,KEY_DOWN]:
				_clear_pointer()
				page_button(-1 if key==KEY_UP else 1)
				return
		if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
			var idx:=int(event.axis==JOY_AXIS_TRIGGER_RIGHT)
			if event.axis_value<.25:_paging[idx]=0.
			if event.axis_value>.65 and _paging[idx]==0.:
				_paging[idx]=1.
				_clear_pointer()
				page_button(1 if idx else -1)
			return
	super.feed(event)


func shift(by: int) -> void:
	change_tab(by)


func change_tab(by: int) -> void:
	jump(posmod(tab+by,tabs.size()))


func jump(index: int) -> void:
	tab=clampi(index,0,tabs.size()-1)
	_reset()
	refill()
	effect()


func back() -> void:
	effect("back")
	game.close_panel()


func activate(_id: String) -> void:
	pass


func accept(key: String="", _point:=Vector2.ZERO) -> void:
	if key=="exit":
		back()
		return
	if key.begins_with("tab:"):
		jump(key.get_slice(":",1).to_int())
		return
	if key=="secondary":
		secondary()
		return
	if key=="less" or key=="more":
		shift(1 if key=="more" else -1)
		return
	if key=="prev" or key=="next":
		page_button(1 if key=="next" else -1)
		return
	if not want_input: return
	if key.is_empty() and selected<rows.size(): key=rows[selected].id
	refill()
	if key.is_empty(): return
	for item in rows:
		if item.id==key:
			activate(key)
			if visible: refill()
			return


func _process(dt: float) -> void:
	if not visible: return
	# Production can add or remove rows while the operator is reading.
	# Preserve the highlighted action and its location in the viewport.
	var before:=rows[selected].id as String if selected<rows.size() else ""
	var anchor:=selected-first
	refill()
	if not before.is_empty() and (selected>=rows.size() or rows[selected].id!=before):
		for i in rows.size():
			if rows[i].id==before:
				selected=i
				first=clampi(i-anchor,0,maxi(0,rows.size()-PAGE))
				break
	update_nav(dt)


func describe(_r: Rect2) -> void:
	pass


func _draw() -> void:
	if not visible: return
	interface_scale=game.visor.interface_scale
	layout(Vector2(1470,938))
	areas.clear()
	var size_ui:=Vector2(minf(1600.,span.x-72.),minf(974.,span.y-52.))
	shell=Rect2(center-size_ui*.5,size_ui)
	var top:=shell.position+Vector2(43,31)
	var w:=size_ui.x-86.
	draw_rect(Rect2(Vector2.ZERO,span),Color(.003,.009,.014,.62))
	draw_rect(shell,Color(.021,.044,.066,.967))
	draw_rect(shell,Color(BORDER,.45),false,1.35)
	title_bar(heading,kicker,top,w)
	tab_bar(Rect2(top+Vector2(0,73),Vector2(w,54)),tabs,tab)
	var content:=Rect2(top+Vector2(0,154),Vector2(w,size_ui.y-300))
	left=Rect2(content.position,Vector2(content.size.x*main_width,content.size.y))
	right=Rect2(left.position+Vector2(left.size.x+43.,0),Vector2(content.size.x-left.size.x-43.,content.size.y))
	describe(left)
	if want_input: _draw_rows(right)
	var bottom:=Vector2(top.x,shell.end.y-55.)
	line(bottom-Vector2(0,40),bottom+Vector2(w,-40))
	var x:=bottom.x
	x+=hint_key(Vector2(x,bottom.y),"LB / RB","Q / E","Tabs")
	if want_input:
		x+=hint_key(Vector2(x,bottom.y),"D-pad","W / S","Select")
		x+=hint_key(Vector2(x,bottom.y),"A","Enter","Use")
	if not footer.is_empty(): x+=hint_key(Vector2(x,bottom.y),"Left / Right","A / D",footer)
	if not action_word.is_empty():
		var act:=Rect2(top.x+w-437.,bottom.y-26.,260.,52.)
		action_button(act,"X    "+action_word,"secondary")
	action_button(Rect2(top.x+w-159.,bottom.y-26.,159.,52.),"Back","exit")
	if message!="" and want_input:
		var alert:=Rect2(Vector2(right.position.x,right.end.y-85.),Vector2(right.size.x,88.))
		line(alert.position,alert.position+Vector2(0,72),COPPER,3.)
		paragraph(alert.position+Vector2(20.,19.),message,22,alert.size.x-24.,PAPER,strong,1.25)
	elif message!="": draw_note()


func _index_height() -> float:
	return 53. if rows.size()>PAGE else 0.


func _row_height() -> float:
	return (right.size.y-_index_height()-95.)/PAGE


func _list_index(r:Rect2) -> void:
	var y:=r.position.y+21.
	var width:=r.size.x
	var buttons:=width-300.
	var range_text:="%02d – %02d   /   %02d"%[first+1,mini(rows.size(),first+PAGE),rows.size()]
	copy(Vector2(r.position.x,y),range_text,20,OKAY,SMALL)
	var shortcut:="LT / RT" if inputs.pad else "Shift + ↑↓"
	if buttons>328.:copy(Vector2(r.position.x+buttons-24.,y),shortcut,19,SUB,strong,1.)
	action_button(Rect2(r.end.x-300.,y-21.,144.,43.),"Previous","prev",false,-1,first>0)
	action_button(Rect2(r.end.x-144.,y-21.,144.,43.),"Next","next",false,-1,first+PAGE<rows.size())


func _list_origin(r:Rect2) -> Vector2:
	return r.position+Vector2.DOWN*_index_height()


func _draw_rows(r: Rect2) -> void:
	if rows.is_empty():
		paragraph(r.position+Vector2(0,22),empty,23,r.size.x,SUB)
		return
	if rows.size()>PAGE:_list_index(r)
	var row:=_row_height()
	var origin:=_list_origin(r)
	var width:=r.size.x-(54. if rows.size()>PAGE else 0.)
	for i in range(first,mini(first+PAGE,rows.size())):
		var row_i:=rows[i]
		var box:=Rect2(origin+Vector2.DOWN*(i-first)*row,Vector2(width,row-5.))
		var active:=i==selected
		draw_rect(box,Color("203c4d") if active else Color("101e29"))
		# Include the inter-row gutter so clicks don't disappear between buttons.
		area(box.grow_individual(0,2.5,0,2.5),row_i.id,i)
		if hovered==row_i.id and _pointed==i:
			draw_rect(box,Color(OKAY,.42),false,1.7)
		var mid:=box.position+Vector2(22.,box.size.y*.5)
		if active: line(box.position+Vector2(1,1),box.position+Vector2(1,box.size.y-1),COPPER,4.)
		var gap:=measure(row_i.value,20,strong)+72.
		clipped(mid,row_i.label,23,width-gap,PAPER if active else TEXT,strong)
		copy(Vector2(box.end.x-20.,mid.y),row_i.value,20,row_i.tint,strong,1.)
	if rows.size()>PAGE:
		scrollbar(Rect2(r.end.x-46.,origin.y,46.,row*PAGE-5.),first,PAGE,rows.size())
	if not message.is_empty():return
	var text: String=rows[selected].note
	if text=="": text=help
	paragraph(Vector2(r.position.x+1.,r.end.y-62.),text,21,r.size.x,SUB,null,1.21)


func strip(v: Vector2, w: float, caption: String, value: String, tint:=PAPER, px:=22) -> void:
	copy(v,caption,px,SUB)
	copy(v+Vector2.RIGHT*w,value,px,tint,strong,1.)


func bar(p: Vector2, width: float, ratio: float, ink:=OKAY) -> void:
	draw_rect(Rect2(p,Vector2(width,8.)),Color(ink,.17))
	draw_rect(Rect2(p,Vector2(width*clampf(ratio,0.,1.),8.)),ink)


func header(p: Vector2, w: float, code: String, label: String, hue:=OKAY) -> void:
	line(p,p+Vector2.RIGHT*32,hue,3.)
	copy(p+Vector2(0,28),code.to_upper(),20,hue,SMALL)
	clipped(p+Vector2(0,72),label,34,w,PAPER,strong)
	line(p+Vector2.DOWN*110.,p+Vector2(w,110),Color(BORDER,.64))


func quantities(items: Dictionary) -> String:
	var text:=PackedStringArray()
	for key: String in items: text.append(Catalog.freight(key,items[key]))
	return ", ".join(text)


func quantity() -> String:
	return "All" if count==PILE.size()-1 else str(PILE[count])


func options(r: Rect2, label: String) -> void:
	var bx:=Rect2(r.position+Vector2(0,r.size.y-59.),Vector2(r.size.x,55.))
	draw_rect(bx,NAVY)
	copy(bx.get_center(),label,22,PAPER,strong,.5)
	for to_left in [true,false]:
		var id:="less" if to_left else "more"
		var cx:=bx.position.x+36. if to_left else bx.end.x-36.
		var hitbox:=Rect2(cx-36.,bx.position.y,72.,bx.size.y)
		draw_rect(hitbox,Color("2c4d5f") if hovered==id else Color("1c3647"))
		area(hitbox,id)
		chevron(Vector2(cx,bx.get_center().y),Vector2.LEFT if to_left else Vector2.RIGHT,8.,COPPER if hovered==id else TEXT,3.)


func graph(r: Rect2, bus: Dictionary) -> void:
	var samples:=yard.grid.forecast(bus,yard.time,12,60.)
	var limit: float=maxf(bus.request,1.)
	for spot: Dictionary in samples: limit=maxf(limit,spot.power)
	limit=ceilf(limit*1.1)
	var top:=r.position+Vector2(0,45.)
	var size_chart:=Vector2(r.size.x,r.size.y-82.)
	copy(r.position+Vector2(0,10),"POWER    /    12 MIN FORECAST",18,OKAY,SMALL)
	copy(Vector2(r.end.x,r.position.y+10),"%.0f kW"%limit,19,SUB,SMALL,1.)
	for i in 5:
		var a:=top+Vector2.DOWN*size_chart.y*i*.25
		line(a,a+Vector2.RIGHT*size_chart.x,Color(BORDER,.43))
	var demand: Vector2=top+Vector2.DOWN*size_chart.y*(1.-samples[0].demand/limit)
	var prev:=top
	for i in samples.size():
		var point: Dictionary=samples[i]
		var x:=size_chart.x*i/(samples.size()-1)
		var p:=top+Vector2(x,size_chart.y*(1.-point.power/limit))
		if i>0:
			var color:=WARN if point.shed else OKAY
			var baseline:=top.y+size_chart.y
			var area_under:=PackedVector2Array([prev,p])
			if p.y<baseline-.01: area_under.append(Vector2(p.x,baseline))
			if prev.y<baseline-.01: area_under.append(Vector2(prev.x,baseline))
			if area_under.size()>2: draw_colored_polygon(area_under,Color(color,.12))
			line(prev,p,color,3.)
		prev=p
		if i%3==0:
			copy(Vector2(p.x,top.y+size_chart.y+25.),"Now" if i==0 else "+%d"%i,17,SUB,SMALL,float(i)/12.)
			pip(p,4.,ERROR if point.shed else OKAY,true)
	draw_dashed_line(demand,demand+Vector2.RIGHT*size_chart.x,COPPER,2.,8.,true,true)
