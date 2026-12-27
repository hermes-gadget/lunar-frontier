extends "res://scripts/ui/drawing.gd"
const Locator:=preload("res://scripts/frontier/ui/locator.gd")
const TOOLS:={"craft":"Craft","earth":"Excavate","links":"Connect","dismantle":"Salvage",
	"blueprints":"Designs","mast":"Survey","jet":"Flight","settings":"Kit options"}
const ORES:=["ore","basalt","silica","ice","ilmenite","sulphur","nickel","zircon"]
var w:Node
var options:=[]
var labels:=[]
var index:=0
var materials:=false
var offset:=Vector2.ZERO
var pressed_at:=-1.
var seam:=false
var _stock:={}

func begin(scan:bool)->void:
	materials=scan
	offset=Vector2.ZERO
	pressed_at=w.elapsed
	options=[]
	labels=[]
	if scan:
		_stock={}
		for k in ORES:
			if not w.sandbox and ((k=="ice" and w.era()<2) or (k in ["sulphur","ilmenite"] and w.era()<3) or (k in ["nickel","zircon"] and w.era()<4)):continue
			options.append(k)
			labels.append(w.item(k))
		index=maxi(0,options.find(w.pilot.preferred))
	else:
		for k in TOOLS:
			if k=="jet" and w.era()<6:continue
			options.append(k)
			labels.append(TOOLS[k])
		index=0
		show()
	w.controls.clear()
	queue_redraw()

func dismiss()->void:
	hide()
	w.controls.clear()
	pressed_at=-1.

func _aim(delta:Vector2)->void:
	if delta.length()<.23:return
	index=posmod(roundi(Vector2.UP.angle_to(delta)*options.size()/TAU),options.size())
	queue_redraw()

func _process(_dt:float)->void:
	if pressed_at<0:return
	if materials and not visible and w.elapsed-pressed_at>.22:
		_stock=Locator.summary(w)
		show()
	if not visible:return
	if w.controls.pad:_aim(w.controls.aim())
	queue_redraw()

func accept()->void:
	var key:String=options[index]
	dismiss()
	if materials:
		w.pilot.preferred=key
		w.scan()
	else:w.tool_command(key)

func feed(event:InputEvent)->void:
	if w.controls.released(event,"survey" if materials else "wheel"):
		accept()
		return
	if w.controls.pressed(event,"back"):
		dismiss()
		return
	if not visible:return
	if materials and ((event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F) or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_Y)):
		var key:String=options[index]
		dismiss()
		w.book.open("sources",{"item":key})
		return
	if event is InputEventMouseMotion:
		offset=(offset+event.relative/units).limit_length(133.)
		_aim(offset/60.)
	if event is InputEventKey and event.pressed:
		if event.keycode>=KEY_1 and event.keycode<KEY_1+options.size():index=event.keycode-KEY_1
		elif event.keycode in [KEY_RIGHT,KEY_DOWN]:index=posmod(index+1,options.size())
		elif event.keycode in [KEY_LEFT,KEY_UP]:index=posmod(index-1,options.size())
		elif event.keycode==KEY_TAB and materials:seam=not seam
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN]:index=posmod(index+1,options.size())
		elif event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP]:index=posmod(index-1,options.size())
		elif event.button_index==JOY_BUTTON_X and materials:seam=not seam

func _draw()->void:
	layout()
	draw_rect(Rect2(Vector2.ZERO,span),Color(.002,.008,.015,.45))
	draw_circle(center,332,DARK,true,-1,true)
	var step:=TAU/options.size()
	for i in options.size():
		var a:=step*i-PI*.5
		var at:=center+Vector2.from_angle(a)*230.
		var paint:=COPPER if i==index else SUB
		draw_arc(center,316,a-step*.5+.024,a+step*.5-.024,54,paint,9. if i==index else 2.,true)
		if i==index:draw_arc(center,226,a-step*.5+.024,a+step*.5-.024,54,Color(paint,.1),145.,true)
		copy(at-Vector2(0,21),"%02d"%(i+1),18,paint,SMALL,.5)
		var px:=21 if measure(labels[i],21,strong)<175 else 17
		copy(at+Vector2(0,17),labels[i],px,PAPER,strong,.5)
	draw_circle(center,142,NAVY,true,-1,true)
	copy(center-Vector2(0,34),"SCANNER" if materials else "FIELD KIT",18,SUB,SMALL,.5)
	copy(center,labels[index],24,PAPER,strong,.5)
	if materials:
		copy(center+Vector2(0,37),"Seams only" if seam else "All deposits",18,OKAY,null,.5)
		var cargo:Dictionary=_stock.get(options[index],{})
		var label:="No stored stock" if cargo.is_empty() else "%d stored · %s"%[cargo.qty,distance_text(cargo.nearest)]
		copy(center+Vector2(0,71),label,17,SUB,null,.5)
	draw_circle(center+Vector2.UP.rotated(index*step)*144,7,COPPER)
	var info:="Release to select    /    D-pad or right stick" if w.controls.pad else "Release to select    /    Aim or press 1–%d"%options.size()
	if materials:info+=("    /    X   Seams    /    Y" if w.controls.pad else "    /    Tab   Seams    /    F")+"   Find stock"
	copy(center+Vector2(0,378),info,22,PAPER,strong,.5,true)
