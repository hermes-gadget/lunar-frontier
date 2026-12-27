extends Node3D
## H01 pressure proof station. All positions are relative to the hab floor.
## The campaign supplies every reading. Visual transitions never drive the test.
const PANEL=preload("res://assets/seal_test/proof_panel.glb")
const MOUNT:=Vector3(-1.95,-.90,-12.)
const TURN:=-.23
const FACE:=Vector3(.106,1.43924,-.3044)
const AIM:=MOUNT+Basis(Vector3.UP,TURN)*FACE
const GLASS:=Vector2(.698,.342)
const PIXELS:=Vector2i(864,424)
const TILT:=.145
const FOLD_TIME:=.7
var phase:=-1
var _level:=0
var _pieces:Dictionary[StringName,MeshInstance3D]={}
var _controls:Array[StandardMaterial3D]=[]
var _case:StaticBody3D
var _light:SpotLight3D
var _atlas:SubViewport
var _surface:Readout
var _screen:MeshInstance3D
var _near:=true
var _cell:=false
var _bus:=false
var _state:=Vector4i(-1,-1,-1,-1)
var _liner:=0.
var _regulator:=0.
var _handle:=0.
var _visor:=0.
var _dock:Vector3
var _drawer:Vector3


func mount(base:Node3D,id:int,quality:int)->void:
	if _case:return
	name="ProofPanel"
	position=MOUNT
	rotation.y=TURN
	if get_parent()==null:base.add_child(self)
	assert(get_parent()==base)
	set_meta(&"piece_id",id)
	var assembly:=PANEL.instantiate()
	add_child(assembly)
	for part:MeshInstance3D in assembly.find_children("*","MeshInstance3D",true,false):
		_pieces[part.name]=part
		part.layers|=8
		part.visible=part.name!=&"Distance"
	_dock=_pieces.Regulator.position
	_drawer=_pieces.Liner.position
	for j in 3:
		var led:=StandardMaterial3D.new()
		led.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		_controls.append(led)
		_pieces["Key%d"%(j+1)].material_override=led
	_case=StaticBody3D.new()
	_case.name="TestStand"
	_case.collision_layer=1
	_case.collision_mask=0
	_case.set_meta(&"piece_id",id)
	var cover:=CollisionShape3D.new()
	cover.set_meta(&"piece_id",id)
	var shape:=BoxShape3D.new()
	shape.size=Vector3(.998,1.684,.661)
	cover.position=Vector3(0,.828,-.034)
	cover.shape=shape
	_case.add_child(cover)
	add_child(_case)
	_light=SpotLight3D.new()
	_light.name="Apron"
	_light.position=Vector3(0,1.604,-.593)
	_light.rotation.x=-1.88
	_light.spot_angle=57.
	_light.spot_range=1.97
	_light.light_color=Color("ffe3be")
	_light.light_specular=.31
	_light.light_cull_mask=8
	add_child(_light)
	_install_screen()
	set_quality(quality)
	_pose()


func aim_point()->Vector3:
	return to_global(FACE)


func set_quality(level:int)->void:
	_level=clampi(level,0,3)
	_pieces.Braid.visibility_range_end=[5.,8.,12.,16.][_level]
	_light.distance_fade_enabled=true
	_light.distance_fade_begin=[4.,6.,9.,12.][_level]
	_light.distance_fade_length=2.


func _install_screen()->void:
	_atlas=SubViewport.new()
	_atlas.name="InstrumentSurface"
	_atlas.size=PIXELS
	_atlas.disable_3d=true
	_atlas.gui_disable_input=true
	_atlas.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(_atlas)
	_surface=Readout.new()
	_surface.size=PIXELS
	_surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_atlas.add_child(_surface)
	_screen=MeshInstance3D.new()
	_screen.name="SealDisplay"
	var face:=QuadMesh.new()
	face.size=GLASS
	_screen.mesh=face
	_screen.position=FACE
	_screen.basis=Basis(Vector3.LEFT,Vector3(0,cos(TILT),sin(TILT)),Vector3(0,sin(TILT),-cos(TILT)))
	_screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_screen.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	var pixels:=StandardMaterial3D.new()
	pixels.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	pixels.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	pixels.albedo_texture=_atlas.get_texture()
	_screen.material_override=pixels
	add_child(_screen)


func _refresh()->void:
	if not _near:return
	_surface.state=_state
	_surface.powered=_bus
	_surface.queue_redraw()
	_atlas.render_target_update_mode=SubViewport.UPDATE_ONCE


func update_console(step:int,progress:float,pressure:float,backup:float,powered:bool)->void:
	var next:=Vector4i(clampi(step,0,4),roundi(clampf(progress,0.,1.)*100),
			roundi(clampf(pressure,0.,1.)*100),roundi(clampf(backup,0.,3.)*100))
	if next==_state and powered==_bus:return
	var start:=phase<0
	var relight:=phase!=next.x or powered!=_bus or _cell!=(next.w>0) or Readout.key(next)!=Readout.key(_state)
	_state=next
	_bus=powered
	_cell=next.w>0
	phase=next.x
	if start or not _near:
		# Restoring a colony must not replay the installation sequence.
		_liner=_fitted(1)
		_regulator=_fitted(2)
		_handle=float(phase>=3)
		if phase>0:_visor=1.
		_pose()
	if relight:
		var current:=Readout.key(next)
		for i in 3:
			var tone:=Readout.WAIT if i==current else Readout.READY if current>i else Readout.OFF
			_controls[i].albedo_color=tone if phase<2 or _bus or _cell else Readout.OFF
		_task_light()
	_pieces.Needle.basis=Basis(_screen.basis.z,2.2-.044*next.z)
	_refresh()


