class_name FlightSettings
extends "res://scripts/ui/navigator.gd"
const Options := preload("res://scripts/core/options.gd")

signal applied
signal closed

var prefs: Options
var section := 0
var first := 0
var capacity := 10
var rows: Array = []
var modal := ""
var choice := 0
var bound_to := ""
var bind_pad := false
var _trial_end := 0
var _drag := ""
var _range_box := Rect2()
var _sizes := {}
var _saving := false
var _resolve_device := false


func open(options: Options, ctl: Inputs, mixer: Audio) -> void:
	attach(ctl,mixer)
	prefs = options
	interface_scale = prefs.data.ui_scale*.01
	visible = true
	set_section(0)
	modal = ""
	_drag = ""
	prefs.mark()


func set_section(index: int) -> void:
	message = ""
	message_t = 0.
	section = wrapi(index,0,Options.SECTIONS.size())
	rows = [Options.DISPLAY_KEYS,Options.QUALITY_KEYS,Options.AUDIO_KEYS,Options.PLAY_KEYS,
		Options.ACCESS_KEYS,Inputs.ACTIONS.keys()][section]
	first = 0
	_drag = ""
	clear_page()
	if section==5: bind_pad = inputs.pad


func change_tab(direction: int) -> void:
	if not modal.is_empty(): return
	effect()
	set_section(section+direction)


func _process(dt: float) -> void:
	if not visible: return
	update_nav(dt)
	if modal=="video":
		prefs.trial_remaining = maxf(0.,(_trial_end-Time.get_ticks_msec())*.001)
		if prefs.trial_remaining<=0.: _rollback()


func move_focus(direction: Vector2i) -> void:
	if not modal.is_empty():
		if modal!="bind":
			var target:=int(direction.x>0 or direction.y>0)
			if choice!=target:
				choice=target
				effect()
		return
	if direction.y!=0:
		choose(wrapi(selected+direction.y,0,rows.size()))
		_scroll()
	elif section==5:
		if bind_pad!=(direction.x>0):
			bind_pad=direction.x>0
			effect()
	else: _shift(rows[selected],direction.x)


func scroll_list(step:int) -> void:
	if not modal.is_empty() or rows.is_empty():return
	if rows.size()<=capacity:choose(clampi(selected+step,0,rows.size()-1))
	else:pan_to(first+step,selected-first)


func pan_to(start:int,anchor:int) -> void:
	if not modal.is_empty():return
	first=clampi(start,0,maxi(0,rows.size()-capacity))
	choose(clampi(first+anchor,0,rows.size()-1))


func page_button(direction:int) -> void:
	pan_to(first+direction*capacity,selected-first)


func _scroll() -> void:
	first = clampi(first,maxi(0,selected-capacity+1),mini(selected,maxi(0,rows.size()-capacity)))


func _shift(k: String, direction: int) -> void:
	if not prefs.allows(k) or direction==0: return
	prefs.adjust(k,direction)
	if k in Options.AUDIO_KEYS: prefs.apply_mix(audio)
	effect()
	if k=="ui_scale": interface_scale=prefs.data.ui_scale*.01


func _slide(k: String, point: Vector2) -> void:
	if not prefs.allows(k): return
	var r := prefs.limits(k)
	var fraction := clampf((point.x-_range_box.position.x)/maxf(1.,_range_box.size.x),0.,1.)
	var n := roundi(lerpf(r[0],r[1],fraction)/float(r[2]))*int(r[2])
	prefs.data[k]=clampi(n,r[0],r[1])
	if k in Options.PROFILE: prefs.data.preset=4
	if k in Options.AUDIO_KEYS: prefs.apply_mix(audio)


