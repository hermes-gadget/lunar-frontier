extends "res://scripts/ui/navigator.gd"
## Shared two-pane field book. The item under the pointer is the item activated,
## even if the current row moved during a production update.
var title:="Orders"
var section:=""
var tabs:Array=[]
var tab:=0
var rows:Array=[]
var top:=0
var capacity:=8
var query:=""
var searching:=false
var searchable:=false
var page:=""
var history:=[]
var context:={}
var w:Node
var _places:={}
var _double_click:=false
var _elapsed:=0.
var _pad_keys:=0
const LETTERS:="ABCDEFGHIJKLMNOPQRSTUVWXYZ 0123456789"
const Shortcuts:=preload("res://scripts/frontier/ui/shortcuts.gd")
const SitePlans:=preload("res://scripts/frontier/ui/site_plans.gd")
const Change:=preload("res://scripts/frontier/ui/change_review.gd")
const DeliverySheet:=preload("res://scripts/frontier/ui/dispatch_review.gd")
const OrdersSheet:=preload("res://scripts/frontier/ui/work_order.gd")
const OrdersCompact:=preload("res://scripts/frontier/ui/orders_compact.gd")
var bar_area:=Rect2()
var manifest:=preload("res://scripts/frontier/ui/manifest.gd").new()
var view:=preload("res://scripts/frontier/ui/desk_view.gd").new()
var note_index:=0
var note_count:=0
var notes_area:=Rect2()
var amount_area:=Rect2()
var tab_area:=Rect2()
var amount_edit:=false
var _previous_quantity:=1
var _digits:=""
var _trigger:=0
var _trigger_time:=0.
var _stick_scroll:=0
var _drawn_id:=""
var lettering:=preload("res://scripts/frontier/ui/letterboard.gd").new()

func setup(owner:Node)->void:
	w=owner
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	attach(w.controls,w.audio)
	process_mode=Node.PROCESS_MODE_PAUSABLE
	view.setup(self)
	hide()

func clear_page(at:=0)->void:
	_reset_detail()
	_trigger=0
	_stick_scroll=0
	manifest._axis=0
	manifest._order_axis=0
	tab_area=Rect2()
	bar_area=Rect2()
	super.clear_page(at)

func _reset_detail()->void:
	note_index=0
	note_count=0
	notes_area=Rect2()
	amount_area=Rect2()
	amount_edit=false
	_digits=""

func choose(i:int)->void:
	if selected!=i:
		_reset_detail()
		message=""
	super.choose(i)

func location()->Array:
	return [page,context,tab,selected,top,query,current().get("id",""),note_index]

func open(which:String,args:Dictionary={},nested:=false)->void:
	if lettering.active:lettering.close(self)
	if visible:_remember()
	# The simulation keeps running while a child screen is open. Store the
	# parent's stable key as well as a fallback position for a vanished row.
	if nested and visible:history.append(location())
	else:history.clear()
	page=which
	context=args
	tab=0
	top=0
	query=""
	searching=false
	message=""
	show()
	clear_page()
	var saved:Dictionary={} if context.has("output") or context.has("ingredient") else _places.get(which,{})
	if not saved.is_empty():
		tab=saved.tab
		top=saved.top
	rebuild(false)
	if not saved.is_empty():
		for i in rows.size():
			if rows[i].id==saved.id:
				selected=i
				top=saved.top
				_reveal()
				break
	w.set_pointer(true)

func _remember()->void:
	if page in ["build","catalog","research","reference"] and not context.has("output") and not context.has("ingredient") and query.is_empty() and not current().is_empty():
		_places[page]={"tab":tab,"top":top,"id":current().id}

func close()->void:
	if not visible:return
	if lettering.active:lettering.close(self)
	_remember()
	history.clear()
	searching=false
	hide()
	w.set_pointer(false)

func back()->void:
	if amount_edit:
		_cancel_digits()
		return
	if lettering.active:
		lettering.close(self)
		return
	if searching:
		searching=false
		return
	if not query.is_empty():
		query=""
		rebuild(false)
		return
	if history.is_empty():
		close()
		return
	_remember()
	message=""
	var previous:Array=history.pop_back()
	page=previous[0]
	context=previous[1]
	tab=previous[2]
	top=previous[4]
	query=previous[5]
	clear_page(previous[3])
	rebuild(false)
	if previous.size()>6 and previous[6]!="":
		var index:=rows.find_custom(func(e):return e.id==previous[6])
		if index>=0:
			selected=index
			top=previous[4]
			if previous.size()>7:note_index=previous[7]
			_reveal()
		else:
			context.erase("drop_confirm")
			tip("List changed. Review the selection.")

