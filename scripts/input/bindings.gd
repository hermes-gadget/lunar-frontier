class_name ExpeditionInput
extends RefCounted
## Actions are context dependent. A seated operator can still open any field
## instrument. UI navigation is independent so a bad rebind cannot trap a save.
const ACTIONS := {
	"north": ["Move forward", KEY_W, -1],
	"south": ["Move back", KEY_S, -1],
	"west": ["Strafe left", KEY_A, -1],
	"east": ["Strafe right", KEY_D, -1],
	"run": ["Sprint / low range", KEY_SHIFT, JOY_BUTTON_LEFT_STICK],
	"slow": ["Precision", KEY_CTRL, -1],
	"jump": ["Jump / brake", KEY_SPACE, JOY_BUTTON_A],
	"use": ["Interact", KEY_E, JOY_BUTTON_X],
	"light": ["Lamp", KEY_F, JOY_BUTTON_RIGHT_STICK],
	"survey": ["Survey / hold for materials", KEY_G, JOY_BUTTON_RIGHT_SHOULDER],
	"build": ["Construction", KEY_B, JOY_BUTTON_Y],
	"craft": ["Craft", KEY_C, -1],
	"wheel": ["Tool wheel", KEY_Q, JOY_BUTTON_LEFT_SHOULDER],
	"log": ["Orders", KEY_TAB, JOY_BUTTON_BACK],
	"inventory": ["Player inventory", KEY_I, -1],
	"map": ["Region map", KEY_M, JOY_BUTTON_DPAD_UP],
	"camera": ["Change view", KEY_V, JOY_BUTTON_DPAD_DOWN],
	"left": ["Rotate left", KEY_Z, JOY_BUTTON_DPAD_LEFT],
	"right": ["Rotate right", KEY_R, JOY_BUTTON_DPAD_RIGHT],
	"action": ["Use tool", -MOUSE_BUTTON_LEFT, -1],
	"back": ["Put away / rear view", -MOUSE_BUTTON_RIGHT, JOY_BUTTON_B],
	"pause": ["Pause", KEY_ESCAPE, JOY_BUTTON_START],
}
const PAD_LABELS := {
	JOY_BUTTON_A:"A",JOY_BUTTON_B:"B",JOY_BUTTON_X:"X",JOY_BUTTON_Y:"Y",
	JOY_BUTTON_LEFT_STICK:"LS click",JOY_BUTTON_RIGHT_STICK:"RS click",
	JOY_BUTTON_BACK:"View",JOY_BUTTON_START:"Menu",
	JOY_BUTTON_LEFT_SHOULDER:"LB",JOY_BUTTON_RIGHT_SHOULDER:"RB",
	JOY_BUTTON_DPAD_UP:"D-Up",JOY_BUTTON_DPAD_DOWN:"D-Down",
	JOY_BUTTON_DPAD_LEFT:"D-Left",JOY_BUTTON_DPAD_RIGHT:"D-Right"
}
const MOUSE_LABELS := {
	MOUSE_BUTTON_LEFT:"LMB",MOUSE_BUTTON_RIGHT:"RMB",MOUSE_BUTTON_MIDDLE:"MMB",
	MOUSE_BUTTON_XBUTTON1:"M4",MOUSE_BUTTON_XBUTTON2:"M5"
}
const DEFAULT_AXES := {
	"west":[JOY_AXIS_LEFT_X,-1.],"east":[JOY_AXIS_LEFT_X,1.],
	"north":[JOY_AXIS_LEFT_Y,-1.],"south":[JOY_AXIS_LEFT_Y,1.],
	"aim_l":[JOY_AXIS_RIGHT_X,-1.],"aim_r":[JOY_AXIS_RIGHT_X,1.],
	"aim_u":[JOY_AXIS_RIGHT_Y,-1.],"aim_d":[JOY_AXIS_RIGHT_Y,1.],
	"slow":[JOY_AXIS_TRIGGER_LEFT,1.],"action":[JOY_AXIS_TRIGGER_RIGHT,1.],
}
const KEYS := {"north":"LS up","south":"LS down","west":"LS left","east":"LS right","slow":"LT","action":"RT"}
const TRIGGER_ON := .72
const TRIGGER_OFF := .38

signal navigation_reset

var pad := false
var device := 0
var vibration := .6
var mouse_gain := .00235
var pad_gain := 2.6
var invert := false
var deadzone := .16
var keys: Dictionary = {}
var buttons: Dictionary = {}
var run_toggle := false
var _run_latched := false
var _building := false
var _trigger_latched: Dictionary[int, bool] = {}
var _trigger_pressed := false
var _mouse := Vector2.ZERO
# Dedicated drive demand survives a switch of prompt glyphs. The vertical
# stick belongs to walking, never to the Kestrel throttle.
var _keys_drive:=Vector2.ZERO
var _triggers:Dictionary[int,Vector2]={}