func intercept(event: InputEvent) -> bool:
	if modal=="bind":
		if not event.is_pressed() or event.is_echo(): return true
		if event is InputEventKey and (event.keycode==KEY_ESCAPE or event.physical_keycode==KEY_ESCAPE):
			_end_modal()
			return true
		if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_START:
			_end_modal()
			return true
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if hit(event.position/units).get("id","")=="cancel":
				_end_modal()
				return true
		var code := 0
		if bind_pad:
			if not event is InputEventJoypadButton: return true
			code = event.button_index
			if code in [JOY_BUTTON_GUIDE,JOY_BUTTON_START]:
				tip("That button is reserved for system controls.")
				return true
		else:
			if event is InputEventKey:
				code = event.physical_keycode
				if code==0: code=event.keycode
				if code in [KEY_F5,KEY_F9,KEY_ESCAPE,KEY_F12]:
					tip("Choose another key. This one controls the game window or saving.")
					return true
			elif event is InputEventMouseButton and event.button_index in Inputs.MOUSE_LABELS:
				code = -event.button_index
			else: return true
		if not Inputs.assignable(bound_to,code,bind_pad):
			tip("Choose another control.")
			return true
		var bindings:Dictionary=inputs.buttons if bind_pad else inputs.keys
		var other=bindings.find_key(code)
		message=""
		if bindings[bound_to]!=code:
			inputs.rebind(bound_to,code,bind_pad)
			prefs.remaps = inputs.keys.duplicate()
			prefs.pad = inputs.buttons.duplicate()
			if other!=null:
				var name_after:String=inputs.pad_name(other) if bind_pad else inputs.key_name(other)
				tip("%s moved to %s." % [Inputs.ACTIONS[other][0],name_after])
		_end_modal()
		effect("submit")
		return true
	if not _drag.is_empty():
		if event is InputEventMouseMotion:
			_slide(_drag,event.position/units)
			return true
		if event is InputEventMouseButton and not event.pressed:
			if _drag=="ui_scale": interface_scale=prefs.data.ui_scale*.01
			_drag=""
			return true
	if event.is_pressed() and not event.is_echo() and modal.is_empty():
		if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_Y:
			_confirm("defaults")
			return true
		if event is InputEventKey and event.keycode==KEY_F1:
			_confirm("defaults")
			return true
	return false


func accept(id := "", point := Vector2.ZERO) -> void:
	if not modal.is_empty():
		if id=="cancel" or (id.is_empty() and choice==0):
			back()
			return
		if id in ["ok",""]:
			match modal:
				"discard": _cancel()
				"defaults":
					prefs.defaults()
					prefs.apply_input(inputs)
					prefs.apply_mix(audio)
					interface_scale = 1.
					_end_modal()
					tip("Defaults restored. Apply to keep them.")
				"video": _commit()
			effect("submit")
		return
	if id=="back": back(); return
	if id=="apply": secondary(); return
	if id=="defaults": _confirm("defaults"); return
	if id.begins_with("tab:"):
		set_section(int(id.get_slice(":",1)))
		effect()
		return
	# The label inspects a setting. Only the value, arrows, slider and
	# individual binding buttons can edit it.
	if id=="row":return
	var k: String = rows[selected]
	if section==5:
		if id=="pad": bind_pad=true
		if id=="key": bind_pad=false
		if k=="pause":
			tip("Pause stays on Esc and Menu so you can always return.")
			return
		if bind_pad and inputs.buttons[k]<0:
			tip("Stick directions and triggers have fixed analogue functions.")
			return
		bound_to=k
		_confirm("bind")
	elif id=="range":
		_range_box=_sizes[k]
		_drag=k
		_slide(k,point)
		effect()
	elif prefs.allows(k): _shift(k,-1 if id=="less" else 1)


func back() -> void:
	effect("back")
	if modal=="video": _rollback()
	elif not modal.is_empty(): _end_modal()
	elif prefs.changed(): _confirm("discard")
	else: _cancel()


func _confirm(id: String) -> void:
	message = ""
	_drag=""
	_held=Vector2i.ZERO
	choice=0
	modal=id
	areas.clear()
	hovered=""
	if id=="video": choice=1
	effect("submit")


func _end_modal() -> void:
	modal=""
	areas.clear()
	_held=Vector2i.ZERO
	hovered=""


func _rollback() -> void:
	prefs.revert_display(get_window())
	_end_modal()
	tip("Previous display mode restored.")


func secondary() -> void:
	if not modal.is_empty() or _saving: return
	if prefs.video_dirty():
		var issue:=prefs.test_display(get_window())
		if not issue.is_empty():
			tip(issue)
			return
		_trial_end = Time.get_ticks_msec()+15000
		_confirm("video")
	else: _commit()


func _commit() -> void:
	if modal=="video":
		var issue:=prefs.display_issue(get_window())
		if issue!="":
			_rollback()
			tip(issue)
			return
	_saving = true
	if not prefs.write():
		prefs.revert_display(get_window())
		tip("Unable to write your settings. Check free disk space.")
		_saving=false
		_end_modal()
		return
	prefs.confirm_display()
	prefs.refresh_sync()
	prefs.apply_mix(audio)
	prefs.apply_input(inputs)
	prefs.render(get_viewport())
	_end_modal()
	effect("submit")
	applied.emit()
	_saving=false
	visible=false
	closed.emit()


func _cancel() -> void:
	prefs.cancel()
	prefs.apply_input(inputs)
	prefs.apply_mix(audio)
	_end_modal()
	visible=false
	closed.emit()


