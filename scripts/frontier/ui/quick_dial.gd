extends RefCounted
## Held quick-build uses relative aim and release, just like the field kit.
## Middle click opens the same dial with a free cursor. Only that mode
## changes the meaning of scrolling, from selecting slots to turning bars.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Shortcuts:=preload("res://scripts/frontier/ui/shortcuts.gd")
const COUNT:=Shortcuts.Bars.SIZE

var mouse:=false
var cleared:=-1
var areas:={}
var _hover:=""
var _mode:="use"
var _last:={}
var _held:={}

func field(d,event:InputEvent)->bool:
	if not event.is_pressed() or event.is_echo():return false
	var w=d.w
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_MIDDLE:
		if not Shortcuts.unbound(w.controls,-MOUSE_BUTTON_MIDDLE):return false
		d.begin(false)
		d.quick_build()
		mouse=true
		w.set_pointer(true)
		return true
	if not event is InputEventKey:return false
	var key:Key=event.physical_keycode if event.physical_keycode else event.keycode
	if key not in [KEY_H,KEY_BRACKETLEFT,KEY_BRACKETRIGHT,KEY_PAGEUP,KEY_PAGEDOWN]:return false
	if not Shortcuts.unbound(w.controls,key):return false
	if key==KEY_H:
		w.book.open("hotbar")
		return true
	var bars=w.pilot.bars
	bars.select(bars.active+(-1 if key in [KEY_BRACKETLEFT,KEY_PAGEUP] else 1))
	var hint:String="H   Edit" if Shortcuts.unbound(w.controls,KEY_H) else w.controls.hint("build")+" + H   Edit"
	w.report(bars.names[bars.active],"Hotbar %d of %d    /    %d assigned    ·    %s"%[bars.active+1,bars.names.size(),w.pilot.hotbar.size(),hint])
	return true

func open(d)->void:
	_held.clear()
	areas.clear()
	_hover=""
	_fill(d)
	var choice:int=_last.get(d.w.pilot.bars.active,0)
	if d.options[choice]=="":
		for i in COUNT:
			if d.options[i]!="":choice=i;break
	d._focus(choice,true)

func close(d)->void:
	if mouse:d.w.set_pointer(false)
	mouse=false

func _fill(d)->void:
	_mode="use"
	cleared=-1
	d.options.clear()
	d.labels.clear()
	for i in COUNT:
		var kind:String=d.w.pilot.hotbar.get((i+1)%COUNT,"")
		d.options.append(kind)
		d.labels.append(d.w.works.cards.get(kind,{}).get("name","Missing design" if kind else "Choose a design"))

func _turn(d,by:int)->void:
	var bars=d.w.pilot.bars
	bars.select(bars.active+by)
	_fill(d)
	d.w.audio.one("select","Interface",-6.)
	d.queue_redraw()

func _edit(d)->void:
	d.dismiss()
	d.w.book.open("hotbar")
	d.w.book.choose(d.index)

func _erase(d)->void:
	_mode="use"
	d.w.pilot.hotbar.erase((d.index+1)%COUNT)
	cleared=d.index
	d.options[d.index]=""
	d.labels[d.index]="Choose a design"
	d.queue_redraw()

func assign(d)->void:
	_last[d.w.pilot.bars.active]=d.index
	d.dismiss()
	d.w.book.open("build",{"assign_slot":(d.index+1)%COUNT})

func equip(d)->void:
	var kind:String=d.options[d.index]
	if not Shortcuts.usable(d.w,kind):
		assign(d)
		return
	_last[d.w.pilot.bars.active]=d.index
	d.dismiss()
	d.w.work.select("place",kind)

func _pick(d,p:Vector2)->String:
	for id in areas:
		if areas[id].has_point(p):return id
	var ray:Vector2=p-d.center
	if ray.length()>370. or ray.length()<143.:return ""
	d._focus(roundi(Vector2.UP.angle_to(ray)*COUNT/TAU),true)
	return "sector"

func _cursor(d,event:InputEventMouse)->void:
	var id:=_pick(d,event.position/d.units)
	if id!=_hover:
		_hover=id
		d.queue_redraw()
	if not event is InputEventMouseButton or not event.pressed:return
	match event.button_index:
		MOUSE_BUTTON_MIDDLE:d.dismiss()
		MOUSE_BUTTON_WHEEL_UP:_turn(d,-1)
		MOUSE_BUTTON_WHEEL_DOWN:_turn(d,1)
		MOUSE_BUTTON_LEFT:
			match id:
				# Moving to the footer can cross several other slots. Never
				# replace or erase the last one the pointer happened to cross.
				"use","assign","clear":
					_mode=id
					d.queue_redraw()
				"sector":
					match _mode:
						"use":equip(d)
						"assign":assign(d)
						"clear":
							if d.options[d.index]:_erase(d)
				"edit":_edit(d)
				"close":d.dismiss()
				_:
					if id.begins_with("bar/"):_turn(d,id.get_slice("/",1).to_int()-d.w.pilot.bars.active)

