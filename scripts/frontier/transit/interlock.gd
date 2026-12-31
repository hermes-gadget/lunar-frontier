extends RefCounted
## A movement authority is a distance along one directed alignment. A train
## acquires every resource at a gate together, then releases each separately
## as its tail passes. Only the authority and the queue ticket need saving.
const GUARD:=6.4 # 4.05 m half length plus clearance for curves and couplers
const BRAKE:=.94
const CELL:=14.
const GAP:=3.8
var d:Node
var zones:={}
var _gates:={}
var _owners:={}
var _signals:={}
var _directions:={}
var _queues:={}

func build(owner:Node)->void:
	d=owner
	zones.clear()
	var trains:=false
	for line:Dictionary in d.lines.values():
		if line.kind!="hopper":zones[line.id]=[]
		if line.kind=="station":trains=true
	if trains:_find_crossings()
	compile_routes()

func compile_routes()->void:
	_gates.clear()
	_signals.clear()
	for uid:int in zones:
		var line:Dictionary=d.lines[uid]
		if line.kind=="station" or not zones[uid].is_empty():
			_gates[uid]=[_compile(line,false),_compile(line,true)]
	sync()

func protects(id:int)->bool:
	return id in _gates

func _conflict(a:Vector3,b:Vector3,c:Vector3,e:Vector3)->bool:
	var closest:=Geometry3D.get_closest_points_between_segments(a,b,c,e)
	var delta:=closest[1]-closest[0]
	return absf(delta.y)<4.25 and delta.x*delta.x+delta.z*delta.z<GAP*GAP

func _record(matches:Array,a:float,b:float,c:float,e:float)->void:
	# Consecutive segment hits belong to one junction or shared alignment.
	# The other line may run in either direction, or visit this point twice.
	for k in range(matches.size()-1,-1,-1):
		var span:Vector4=matches[k]
		if a>span.y+12.:continue
		if c<=span.w+12. and e>=span.z-12.:
			matches[k]=Vector4(span.x,maxf(span.y,b),minf(span.z,c),maxf(span.w,e))
			return
	matches.append(Vector4(a,b,c,e))

func _find_crossings()->void:
	# Broad phase on short track pieces. The exact 3-D test keeps a bridge
	# independent of the line below. Self crossings have two separate visits.
	var bins:={}
	var markers:={}
	var order:=zones.keys()
	order.sort()
	for uid:int in order:
		var line:Dictionary=d.lines[uid]
		var hits:={}
		for i in range(1,line.path.size()):
			var a:Vector3=line.path[i-1]
			var b:Vector3=line.path[i]
			var mid:=(a+b)*.5
			var key:=Vector3i((mid/CELL).floor())
			for x in range(key.x-1,key.x+2):
				for z in range(key.z-1,key.z+2):
					for piece in bins.get(Vector2i(x,z),[]):
						var other:Dictionary=piece[0]
						var j:int=piece[1]
						if line.kind!="station" and other.kind!="station":continue
						if uid==other.id and line.offsets[i-1]-line.offsets[j]<19.:continue
						if mid.distance_squared_to(piece[2])>121.:continue
						if _conflict(a,b,other.path[j-1],other.path[j]):
							_record(hits.get_or_add(other.id,[]),line.offsets[i-1],line.offsets[i],other.offsets[j-1],other.offsets[j])
			bins.get_or_add(Vector2i(key.x,key.z),[]).append([line,i,mid])
		for peer:int in hits:
			for index in hits[peer].size():
				var span:Vector4=hits[peer][index]
				var code:="J%d/%d/%d"%[uid,peer,index]
				zones[uid].append({"code":code,"other":peer,"lo":span.x,"hi":span.y})
				zones[peer].append({"code":code,"other":uid,"lo":span.z,"hi":span.w})
		# Curving around the same physical post can put two centre lines
		# several metres apart. The routes still share that switch.
		for signal_id:int in line.signals:
			var at:float=line.signals[signal_id]
			# The same switch post can serve the parallel tracks. Their
			# approaches still conflict where the physical rails converge.
			var lane:int=line.get("siding",{}).get(signal_id,0)
			var users:Array=markers.get_or_add(Vector2i(signal_id,lane),[])
			for peer:int in users:
				var peer_at:float=d.lines[peer].signals[signal_id]
				var covered:=false
				for span:Vector4 in hits.get(peer,[]):
					if span.x<=at and at<=span.y and span.z<=peer_at and peer_at<=span.w:
						covered=true
						break
				if covered:continue
				var code:="S%d/%d/%d"%[signal_id,uid,peer]
				zones[uid].append({"code":code,"other":peer,"lo":at,"hi":at})
				zones[peer].append({"code":code,"other":uid,"lo":peer_at,"hi":peer_at})
			users.append(uid)

