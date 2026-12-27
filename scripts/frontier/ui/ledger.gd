extends "res://scripts/ui/navigator.gd"
## Shared two-pane field book. The item under the pointer is the item activated,
## even if the current row moved during a production update.
var title:="Field desk"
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
var lettering:=preload("res://scripts/frontier/ui/letterboard.gd").new()

func setup(owner:Node)->void:
	w=owner
	attach(w.controls,w.audio)
	process_mode=Node.PROCESS_MODE_PAUSABLE
	hide()

func open(which:String,args:Dictionary={},nested:=false)->void:
	if lettering.active:lettering.close(self)
	if visible:_remember()
	if nested and visible:history.append([page,context,tab,selected,top,query])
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
	var saved:Dictionary={} if context.has("output") else _places.get(which,{})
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
	if page in ["build","catalog","research","reference"] and not context.has("output") and query.is_empty() and not current().is_empty():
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

func current()->Dictionary:
	return rows[selected] if not rows.is_empty() and selected>=0 and selected<rows.size() else {}

func row(id:String,label:String,note:String,description:String,verb:String,aux:="",readout:="",state:Color=TEXT)->void:
	if not query.is_empty() and not (label+" "+note+" "+id).to_lower().contains(query.to_lower()):return
	rows.append({"id":id,"name":label,"note":note,"description":description,"verb":verb,"aux":aux,"readout":readout,"tint":state})

func heading(label:String,group:String,choices:Array,allow_search:=true)->void:
	title=label
	section=group
	tabs=choices
	tab=clampi(tab,0,maxi(0,tabs.size()-1))
	searchable=allow_search

func populate()->void:pass
func invoke(_id:String,_secondary:bool)->void:pass
func adjust(_by:int)->void:pass
func adjust_large(by:int)->void:adjust(by*10)
func has_amount()->bool:return false
func extra_input(_event:InputEvent)->bool:return false
func illustration(_area:Rect2,_row:Dictionary)->void:pass

func rebuild(preserve:=true)->void:
	var key:String=current().get("id","") if preserve else ""
	rows=[]
	tabs=[]
	populate()
	if not key.is_empty():
		for i in rows.size():
			if rows[i].id==key:
				selected=i
				break
	selected=clampi(selected,0,maxi(0,rows.size()-1))
	_reveal()
	queue_redraw()

func _reveal()->void:
	top=clampi(top,maxi(0,selected-capacity+1),mini(selected,maxi(0,rows.size()-capacity)))

func _process(dt:float)->void:
	if not visible:return
	update_nav(dt)
	_elapsed+=dt
	if _elapsed>.5:
		_elapsed=0.
		rebuild()

func move_focus(dir:Vector2i)->void:
	if lettering.active:
		lettering.move(dir)
	elif searching and inputs.pad:
		_pad_keys=posmod(_pad_keys+dir.x+dir.y*7,LETTERS.length())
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
	choose(clampi(selected+step,0,rows.size()-1))
	_reveal()

func page_button(direction:int)->void:scroll_list(direction*capacity)

func pan_to(first:int,anchor:int)->void:
	top=clampi(first,0,maxi(0,rows.size()-capacity))
	choose(clampi(top+anchor,0,maxi(0,rows.size()-1)))

func _search(delta:String)->void:
	query=(query+delta).left(32)
	top=0
	selected=0
	rebuild(false)

func _filter(value:String)->String:
	query=value
	_search("")
	return ""

func intercept(event:InputEvent)->bool:
	if lettering.active:return lettering.intercept(self,event)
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
	if event is InputEventKey and event.pressed and has_amount() and event.shift_pressed and event.keycode in [KEY_LEFT,KEY_RIGHT]:
		adjust_large(1 if event.keycode==KEY_RIGHT else -1)
		return true
	if event is InputEventKey and event.pressed and event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
		page_button(-1 if event.keycode==KEY_PAGEUP else 1)
		return true
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
		if event.axis_value>.75 and _elapsed>.18:
			var direction:=-1 if event.axis==JOY_AXIS_TRIGGER_LEFT else 1
			if has_amount():adjust_large(direction)
			else:page_button(direction)
			_elapsed=0.
		return true
	return extra_input(event)