func _draw() -> void:
	if not prefs: return
	layout(Vector2(1310,858))
	areas.clear()
	_sizes.clear()
	draw_rect(Rect2(Vector2.ZERO,span),Color(.018,.034,.052,.93))
	var width := minf(span.x-margin*3.,1610.)
	var h := minf(span.y-margin*1.74,1048.)
	var box := Rect2(center-Vector2(width,h)*.5,Vector2(width,h))
	var origin := box.position
	var foot := box.end.y-62
	var device := prefs.renderer.replace("_"," ").to_upper().replace("PLUS","+")
	title_bar("Settings",device+"     /     "+Options.NAMES[prefs.data.preset].to_upper(),origin,width)
	tab_bar(Rect2(origin+Vector2(0,86),Vector2(width,60)),Options.SECTIONS,section)
	var row_width := width*.681
	var open_area := foot-origin.y-212.
	capacity = maxi(5,floori(open_area/58.))
	var height := open_area/capacity
	_scroll()
	var start := origin+Vector2(0,175)
	for i in range(first,mini(rows.size(),first+capacity)):
		var rect := Rect2(start+Vector2(0,height*(i-first)),Vector2(row_width,height-2.))
		_row(rect,rows[i],i)
	if rows.size()>capacity:
		scrollbar(Rect2(start.x+row_width+4.,start.y,44.,open_area-2.),first,capacity,rows.size())
	_detail(Rect2(start+Vector2(row_width+54,0),Vector2(width-row_width-54,open_area)))
	line(Vector2(origin.x,foot-18),Vector2(box.end.x,foot-18),BORDER)
	var down := Vector2(origin.x,foot+26)
	var back_label := "Back"
	down.x += hint_key(down,"LB / RB","Q / E","Category")
	if width>1310.: down.x += hint_key(down,"D-pad","Arrows","Change")
	down.x += hint_key(down,"X","X","Apply")
	action_button(Rect2(box.end.x-657,foot,205,57),"Y   Reset all" if inputs.pad else "F1   Reset all","defaults")
	action_button(Rect2(box.end.x-431,foot,176,57),back_label,"back")
	var apply_label := "Use for session" if prefs.preview or prefs.safe else "Apply settings"
	action_button(Rect2(box.end.x-234,foot,234,57),apply_label,"apply",true)
	if not modal.is_empty():
		_dialog()
		draw_note()


func _row(r: Rect2, k: String, index: int) -> void:
	var active := index==selected
	var enabled := section==5 or prefs.allows(k)
	var tint := PAPER if enabled else FAINT
	if active:
		draw_rect(r,Color("243b4a"))
		line(r.position,r.position+Vector2(0,r.size.y),COPPER,4.)
	elif index%2==0: draw_rect(r,Color(.16,.27,.36,.15))
	var caption: String = Inputs.ACTIONS[k][0] if section==5 else Options.LABELS.get(k,k)
	var base := Vector2(r.position.x+22,r.get_center().y)
	copy(base,caption,23,tint,strong if active else typeface)
	area(r.grow_individual(0.,1.,0.,1.),"row",index)
	if section==5:
		for col in 2:
			var button := Rect2(r.end.x-448.+col*219.,r.position.y+7.,207.,r.size.y-14.)
			if active and bind_pad==bool(col): draw_rect(button,COPPER,false,1.65)
			var text := inputs.pad_name(k) if col==1 else inputs.key_name(k)
			if col==1: text="Pad   "+text
			area(button.grow_individual(3.,7.,3.,7.),"pad" if col==1 else "key",index)
			copy(button.get_center(),text,21,PAPER if active else SUB,strong,.5)
		return
	var is_slider := k in Options.RANGES or k in Options.AUDIO_KEYS
	if is_slider:
		var width := minf(276.,r.size.x*.30)
		var slider := Rect2(r.end.x-width-166,base.y-14,width,28)
		var limits := prefs.limits(k)
		var t := inverse_lerp(float(limits[0]),float(limits[1]),float(prefs.data[k]))
		var a := slider.position+Vector2(0,14)
		var b := a+Vector2(width,0)
		var cap := a.lerp(b,t)
		line(a,b,Color(BORDER,.65),4.)
		if t>0: line(a,cap,COPPER if active else SUB,4.)
		draw_circle(cap,6.,tint,true,-1.,true)
		if enabled:
			area(Rect2(slider.position.x,r.position.y,width,r.size.y),"range",index)
			_sizes[k]=slider
		copy(Vector2(r.end.x-43,base.y),prefs.formatted(k),21,tint,strong,1.)
	else:
		var mid := Vector2(r.end.x-204,base.y)
		copy(mid,prefs.formatted(k),22,COPPER if active and enabled else tint,strong,.5)
		if enabled:
			area(Rect2(mid-Vector2(130.,r.size.y*.5),Vector2(260.,r.size.y)),"cycle",index)
			for side: float in [-1.,1.]:
				var pos := mid+Vector2(side*167.,0)
				var id:="less" if side<0 else "more"
				var click:=Rect2(Vector2(pos.x-37.,r.position.y),Vector2(74.,r.size.y))
				var hot:=hovered==id and _pointed==index
				if hot or active:draw_rect(click.grow(-5.),Color("305264") if hot else NAVY)
				chevron(pos,Vector2.RIGHT*side,8.,COPPER if hot else (tint if active else SUB),2.4)
				area(click,id,index)


