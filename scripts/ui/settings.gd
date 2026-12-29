class_name FlightSettings
extends "res://scripts/ui/navigator.gd"
const Options := preload("res://scripts/core/options.gd")
const View:=preload("res://scripts/ui/settings_view.gd")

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
var _swap_receipt:=""
var _swap_at:=Vector2i(-1,-1)
var _places:={}


func open(options: Options, ctl: Inputs, mixer: Audio) -> void:
	attach(ctl,mixer)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	prefs = options
	# The driver can substitute a mode or change it outside this window.
	# Capture the real baseline for both the display readout and rollback.
	if DisplayServer.get_name()!="headless":prefs.actual_sync=DisplayServer.window_get_vsync_mode()
	interface_scale = prefs.data.ui_scale*.01
	visible = true
	rows=[]
	_places.clear()
	set_section(0)
	modal = ""
	_drag = ""
	prefs.mark()


func set_section(index: int) -> void:
	if not rows.is_empty():
		_places[section]={"id":rows[selected],"first":first,"pad":bind_pad}
	message = ""
	message_t = 0.
	section = wrapi(index,0,Options.SECTIONS.size())
	rows = [Options.DISPLAY_KEYS,Options.QUALITY_KEYS,Options.AUDIO_KEYS,Options.PLAY_KEYS,
		Options.ACCESS_KEYS,Inputs.ACTIONS.keys()][section]
	var place:Dictionary=_places.get(section,{})
	first = place.get("first",0)
	clear_page(maxi(0,rows.find(place.get("id",""))))
	if section==5:bind_pad=place.get("pad",inputs.pad)


func change_tab(direction: int) -> void:
	if not modal.is_empty(): return
	effect()
	set_section(section+direction)


func _process(dt: float) -> void:
	if not visible: return
	update_nav(dt)
	# A swap receipt belongs to the edited column and row. Keep unrelated
	# errors (for example a failed settings write) until their usual timeout.
	if _swap_receipt!="" and _swap_at!=Vector2i(selected,int(bind_pad)):
		if message==_swap_receipt:
			message=""
			message_t=0.
		_swap_receipt=""
	if modal=="video":
		prefs.trial_remaining = maxf(0.,(_trial_end-Time.get_ticks_msec())*.001)
		if prefs.trial_remaining<=0.: _rollback()


func move_focus(direction: Vector2i) -> void:
	_finish_drag()
	if modal=="picker":
		var n:=offered(rows[selected]).size()
		var cols:=picker_columns(n)
		var column:=choice%cols
		var index:=choice
		if direction.x:
			index=wrapi(choice+direction.x,0,n)
		elif direction.y:
			var count:=ceili((n-column)/float(cols))
			index=column+cols*wrapi(floori(choice/float(cols))+direction.y,0,count)
		if index!=choice:
			choice=index
			effect()
		return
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
	else:
		var key:String=rows[selected]
		# A held stick sets the rocker once. Enter / A still toggles it.
		if prefs.data[key] is bool and prefs.data[key]==(direction.x>0):return
		_shift(key,direction.x)


func scroll_list(step:int) -> void:
	if modal=="picker":
		choice=clampi(choice+step,0,offered(rows[selected]).size()-1)
		return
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


func _finish_drag() -> void:
	if _drag=="ui_scale": interface_scale=prefs.data.ui_scale*.01
	_drag=""


func reset_navigation() -> void:
	_finish_drag()
	super.reset_navigation()


func binding_fixed(k:String,pad:bool)->bool:
	return k=="pause" or (pad and inputs.buttons[Inputs.pad_owner(k)]<0)


func preview_on_hover(_id:String)->bool:
	# Passing over a column must never redirect a remap or a digital edit.
	return false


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
		_swap_receipt=""
		if bindings[bound_to]!=code:
			inputs.rebind(bound_to,code,bind_pad)
			prefs.remaps = inputs.keys.duplicate()
			prefs.pad = inputs.buttons.duplicate()
			if other!=null:
				var name_after:String=inputs.pad_name(other) if bind_pad else inputs.key_name(other)
				_swap_receipt="%s moved to %s." % [Inputs.ACTIONS[other][0],name_after]
				_swap_at=Vector2i(selected,int(bind_pad))
		_end_modal()
		if _swap_receipt!="":tip(_swap_receipt)
		effect("submit")
		return true
	if not _drag.is_empty():
		if event is InputEventMouseMotion:
			_slide(_drag,event.position/units)
			return true
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			_finish_drag()
			return true
		# A wheel, key or button can change the active row before LMB is up.
		if event.is_pressed() and (event is InputEventMouseButton or event is InputEventKey or event is InputEventJoypadButton):
			_finish_drag()
	if event.is_pressed() and not event.is_echo() and modal.is_empty():
		if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_Y:
			_confirm("defaults")
			return true
		if event is InputEventKey and event.keycode==KEY_F1:
			_confirm("defaults")
			return true
	return false


func picker_columns(n:int)->int:
	return 3 if n>14 else (2 if n>4 else 1)


func offered(k:String)->Array:
	# Keep the same order as Options.adjust so unsupported AA modes never
	# appear, and a direct choice applies exactly the same renderer rules.
	if k=="upscale" and prefs.data.scale==100:return ["Native","FSR 2"]
	if k=="frame_gen":return ["Off","DLSS 2×" if prefs.dlss_active() else "Motion 2×"]
	if k=="antialias" and not prefs.native:
		var modes:=[0,4,5,6] if prefs.renderer=="gl_compatibility" else [0,1,2,4,5,6]
		var all:=prefs.choices(k)
		return modes.map(func(i:int)->String:return all[i])
	return prefs.choices(k)


func accept(id := "", point := Vector2.ZERO) -> void:
	if modal=="picker":
		if id=="cancel":back();return
		var key:String=rows[selected]
		var opts:=offered(key)
		var i:=choice if id in ["","choose"] else int(id.get_slice(":",1))
		if i>=0 and i<opts.size() and (id in ["","choose"] or id.begins_with("pick:")):
			_shift(key,i-opts.find(prefs.formatted(key)))
			_end_modal()
		return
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
		# The current row explains its fixed input. A transient warning here
		# would cover the next action after the player moves on.
		if binding_fixed(k,bind_pad):
			effect("back")
			return
		bound_to=Inputs.pad_owner(k) if bind_pad else k
		_confirm("bind")
	elif id.begins_with("preset:") and k=="preset":
		prefs.set_preset(int(id.get_slice(":",1)))
		effect("submit")
	elif (id=="cycle" or id=="") and prefs.allows(k) and k!="preset" and offered(k).size()>2:
		_confirm("picker")
		choice=maxi(0,offered(k).find(prefs.formatted(k)))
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
	reset_navigation()
	choice=0
	modal=id
	areas.clear()
	if id=="video": choice=1
	effect("submit")


func _end_modal() -> void:
	if modal=="bind":
		message=""
		message_t=0.
	modal=""
	areas.clear()
	reset_navigation()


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
		# Input can arrive after the deadline but before the next _process.
		if Time.get_ticks_msec()>=_trial_end:
			_rollback()
			return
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
	if not prefs:return
	layout(Vector2(1320.,890.))
	areas.clear()
	_sizes.clear()
	View.settings(self)
	if not modal.is_empty():
		View.dialog(self)
		draw_note()