func _compile(line:Dictionary,back:bool)->Array:
	var blocks:=[]
	var junctions:=[]
	var entries:=[]
	if line.kind=="station":
		var origin:int=line.b if back else line.a
		var terminus:int=line.a if back else line.b
		# Parked rolling stock normally clears into sidings. A passenger
		# getting on or off retains the platform until the apron is safe.
		junctions.append({"enter":0.,"clear":5.+GUARD,"code":"P%d"%origin,"name":"Platform %d"%origin})
		junctions.append({"enter":line.length-5.-GUARD,"clear":line.length+GUARD,"code":"P%d"%terminus,"name":"Platform %d"%terminus})
		for mid in line.get("calls",[]):
			var center:float=line.length-mid.at if back else mid.at
			junctions.append({"enter":center-5.-GUARD,"clear":center+5.+GUARD,"code":"P%d"%mid.id,"name":"Platform %d"%mid.id})
		var count:int=line.blocks.size()-1
		var start:=0.
		for i in count:
			var idx:=count-i-1 if back else i
			var lo:float=line.length-line.blocks[idx+1] if back else line.blocks[idx]
			var hi:float=line.length-line.blocks[idx] if back else line.blocks[idx+1]
			var mark:=idx if back else idx-1
			var posted:bool=mark>=0 and mark<line.via.size()
			var path:bool=posted and d.stops[line.via[mark]].path
			if not path:start=maxf(0.,lo-GUARD)
			var code:="B%d/%d"%[line.id,idx]
			if posted:_signals.get_or_add(line.via[mark],[]).append(code)
			blocks.append({"enter":start,"clear":hi+GUARD,"code":code,"name":"Block %02d"%(idx+1),"path":path})
	for z:Dictionary in zones[line.id]:
		var lo:float=line.length-z.hi if back else z.lo
		var hi:float=line.length-z.lo if back else z.hi
		var approach:=maxf(0.,lo-GUARD)
		for block in blocks:
			if block.enter>approach:break
			if block.clear>=approach and (block.path or approach-block.enter<14.):
				approach=block.enter
				break
		junctions.append({"enter":approach,"clear":hi+GUARD,"code":z.code,"name":"Junction with line %d"%z.other})
	# Do not stop across a switch while requesting the exit block. Nearby
	# conflicting paths with no room to stand are one atomic reservation.
	junctions.sort_custom(func(a,b):return a.enter<b.enter)
	var begin:=-1.
	var finish:=-1.
	for zone in junctions:
		if zone.enter>finish+1. or begin<0.:begin=zone.enter
		finish=maxf(zone.clear,finish)
		zone.enter=begin
		for block in blocks:
			if block.enter>=begin and block.enter<finish+1.:block.enter=begin
		entries.append(zone)
	entries.append_array(blocks)
	entries.sort_custom(func(a,b):return a.enter<b.enter)
	var gates:=[]
	for entry in entries:
		if gates.is_empty() or gates[-1].at!=entry.enter:gates.append({"at":entry.enter,"parts":[]})
		gates[-1].parts.append(entry)
	return gates

static func _earlier(a:Dictionary,b:Dictionary)->bool:
	var first:float=a.get("waiting",INF)
	var other:float=b.get("waiting",INF)
	return first<other or (first==other and a.id<b.id)

