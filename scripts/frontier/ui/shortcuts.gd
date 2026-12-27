extends RefCounted
## The catalogue, Tool options and the dial all point at the same active
## row of the pilot's shortcuts. Equipping only starts a projection.
const Bars:=preload("res://scripts/frontier/sim/hotbars.gd")

static func unbound(inputs,code:int)->bool:
	# Optional field accelerators yield to the pilot's custom bindings.
	return inputs.keys.find_key(code)==null

static func dial_key(inputs)->String:
	if inputs.pad:return inputs.hint("left")
	if unbound(inputs,-MOUSE_BUTTON_MIDDLE):return "MMB"
	return inputs.hint("wheel")+" + F"

static func turn_key(inputs)->String:
	if inputs.pad:return "LT RT"
	if unbound(inputs,KEY_BRACKETLEFT) and unbound(inputs,KEY_BRACKETRIGHT):return "[  ]"
	return "PgUp Dn"

static func editor(b)->bool:
	return b.page=="hotbar" or (b.page=="tools" and b.tab==1)

static func usable(w,kind:String)->bool:
	return kind in w.works.cards and w.works.cards[kind].era<=w.era()

static func save(b,slot:int,kind:String)->bool:
	if kind not in b.w.works.cards or slot<0 or slot>=Bars.SIZE:return false
	if not usable(b.w,kind):
		b.tip("That design is locked")
		return false
	b.w.pilot.hotbar[slot]=kind
	return true

static func _receipt(b,slot:int)->void:
	var bars=b.w.pilot.bars
	b.tip("%s    /    Slot %d    ·    %s"%[bars.names[bars.active],slot,b.w.works.cards[b.w.pilot.hotbar[slot]].name])

static func catalogue(b,slot:int)->void:
	var key:String=b.current().get("id","")
	if save(b,slot,key):_receipt(b,slot)

static func _active(b)->String:
	if b.page=="hotbar" and b.context.has("kind"):return b.context.kind
	var kit=b.w.work
	if kit.tool=="place" and usable(b.w,kit.kind):return kit.kind
	return ""

static func rows(b)->void:
	if b.page=="hotbar":
		b.heading("Assign shortcut" if b.context.has("kind") else "Hotbars","Numbered slots",[],false)
	var assigning:bool=b.page=="hotbar" and b.context.has("kind")
	var active:=_active(b)
	for i in Bars.SIZE:
		var slot:=(i+1)%Bars.SIZE
		var prior:String=b.w.pilot.hotbar.get(slot,"")
		var available:=usable(b.w,prior)
		var candidate:=not active.is_empty() and active!=prior
		var title:String=b.w.works.cards.get(prior,{}).get("name","Empty" if not prior else "Missing design")
		var verb:="Equip" if available else "Choose design"
		var aux:="Replace" if available else ""
		var primary:="equip" if available else "pick"
		var secondary:="pick" if available else ""
		if assigning:
			verb="Assign slot %d"%slot if candidate else "Keep assignment"
			aux=""
			primary="save"
			secondary=""
		elif candidate:
			if available:
				aux="Save in hand"
				secondary="save"
			else:
				verb="Save in hand"
				aux="Choose design"
				primary="save"
				secondary="pick"
		var detail:={"slot":slot,"prior":prior,"candidate":active,"available":available,"primary":primary,"secondary":secondary}
		b.row("quick/"+str(slot),title,"Slot %d"%slot,"",verb,aux,"",b.TEXT,detail)

static func invoke(b,aux:bool)->void:
	var e:Dictionary=b.current()
	var slot:int=e.details.slot
	match e.details.secondary if aux else e.details.primary:
		"save":
			if not save(b,slot,e.details.candidate):return
			if b.page=="hotbar" and b.context.has("kind"):b.back()
			_receipt(b,slot)
		"equip":
			if not usable(b.w,e.details.prior):return
			b.close()
			b.w.work.select("place",e.details.prior)
		"pick":b.child("build",{"assign_slot":slot,"return_to_bar":true})

static func pick(b,kind:String)->void:
	var slot:int=b.context.assign_slot
	if not save(b,slot,kind):return
	if b.context.get("return_to_bar",false):
		# Commit exactly one chosen entry and return to the same numbered
		# slot even if the pilot used a text search to narrow the picker.
		b.query=""
		b.back()
		_receipt(b,slot)
	else:
		b.close()
		b.w.work.select("place",kind)

static func turn(b,by:int)->void:
	var bars=b.w.pilot.bars
	bars.select(bars.active+by)
	b.message=""
	# Never let a second click hit a slot printed for the preceding bar.
	b.areas.clear()
	b.effect()
	b.rebuild()

static func act(b,id:String)->void:
	var bars=b.w.pilot.bars
	var edit:=editor(b)
	if not edit and (b.page!="build" or b.context.has("assign_slot")):return
	match id.get_slice("/",1):
		"edit":
			if b.page!="build":return
			var kind:String=b.current().get("id","")
			if kind in b.w.works.cards:
				if not usable(b.w,kind):
					b.tip("That design is locked")
					return
				b.child("hotbar",{"kind":kind})
			else:b.child("hotbar")
		"turn":turn(b,int(id.get_slice("/",2)))
		"select":turn(b,int(id.get_slice("/",2))-bars.active)
		"focus":
			if edit:b.choose(int(id.get_slice("/",2)))
		"rename":
			if edit:b.lettering.begin(b,"Name hotbar %d"%(bars.active+1),bars.names[bars.active],Bars.NAME_LIMIT,bars.rename.bind(bars.active))
		"clear":
			if not edit or b.current().is_empty():return
			var slot:int=b.current().details.slot
			if b.w.pilot.hotbar.erase(slot):
				b.tip("Cleared slot %d    /    %s"%[slot,bars.names[bars.active]])
				b.areas.clear()
				b.effect()
				b.rebuild()

static func input(b,event:InputEvent)->bool:
	var edit:=editor(b)
	var build:bool=b.page=="build" and not b.context.has("assign_slot")
	if not (edit or build):return false
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if not b.bar_area.has_point(event.position/b.units):return false
		turn(b,-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		return true
	if not event.is_pressed() or event.is_echo():return false
	var key:int=event.keycode if event is InputEventKey else -1
	var button:int=event.button_index if event is InputEventJoypadButton else -1
	if key in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT]:turn(b,1 if key==KEY_BRACKETRIGHT else -1)
	elif build and (key==KEY_H or button==JOY_BUTTON_LEFT_STICK):act(b,"bar/edit")
	elif edit and (key==KEY_R or button==JOY_BUTTON_Y):act(b,"bar/rename")
	elif edit and (key==KEY_DELETE or button==JOY_BUTTON_RIGHT_STICK):act(b,"bar/clear")
	elif edit and key>=KEY_0 and key<=KEY_9:
		b.choose(posmod(key-KEY_1,Bars.SIZE))
		if b.page=="hotbar" and b.context.has("kind"):b.accept()
	else:return false
	return true