func current()->Dictionary:
	return rows[selected] if not rows.is_empty() and selected>=0 and selected<rows.size() else {}

func row(id:String,label:String,note:String,description:String,verb:String,aux:="",readout:="",state:Color=TEXT,details:Dictionary={})->void:
	if id.begins_with("stack/") and manifest.active(self) and not manifest.includes(self,id.trim_prefix("stack/")):return
	if context.has("ingredient"):
		if page=="catalog" and context.ingredient not in w.net.recipes.get(id,{}).get("inputs",{}):return
		if page=="build" and context.ingredient not in w.works.cards.get(id,{}).get("cost",{}):return
	if not query.is_empty():
		# 2.1 renamed Build frames to Structural frame; the old name stays a
		# search alias so existing habits and saved searches still reach it.
		var hay:String=label+" "+note+" "+id
		if label=="Structural frame":hay+=" build frames"
		if not hay.to_lower().contains(query.to_lower()):return
	rows.append({"id":id,"name":label,"note":note,"description":description,"verb":verb,"aux":aux,"readout":readout,"tint":state,"details":details})

func heading(label:String,group:String,choices:Array,allow_search:=true)->void:
	title=label
	section=group
	tabs=choices
	if context.has("ingredient") and page in ["catalog","build"]:
		tabs=[]
		section="Uses    /    "+w.item(context.ingredient)
	tab=clampi(tab,0,maxi(0,tabs.size()-1))
	searchable=allow_search

func populate()->void:pass
func invoke(_id:String,_secondary:bool)->void:pass
func adjust(_by:int)->void:pass
func adjust_large(by:int)->void:adjust(by*10)
func has_amount()->bool:return false
func extra_input(_event:InputEvent)->bool:return false

func rebuild(preserve:=true)->void:
	var key:String=current().get("id","") if preserve else ""
	rows=[]
	tabs=[]
	manifest.prepare()
	populate()
	if not key.is_empty():
		for i in rows.size():
			if rows[i].id==key:
				selected=i
				break
	selected=clampi(selected,0,maxi(0,rows.size()-1))
	if manifest.active(self):manifest.arrange(self)
	else:_reveal()
	if page=="transfer" and amount_edit and not has_amount():
		amount_edit=false
		_digits=""
	queue_redraw()

func _reveal()->void:
	if manifest.active(self):
		manifest.reveal(self)
		return
	top=clampi(top,maxi(0,selected-capacity+1),mini(selected,maxi(0,rows.size()-capacity)))

func _process(dt:float)->void:
	if not visible:return
	update_nav(dt)
	if _trigger!=0 and clock>=_trigger_time and not searching and not lettering.active:
		if manifest.active(self) and has_amount():adjust_large(_trigger)
		else:_jump(_trigger)
		_trigger_time=clock+.155
	_elapsed+=dt
	if _elapsed>.5:
		_elapsed=0.
		rebuild()

func move_focus(dir:Vector2i)->void:
	if lettering.active:
		lettering.move(dir)
	elif searching and inputs.pad:
		_pad_keys=posmod(_pad_keys+dir.x+dir.y*7,LETTERS.length())
	elif manifest.active(self):
		manifest.move(self,dir)
	elif dir.x and page=="desk" and rows.size()>1:
		var half:=ceili(rows.size()*.5)
		choose(selected-half if selected>=half else mini(selected+half,rows.size()-1))
	elif dir.y:
		if rows.is_empty():return
		choose(posmod(selected+dir.y,rows.size()))
		_reveal()
	elif dir.x:adjust(dir.x)

func change_tab(direction:int)->void:
	if tabs.size()<2:return
	tab=posmod(tab+direction,tabs.size())
	top=0
	message=""
	clear_page()
	rebuild(false)

