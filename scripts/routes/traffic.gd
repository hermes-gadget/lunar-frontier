extends RefCounted
## Reserve the swept envelope of certified roads. Buildings and low rails
## cannot enter it. Crossing roads share a signal, parallel ones can run
## concurrently. No search scales with the number of visual wheel meshes.
const Foundation:=preload("res://scripts/sim/foundation.gd")
const Clearance:=preload("res://scripts/routes/clearance.gd")
const TILE:=32.
const HALF_WIDTH:=2.36
const STOP_WIDTH:=2.90
const HALF_LENGTH:=3.86
var blocks:={}
var conflicts:={}


func _insert(rect:Clearance.Box) -> void:
	var extent:=Vector2.ONE*rect.half.length()
	var lo:=Vector2i(((rect.center-extent)/TILE).floor())
	var hi:=Vector2i(((rect.center+extent)/TILE).floor())
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var key:=Vector2i(x,z)
			if not blocks.has(key):blocks[key]=[]
			blocks[key].append(rect)


func touch(p:Vector2,axis:Vector2,half:Vector2,ignore:=0) -> int:
	if blocks.is_empty():return 0
	var extent:=Vector2.ONE*half.length()
	var lo:=Vector2i(((p-extent)/TILE).floor())
	var hi:=Vector2i(((p+extent)/TILE).floor())
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for box:Clearance.Box in blocks.get(Vector2i(x,z),[]):
				if box.id!=ignore and box.overlaps(p,axis,half.x,half.y):return box.id
	return 0


func occupied(position:Vector3,yaw:float,size:Vector2) -> int:
	return touch(Foundation.xz(position),Vector2(sin(yaw),cos(yaw)),.5*size)


func track(path:Dictionary) -> Dictionary:
	if not blocks.is_empty():
		for part:Dictionary in Foundation.track_obstacles(path,-1):
			var id:=occupied(part.position,part.yaw,part.size)
			if id>0:return {"ok":false,"message":"Tern %02d needs this road. Use a crossing."%id,"at":part.position}
	return path


func rebuild(lines:Dictionary) -> void:
	blocks.clear()
	conflicts.clear()
	for line:Dictionary in lines.values():
		var id:int=line.id
		conflicts[id]={}
		var road:Dictionary=line.road
		if not road.ok:continue
		var path:PackedVector3Array=road.points
		for i in path.size():
			var rect:=Clearance.Box.new()
			rect.id=id
			rect.center=Foundation.xz(path[i])
			rect.back=Foundation.xz(road.bases[i].z).normalized()
			rect.right=Vector2(rect.back.y,-rect.back.x)
			rect.half=Vector2(STOP_WIDTH,HALF_LENGTH) if i==0 or i+1==path.size() else Vector2(HALF_WIDTH,HALF_LENGTH+.51)
			var axes:=rect.half.length()
			var key:=Vector2i((rect.center/TILE).floor())
			for x in range(key.x-1,key.x+2):
				for z in range(key.y-1,key.y+2):
					for old:Clearance.Box in blocks.get(Vector2i(x,z),[]):
						if old.id==id or conflicts[id].has(old.id):continue
						if rect.center.distance_squared_to(old.center)>4.1*axes*axes:continue
						if old.overlaps(rect.center,rect.back,rect.half.x,rect.half.y):
							conflicts[id][old.id]=true
							conflicts[old.id][id]=true
			_insert(rect)


func clear_to_leave(line:Dictionary,lines:Dictionary) -> bool:
	for other:int in conflicts.get(line.id,{}):
		var nearby:Dictionary=lines[other]
		if nearby.stage=="moving":return false
		if nearby.queue_at>=0. and (nearby.queue_at<line.queue_at or (nearby.queue_at==line.queue_at and other<line.id)):
			return false
	return true