func feed(d,event:InputEvent)->bool:
	if mouse and event is InputEventMouse:
		_cursor(d,event)
		return true
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
		if event.axis_value<ExpeditionInput.TRIGGER_OFF:_held.erase(event.axis)
		elif event.axis_value>ExpeditionInput.TRIGGER_ON and not _held.has(event.axis):
			_held[event.axis]=true
			_turn(d,-1 if event.axis==JOY_AXIS_TRIGGER_LEFT else 1)
		return true
	if not event.is_pressed() or event.is_echo():return false
	_mode="use"
	var key:int=event.keycode if event is InputEventKey else -1
	var button:int=event.button_index if event is InputEventJoypadButton else -1
	if key in [KEY_BRACKETLEFT,KEY_PAGEUP]:_turn(d,-1)
	elif key in [KEY_BRACKETRIGHT,KEY_PAGEDOWN]:_turn(d,1)
	elif key==KEY_H or button==JOY_BUTTON_LEFT_STICK:_edit(d)
	elif key==KEY_DELETE or button==JOY_BUTTON_X:_erase(d)
	else:return false
	return true

func readout(d)->String:
	var kind:String=d.options[d.index]
	if mouse:
		if _mode=="assign":return "Click to assign" if not kind else "Click to replace"
		if _mode=="clear":return "Click to clear" if kind else "Already empty"
	if cleared==d.index:return "Cleared"
	if not kind:return "Assign"
	return "Equip" if Shortcuts.usable(d.w,kind) else "Replace"

func _tabs(d,r:Rect2)->void:
	var bars=d.w.pilot.bars
	var hint:String="LT RT" if d.w.controls.pad else ("Wheel" if mouse else "[  ]")
	d.draw_rect(r,d.GRAPHITE)
	var p:=Vector2(r.position.x+16.,r.get_center().y)
	p.x+=D.key(d,p,hint,true)+12.
	d.copy(p,"Hotbars",25,d.CERAMIC,D.TITLE)
	var left:=p.x+95.
	var step:float=(r.end.x-left)/bars.names.size()
	for i in bars.names.size():
		var chosen:bool=i==bars.active
		var id:="bar/"+str(i)
		var rect:=Rect2(left+step*i,r.position.y,step-2.,r.size.y)
		areas[id]=rect
		d.draw_rect(rect,d.CERAMIC if chosen else D.STEEL if _hover==id else d.SLATE)
		if chosen:D.rule(d,rect.position,rect.size.x,d.ORANGE,5.)
		var at:=Vector2(rect.get_center().x,rect.position.y+27.)
		D.fit(d,at,bars.names[i],26,rect.size.x-14.,d.GRAPHITE if chosen else d.CERAMIC,D.TITLE,.5)
		var width:=(rect.size.x-26.)/COUNT
		for j in COUNT:
			var saved:bool=(j+1)%COUNT in bars.slots[i]
			var ink:Color=(D.GREEN if chosen else d.MINT) if saved else (D.RULE if chosen else D.STEEL)
			D.rule(d,rect.position+Vector2(15.+j*width,rect.size.y-17.),width-4.,ink,6.)

func _buttons(d,limit:float)->void:
	var pad:bool=d.w.controls.pad
	var filled:bool=not d.options[d.index].is_empty()
	var state:="equip" if Shortcuts.usable(d.w,d.options[d.index]) else "assign"
	if cleared==d.index:state="close"
	var key:String=d.w.controls.hint(d._trigger)
	var verb:="Release to "+state
	var actions:=[
		["use",key,verb],["assign","Y" if pad else "F","Replace" if filled else "Assign"],
		["clear","X" if pad else "Del","Clear"],["edit","LS click" if pad else "H","Edit bars"],
		["close",d.w.controls.hint("back"),"Back"]]
	if mouse:
		actions=[["","LMB","Click a slot"],["use","","Use"],["assign","","Assign"],["clear","","Clear"],actions[3],actions[4]]
	var total:=0.
	for a in actions:
		var width:float=(d.tag_width(a[1],19) if a[1] else 0.)+d.measure(a[2],21,d.strong)+46.
		a.append(width)
		total+=width
	var factor:=minf(1.,limit/total)
	var p:Vector2=d.center+Vector2(-total*factor*.5,416.)
	for a in actions:
		var rect:=Rect2(p.x,p.y-30.,a[3]*factor-2.,60.)
		var enabled:bool=a[0]!="clear" or (not d.w.pilot.hotbar.is_empty() if mouse else filled)
		if enabled and a[0]:areas[a[0]]=rect
		var chosen:bool=mouse and _mode==a[0]
		var hover:bool=not _hover.is_empty() and _hover==a[0]
		d.draw_rect(rect,d.CERAMIC if chosen else D.STEEL if hover else d.GRAPHITE)
		if chosen:D.rule(d,rect.position,rect.size.x,d.ORANGE,5.)
		if a[1].is_empty():
			d.copy(rect.get_center(),a[2],21,d.GRAPHITE if chosen else d.CERAMIC if enabled else D.SILVER,d.strong,.5)
			p.x+=a[3]*factor
			continue
		var x:float=p.x+15.
		x+=D.key(d,Vector2(x,p.y),a[1],true)+10.
		D.fit(d,Vector2(x,p.y),a[2],21,rect.end.x-x-11.,d.CERAMIC if enabled else D.SILVER,d.strong)
		p.x+=a[3]*factor

func draw(d)->void:
	areas.clear()
	var width:=minf(d.span.x-52.,1198.)
	_tabs(d,Rect2(d.center-Vector2(width*.5,454.),Vector2(width,68.)))
	_buttons(d,width)