func configure(remaps: Dictionary = {}, gamepad: Dictionary = {}) -> void:
	for op: String in ACTIONS:
		keys[op] = remaps.get(op,ACTIONS[op][1])
		buttons[op] = gamepad.get(op,ACTIONS[op][2])
	for op: String in ["aim_l","aim_r","aim_u","aim_d"] + ACTIONS.keys():
		var a := id(op)
		if InputMap.has_action(a):
			InputMap.action_erase_events(a)
		else:
			InputMap.add_action(a,deadzone)
		InputMap.action_set_deadzone(a,deadzone)
		var k: int = keys.get(op,0)
		if k>0:
			var key := InputEventKey.new()
			key.physical_keycode = k as Key
			InputMap.action_add_event(a,key)
		elif k<0:
			var mb := InputEventMouseButton.new()
			mb.button_index = -k as MouseButton
			InputMap.action_add_event(a,mb)
		var b: int = buttons.get(op,-1)
		if b>=0:
			var button := InputEventJoypadButton.new()
			button.button_index = b as JoyButton
			InputMap.action_add_event(a,button)
		if DEFAULT_AXES.has(op):
			var stick := InputEventJoypadMotion.new()
			stick.axis = DEFAULT_AXES[op][0]
			stick.axis_value = DEFAULT_AXES[op][1]
			InputMap.action_add_event(a,stick)


static func id(op: String) -> StringName:
	return StringName("lf_"+op)


static func assignable(op:String,code:int,controller:bool) -> bool:
	if not ACTIONS.has(op) or op=="pause":return false
	if controller:
		return ACTIONS[op][2]>=0 and code>=0 and code<JOY_BUTTON_MAX and code not in [JOY_BUTTON_START,JOY_BUTTON_GUIDE]
	if code<0:return MOUSE_LABELS.has(-code)
	if code in [KEY_ESCAPE,KEY_F5,KEY_F9,KEY_F12]:return false
	# The saved value is a physical key, never a modifier mask or a
	# typed Unicode character. Reject unknown codes before creating events.
	if code>=KEY_ESCAPE and code<=KEY_JIS_KANA:return true
	if code>=KEY_KP_MULTIPLY and code<=KEY_KP_9:return true
	if code<KEY_SPACE or code>0xff:return false
	return OS.find_keycode_from_string(OS.get_keycode_string(code as Key))==code


static func swap_binding(group:Dictionary,op:String,code:int) -> void:
	var previous: int = group[op]
	for other: String in group:
		if group[other] == code:
			group[other] = previous
			break
	group[op] = code


func rebind(op: String, code: int, controller: bool) -> void:
	if not assignable(op,code,controller):return
	swap_binding(buttons if controller else keys,op,code)
	configure(keys,buttons)
	clear()


func reset() -> void:
	configure()
	clear()


func observe(event: InputEvent, capture_look: bool) -> void:
	# Follow the trigger across page changes. A release can arrive after a
	# build has closed, or while a dialog is covering the projection.
	_trigger_pressed = false
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_TRIGGER_RIGHT:
		if event.axis_value < TRIGGER_OFF:
			_trigger_latched.erase(event.device)
		elif event.axis_value > TRIGGER_ON and not _trigger_latched.has(event.device):
			_trigger_latched[event.device] = true
			_trigger_pressed = true
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value)>.38):
		pad = true
		device = event.device
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false
	elif event is InputEventMouseMotion and event.screen_relative.length_squared()>0.:
		pad = false
		if capture_look:
			_mouse += event.screen_relative
	if capture_look:_drive_event(event)
	if capture_look and not _building and pressed(event,"run") and (pad or run_toggle):
		_run_latched = not _run_latched


