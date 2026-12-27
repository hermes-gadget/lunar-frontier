extends RefCounted
## The binding list and the assignment prompt share one physical diagram.
## Follow the saved button owner, including the inventory / rotate alias.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const INPUT:=preload("res://scripts/input/bindings.gd")
const ARROWS:={"north":Vector2.UP,"south":Vector2.DOWN,"west":Vector2.LEFT,"east":Vector2.RIGHT}
const BUTTONS:=[JOY_BUTTON_Y,JOY_BUTTON_B,JOY_BUTTON_A,JOY_BUTTON_X]
const DIRECTIONS:=[JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT]
const NOTES:={
	"run":"Sprint on foot. In the rover, switch between normal and low range.",
	"slow":"Hold for precise movement and fine placement. With the flight pack on, hold to descend.",
	"jump":"Jump on foot, climb with the flight pack or hold to brake in the rover.",
	"use":"Open a door, inspect equipment or hold to gather a sample by hand.",
	"light":"Switch your helmet lamp on foot or the headlights while driving.",
	"survey":"Tap to scan. Hold to choose the material you want to find.",
	"build":"Open the construction catalogue. Choose a design to project it onto the ground.",
	"wheel":"Hold to open the field kit. Aim at a tool, then release to use it.",
	"log":"Open the field desk on foot or the vehicle panel while driving.",
	"inventory":"Open your pack to inspect cargo, split stacks or fit a fresh suit cell.",
	"map":"Open the regional map to inspect terrain, deposits and routes.",
	"camera":"Hide or show the visor on foot with tools stowed. Change the camera in the rover or during a flight.",
	"left":"Rotate a projected piece to the left.",
	"right":"Rotate a projected piece to the right.",
	"action":"Operate your tool or confirm a projected design.",
	"back":"Back up one placement step or put away the tool. Hold for rear view in the rover.",
	"pause":"Esc and Menu stay assigned to Pause so you can always return."}

static func explain(key:String,pad:bool)->String:
	if pad:
		if key in ["inventory","right"]:return "Open your pack on foot or rotate a piece to the right. Reassigning this button changes both actions."
		if key=="left":return "Use Quick Build on foot or rotate a piece to the left. Reassigning this button changes both actions."
		if key in ARROWS:return "Movement uses the left stick. Choose the keyboard column to change the key."
	return NOTES.get(key,"Use the movement keys to walk or the left stick on a controller.")

static func pair(b,r:Rect2,key:String)->void:
	var split:=r.size.x*.4
	var half:=r.size.y-34.
	var left:=Rect2(r.position,Vector2(split,half))
	var right:=Rect2(r.position+Vector2.RIGHT*split,Vector2(r.size.x-split,half))
	paint(b,left,key,false,not b.bind_pad)
	paint(b,right,key,true,b.bind_pad)
	var keyboard:="Mouse" if b.inputs.keys[key]<0 else "Keyboard"
	b.copy(Vector2(left.get_center().x,r.end.y-14.),keyboard,21,S.SECOND,null,.5)
	var control:String=b.inputs.pad_name(key)
	D.fit(b,Vector2(right.get_center().x,r.end.y-14.),control,23,right.size.x,S.SHELL,b.strong,.5)

static func paint(b,r:Rect2,key:String,pad:bool,active:=true)->void:
	var code:int=b.inputs.buttons[INPUT.pad_owner(key)] if pad else b.inputs.keys[key]
	var accent:=S.ACCENT if active else S.SECOND
	if pad or code<0:
		var size:=Vector2(246.,158.) if pad else Vector2(111.,158.)
		var scale:=minf(r.size.x/size.x,r.size.y/size.y)
		var origin:=r.get_center()-size*scale*.5
		b.draw_set_transform(origin*b.units,0.,Vector2.ONE*scale*b.units)
		if pad:_pad(b,code,key,accent)
		else:_mouse(b,-code,accent)
		b.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*b.units)
		return
	var label:String=b.inputs.key_name(key)
	var h:=minf(89.,r.size.y*.89)
	var w:=minf(r.size.x-8.,maxf(h*1.1,b.measure(label,31,b.strong)+43.))
	var base:=Rect2(r.get_center()-Vector2(w,h)*.5,Vector2(w,h))
	var cap:=base.grow_individual(-6.,-4.,-6.,-13.)
	b.draw_rect(base,S.RIM)
	b.draw_colored_polygon(PackedVector2Array([base.position,cap.position,
			Vector2(cap.position.x,cap.end.y),Vector2(base.position.x,base.end.y)]),S.SECOND)
	b.draw_rect(cap,accent)
	b.draw_rect(Rect2(cap.position,Vector2(cap.size.x,3.)),Color(S.SHELL,.5))
	b.draw_rect(Rect2(base.position.x,base.end.y-6.,w,6.),S.KEY)
	D.fit(b,cap.get_center(),label,32,w-22.,S.DEEP,b.strong,.5)

static func _shell(b,points:PackedVector2Array)->void:
	b.draw_colored_polygon(points,S.KEY)
	points.append(points[0])
	b.draw_polyline(points,S.SECOND,2.5,true)