func scroll_list(step:int)->void:
	if rows.is_empty():return
	if manifest.active(self):
		if manifest.stacks>capacity:manifest.pan(self,maxi(0,top-manifest.start)/manifest.columns+step)
		else:choose(clampi(selected+step,0,rows.size()-1))
		return
	# A wheel scroll should move the view immediately, even with the
	# cursor at the beginning of the first page.
	var next:=clampi(top+step,0,maxi(0,rows.size()-capacity))
	if next!=top:
		top=next
		choose(clampi(selected,top,top+capacity-1))
	else:choose(clampi(selected+step,0,rows.size()-1))
	_reveal()

func page_button(direction:int)->void:
	if rows.is_empty():return
	if manifest.active(self):
		manifest.page(self,direction)
		return
	choose(clampi(selected+direction*capacity,0,rows.size()-1))
	_reveal()

func pan_to(first:int,anchor:int)->void:
	if manifest.active(self):
		manifest.pan(self,first)
		return
	top=clampi(first,0,maxi(0,rows.size()-capacity))
	choose(clampi(top+anchor,0,maxi(0,rows.size()-1)))

func _search(delta:String)->void:
	_reset_detail()
	# Filtering changes the inspected design before the next draw. A
	# highlighted material belongs to that design, even if both use iron.
	if page=="build":context.erase("cost_item")
	query=(query+delta).left(32)
	top=0
	selected=0
	rebuild(false)

func _filter(value:String)->String:
	query=value
	_search("")
	return ""

func _pointer_action(item:Dictionary)->void:
	# The simulation may deliver or take the last parcel between two
	# draws. Bind a click to the visible key, never its recycled slot.
	if item.id.begins_with("row/"):
		var key:String=item.id.substr(4)
		if item.i>=rows.size() or rows[item.i].id!=key:
			tip("List changed. Choose the item again.")
			queue_redraw()
			return
		if current().get("id","")!=key:_double_click=false
	elif item.id.begins_with("cost/"):
		var design:=current()
		var bill:Dictionary=design.get("details",{}).get("bill",{})
		if page!="build" or _drawn_id!=design.get("id","") or not bill.has(item.id.trim_prefix("cost/")):
			tip("Design changed. Check its materials.")
			queue_redraw()
			return
	elif (item.id in ["apply","aux","design_plan","all","amount","quick","use_index","bar/edit","bar/clear"] or item.id.begins_with("slot/")) and _drawn_id!=current().get("id",""):
		tip("Selection changed. Check the item first.")
		queue_redraw()
		return
	super._pointer_action(item)

func _jump(direction:int)->void:
	if has_amount() and manifest.active(self):adjust(direction)
	elif has_amount():adjust_large(direction)
	else:page_button(direction)

func _numbers(value:int)->void:
	# Use the existing page-specific limits and preview calculations.
	context.n=0
	adjust(value)

func _start_digits()->void:
	if amount_edit:return
	amount_edit=true
	_previous_quantity=context.get("n",1)
	_digits=""

func _cancel_digits()->void:
	amount_edit=false
	if _previous_quantity==99999:
		context.n=99999
		rebuild()
	else:_numbers(_previous_quantity)

func _number_input(e:InputEvent)->bool:
	if not has_amount() or current().is_empty():return false
	var all_allowed:=page in ["inventory","transfer"]
	if e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_RIGHT_STICK and all_allowed:
		amount_edit=false
		accept("all")
		return true
	if e is InputEventKey and e.pressed:
		var k:Key=e.keycode if e.keycode!=KEY_NONE else e.physical_keycode
		if all_allowed and k==KEY_A and e.ctrl_pressed:
			amount_edit=false
			if not e.echo:accept("all")
			return true
		var d:=-1
		if k>=KEY_0 and k<=KEY_9:d=k-KEY_0
		if k>=KEY_KP_0 and k<=KEY_KP_9:d=k-KEY_KP_0
		if d>=0 and not e.ctrl_pressed and not e.alt_pressed:
			_start_digits()
			if _digits.length()<4 and (_digits!="" or d!=0):
				_digits+=str(d)
				_numbers(int(_digits))
				_digits=str(context.get("n",1))
			return true
		if amount_edit:
			match k:
				KEY_BACKSPACE:
					_digits=_digits.left(-1)
					_numbers(maxi(1,int(_digits)))
					return true
				KEY_ESCAPE:
					_cancel_digits()
					return true
				KEY_KP_ENTER,KEY_ENTER:
					amount_edit=false
					return true
	if (e is InputEventKey or e is InputEventJoypadButton or e is InputEventMouseButton) and e.is_pressed():
		amount_edit=false
	return false

