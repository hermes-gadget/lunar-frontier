extends "res://scripts/frontier/industry/enclosure_kit.gd"
## A single local maintenance display per observer. The panel folds over
## the lower service hatch, below the centrifugal blower at the H01 entry.
const OFFSET:=Vector3(1.716,.773,-3.015)
const PIXELS:=Vector2i(960,536)
const GLASS:=Vector2(.803,.448)
const TILT:=.414
var atlas:=SubViewport.new()
var readout:=Glass.new()
var active_id:=0
var _signature:=[]

func install(parent:Node3D,id:int)->void:
	name="HabitatTelemetry"
	active_id=id
	parent.add_child(self)
	position=OFFSET
	basis=Basis(Vector3.UP,-PI*.5)*Basis(Vector3.RIGHT,-TILT)
	_kit=Kit.new()
	_case(Vector3(0,0,-.105),Vector3(.931,.59,.203),.048,"dark")
	_case(Vector3(0,0,-.027),Vector3(.923,.576,.078),.041,"shell")
	_case(Vector3.ZERO,Vector3(.845,.486,.057),.02,"rubber")
	for s:float in [-1.,1.]:
		for t:float in [-1.,1.]:
			var p:=Vector3(s*.427,t*.254,.015)
			_cap(p,.033,.013,"alloy")
			_kit.put("box","dark",p+Vector3.BACK*.0075,Vector3(.021,.006,.003),Basis(Vector3.BACK,.48))
		_kit.put("box","copper",Vector3(s*.457,-.049,.017),Vector3(.038,.231,.027))
		for j in 5:
			_kit.put("box","amber",Vector3(s*.463,-.137+.044*j,.036),Vector3(.024,.016,.011))
		for j in 8:
			_kit.put("box","dark",Vector3(.027*s*(j+2),.262,.013),Vector3(.014,.023,.009))
	_kit.flush(self)
	for obj:GeometryInstance3D in get_children():obj.layers|=8
	atlas.name="H01"
	atlas.size=PIXELS
	atlas.disable_3d=true
	atlas.gui_disable_input=true
	atlas.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(atlas)
	readout.size=PIXELS
	readout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	atlas.add_child(readout)
	var display:=MeshInstance3D.new()
	display.name="LifeSupport"
	var glass:=QuadMesh.new()
	glass.size=GLASS
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mat.albedo_texture=atlas.get_texture()
	glass.material=mat
	display.mesh=glass
	display.position=Vector3.BACK*.031
	display.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	add_child(display)

func sample(info:Dictionary,safe:bool,refuge:bool,home:bool,required:=0,sealed:=0)->void:
	var seconds:=clampi(floori(info.seconds),0,120)
	var online:bool=info.proven and safe and info.get("online",false)
	var current:=[seconds,online,info.note,info.proven,refuge,home,safe,required,sealed]
	if current==_signature:return
	_signature=current
	var fault:String=info.note
	if fault in ["Testing live generation","Testing reserve bank","Respawn available"]:fault=""
	if not safe and info.proven:fault="Restore cabin pressure and power"
	elif not online and info.proven and fault.is_empty():fault="Check water and power"
	readout.title=("HOME   /   READY" if home and not refuge else "RESPAWN READY") if online else ("BACKUP BERTH" if info.proven else "RESPAWN LOCKED")
	if refuge and fault.is_empty():
		fault="Restart watch at console" if sealed>=required else "Supply rack   %d / %d kits"%[sealed,required]
	readout.note=fault if fault else "Live supply healthy" if online else "Testing reserve bank" if seconds>=60 else "Testing generation"
	readout.online=online
	readout.refuge=refuge
	readout.live_seconds=mini(60,seconds)
	readout.bank_seconds=maxi(0,seconds-60)
	readout.fault=not fault.is_empty()
	readout.queue_redraw()
	atlas.render_target_update_mode=SubViewport.UPDATE_ONCE

class Glass:
	extends Control
	const FONT:=preload("res://assets/identity/meridian.ttf")
	const DIGITS:=preload("res://assets/identity/transit.ttf")
	const INK:=Color("071b20")
	const TEXT:=Color("f1f8ed")
	const SOFT:=Color("bacfd2")
	const READY:=Color("76f6ce")
	const PENDING:=Color("ffb269")
	const OFF:=Color("26444a")
	const WARNING:=Color("ff6e39")
	var title:=""
	var note:=""
	var online:=false
	var refuge:=false
	var fault:=false
	var live_seconds:=0
	var bank_seconds:=0

	func _text(word:String,x:float,y:float,width:float,height:int,ink:Color,figures:=false)->void:
		var font:=DIGITS if figures else FONT
		var span:=font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x
		var px:=mini(height,floori(width*height/maxf(1.,span)))
		draw_string(font,Vector2(x,y),word,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

	func _gauge(x:float,label:String,seconds:int,open:bool)->void:
		var color:=READY if seconds==60 else PENDING if open else SOFT
		_text(label,x,280.,413.,52,color)
		_text("%02d / 60 s"%seconds,x,369.,423.,80,TEXT,true)
		draw_rect(Rect2(x,387,410,26),OFF)
		if seconds:draw_rect(Rect2(x,387,410.*seconds/60.,26),color)
		for i in range(1,10):draw_rect(Rect2(x+i*41.,387.,4.,26.),INK)

	func _draw()->void:
		draw_rect(Rect2(0,0,960,536),INK)
		draw_rect(Rect2(0,0,960,92),WARNING if refuge else READY if online else PENDING)
		_text("H01",30,70,151,64,INK)
		draw_rect(Rect2(194,15,4,62),INK)
		_text("CREW REFUGE   /   RESTART" if refuge else "LIFE SUPPORT",228,69.,701.,61,INK)
		_text(title,29,190,902,95,TEXT)
		draw_rect(Rect2(29,212,902,4),OFF)
		draw_rect(Rect2(476,240,4,179),OFF)
		_gauge(32.,"1   GRID",live_seconds,true)
		_gauge(515.,"2   BANK",bank_seconds,live_seconds==60)
		_text(note,30,502,897,62,PENDING if fault else TEXT)