func _detail(r: Rect2) -> void:
	var k: String = rows[selected]
	var p := r.position+Vector2(0,23.)
	var label: String = Inputs.ACTIONS[k][0] if section==5 else Options.LABELS.get(k,k)
	copy(p,"%02d / %02d" % [selected+1,rows.size()],20,COPPER,SMALL)
	p.y=paragraph(p+Vector2(0,55.),label,31,r.size.x,PAPER,strong)+11.
	var body: String = Options.DESCRIPTIONS.get(k,"")
	if section==5:
		body="Choose a key or controller button. Select it to reassign. Conflicting actions swap places automatically."
		if k=="pause": body="Pause is always available on Esc or the controller Menu button."
	elif section==2: body="Changes are audible immediately. Set to zero to mute this channel."
	elif k=="antialias" and prefs.renderer=="gl_compatibility":
		body="OpenGL supports MSAA here. The setting shown is the mode in use. Choose Off to reduce video memory use."
	elif not prefs.allows(k):
		if k=="screen": body="One monitor detected. Additional displays appear here when connected at startup."
		if k in ["contact","reflection","indirect","upscale","ao","deband"] and not prefs.native:
			body="This feature needs the Forward+ renderer."
		if k=="antialias": body="FSR 2 already handles temporal antialiasing."
		if k=="sharpen": body="Choose FSR with 3D resolution below 100% to adjust sharpening."
	# Never hide a rejected change behind a long help paragraph.
	if modal.is_empty() and not message.is_empty():
		paragraph(p,message,22,r.size.x,WARN,strong)
		return
	p.y=paragraph(p,body,22,r.size.x,SUB)+30.
	var data_point := Vector2(p.x,r.end.y-144.)
	if data_point.y<p.y: return
	line(data_point,data_point+Vector2(r.size.x,0.),BORDER)
	copy(data_point+Vector2(0,33.),"CURRENT DISPLAY",18,SUB,SMALL)
	copy(data_point+Vector2(0,68.),"%d × %d    /    VSync %s" % [get_window().size.x,
		get_window().size.y,Options.CHOICES.v_sync[prefs.actual_sync]],20,PAPER,strong)
	if prefs.preview or prefs.safe:
		copy(data_point+Vector2(0,112.),"Temporary session",20,WARN,strong)
	elif prefs.changed(): copy(data_point+Vector2(0,112.),"Changes pending",20,WARN,strong)


func _dialog() -> void:
	areas.clear()
	draw_rect(Rect2(Vector2.ZERO,span),Color(.006,.013,.024,.80))
	var rect := Rect2(center-Vector2(388,162),Vector2(776,324))
	draw_rect(rect,INK)
	draw_rect(rect,BORDER,false,1.4)
	line(rect.position,rect.position+Vector2(106.,0),COPPER,4.)
	var title := ""
	var body := ""
	var ok := ""
	var cancel := "Cancel"
	match modal:
		"discard":
			title="Discard changes?"
			body="Your previous settings and control assignments will be restored."
			ok="Discard"
		"defaults":
			title="Restore all defaults?"
			body="Resets display, graphics, audio and input assignments. Apply to keep the defaults."
			ok="Reset all"
		"video":
			title="Keep this display mode?"
			body="The previous mode will return in %d s." % ceili(prefs.trial_remaining)
			ok="Keep display"
			cancel="Revert"
		"bind":
			title=Inputs.ACTIONS[bound_to][0]
			body="Press a controller button. Menu cancels." if bind_pad else "Press a key or mouse button. Esc cancels."
	copy(rect.position+Vector2(39,57.),title,33,PAPER,strong)
	paragraph(rect.position+Vector2(39,122.),body,24,682.,SUB)
	var p := rect.end-Vector2(475,93)
	if not ok.is_empty():
		action_button(Rect2(p+Vector2(230,0),Vector2(209,57)),ok,"ok",choice==1)
	else: p.x+=230
	action_button(Rect2(p,Vector2(209,57)),cancel,"cancel",choice==0)
