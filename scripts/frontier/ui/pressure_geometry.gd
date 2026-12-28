extends RefCounted
## Geometry only. Keep one drawing in the book's current context. Never
## cache pressure, power, whether a collar is open, or a refit receipt.
const Hall:=preload("res://scripts/frontier/sim/hall_plans.gd")
const Hull:=Hall.Hull
const Kit:=Hall.Kit

var floors:Array[AABB]=[]
var roofs:Array[AABB]=[]
var walls:Array[Dictionary]=[]
var plants:Array[AABB]=[]
var hatches:Array[Dictionary]=[]
var ports:Array[Vector3]=[]
var gaps:=[]
var spans:Array[AABB]=[]
var crossings:=[]
var bounds:=AABB()
var hall_size:=Vector3.ZERO
var module:=0
var focus:Variant=null
var side:=""

func _plate(box:AABB,top:bool)->void:
	if top:roofs.append(box)
	else:floors.append(box)
	_expand(box)

func _expand(box:AABB)->void:
	bounds=box if bounds.size==Vector3.ZERO else bounds.merge(box)

func _wall(a:Vector3,z:Vector3,height:float,front:bool,glass:=false)->void:
	walls.append({"a":a,"z":z,"height":height,"front":front,"glass":glass})
	_expand(AABB(a,z-a+Vector3.UP*height))

# One long plate can cover two rooms. Clip it to this side of a partition
# using the solver's metre cells, coalescing identical runs on adjacent rows.
# A floor upstairs can also be the ceiling of the lower room.
func _cap(hull,rooms:Dictionary,p:Dictionary,size:Vector3)->void:
	var base:=Hull.key(p.pos-size*Vector3(.5,0.,.5))
	var previous:={}
	for z in int(size.z):
		var row:={}
		var start:=0
		var mask:=0
		for x in int(size.x)+1:
			var next:=0
			if x<size.x:
				var k:=base+Vector3i(4*x,0,4*z)
				if rooms.has(hull.cells.get(k,0)):next|=1
				if rooms.has(hull.cells.get(k-Vector3i.UP*16,0)):next|=2
			if next==mask:continue
			if mask:
				var key:=Vector3i(start,x,mask)
				var list:=floors if mask&1 else roofs
				if previous.has(key):
					var index:int=previous[key]
					list[index].size.z+=1.
					_expand(list[index])
					row[key]=index
				else:
					row[key]=list.size()
					_plate(AABB(Vector3(base)*.25+Vector3(start,0.,z),Vector3(x-start,0.,1.)),(mask&1)==0)
			start=x
			mask=next
		previous=row

func _panel(h,hull,rooms:Dictionary,p:Dictionary,kind:String)->void:
	var size:Vector3=h.dims(p)
	if size.y<1.:
		_cap(hull,rooms,p,size)
		return
	var axis:=Vector3.RIGHT if size.x>size.z else Vector3.BACK
	var normal:=Vector3.BACK if size.x>size.z else Vector3.RIGHT
	var length:=roundi(maxf(size.x,size.z))
	var a:Vector3=p.pos-axis*length*.5
	var start:=0
	var face:=0
	for i in length+1:
		var next:=0
		if i<length:
			var k:=Hull.key(a+axis*i)
			if rooms.has(hull.cells.get(k,0)):next=-1
			if rooms.has(hull.cells.get(k-Vector3i(normal)*4,0)):next=1
		if face==next:continue
		if face:
			_wall(a+axis*start,a+axis*i,size.y,face>0,kind=="pressure_glass")
			if start<=length*.5 and i>length*.5:
				if kind in Kit.FEEDS:ports.append(p.pos+Vector3.UP*2.)
				if kind in Kit.DOCKS:
					hatches.append({"id":p.id,"pos":p.pos,"axis":axis,"slot":-1,"kind":"dock"})
		start=i
		face=next

func _shell(h,rooms:Dictionary,targets:Dictionary={})->void:
	var faces:={}
	for zone in rooms:
		faces.merge(h.hull.boundaries[zone])
		for id in h.fixtures.get(zone,[]):
			var p:Dictionary=h.pieces[id]
			if p.kind=="air_plant":plants.append(h.bounds(p))
	for id in faces:
		var p:Dictionary=h.pieces[id]
		_panel(h,h.hull,rooms,p,targets.get(id,p.kind))

func _exposed(hull,rooms:Dictionary,at:Vector3,dir:Vector3)->bool:
	return rooms.has(hull.locate(at-dir*.25)) and not hull.locate(at+dir*.25)