static func _dot(b,p:Vector2,r:float,hot:bool,accent:Color)->void:
	b.draw_circle(p,r+3.,S.DEEP,true,-1.,true)
	b.draw_circle(p,r,accent if hot else S.RIM,true,-1.,true)
	if hot:b.draw_circle(p,r+3.,S.SHELL,false,2.4,true)
	elif r>12.:b.draw_circle(p,r-4.,S.KEY,false,2.2,true)

static func _pad(b,button:int,key:String,accent:Color)->void:
	for side in 2:
		var x:=31.+side*131.
		var trigger:bool=key==("action" if side else "slow") and button<0
		var shoulder:bool=button==(JOY_BUTTON_RIGHT_SHOULDER if side else JOY_BUTTON_LEFT_SHOULDER)
		b.draw_rect(Rect2(x+7.,3.,39.,18.),accent if trigger else S.RIM)
		b.draw_rect(Rect2(x+6.,14.,41.,4.),S.DEEP)
		b.draw_rect(Rect2(x,17.,53.,14.),accent if shoulder else S.SECOND)
	var half:=PackedVector2Array([Vector2(123,34),Vector2(80,28),Vector2(36,28),Vector2(22,38),
		Vector2(13,59),Vector2(3,119),Vector2(4,139),Vector2(13,152),Vector2(28,155),
		Vector2(39,149),Vector2(67,117),Vector2(91,119),Vector2(109,110)])
	var shell:=half.duplicate()
	for i in range(half.size()-1,0,-1):shell.append(Vector2(246.-half[i].x,half[i].y))
	_shell(b,shell)
	for side in 2:
		var p:=Vector2(105.+side*36.,57.)
		var hot:bool=button==(JOY_BUTTON_START if side else JOY_BUTTON_BACK)
		_dot(b,p,7.,hot,accent)
		var v:=1. if not side else -1.
		var grip:=Vector2(21.+side*204.,84.)
		for i in 5:
			var at:=grip+Vector2(v*(9.-i*2.),i*9.)
			b.line(at,at+Vector2(16.*v,10.),S.RIM,3.)
	b.draw_circle(Vector2(123.,42.),4.,S.SECOND,true,-1.,true)
	for i in 4:
		var dir:=Vector2.UP.rotated(PI*i*.5)
		var face:=Vector2(194.,62.)+dir*18.
		_dot(b,face,9.,button==BUTTONS[i],accent)
		if button==BUTTONS[i]:b.copy(face,INPUT.PAD_LABELS[button],15,S.DEEP,b.strong,.5)
		var tip:=Vector2(89.,93.)+dir*13.
		var hot:bool=button==DIRECTIONS[i]
		b.draw_rect(Rect2(tip-Vector2.ONE*8.,Vector2.ONE*16.),accent if hot else S.DEEP)
		if hot:b.draw_rect(Rect2(tip-Vector2.ONE*8.,Vector2.ONE*16.),S.SHELL,false,2.2)
	b.draw_rect(Rect2(84.,88.,10.,10.),S.DEEP)
	_dot(b,Vector2(157.,93.),18.,button==JOY_BUTTON_RIGHT_STICK,accent)
	var stick:=Vector2(52.,61.)
	_dot(b,stick,18.,button==JOY_BUTTON_LEFT_STICK or key in ARROWS,accent)
	if ARROWS.has(key):
		var v:Vector2=ARROWS[key]
		b.line(stick-v*9.,stick+v*8.,S.DEEP,4.)
		b.chevron(stick+v*9.,v,8.,S.DEEP,4.)

static func _mouse(b,button:int,accent:Color)->void:
	var p:=PackedVector2Array([Vector2(18,37),Vector2(26,17),Vector2(41,6),Vector2(62,2),Vector2(83,6),
		Vector2(98,17),Vector2(106,37),Vector2(106,119),Vector2(96,140),Vector2(80,151),Vector2(62,155),
		Vector2(44,151),Vector2(28,140),Vector2(18,119)])
	_shell(b,p)
	for side in 2:
		var hot:bool=button==(MOUSE_BUTTON_RIGHT if side else MOUSE_BUTTON_LEFT)
		var direction:=1. if side else -1.
		var face:=PackedVector2Array()
		for pt:Vector2 in [Vector2(3.,8.),Vector2(17.,11.),Vector2(32.,21.),Vector2(39.,38.),Vector2(38.,65.),Vector2(3.,65.)]:
			face.append(Vector2(62.+pt.x*direction,pt.y))
		b.draw_colored_polygon(face,accent if hot else S.RIM)
		var thumb:bool=button==(MOUSE_BUTTON_XBUTTON1 if side else MOUSE_BUTTON_XBUTTON2)
		b.draw_rect(Rect2(6.,47.+side*29.,13.,24.),accent if thumb else S.RIM)
	b.draw_rect(Rect2(51.,23.,22.,41.),S.DEEP)
	b.draw_rect(Rect2(55.,27.,14.,33.),accent if button==MOUSE_BUTTON_MIDDLE else S.SECOND)
	for j in 4:b.draw_rect(Rect2(56.,31.+j*7.,12.,2.),S.KEY)
	b.badge(Vector2(62.,117.),16.,S.SECOND,S.RIM)