func sync()->void:
	_owners.clear()
	_directions.clear()
	_queues.clear()
	for v:Dictionary in d.fleet.values():
		if v.line not in _gates:continue
		var line:Dictionary=d.lines[v.line]
		var moving:bool=v.mode in ["out","return"]
		var back:bool=v.mode in ["away","return"]
		if not moving:
			if line.kind=="station" and d.w.freight.train==v.id:
				_owners["P%d"%(line.b if back else line.a)]=v.id
			if v.has("waiting") and line.kind=="station" and (back or line.enabled):
				var pair:Array=_queues.get_or_add(v.line,[{},{}])
				if pair[int(back)].is_empty() or _earlier(v,pair[int(back)]):pair[int(back)]=v
			continue
		_directions.get_or_add(v.line,[0,0])[int(back)]=v.id
		var u:float=line.length-v.s if back else v.s
		# Older colonies did not store a reservation distance. Occupy at
		# least the part physically beneath the moving train on load.
		var permit:=maxf(float(v.get("permit",0.)),u-.0001)
		for gate in _gates[v.line][int(back)]:
			if gate.at>permit:break
			for claim in gate.parts:
				if u<claim.clear:_owners[claim.code]=v.id

func order()->Array:
	sync()
	var trains:=[]
	for v:Dictionary in d.fleet.values():
		if protects(v.line):trains.append(v)
	trains.sort_custom(_earlier)
	return trains

func owner(signal_id:int)->int:
	for code in _signals.get(signal_id,[]):
		if code in _owners:return _owners[code]
	return 0

func berth(stop_id:int)->int:
	return _owners.get("P%d"%stop_id,0)

func boarding_hold(v:Dictionary)->int:
	# Putting a passenger out of the siding and onto the only platform
	# would deadlock an incoming train on that single track.
	var line:Dictionary=d.lines[v.line]
	var back:bool=v.mode=="away"
	var apron:=berth(line.b if back else line.a)
	if apron and apron!=v.id:return apron
	return _directions.get(v.line,[0,0])[int(not back)]

func ahead(signal_id:int,v:Dictionary)->int:
	var line:Dictionary=d.lines[v.line]
	var mark:int=line.via.find(signal_id)
	if mark<0:return owner(signal_id)
	var block:=mark if v.mode=="return" else mark+1
	var holder:int=_owners.get("B%d/%d"%[line.id,block],0)
	if holder==v.id:return 0
	if holder:return holder
	var through:=owner(signal_id)
	return v.blocked if through==v.id else through

func hold(v:Dictionary,peer:int,why:String)->void:
	if not v.has("waiting"):v.waiting=d.time
	v.blocked=peer
	v.hold=why
	v.status="Signal hold · %s · #%d"%[why,peer]

func reset(v:Dictionary)->void:
	v.blocked=0
	v.erase("waiting")
	v.erase("hold")

func admit(line:Dictionary,v:Dictionary,back:bool)->bool:
	if line.kind=="station":
		var peer:int=_directions.get(line.id,[0,0])[int(not back)]
		if peer:
			hold(v,peer,"Oncoming")
			return false
		# Close admission to a convoy behind an older return request.
		# Existing trains drain first, then the oldest direction can go.
		var opposite:Dictionary=_queues.get(line.id,[{},{}])[int(not back)]
		if not opposite.is_empty() and _earlier(opposite,v):
			hold(v,opposite.id,"Direction change")
			return false
	v.permit=-1.
	if authority(line,v,back)<=.0001:return false
	_directions.get_or_add(line.id,[0,0])[int(back)]=v.id
	return true

func authority(line:Dictionary,v:Dictionary,back:bool)->float:
	# Return distance to the first denied gate, measured from vehicle centre.
	# Ask early enough to stop at it even on a full-speed approach.
	var u:float=line.length-v.s if back else v.s
	var request:float=u+v.speed*v.speed/(2.*BRAKE)+v.speed*.5+4.
	for gate in _gates[line.id][int(back)]:
		if gate.at>request:break
		if gate.at<=v.get("permit",-1.):continue
		for claim in gate.parts:
			var other:int=_owners.get(claim.code,0)
			if other and other!=v.id and u<claim.clear:
				hold(v,other,claim.name)
				return maxf(0.,gate.at-u)
		for claim in gate.parts:
			if u<claim.clear:_owners[claim.code]=v.id
		v.permit=gate.at
	reset(v)
	return maxf(0.,line.length-u)
