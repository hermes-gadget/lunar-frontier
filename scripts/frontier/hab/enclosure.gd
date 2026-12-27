extends RefCounted
## Rated shells. Keep a canonical 1 × 4 × 1 m atmosphere ledger. Trace
## connected spaces in larger blocks only when every edge fits that grid.
## Keys use integer quarter-metres, including the local storey origin.
const Grid:=preload("res://scripts/frontier/hab/shell_grid.gd")
const DELTA := [Vector3i(4,0,0),Vector3i(-4,0,0),Vector3i(0,0,4),Vector3i(0,0,-4),Vector3i(0,16,0),Vector3i(0,-16,0)]
var cells:Dictionary={}
var owners:Dictionary={}
var boundaries:Dictionary={}
var shared:Dictionary={}
var leaks:Dictionary={}
var volumes:Dictionary={}
var visits:=0
var _phases:={}
var _steps:={1:DELTA}

static func key(p:Vector3)->Vector3i:
	return Vector3i((p*4.).round())

static func centre(k:Vector3i)->Vector3:
	return Vector3(k)*.25+Vector3(.5,2,.5)

func _directions(step:int)->Array:
	if not _steps.has(step):
		var offsets:=[]
		for d:Vector3i in DELTA:offsets.append(d if d.y else d*step)
		_steps[step]=offsets
	return _steps[step]

func rebuild(model)->void:
	cells.clear()
	owners.clear()
	boundaries.clear()
	shared.clear()
	leaks.clear()
	volumes.clear()
	_phases.clear()
	visits=0
	var caps:={}
	var walls:={}
	var base:={}
	var steps:={}
	var grid:=Grid.new(model)
	for p:Dictionary in grid.panels:
		var step:int=p.layout.step
		var corner:Vector3i=p.corner
		var width:Vector3i=p.extent
		if p.cap:
			for x in range(0,width.x,step*4):
				for z in range(0,width.z,step*4):
					var point:=corner+Vector3i(x,0,z)
					var column:=Vector2i(point.x,point.z)
					if not caps.has(column):
						caps[column]=[]
						steps[column]=step
					caps[column].append(point.y)
					base[point]=p.id
		else:
			var along:=Vector3i.RIGHT if width.x else Vector3i.BACK
			var side:=Vector3i.BACK if width.x else Vector3i.RIGHT
			var face:=corner-side*(step*2)
			for i in range(0,maxi(width.x,width.z),step*4):
				walls[face+along*i]=p.id
	var blocks:={}
	for column:Vector2i in caps:
		var ys:Array=caps[column]
		ys.sort()
		for i in ys.size()-1:
			var height:int=ys[i+1]-ys[i]
			if height%16 or height>1024:continue
			var start:=Vector3i(column.x,ys[i],column.y)
			if model.catalog[model.pieces[base[start]].kind].shape!="floor":continue
			_phases[Vector3i(posmod(start.x,4),posmod(start.y,16),posmod(start.z,4))]=true
			for y in range(ys[i],ys[i+1],16):
				blocks[Vector3i(column.x,y,column.y)]=0
	visits=blocks.size()
	var zone:=0
	for seed:Vector3i in blocks:
		if blocks[seed]!=0:continue
		zone-=1
		blocks[seed]=zone
		volumes[zone]=0.
		var faces:={}
		boundaries[zone]=faces
		var step:int=steps[Vector2i(seed.x,seed.z)]
		var offsets:=_directions(step)
		var half:=Vector3(step*.5,2.,step*.5)
		var stack:=[seed]
		while not stack.is_empty():
			var here:Vector3i=stack.pop_back()
			volumes[zone]+=4.*step*step
			# Keep edits exact even when the next rebuild changes scale.
			for dx in step:
				for dz in step:
					cells[here+Vector3i(dx*4,0,dz*4)]=zone
			for offset:Vector3i in offsets:
				var there:=here+offset
				var id:int
				if offset.y:
					id=base.get(there if offset.y>0 else here,0)
				else:
					id=walls.get(here+offset/2,0)
				if id:
					if owners.get(id,zone)!=zone:shared[id]=true
					owners[id]=zone
					faces[id]=true
					continue
				if not blocks.has(there):
					if not leaks.has(zone):leaks[zone]=Vector3(here)*.25+half+Vector3(offset)*.125
				elif blocks[there]==0:
					blocks[there]=zone
					stack.append(there)

func locate(p:Vector3)->int:
	if cells.is_empty():return 0
	var hi:=Vector3i((p*4.).floor())
	var best:=256
	var found:=0
	# Most settlements have one datum. Check only the real grid phases.
	# Resolve overlaps in the same x, z, y order as the fine grid.
	if _phases.size()<=32:
		for origin:Vector3i in _phases:
			var delta:=hi-origin
			var shift:=Vector3i(posmod(delta.x,4),posmod(delta.y,16),posmod(delta.z,4))
			var rank:=shift.x*64+shift.z*16+shift.y
			if rank>=best:continue
			var id:int=cells.get(hi-shift,0)
			if id:
				best=rank
				found=id
		return found
	for x in 4:
		for z in 4:
			var column:=hi-Vector3i(x,0,z)
			for y in 16:
				var id:int=cells.get(column-Vector3i(0,y,0),0)
				if id:return id
	return 0
