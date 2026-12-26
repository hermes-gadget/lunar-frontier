extends Node
## A local pair of rolling pressure maps. The finer one resolves the
## individual ribs. The larger one carries compacted lanes out to distance.
## Both feed the existing terrain material, so light, grade, self-shadow
## and the geology under every print stay continuous across terrain LODs.
const Ink:=preload("res://shaders/imprint.gdshader")
const NEAR:=[0,768,1280,2048,3072]
const FAR:=[0,512,768,1024,1536]
const WIDTH:=[0.,12.,14.,17.,21.]
const COVERAGE:=[0.,64.,86.,112.,144.]
const Record:=preload("res://scripts/world/pressure_record.gd")
const SHEETS:=Record.SHEETS
const PAGE:=Record.PAGE

class Sheet:
	var marks:=MultiMesh.new()
	var active:=0
	var entries:=PackedFloat32Array()
	var close:MultiMeshInstance2D
	var far:MultiMeshInstance2D

	func _init(mesh:Mesh) -> void:
		marks.transform_format=MultiMesh.TRANSFORM_2D
		marks.use_custom_data=true
		marks.mesh=mesh
		marks.instance_count=PAGE
		marks.visible_instance_count=0

	func stamp(pose:Transform2D,data:Color) -> void:
		entries.append_array(PackedFloat32Array([pose.x.x,pose.x.y,pose.y.x,pose.y.y,pose.origin.x,pose.origin.y,
			data.r,data.g,data.b,data.a]))
		marks.set_instance_transform_2d(active,pose)
		marks.set_instance_custom_data(active,data)
		active+=1
		marks.visible_instance_count=active

	func recycle() -> void:
		active=0
		entries.clear()
		marks.visible_instance_count=0
		# Draw the newest contact on top, including after ring wrap.
		for image in [close,far]:
			if image:image.move_to_front()


class Paper:
	var pane:=SubViewport.new()
	var page:=Node2D.new()
	var material:=ShaderMaterial.new()
	var width:=0.
	var pixels:=0
	var focus:=Vector2(1e5,1e5)
	var dirty:=true
	var passes:=0

	func setup(owner:Node,broad:bool,dimension:int,extent:float) -> void:
		pixels=dimension
		width=extent
		pane.name="WheelLanes" if broad else "ContactImprints"
		pane.disable_3d=true
		pane.transparent_bg=true
		pane.render_target_update_mode=SubViewport.UPDATE_DISABLED
		pane.gui_disable_input=true
		pane.size=Vector2i(pixels,pixels)
		owner.add_child(pane)
		pane.add_child(page)
		material.shader=Ink
		material.set_shader_parameter("broad",broad)

	func add(buffer:MultiMesh) -> MultiMeshInstance2D:
		var image:=MultiMeshInstance2D.new()
		image.multimesh=buffer
		image.material=material
		page.add_child(image)
		return image

	func move(center:Vector2) -> bool:
		if focus.distance_squared_to(center)<width*width*.0036:return false
		var ppm:=pixels/width
		# Integer texel translations keep an unmoving boot impression
		# fixed at subpixel precision as the observer moves away.
		focus=(center*ppm).round()/ppm
		page.transform=Transform2D(Vector2.RIGHT*ppm,Vector2.DOWN*ppm,Vector2.ONE*(.5*pixels)-focus*ppm)
		dirty=true
		return true

	func update() -> void:
		if dirty:
			pane.render_target_update_mode=SubViewport.UPDATE_ONCE
			passes+=1
			dirty=false

	func bounds() -> Vector4:
		return Vector4(focus.x,focus.y,1./width,1./pixels)


var level:=-1
var count:=0
var resident:=0
var latest:=Transform2D.IDENTITY
var data:=Color()
var sheets:Array[Sheet]=[]
var fine:Paper
var broad:Paper
var terrain:ShaderMaterial
var _head:=0
var _paused:=PackedFloat32Array()
var _display:=false
var _visible:=false
var _paper:=QuadMesh.new()


func setup(surface:ShaderMaterial,detail:int) -> void:
	name="PressureMaps"
	terrain=surface
	_display=DisplayServer.get_name()!="headless" and terrain!=null
	set_detail(detail)


func set_detail(detail:int) -> void:
	var q:=clampi(detail,0,4)
	if level==q:return
	_paused=snapshot()
	close()
	level=q
	if not level:return
	if _display:
		fine=Paper.new()
		fine.setup(self,false,NEAR[level],WIDTH[level])
		broad=Paper.new()
		broad.setup(self,true,FAR[level],COVERAGE[level])
		terrain.set_shader_parameter("sole_map",fine.pane.get_texture())
		terrain.set_shader_parameter("lane_map",broad.pane.get_texture())
	_add_sheet()
	if not _paused.is_empty():restore(_paused)


func snapshot() -> PackedFloat32Array:
	if level<=0:return _paused.duplicate()
	var data_only:=PackedFloat32Array()
	for i in sheets.size():
		# The sheet after the writing head contains the oldest record.
		data_only.append_array(sheets[(_head+1+i)%sheets.size()].entries)
	return data_only


func restore(raw:PackedFloat32Array) -> void:
	if not Record.valid(raw):return
	if level<=0:
		_paused=raw.duplicate()
		return
	var start:=maxi(0,raw.size()-SHEETS[level]*PAGE*Record.STRIDE)
	for i in range(start,raw.size(),Record.STRIDE):
		var pose:=Transform2D(Vector2(raw[i],raw[i+1]),Vector2(raw[i+2],raw[i+3]),Vector2(raw[i+4],raw[i+5]))
		stamp(pose,Color(raw[i+6],raw[i+7],raw[i+8],raw[i+9]))
	_paused=PackedFloat32Array()


func _add_sheet() -> void:
	var sheet:=Sheet.new(_paper)
	sheets.append(sheet)
	if _display:
		sheet.close=fine.add(sheet.marks)
		sheet.far=broad.add(sheet.marks)


func stamp(pose:Transform2D,profile:Color) -> void:
	if level<=0:return
	if sheets[_head].active==PAGE:
		_head=(_head+1)%SHEETS[level]
		if _head==sheets.size():_add_sheet()
		else:
			resident-=sheets[_head].active
			sheets[_head].recycle()
	sheets[_head].stamp(pose,profile)
	count+=1
	resident+=1
	latest=pose
	data=profile
	if _display:
		fine.dirty=true
		broad.dirty=true


func update(local:Vector2) -> void:
	if not _display or level<=0 or not resident:return
	if fine.move(local):terrain.set_shader_parameter("sole_rect",fine.bounds())
	if broad.move(local):terrain.set_shader_parameter("lane_rect",broad.bounds())
	if not _visible:
		_visible=true
		terrain.set_shader_parameter("traffic",true)
	fine.update()
	broad.update()


func close() -> void:
	if fine:
		terrain.set_shader_parameter("traffic",false)
		terrain.set_shader_parameter("sole_map",null)
		terrain.set_shader_parameter("lane_map",null)
		fine.pane.queue_free()
		broad.pane.queue_free()
		fine=null
		broad=null
	sheets.clear()
	resident=0
	count=0
	_head=0
	_visible=false


func _exit_tree() -> void:
	if terrain:
		terrain.set_shader_parameter("traffic",false)
		terrain.set_shader_parameter("sole_map",null)
		terrain.set_shader_parameter("lane_map",null)