func tool_pressed(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_TRIGGER_RIGHT:
		return _trigger_pressed
	return pressed(event,"action")


func tool_held() -> bool:
	return held("use") or Input.get_action_raw_strength(id("action"))>=TRIGGER_OFF


func build_context(active: bool) -> void:
	_building = active
	if active:
		_run_latched = false


func _drive_event(event:InputEvent) -> void:
	if event is InputEventJoypadMotion:
		if event.axis not in [JOY_AXIS_TRIGGER_RIGHT,JOY_AXIS_TRIGGER_LEFT]:return
		var demand:Vector2=_triggers.get(event.device,Vector2.ZERO)
		var channel:=0 if event.axis==JOY_AXIS_TRIGGER_RIGHT else 1
		demand[channel]=clampf((event.axis_value-deadzone)/maxf(.01,1.-deadzone),0.,1.)
		_triggers[event.device]=demand
	elif event is InputEventKey or event is InputEventMouseButton:
		if event.is_echo():return
		if event.is_action(id("north")):_keys_drive.x=float(event.is_pressed())
		elif event.is_action(id("south")):_keys_drive.y=float(event.is_pressed())


func pad_connection(id_num:int,connected:bool) -> void:
	_triggers.erase(id_num)
	_trigger_latched.erase(id_num)
	if not connected:
		navigation_reset.emit()
	if not connected and id_num==device:
		pad=false
		_run_latched=false


func drive_demand() -> float:
	var pressure:=_keys_drive
	for analog:Vector2 in _triggers.values():pressure=pressure.max(analog)
	return pressure.x-pressure.y


func clear() -> void:
	navigation_reset.emit()
	_keys_drive=Vector2.ZERO
	_triggers.clear()
	_mouse = Vector2.ZERO
	_run_latched = false


func rumble(soft: float, hard: float, seconds: float) -> void:
	if not pad or vibration<=0. or device not in Input.get_connected_joypads(): return
	Input.start_joy_vibration(device,clampf(soft*vibration,0.,1.),clampf(hard*vibration,0.,1.),seconds)


func walk() -> Vector2:
	return Input.get_vector(&"lf_west",&"lf_east",&"lf_north",&"lf_south",deadzone)


func aim() -> Vector2:
	return Input.get_vector(&"lf_aim_l",&"lf_aim_r",&"lf_aim_u",&"lf_aim_d",deadzone)


func look(dt: float, zoom := 1.) -> Vector2:
	var stick := aim()
	var change := (_mouse*mouse_gain+stick*(.25+.75*stick.length())*dt*pad_gain)*zoom
	_mouse = Vector2.ZERO
	if invert:
		change.y = -change.y
	return change


func sprint() -> bool:
	if _building:
		return false
	if pad or run_toggle:
		return _run_latched
	return held("run")


## Optional field shortcuts must yield even to actions polled while held,
## such as walking and Precision. Menus handle their own navigation keys.
func shortcut_key(event: InputEvent) -> Key:
	if not event is InputEventKey or not event.pressed:return KEY_NONE
	var key:Key=event.physical_keycode if event.physical_keycode else event.keycode
	return key if keys.find_key(key)==null else KEY_NONE


static func held(op: String) -> bool:
	return Input.is_action_pressed(id(op))


static func pressed(event: InputEvent, op: String, echo := false) -> bool:
	return event.is_action_pressed(id(op),echo)


static func released(event: InputEvent, op: String) -> bool:
	return event.is_action_released(id(op))


func key_name(op: String) -> String:
	return _key_label(keys[op])


static func _key_label(code:int)->String:
	if code<0:
		return MOUSE_LABELS.get(-code,"M%d" % -code)
	if DisplayServer.get_name()=="headless": return OS.get_keycode_string(code as Key)
	var local := DisplayServer.keyboard_get_keycode_from_physical(code as Key)
	return OS.get_keycode_string(local if local != KEY_NONE else (code as Key))


## Survey stays held until release. Back must still cancel the wheel.
## Each has its own spare in case both scanner shortcuts are occupied.
func _scan_code(op:String,controller:bool)->int:
	var profile:=buttons if controller else keys
	var code:int
	if op=="next" and controller:
		for candidate in [JOY_BUTTON_RIGHT_STICK,JOY_BUTTON_LEFT_STICK,JOY_BUTTON_BACK,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_A]:
			if candidate not in [profile.survey,profile.back,_scan_code("stock",true),_scan_code("seams",true)]:
				return candidate
	if op=="seams":code=JOY_BUTTON_X if controller else KEY_TAB
	else:code=JOY_BUTTON_Y if controller else KEY_F
	var first:int=JOY_BUTTON_RIGHT_SHOULDER if controller else KEY_G
	var second:int=JOY_BUTTON_LEFT_SHOULDER if controller else KEY_R
	if code==profile.survey:return second if first==profile.back else first
	if code==profile.back:return first if second==profile.survey else second
	return code


func scan_action(event:InputEvent)->String:
	var code:int
	if event is InputEventJoypadButton and event.pressed:code=event.button_index
	elif event is InputEventKey and event.pressed and not event.echo:
		code=event.physical_keycode if event.physical_keycode else event.keycode
	else:return ""
	var controller:=event is InputEventJoypadButton
	if code==_scan_code("seams",controller):return "seams"
	if code==_scan_code("stock",controller):return "stock"
	if controller and code==_scan_code("next",true):return "next"
	return ""


func scan_hint(op:String)->String:
	var code:=_scan_code(op,pad)
	return PAD_LABELS[code] if pad else _key_label(code)


## The same physical control has different jobs in the field and with a
## build ghost. Keep just one owner in the saved map and when swapping.
static func pad_owner(op:String)->String:
	return "right" if op=="inventory" else op


func pad_name(op: String) -> String:
	var code: int = buttons[pad_owner(op)]
	if code<0: return KEYS.get(op,"—")
	return PAD_LABELS.get(code,"J%d" % code)


func hint(op: String) -> String:
	return pad_name(op) if pad else key_name(op)