func accept(id:="",point:=Vector2.ZERO)->void:
	if id=="back":
		back()
		return
	if id=="search":
		searching=true
		return
	if id.begins_with("tab/"):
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
		if not _double_click and page not in ["desk","links","earth"]:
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

func _draw()->void:
	if not visible:return
	layout(Vector2(1472,948))
	areas.clear()
	draw_rect(Rect2(Vector2.ZERO,span),Color(.002,.008,.014,.58))
	var size_used:=Vector2(minf(span.x-margin*2,1650),minf(span.y-margin*1.25,1050))
	var frame:=Rect2(center-size_used*.5,size_used)
	draw_rect(frame,Color("0b1720fa"))
	line(frame.position,frame.position+Vector2(frame.size.x,0),BORDER,1.)
	var p:=frame.position+Vector2(38,38)
	var width:=frame.size.x-76
	copy(p,"LF    /    "+section.to_upper(),19,COPPER,SMALL)
	copy(p+Vector2(0,52),title,42,PAPER,strong)
	var back_box:=Rect2(frame.end.x-178,p.y+4,142,48)
	action_button(back_box,("B" if inputs.pad else "Esc")+"   Back","back")
	if searchable:
		var searchbox:=Rect2(back_box.position-Vector2(396,0),Vector2(376,48))
		area(searchbox,"search")
		draw_rect(searchbox,NAVY)
		draw_rect(searchbox,COPPER if searching else BORDER,false,1.5)
		var prompt:=("Y" if inputs.pad else "/")+"    Search" if query=="" and not searching else query+("▏" if searching else "")
		clipped(searchbox.position+Vector2(15,24),prompt,22,346,PAPER if searching else SUB)
	var tab_y:=p.y+114
	var usable:=width
	if tabs.size()>1:
		var visible_tabs:=mini(7 if width>1460. else 6,tabs.size())
		var first:=clampi(tab-visible_tabs/2,0,tabs.size()-visible_tabs)
		var tw:=(usable-106)/visible_tabs
		for i in range(first,first+visible_tabs):
			var zone:=Rect2(p.x+53+(i-first)*tw,tab_y-26,tw-3,52)
			area(zone,"tab/"+str(i))
			draw_rect(zone,Color("29404b") if i==tab or hovered=="tab/"+str(i) else NAVY)
			var px:=21 if measure(tabs[i],21,strong)<zone.size.x-10 else 18
			copy(zone.get_center(),tabs[i],px,PAPER if i==tab else SUB,strong,.5)
			if i==tab:line(zone.end-Vector2(zone.size.x,0),zone.end,COPPER,4.)
		for side in [-1,1]:
			var mid:=Vector2(p.x+24 if side<0 else p.x+width-24,tab_y)
			var slot:=Rect2(mid-Vector2(24,26),Vector2(48,52))
			var arrow:="tab/"+str(posmod(tab+side,tabs.size()))
			draw_rect(slot,Color("314c5a") if hovered==arrow else NAVY)
			chevron(mid,Vector2(side,0),8.,PAPER,2.)
			area(slot,arrow)
	var y:=tab_y+48 if tabs.size()>1 else tab_y-9
	var list_height:=frame.end.y-y-92.
	var left:=floorf(width*.48)
	capacity=maxi(5,floori(list_height/78.))
	var rh:=list_height/capacity
	_reveal()
	if rows.is_empty():copy(Vector2(p.x+20,y+42),"No matches in this category",25,SUB)
	for i in range(top,mini(rows.size(),top+capacity)):
		var entry:Dictionary=rows[i]
		var rect:=Rect2(p.x,y+(i-top)*rh,left-28,rh-4)
		var active:=selected==i
		area(rect,"row/"+entry.id,i)
		draw_rect(rect,Color("25404e") if active else Color("101f2b"))
		if hovered=="row/"+entry.id:draw_rect(rect,OKAY,false,2.)
		if active:line(rect.position,rect.position+Vector2(0,rect.size.y),COPPER,5.)
		var at:=rect.position+Vector2(21,rect.size.y*.5)
		var suffix_width:=measure(entry.readout,20,SMALL)
		clipped(at-Vector2(0,13),entry.name,24,rect.size.x-57-suffix_width,PAPER,strong)
		clipped(at+Vector2(0,16),entry.note,19,rect.size.x-44,SUB)
		copy(Vector2(rect.end.x-17,at.y-13),entry.readout,20,entry.tint,SMALL,1.)
	scrollbar(Rect2(p.x+left-21,y,15,list_height-4),top,capacity,rows.size())
	var detail:=Rect2(p.x+left+14,y,width-left-14,list_height-4)
	draw_rect(detail,Color("11232e"))
	if not rows.is_empty():_card(detail,current())
	var foot:=Vector2(p.x,frame.end.y-47)
	var n:=("%02d / %02d"%[selected+1,rows.size()]) if not rows.is_empty() else "—"
	copy(foot,n,19,COPPER,SMALL)
	var help:="LB / RB   Category      ↑ ↓   Select      A   Use      X   Alternate      B   Back" if inputs.pad else "Q / E   Category      ↑ ↓   Select      Enter   Use      X   Alternate      Esc   Back"
	if has_amount():
		help="D-pad   Select / quantity      LT / RT   ±10      A   Use      X   Alternate      B   Back" if inputs.pad else "↑ ↓   Select      ← →   Quantity      Shift + ← →   ±10      Enter   Use      X   Alternate"
	elif page=="blueprints" and current().get("id","").is_valid_int():
		help="D-pad   Select      A   Project      RS   Plan      X   Manage      Y   Search      B   Back" if inputs.pad else "Double-click to project      P   Plan      X   Manage      /   Search      Esc   Back"
	elif tabs.size()<2:
		help="D-pad   Select      A   Use      X   Alternate      B   Back" if inputs.pad else "Click to select     Double-click to use      Enter   Use      X   Alternate      Esc   Back"
	elif not inputs.pad and page not in ["desk","links","earth"]:
		help="Click to select     Double-click to use      Q / E   Category      Enter   Use      X   Alternate"
	if searching:help=("D-pad   Choose    [ "+LETTERS[_pad_keys]+" ]    A   Add    X   Delete    Y   Done") if inputs.pad else ("Search all designs" if page=="build" else "Type to filter this category")+"     •     Enter to finish"
	if context.has("help") and not searching:help=context.help
	if not message.is_empty() and not searching:
		line(foot+Vector2(135,-17),foot+Vector2(135,17),COPPER,4.)
		clipped(foot+Vector2(156,0),message,21,width-168,PAPER,strong)
	else:clipped(foot+Vector2(140,0),help,20,width-148,SUB)
	if lettering.active:lettering.draw(self)

func _card(rect:Rect2,entry:Dictionary)->void:
	var p:=rect.position+Vector2(31,36)
	var width:=rect.size.x-62
	clipped(p,entry.name,30,width,PAPER,strong)
	clipped(p+Vector2(0,43),entry.note,20,width,entry.tint)
	line(p+Vector2(0,76),p+Vector2(width,76),BORDER,1.)
	var y:=p.y+108
	var bottom:=rect.end.y-112 if entry.verb!="" else rect.end.y-28
	var lines:=wrap_text(entry.description,22,width)
	var px:=22
	if lines.size()*29>bottom-y:
		px=19
		lines=wrap_text(entry.description,px,width)
	for s in lines:
		if y>bottom:break
		clipped(Vector2(p.x,y),s,px,width,TEXT)
		y+=px*1.3
	illustration(Rect2(p.x,y,width,bottom-y),entry)
	if entry.verb!="":
		var bw:=width if entry.aux=="" else width*.5-6
		action_button(Rect2(p.x,rect.end.y-83,bw,56),entry.verb,"apply",true)
		if entry.aux!="":action_button(Rect2(p.x+bw+12,rect.end.y-83,bw,56),entry.aux,"aux")
