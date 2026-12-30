extends OccluderInstance3D
## Conservative opaque inserts for H01 and modular rooms, in deck coordinates. Only enable
## software occlusion for the current Low viewport while looking from inside.
## Both hatches stay completely clear, including the collar sightline.
const Kit=preload("res://scripts/frontier/industry/module_screen.gd")
var modules_enabled:=true
var _modules:=[]
var _hab:RefCounted
var _revision:=-1
var _kit:Kit
var _hearth:ArrayOccluder3D
var _world:Node
var _homes:=[]
var _active:Viewport
var _saved:=false
var _vertices:=PackedVector3Array()
var _indices:=PackedInt32Array()

func _init()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	visible=false
	set_process(false)
	# Behind the solid floor, ceiling and pressure panels. Give the
	# window reveals an extra margin on all sides, even at a grazing angle.
	for side in [-1.,1.]:
		_plane(Vector3(0,3. if side>0 else -.18,0),Vector3.RIGHT*2.6,Vector3.BACK*4.58)
		for end in [-1.,1.]:
			_plane(Vector3(end*1.91,1.35,4.8*side),Vector3.RIGHT*.78,Vector3.UP*1.33)
			_plane(Vector3(2.94*side,1.35,3.32*end),Vector3.BACK*1.21,Vector3.UP*1.32)
		_plane(Vector3(2.94*side,1.35,0),Vector3.BACK*.22,Vector3.UP*1.32)
		_plane(Vector3(2.94*side,.43,0),Vector3.BACK*2.11,Vector3.UP*.42)
		_plane(Vector3(2.94*side,2.46,0),Vector3.BACK*2.11,Vector3.UP*.19)
	var insert:=ArrayOccluder3D.new()
	insert.set_arrays(_vertices,_indices)
	_hearth=insert
	occluder=insert

func _plane(centre:Vector3,x:Vector3,y:Vector3)->void:
	var a:=_vertices.size()
	_vertices.append_array(PackedVector3Array([centre-x-y,centre+x-y,centre+x+y,centre-x+y]))
	_indices.append_array(PackedInt32Array([a,a+1,a+2,a,a+2,a+3]))

func watch(world:Node,homes:Array,eye:=Vector3.INF)->void:
	_world=world
	_homes=homes
	_modules.clear()
	_hab=null
	# Only Hearth owns a grid consumer. Extension rooms share its supply.
	# Keep a 12 m margin beyond the industry view's 20 m refresh stride.
	if world and eye.is_finite() and world.hab_view is Node and world.hab_view.hab:
		_hab=world.hab_view.hab
		_revision=_hab.revision
		for p:Dictionary in _hab.near(eye,32.):
			if p.kind in ["room","control"]:_modules.append(p.id)
	set_process(not homes.is_empty() or not _modules.is_empty())
	if not is_processing():_release()

func refresh_modules(origin:Vector3)->void:
	# Room additions do not change the grid. Retain the 32 m search
	# around the industry streaming origin until its next 20 m step.
	if _hab and _revision!=_hab.revision:watch(_world,_homes,origin)

func _inside()->Node3D:
	if not _world or not _world.can_process() or not get_parent().is_visible_in_tree():return null
	var eye:=get_viewport().get_camera_3d()
	if not eye or eye!=_world.camera or _world.book.visible or _world.map.visible or _world.work.mast:return null
	for id in _homes:
		var room:Node3D=_world.hab_view.models.get(id)
		if not room or not room.is_visible_in_tree():continue
		var p:=room.to_local(eye.global_position)
		if absf(p.x)<2.3 and absf(p.z)<4.4 and p.y>.15 and p.y<2.65:
			if occluder!=_hearth:occluder=_hearth
			return room
	if not modules_enabled:return null
	for id in _modules:
		var room:Node3D=_world.hab_view.models.get(id)
		if not room or not room.is_visible_in_tree():continue
		var p:=room.to_local(eye.global_position)
		if absf(p.x)>=3.45 or absf(p.z)>=3.45 or p.y<=.15 or p.y>=3.45:continue
		if not _kit or not is_instance_valid(_kit.base) or _kit.base!=room:
			_kit=Kit.new(room,_world.hab_view.parts)
		if not _kit.intact(eye.cull_mask):return null
		if occluder!=_kit:occluder=_kit
		return room
	return null

func _process(_dt:float)->void:
	var room:=_inside()
	if not room:
		_release()
		return
	if not _active:
		global_transform=room.global_transform
		_active=get_viewport()
		_saved=_active.use_occlusion_culling
		visible=true
		_active.use_occlusion_culling=true
	elif global_transform!=room.global_transform:global_transform=room.global_transform

func _release()->void:
	if not _active:return
	_active.use_occlusion_culling=_saved
	visible=false
	_active=null

func _exit_tree()->void:
	_release()