func _task_light()->void:
	# The habitat view owns visibility through the local lighting preference.
	_light.light_energy=.49 if _near and (phase<2 or _bus or _cell) else 0.


func _fitted(stage:int)->float:
	return _state.y*.01 if phase==stage else float(phase>stage)


func _pose()->void:
	_pieces.Visor.rotation.x=.86*(1.-smoothstep(0.,1.,_visor))
	_pieces.WitnessCover.rotation.x=-3.01*smoothstep(0.,.93,_liner)
	_pieces.Liner.visible=_near and _liner>.35
	_pieces.Liner.position=_drawer+Vector3(0,.054,-.114)*(1.-smoothstep(.35,1.,_liner))
	_pieces.Regulator.visible=_near and _regulator>.0
	var seat:=1.-smoothstep(0.,1.,_regulator)
	_pieces.Regulator.position=_dock+Vector3.FORWARD*.144*seat
	_pieces.Regulator.rotation.z=.94*seat
	_pieces.Valve.basis=Basis(Vector3(0,sin(.67),-cos(.67)),PI*.5*smoothstep(0.,1.,_handle))


func update_distance(metres:float)->void:
	var limit:float=[13.,17.,22.,28.][_level]
	var close:=metres<limit+(1. if _near else 0.)
	if close==_near:return
	_near=close
	for key in _pieces:_pieces[key].visible=not close if key==&"Distance" else close
	_screen.visible=close
	_task_light()
	_pose()
	if phase>=0:_refresh()


func _process(delta:float)->void:
	if not _case or not is_visible_in_tree():return
	var camera:=get_viewport().get_camera_3d()
	if camera:update_distance(camera.global_position.distance_to(global_position))
	if not _near or phase<0:return
	var liner:=_fitted(1)
	var regulator:=_fitted(2)
	var handle:=float(phase>=3)
	if _visor==1. and _liner==liner and _regulator==regulator and _handle==handle:return
	_visor=move_toward(_visor,1.,delta/.54)
	_liner=move_toward(_liner,liner,delta/FOLD_TIME)
	_regulator=move_toward(_regulator,regulator,delta/.46)
	_handle=move_toward(_handle,handle,delta/.35)
	_pose()


class Readout:
	extends Control
	const FONT:=preload("res://assets/identity/meridian.ttf")
	const FIGURES:=preload("res://assets/identity/transit.ttf")
	const INK:=Color("07191e")
	const SOFT:=Color("aed2d6")
	const TEXT:=Color("f4fffa")
	const OFF:=Color("304652")
	const READY:=Color("5af0c8")
	const WAIT:=Color("ffae4e")
	var state:=Vector4i(-1,-1,-1,-1)
	var powered:=false

	static func key(data:Vector4i)->int:
		if data.x in [1,2] and data.y<100:return data.x-1
		return 2 if data.x==3 else data.x

	func _label(text:String,x:float,y:float,height:int,colour:Color,width:int,numbers:=false)->void:
		var font:=FIGURES if numbers else FONT
		var written:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x
		var fit:=mini(height,floori(width*height/maxf(1.,written)))
		draw_string(font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,-1,fit,colour)

	func _draw()->void:
		draw_rect(Rect2(0,0,864,424),INK)
		var stage:=state.x
		if stage<0:return
		var current:=key(state)
		var fitting:=stage in [1,2] and current<stage
		var live:=powered or state.w>0
		var tone:=WAIT if stage<3 or not live else READY
		var title:String=["FIT LINER","FIT REGULATOR","ADMIT GAS","TESTING  %d%%"%state.y,"IN SERVICE"][stage]
		var fraction:=0.
		if fitting:
			title=("LINER" if stage==1 else "REGULATOR")+"  %d%%"%state.y
			fraction=state.y*.01
		elif stage>=2 and not live:
			title="ADD POWER" if stage==2 else "RESTORE POWER"
		elif stage==3:
			if state.z<100:
				title="FILLING"
				fraction=state.z*.01
			else:fraction=state.y*.01
		elif stage==4:
			fraction=state.z*.01
			if state.z<92:
				title="LOW PRESSURE"
				tone=WAIT
		draw_rect(Rect2(26,20,392,61),tone)
		_label("HEARTH   /   H01",43,67,48,INK,366)
		_label("AIR",537,67,47,SOFT,92)
		_label("%3d%%"%state.z,650,69,57,TEXT,184,true)
		_label(title,25,192,118,TEXT if live or stage<2 else WAIT,819)
		draw_rect(Rect2(26,214,812,10),OFF)
		draw_rect(Rect2(26,214,812*fraction,10),tone)
		for i in 3:
			var x:float=[26.,258.,624.][i]
			var w:int=[217,351,214][i]
			var active:=current==i
			var done:=current>i
			draw_rect(Rect2(x,249,w,77),WAIT if active else READY if done else OFF)
			var color:=INK if active or done else SOFT
			if done:
				draw_polyline(PackedVector2Array([Vector2(x+14,286),Vector2(x+29,301),Vector2(x+52,273)]),color,9.)
			else:_label(str(i+1),x+19,306,54,color,40,true)
			_label(["LINER","REGULATOR","GAS"][i],x+65,303,47,color,w-76)
		var battery:=READY if state.w>45 else WAIT
		draw_rect(Rect2(27,361,168,42),battery,false,5.)
		draw_rect(Rect2(199,373,8,17),battery)
		for i in 9:
			draw_rect(Rect2(36+17*i,369,13,26),battery if i*300<state.w*9 else OFF)
		_label("-- kWh" if not live and stage<2 else "%.2f kWh"%(state.w*.01),236,402,52,TEXT,311,true)
		_label("GRID" if powered else "BACKUP" if live else "STANDBY" if stage<2 else "OFFLINE",620,400,51,READY if powered else WAIT,216)
