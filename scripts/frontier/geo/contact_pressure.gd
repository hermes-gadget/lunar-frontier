extends Node
## Reuse the two rolling 2-D canvases and bounded instancing pages. Their
## original save format assumes a single height and a six-km map. This local
## visual history carries the measured floor height. A save may include a
## short tail of recent marks independently of the simulation snapshot.
const Maps:=preload("res://scripts/world/impressions.gd")
const Ink:=preload("res://shaders/frontier_contact.gdshader")
const FINE:=[0,768,1024,1536,2048]
const WIDTH:=[0.,8.,10.,13.,16.]
const BROAD:=[0,416,544,736,960]
const RANGE:=[0.,48.,64.,84.,106.]
const PAGES:=[0,6,10,15,22]
const STRIDE:=Maps.Record.STRIDE
const MAX_MARKS:=1024
var fine:Maps.Paper
var broad:Maps.Paper
var pages:Array[Maps.Sheet]=[]
var resident:=0
var level:=0
var terrain:ShaderMaterial
var _head:=0
var _mesh:=QuadMesh.new()
var _anchor:=INF
var _inked:=false

func _canvas(wide:bool,pixels:int,metres:float)->Maps.Paper:
	var paper:=Maps.Paper.new()
	paper.setup(self,wide,pixels,metres)
	paper.material.shader=Ink
	paper.material.set_shader_parameter("broad",wide)
	return paper

func set_detail(q:int)->void:
	if q==level:return
	# Keep the newest pages when the user changes density. Off releases
	# both the render targets and the in-memory pressure history.
	var kept:Array[Maps.Sheet]=[]
	for age in range(mini(PAGES[q],pages.size())-1,-1,-1):
		kept.append(pages[posmod(_head-age,pages.size())])
	_clear()
	level=q
	for page in kept:
		_attach(page)
		resident+=_live(page)
	_head=maxi(0,pages.size()-1)

func _clear()->void:
	if terrain and fine:
		terrain.set_shader_parameter("traffic",false)
		terrain.set_shader_parameter("sole_map",null)
		terrain.set_shader_parameter("lane_map",null)
		fine.pane.queue_free()
		broad.pane.queue_free()
	fine=null
	broad=null
	pages.clear()
	_head=0
	resident=0
	_anchor=INF
	_inked=false

func _exit_tree()->void:
	_clear()

func _live(page:Maps.Sheet)->int:
	var count:=0
	for i in page.active:
		if page.entries[i*Maps.Record.STRIDE+9]>0.:count+=1
	return count

func _attach(page:Maps.Sheet)->void:
	# Allocate render targets only when there is actual traffic.
	if pages.is_empty() and DisplayServer.get_name()!="headless":
		fine=_canvas(false,FINE[level],WIDTH[level])
		broad=_canvas(true,BROAD[level],RANGE[level])
		terrain.set_shader_parameter("sole_map",fine.pane.get_texture())
		terrain.set_shader_parameter("lane_map",broad.pane.get_texture())
	pages.append(page)
	if fine:
		page.close=fine.add(page.marks)
		page.far=broad.add(page.marks)

func _page()->void:
	if pages.size()==PAGES[level]:
		# Retire the oldest 128 contacts together so overlapping tyre lanes
		# always show the most recent pressure, even after the ring wraps.
		var oldest:=pages[_head]
		resident-=_live(oldest)
		oldest.recycle()
		return
	_attach(Maps.Sheet.new(_mesh))

func stamp(pose:Transform2D,height:float,phase:float,span:float,pressure:float)->void:
	if not level:return
	if pages.is_empty():_page()
	if pages[_head].active==Maps.PAGE:
		_head=(_head+1)%PAGES[level]
		_page()
	pages[_head].stamp(pose,Color(height,phase,span,pressure))
	resident+=1
	if fine:
		fine.dirty=true
		broad.dirty=true


func recent()->PackedFloat32Array:
	var count:=mini(MAX_MARKS,resident)
	var raw:=PackedFloat32Array()
	raw.resize(count*STRIDE)
	# Retire erased contacts and read the circular buffer newest first.
	# The file goes oldest first so lower presets can trim the front.
	for age in pages.size():
		var page:=pages[posmod(_head-age,pages.size())]
		for i in range(page.active-1,-1,-1):
			if not count:return raw
			var start:=i*STRIDE
			if page.entries[start+9]<=0.:continue
			count-=1
			for j in STRIDE:raw[count*STRIDE+j]=page.entries[start+j]
	return raw


static func _valid(raw:PackedFloat32Array)->bool:
	if raw.size()>MAX_MARKS*STRIDE or raw.size()%STRIDE:return false
	for value:float in raw:
		if not is_finite(value):return false
	for i in range(0,raw.size(),STRIDE):
		var across:=Vector2(raw[i],raw[i+1])
		var along:=Vector2(raw[i+2],raw[i+3])
		if absf(raw[i+4])>8001. or absf(raw[i+5])>8001. or absf(raw[i+6])>4096.:return false
		if across.length()>.58 or along.length()>1.24 or across.cross(along)<.05 or absf(across.dot(along))>.0001:return false
		var phase:=raw[i+7]
		if phase not in [-1.,-2.] and (phase<0. or phase>1.):return false
		if raw[i+8]<.25 or raw[i+8]>1.5 or raw[i+9]<=0. or raw[i+9]>1.:return false
	return true


func restore_recent(data:Variant)->void:
	# Only a newly loaded world can accept a record. Drop the entire
	# optional field on a malformed entry, before any renderer allocation.
	if not level or not pages.is_empty() or not data is PackedFloat32Array or not _valid(data):return
	var raw:PackedFloat32Array=data
	var start:=maxi(0,raw.size()-PAGES[level]*Maps.PAGE*STRIDE)
	for i in range(start,raw.size(),STRIDE):
		var pose:=Transform2D(Vector2(raw[i],raw[i+1]),Vector2(raw[i+2],raw[i+3]),Vector2(raw[i+4],raw[i+5]))
		stamp(pose,raw[i+6],raw[i+7],raw[i+8],raw[i+9])

func erase(bounds:AABB)->void:
	# Invalidate only pressure touching an excavation. This also handles
	# small grades where the new floor falls within the shader's tolerance.
	var area:=bounds.grow(.74)
	for page in pages:
		for i in page.active:
			var j:=i*Maps.Record.STRIDE
			if page.entries[j+9]<=0.:continue
			var p:=Vector3(page.entries[j+4],page.entries[j+6],page.entries[j+5])
			if not area.has_point(p):continue
			page.entries[j+9]=0.
			page.marks.set_instance_custom_data(i,Color(0.,0.,0.,0.))
			resident-=1
	if fine:
		fine.dirty=true
		broad.dirty=true

func update(eye:Vector3)->void:
	if not fine:return
	if _inked!=(resident>0):
		_inked=resident>0
		terrain.set_shader_parameter("traffic",_inked)
	if not _inked:return
	# Quantise Y relative to a slowly moving origin, independent of district
	# elevation. The ink and the receiving material change on the same frame.
	if absf(eye.y-_anchor)>4.:
		_anchor=roundf(eye.y/4.)*4.
		for paper:Maps.Paper in [fine,broad]:
			paper.material.set_shader_parameter("contact_y",_anchor)
			paper.dirty=true
		terrain.set_shader_parameter("contact_y",_anchor)
	var focus:=Vector2(eye.x,eye.z)
	if fine.move(focus):terrain.set_shader_parameter("sole_rect",fine.bounds())
	if broad.move(focus):terrain.set_shader_parameter("lane_rect",broad.bounds())
	fine.update()
	broad.update()
