extends RefCounted
## A continuous fence or plate aligns to one construction grid. Work out
## the widest square that can safely cover each area without crossing
## any panel edge. A distant site may have a different grid origin.
const TILE:=128. # 32 m, coordinates in quarter-metres.
var panels:=[]
var _regions:={}
var _parent:={}
var _spans:={}

func _root(id:int)->int:
	while _parent[id]!=id:
		_parent[id]=_parent[_parent[id]]
		id=_parent[id]
	return id

func _add(id:int,corner:Vector3i,extent:Vector3i)->void:
	# Store both ends inclusively. Touching parts share at least one
	# bucket even when the seam lies exactly on a bucket boundary.
	var low:=Vector2i(floori(corner.x/TILE),floori(corner.z/TILE))
	var high:=Vector2i(floori((corner.x+extent.x)/TILE),floori((corner.z+extent.z)/TILE))
	_parent[id]=id
	for x in range(low.x,high.x+1):
		for z in range(low.y,high.y+1):
			var key:=Vector2i(x,z)
			if _regions.has(key):_parent[_root(_regions[key])]=id
			else:_regions[key]=id

func _init(model)->void:
	for p in model.pieces.values():
		if not model.catalog[p.kind].rated:continue
		var size:Vector3=model.dims(p)
		var cap:=size.y<1.
		var extent:=Vector3i(roundi(size.x)*4,0,roundi(size.z)*4)
		var corner:=Vector3i((p.pos*4.).round())-extent/2
		_add(p.id,corner,extent)
		panels.append({"id":p.id,"cap":cap,"corner":corner,"extent":extent})
	# Keep the original panel order. The order of first occupied columns
	# determines the persistent zone numbers used in colony archives.
	for panel in panels:
		var root:=_root(panel.id)
		var at:Vector3i=panel.corner
		var dimensions:Vector3i=panel.extent
		if not _spans.has(root):_spans[root]={"start":at,"step":4}
		var grid:Dictionary=_spans[root]
		var offset:Vector3i=at-grid.start
		var edges:=offset.x | offset.z | dimensions.x | dimensions.z
		if edges & 7:grid.step=1
		elif edges & 15:grid.step=mini(grid.step,2)
		panel.layout=grid