# The planner reports run centres. Follow each face out to the next jamb
# or the end of its cells. The live pin can be anywhere along that run.
# Half-metre samples handle odd as well as even numbers of metre cells.
func _spans(h,rooms:Dictionary,leak:Variant=null)->void:
	if not gaps or not rooms:return
	var closed:={}
	for wall in walls:
		var edge:Vector3=wall.z-wall.a
		var start:Vector3=wall.a+Vector3.UP*2.
		for i in roundi(edge.length()*2.):
			closed[Hull.key(start+edge.normalized()*(i*.5+.25))]=true
	for mark:Vector3 in gaps:
		for dir:Vector3 in h.DIRS:
			if not _exposed(h.hull,rooms,mark,dir):continue
			var axis:=Vector3.BACK if dir.x else Vector3.RIGHT
			var at:=mark+axis*.25
			var width:=0.
			while not closed.has(Hull.key(at)) and _exposed(h.hull,rooms,at,dir):
				width+=1.
				at+=axis*.5
			if not width:continue
			var size:=axis*width+Vector3.UP*4.
			var span:=AABB(mark-size*.5,size)
			spans.append(span)
			if leak is Vector3 and span.grow(.01).has_point(leak):
				focus=mark
				side=["North","East","South","West"][h.DIRS.find(dir)]
			break

func _opening(h,rooms:Dictionary,leak:Variant)->void:
	if leak==null:return
	Hall._openings(h,rooms,gaps)
	if not gaps:crossings.append(leak)
	_spans(h,rooms,leak)

func _cabin(h,id:int)->void:
	module=id
	var p:Dictionary=h.pieces[id]
	# Hearth's catalogue envelope includes its ramp. Use the cabin and
	# chamber limits from zone_at / chamber_at instead of enclosing the ramp.
	var size:Vector3=h.turn(Vector3(6.,3.,10.),p.yaw).abs() if p.kind=="hearth" else h.dims(p)
	_box(p.pos,size)
	for s in h.sockets(p):
		hatches.append({"id":id,"pos":s.pos,"axis":s.dir.cross(Vector3.UP),"slot":s.slot,"kind":"collar"})
	if p.kind=="hearth":_lock(h,p)
	for item in h.fixtures.get(id,[]):
		var obj:Dictionary=h.pieces[item]
		if obj.kind=="air_plant":plants.append(h.bounds(obj))

func _box(pos:Vector3,size:Vector3)->void:
	var x:=Vector3.RIGHT*size.x
	var z:=Vector3.BACK*size.z
	var a:=pos-(x+z)*.5
	_plate(AABB(a,x+z),false)
	_plate(AABB(a+Vector3.UP*size.y,x+z),true)
	_wall(a,a+x,size.y,false)
	_wall(a,a+z,size.y,false)
	_wall(a+x,a+x+z,size.y,true)
	_wall(a+z,a+z+x,size.y,true)

func _lock(h,p:Dictionary)->void:
	var built_in:bool=p.kind=="hearth"
	var back:Vector3=h.turn(Vector3.BACK,p.yaw)
	var center:Vector3=p.pos-back*(6.8 if built_in else 0.)
	var length:=3.6 if built_in else 4.
	if not built_in:
		# The rear door occupies the same opening as its docking collar.
		var rear:=center+back*length*.5
		hatches=hatches.filter(func(door):return not door.pos.is_equal_approx(rear))
	_box(center,Vector3(3.6,3.,3.6) if built_in else h.dims(p))
	for signum:float in [-1.,1.]:
		hatches.append({"id":p.id,"pos":center+back*signum*length*.5,"axis":back.cross(Vector3.UP),
			"slot":-1,"kind":"inner" if signum>0 else "outer"})

func live(h,id:int)->void:
	var zone:int=h.owners.get(id,0)
	if zone<0:
		_shell(h,{zone:true})
		# A selected auxiliary lock extends the drawing, not the hall.
		hall_size=bounds.size
		_opening(h,{zone:true},h.zones[zone].leak)
	elif zone>0:_cabin(h,zone)
	var p:Dictionary=h.pieces[id]
	if p.kind=="airlock":_lock(h,p)
	elif not zone and p.kind=="air_plant":
		bounds=h.bounds(p)
		plants.append(bounds)
	elif not zone and h.shape(p) in ["floor","roof","wall"]:_unpaired(h,p)

func _unpaired(h,p:Dictionary)->void:
	var size:Vector3=h.dims(p)
	if size.y<1.:
		size.y=0.
		_plate(AABB(p.pos-size*.5,size),h.shape(p)=="roof")
	else:
		var half:=Vector3.RIGHT*size.x*.5 if size.x>size.z else Vector3.BACK*size.z*.5
		_wall(p.pos-half,p.pos+half,size.y,false)

func refit(w:Node,scan:Dictionary)->void:
	# Reconstruct the private, lined model once for the cut. Never add
	# planning-only cells or fittings to the world's live atmosphere.
	var h:=Hall._project(w,[],{},{})
	if not h.hull.boundaries.has(scan.zone):return
	var rooms:={scan.zone:true}
	_shell(h,rooms,scan.targets)
	_opening(h,rooms,scan.leak)

func planned(w:Node,c:Dictionary)->void:
	var ids:={}
	var h:=Hall._project(w,c.parts,{},ids)
	var rooms:=Hall._rooms(h,ids,c.parts,{"unmatched":[],"openings":[]})
	_shell(h,rooms)
	for uid in ids.values():
		var p:Dictionary=h.pieces[uid]
		if uid not in h.hull.owners and h.shape(p) in ["floor","roof","wall"]:_unpaired(h,p)
	gaps=c.report.openings
	crossings=c.report.feed_at
	_spans(h,rooms)
