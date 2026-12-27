extends RefCounted
## Rated factory shells. Sparse 1 m² columns use four stacked 1 m³ cells
## per run: all kit walls start/end on 4 m storey boundaries. Face keys
## use integer quarter-metres so separate local grids cannot drift together.
const DELTA := [Vector3i(4,0,0),Vector3i(-4,0,0),Vector3i(0,0,4),Vector3i(0,0,-4),Vector3i(0,16,0),Vector3i(0,-16,0)]
var cells:Dictionary={}
var owners:Dictionary={}
# A partition can belong to two enclosed rooms. Keep both sides for
# refit estimates and safety checks, even when a station shows one side.
var boundaries:Dictionary={}
var shared:Dictionary={}
var leaks:Dictionary={}
var volumes:Dictionary={}

static func key(p:Vector3)->Vector3i:
	return Vector3i((p*4.).round())

static func centre(k:Vector3i)->Vector3:
	return Vector3(k)*.25+Vector3(.5,2,.5)

func rebuild(model)->void:
	cells.clear()
	owners.clear()
	boundaries.clear()
	shared.clear()
	leaks.clear()
	volumes.clear()
	var caps:={}
	var walls:={}
	var base:={}
	for p in model.pieces.values():
		if not model.catalog[p.kind].rated:continue
		var size:Vector3=model.dims(p)
		if size.y<1.:
			var start:=key(p.pos-Vector3(size.x,0,size.z)*.5)
			for x in int(size.x):
				for z in int(size.z):
					var point:=start+Vector3i(x*4,0,z*4)
					var column:=Vector2i(point.x,point.z)
					if not caps.has(column):caps[column]=[]
					caps[column].append(point.y)
					base[point]=p.id
		else:
			var step:=Vector3.RIGHT if size.x>size.z else Vector3.BACK
			var side:=Vector3.BACK if size.x>size.z else Vector3.RIGHT
			var width:=roundi(maxf(size.x,size.z))
			for i in width:
				var start:Vector3=p.pos+step*(i-width*.5)
				# X and Z face midpoints are offset by half a metre.
				walls[key(start-side*.5)]=p.id
	for column:Vector2i in caps:
		var ys:Array=caps[column]
		ys.sort()
		for i in ys.size()-1:
			var height:int=ys[i+1]-ys[i]
			if height%16 or height>1024:continue
			var start:=Vector3i(column.x,ys[i],column.y)
			if model.catalog[model.pieces[base[start]].kind].shape!="floor":continue
			for y in range(ys[i],ys[i+1],16):
				cells[Vector3i(column.x,y,column.y)]=0
	var zone:=0
	for seed:Vector3i in cells:
		if cells[seed]!=0:continue
		zone-=1
		cells[seed]=zone
		volumes[zone]=0.
		boundaries[zone]={}
		var stack:=[seed]
		while not stack.is_empty():
			var here:Vector3i=stack.pop_back()
			volumes[zone]+=4.
			for offset:Vector3i in DELTA:
				var there:=here+offset
				var id:int
				if offset.y:
					id=base.get(there if offset.y>0 else here,0)
				else:
					id=walls.get(here+offset/2,0)
				if id:
					if owners.get(id,zone)!=zone:shared[id]=true
					owners[id]=zone
					boundaries[zone][id]=true
					continue
				if not cells.has(there):
					if not leaks.has(zone):leaks[zone]=(centre(here)+centre(there))*.5
				elif cells[there]==0:
					cells[there]=zone
					stack.append(there)

func locate(p:Vector3)->int:
	# The storey origins are local. Query around the nearest whole metre
	# without assuming a grid's phase relative to sea level.
	if cells.is_empty():return 0
	var hi:=Vector3i((p*4.).floor())
	for x in 4:
		for z in 4:
			var column:=hi-Vector3i(x,0,z)
			for y in 16:
				var id:int=cells.get(column-Vector3i(0,y,0),0)
				if id:return id
	return 0