func _note_step(direction:int)->void:
	note_index=clampi(note_index+direction,0,maxi(0,note_count-1))
	queue_redraw()

func intercept(event:InputEvent)->bool:
	if lettering.active:return lettering.intercept(self,event)
	if not searching and _number_input(event):return true
	if not searching and manifest.active(self) and manifest.handle(self,event):return true
	if searchable and not searching and event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_Y:
		lettering.begin(self,"Search "+title,query,32,_filter,"Search")
		return true
	if searching:
		if event is InputEventKey and event.pressed:
			match event.keycode:
				KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER:searching=false
				KEY_BACKSPACE:
					query=query.left(-1)
					_search("")
				_:
					if event.unicode>=32 and event.unicode<127:_search(String.chr(event.unicode))
			return true
		if event is InputEventJoypadButton and event.pressed:
			match event.button_index:
				JOY_BUTTON_A:_search(LETTERS[_pad_keys])
				JOY_BUTTON_X:
					query=query.left(-1)
					_search("")
				JOY_BUTTON_Y,JOY_BUTTON_B:searching=false
				_:return false
			return true
		if event is InputEventMouseButton and event.pressed:searching=false
		return false
	if searchable and event.is_pressed() and ((event is InputEventKey and event.keycode==KEY_SLASH) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_Y)):
		searching=true
		return true
	# The selected entry is latched. Moving diagonally across other rows
	# on the way to a button must never change what that button will buy.
	if event is InputEventMouseMotion:
		pointer=event.position/units
		hovered=hit(pointer).get("id","")
		return true
	if event is InputEventMouseButton:
		_double_click=event.double_click
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var dir:=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			var at:Vector2=event.position/units
			if tab_area.has_point(at):
				change_tab(dir)
				return true
			if note_count>1 and notes_area.has_point(at):
				_note_step(dir)
				return true
			if amount_area.has_point(at) and has_amount():
				if event.shift_pressed:adjust_large(-dir)
				else:adjust(-dir)
				return true
	if event is InputEventKey and event.pressed and note_count>1 and event.keycode in [KEY_COMMA,KEY_PERIOD]:
		_note_step(1 if event.keycode==KEY_PERIOD else -1)
		return true
	if event is InputEventJoypadMotion and event.axis==JOY_AXIS_RIGHT_Y:
		var value:=signi(roundi(event.axis_value)) if absf(event.axis_value)>.55 else 0
		if value and value!=_stick_scroll and note_count>1:_note_step(value)
		_stick_scroll=value
		return true
	if event is InputEventKey and event.pressed and has_amount() and event.shift_pressed and event.keycode in [KEY_LEFT,KEY_RIGHT]:
		adjust_large(1 if event.keycode==KEY_RIGHT else -1)
		return true
	if event is InputEventKey and event.pressed and event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
		page_button(-1 if event.keycode==KEY_PAGEUP else 1)
		return true
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
		var direction:=-1 if event.axis==JOY_AXIS_TRIGGER_LEFT else 1
		if event.axis_value>.68 and _trigger!=direction:
			_trigger=direction
			_trigger_time=clock+.39
			_jump(direction)
		elif event.axis_value<.32 and _trigger==direction:_trigger=0
		return true
	return extra_input(event)

func set_slot(slot:int)->void:
	if not context.has("assign_slot"):Shortcuts.catalogue(self,slot)

func accept(id:="",point:=Vector2.ZERO)->void:
	if manifest.active(self) and manifest.control(self,id):return
	if id in ["prev_tab","next_tab"]:
		change_tab(1 if id=="next_tab" else -1)
		return
	if id.begins_with("slot/") and page=="build" and current().get("id") in w.works.cards:
		set_slot(int(id.get_slice("/",1)))
		return
	if id=="desk_map" and page=="desk":
		invoke("atlas",false)
		return
	if id=="note_prev" or id=="note_next":
		_note_step(-1 if id=="note_prev" else 1)
		return
	if id=="amount":
		_start_digits()
		return
	if id=="clear_search":
		query=""
		searching=false
		_search("")
		return
	if id=="back":
		back()
		return
	if id=="search":
		searching=true
		return
	if id.begins_with("bar/"):
		Shortcuts.act(self,id)
		return
	if id.begins_with("tab/"):
		if not query.is_empty() and page=="build":query=""
		change_tab(int(id.substr(4))-tab)
		return
	if id=="prev" or id=="next":
		adjust(-1 if id=="prev" else 1)
		return
	if id in ["ten_less","ten_more"]:
		adjust_large(-1 if id=="ten_less" else 1)
		return
	if id=="all":
		context.n=99999 if context.get("n",1)!=99999 else 1
		rebuild()
		return
	if id=="aux":
		secondary()
		return
	if id.begins_with("row/"):
		var key:=id.substr(4)
		if current().get("id","")!=key:return
		if page=="inventory" and tab==0:return
		if not _double_click and not key.begins_with("chain/") and page not in ["desk","links","earth","change","outlines"] and not current().details.get("tool",false):
			message=""
			return
	if current().is_empty() or current().verb=="":return
	effect("submit")
	invoke(current().id,false)
	if visible:rebuild()

func secondary()->void:
	if current().is_empty() or current().aux=="":return
	effect()
	invoke(current().id,true)
	if visible:rebuild()


func compact_instrument()->bool:
	var window:=get_window().size
	return window.x<1120 or window.y<640 or interface_scale>1.

# Fixed equipment panels share one design space. The area list and text
# samples stay in window coordinates for pointer input and accessibility.
var instrument_origin:=Vector2.ZERO

func _draw()->void:
	if not visible:return
	# Fixed instruments switch to larger controls and paginated readings
	# instead of magnifying one corner and hiding Back or Transfer.
	var compact_orders:=page=="orders" and tab==0 and compact_instrument()
	var fixed:bool=compact_orders or page=="grid" or (page=="station" and tab==0 and view.press_face.applies(w,context.get("id",0)))
	var minimum:=Vector2(1920,1080) if fixed else Vector2(1456,934)
	if page in ["desk","handover"] and not context.get("directory",false):minimum=Vector2(1456,864)
	# At 4:3 the former minimum occupied the entire width even at 100%.
	# Use the narrower sheets only where the rows and footer can reflow.
	var adaptive:bool=page in ["build","craft","inventory","life","district"] or (page=="desk" and not context.get("directory",false))
	if adaptive:minimum=Vector2(1280,864 if page=="desk" else 934)
	layout(minimum)
	instrument_origin=Vector2.ZERO
	var canvas:=span
	if fixed:
		var max_height:=1440. if compact_instrument() and page!="grid" else 1080.
		var frame:=span.min(Vector2(1920.,max_height))
		instrument_origin=((canvas-frame)*.5*units).round()/units
		if instrument_origin!=Vector2.ZERO:
			draw_rect(Rect2(Vector2.ZERO,canvas),Color(.01,.015,.02,.62))
			span=frame
			center=span*.5
			draw_set_transform(instrument_origin*units,0,Vector2.ONE*units)
	areas.clear()
	if capturing:cap_texts.clear()
	_drawn_id=current().get("id","")
	note_count=0
	notes_area=Rect2()
	amount_area=Rect2()
	tab_area=Rect2()
	bar_area=Rect2()
	if page=="outlines":SitePlans.draw(self)
	elif page=="change":Change.draw(self)
	elif page=="handover":DeliverySheet.draw(self)
	elif OrdersSheet.active(self):
		view.map.hide()
		OrdersSheet.draw(self)
	elif compact_orders:
		OrdersCompact.draw(self)
	else:
		view.draw(self)
	if instrument_origin!=Vector2.ZERO:
		for target in areas:
			target.rect.position+=instrument_origin
		if capturing:
			for sample in cap_texts:
				sample.x+=instrument_origin.x
				sample.y+=instrument_origin.y
		if notes_area.has_area():notes_area.position+=instrument_origin
		if amount_area.has_area():amount_area.position+=instrument_origin
		if tab_area.has_area():tab_area.position+=instrument_origin
		if bar_area.has_area():bar_area.position+=instrument_origin
		span=canvas
		center=span*.5
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE*units)
	if lettering.active:lettering.draw(self)

func _card(rect:Rect2,entry:Dictionary)->void:
	view.card(self,rect,entry)
