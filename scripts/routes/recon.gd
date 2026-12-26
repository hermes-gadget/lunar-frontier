extends RefCounted
## Advisory surface route. Search the live height field in short main-thread
## slices so that changes to nearby rocks and foundations need no copied map.
## A suggestion has no write access to the driven survey or freight dispatch.

const Region:=preload("res://scripts/world/region.gd")
const Clearance:=preload("res://scripts/routes/clearance.gd")
const STEP:=12.
const LIMIT:=2940.
const DIRECTIONS:=[Vector2i(0,-1),Vector2i(1,-1),Vector2i(1,0),Vector2i(1,1),
	Vector2i(0,1),Vector2i(-1,1),Vector2i(-1,0),Vector2i(-1,-1)]
const MAX_VISITS:=12200
const LANDMARKS:=6
const CHART_WIDTH:=751
const MISSING:=65535
const STRIDE:=LANDMARKS*2
const MAX_GRADE:=.42
# Match Kestrel. A passable centre line can still straddle a crater rim.
const TRACK_RADIUS:=1.545
const FINISH:=15.
const IDLE:=0
const SEARCH:=1
const REFINE:=2
const READY:=3
const NO_ROUTE:=4

var state:=IDLE
var start:=Vector2.ZERO
var destination:=Vector2.ZERO
var field:Region
var clearance:=Clearance.new()
var nodes:=PackedVector2Array()
var path:=PackedVector3Array()
var metres:=PackedFloat32Array()
var pace:=PackedFloat32Array()
var travel_time:=0.
var peak:=0.
var climb:=0.
var examined:=0
var _heap:=PackedVector3Array()
var _cost:Dictionary[Vector2i,float]={}
var _closed:Dictionary[Vector2i,bool]={}
var _parent:Dictionary[Vector2i,Vector2i]={}
var _resolution:=STEP
var _raw:=PackedVector2Array()
var _cursor:=0
var _start_offset:=0.
var _arrival_radius:=FINISH
var docking:=false
var _chart:=PackedByteArray()
var _goal_index:=0


func setup(terrain:Region,geology) -> void:
	field=terrain
	clearance.setup(geology)
	_chart=field.ranges


func cancel() -> void:
	state=IDLE
	nodes.clear()
	path.clear()
	metres.clear()
	pace.clear()
	travel_time=0.
	peak=0.
	climb=0.
	examined=0
	_prune()


func _prune() -> void:
	_heap.clear()
	_cost.clear()
	_closed.clear()
	_parent.clear()
	_raw.clear()
	_cursor=0


func begin(at:Vector2,goal:Vector2,obstacles:Array,dock:=false) -> void:
	cancel()
	docking=dock
	start=at
	destination=goal
	if not at.is_finite() or not goal.is_finite() or goal.abs()[goal.abs().max_axis_index()]>LIMIT:
		state=NO_ROUTE
		return
	clearance.buildings(obstacles)
	_goal_index=_offset(destination)
	# A settlement pin can be a landing stage or the centre of an occupied pad.
	var structure:=clearance.hit(destination,Vector2.UP)
	_arrival_radius=clampf(structure.half.length()+STEP,FINISH,30.) if structure else FINISH
	_start_offset=6. if clearance.hit(start,start.direction_to(destination)) else 0.
	_seed(STEP)


func _seed(step:float) -> void:
	_prune()
	_resolution=step
	_cost[Vector2i.ZERO]=0.
	_heap.append(Vector3.ZERO)
	state=SEARCH


func _push(key:Vector2i,score:float) -> void:
	var at:=_heap.size()
	_heap.append(Vector3.ZERO)
	while at:
		var parent:=(at-1)>>1
		if _heap[parent].z<=score:break
		_heap[at]=_heap[parent]
		at=parent
	_heap[at]=Vector3(key.x,key.y,score)


func _pop() -> Vector2i:
	var n:=_heap.size()-1
	var best:=Vector2i(int(_heap[0].x),int(_heap[0].y))
	var next:=_heap[n]
	_heap.resize(n)
	if not n:return best
	var at:=0
	while true:
		var child:=at*2+1
		if child>=n:break
		if child+1<n and _heap[child+1].z<_heap[child].z:child+=1
		if _heap[child].z>=next.z:break
		_heap[at]=_heap[child]
		at=child
	_heap[at]=next
	return best


static func _offset(p:Vector2) -> int:
	return ((roundi(p.y*.125)+375)*CHART_WIDTH+roundi(p.x*.125)+375)*STRIDE


func _estimate(p:Vector2) -> float:
	# Two points separated by a cliff can lie hundreds of metres apart by
	# road. The difference in their distances from a landmark estimates the
	# detour without making any assumptions about live changes to the road.
	var result:=p.distance_to(destination)
	if _chart.is_empty():return result
	var offset:=_offset(p)
	for i in LANDMARKS:
		var a:=_chart.decode_u16(offset+i*2)
		var b:=_chart.decode_u16(_goal_index+i*2)
		if a!=MISSING and b!=MISSING:result=maxf(result,absf(a-b))
	return result


func _surface(a:Vector2,b:Vector2,strict:=false) -> float:
	var d:=a.distance_to(b)
	if d<.01:return 0.
	var forward:=(b-a)/d
	var samples:=ceili(d/(1.4 if strict else 2.8))
	var scale:=1./samples
	var penalty:=0.
	var max_slope:=.39 if strict else MAX_GRADE
	var side:=forward.orthogonal()*TRACK_RADIUS
	var prior:=Vector2(field.height(a.x-side.x,a.y-side.y),field.height(a.x+side.x,a.y+side.y))
	var interval:=d*scale
	for i in range(1,samples+1):
		var at:=a.lerp(b,i*scale)
		var up:=field.up(at.x,at.y,1.75)
		var slope2:=1./(up.y*up.y)-1.
		if slope2>max_slope*max_slope:return INF
		var tyre:=Vector2(field.height(at.x-side.x,at.y-side.y),field.height(at.x+side.x,at.y+side.y))
		var grade:=(tyre-prior).abs()/interval
		var lip:=absf(field.height(at.x,at.y)-(tyre.x+tyre.y)*.5)
		if lip>.29 or maxf(grade.x,grade.y)>.45 or absf(tyre.x-tyre.y)>.95:return INF
		prior=tyre
		if (_start_offset<=0. or start.distance_squared_to(at)>_start_offset*_start_offset) and clearance.hit(at,forward):
			return INF
		# Prefer traverse lines along open benches. A grade of 20 percent
		# costs ~35% extra distance before the turn allowance.
		penalty+=slope2*(5.+92.*slope2)
	return d*(1.+penalty*scale)


func _point(key:Vector2i) -> Vector2:
	return start+Vector2(key)*_resolution


func _dock(at:Vector2,heading:Vector2) -> Vector2:
	# Two almost identical starts can put a 12 m search cell on opposite
	# sides of a building. Fit the final approach on the actual surface
	# inside transfer range, leaving room for the rover to brake and park.
	var delta:=at-destination
	if delta.length()<=10.6 and not clearance.hit(at,heading,true):return at
	for steps:float in [0.,1.,-1.,2.,-2.,3.,-3.,4.,-4.]:
		var turn:=delta.normalized().rotated(steps*.35)
		var target:=destination+turn*9.4
		var final:=at.direction_to(target)
		if heading.dot(final)<-.1 or clearance.hit(target,final,true):continue
		if _surface(at,target,true)<INF:return target
	return Vector2.INF


func _expand() -> void:
	if _heap.is_empty() or examined>=MAX_VISITS:
		# A small local obstacle may block every vertex at 12 m.
		if _resolution==STEP and examined<540:
			_seed(STEP*.5)
			return
		state=NO_ROUTE
		_prune()
		return
	var key:=_pop()
	if _closed.has(key):return
	_closed[key]=true
	examined+=1
	var p:=_point(key)
	var heading:=Vector2.ZERO
	if _parent.has(key):heading=Vector2(key-_parent[key]).normalized()
	var near:=p.distance_squared_to(destination)
	var stop:=Vector2.INF
	if docking and near<42.*42.:
		stop=_dock(p,heading if heading!=Vector2.ZERO else p.direction_to(destination))
	if stop.is_finite() or (not docking and near<=_arrival_radius*_arrival_radius):
		_raw.append(p)
		while _parent.has(key):
			key=_parent[key]
			_raw.append(_point(key))
		_raw.reverse()
		if docking:
			if p.distance_to(stop)>.1:_raw.append(stop)
		elif _surface(p,destination)<INF and p.distance_to(destination)>1.:_raw.append(destination)
		nodes.append(start)
		path.append(field.ground(start))
		metres.append(0.)
		state=REFINE
		return
	var expense:=_cost[key]
	for step:Vector2i in DIRECTIONS:
		var next:=key+step
		if _closed.has(next):continue
		var b:=_point(next)
		if absf(b.x)>LIMIT or absf(b.y)>LIMIT:continue
		var old:float=_cost.get(next,INF)
		if expense+p.distance_to(b)>=old:continue
		var bend:=1.-heading.dot(Vector2(step).normalized()) if heading!=Vector2.ZERO else 0.
		var value:=expense+_surface(p,b)+bend*_resolution*1.22
		if value>=old:continue
		_cost[next]=value
		_parent[next]=key
		_push(next,value+_estimate(b)*1.50)


func _extend() -> void:
	if _cursor>=_raw.size()-1:
		_pace_profile()
		state=READY
		_prune()
		return
	var a:=_raw[_cursor]
	var best:=_cursor+1
	# Pull the guide taut around a rock, keeping gentler terrain if the
	# direct cut is substantially steeper. Only a short window is tested.
	var limit:=mini(_cursor+10,_raw.size()-1)
	var cost:=0.
	for index in range(_cursor+1,limit+1):
		cost+=_surface(_raw[index-1],_raw[index])
	for index in range(limit,_cursor+1,-1):
		if _surface(a,_raw[index],true)<=cost*1.12:
			best=index
			break
		cost-=_surface(_raw[index-1],_raw[index])
	var b:=_raw[best]
	if best==_raw.size()-2 and _round_stop(a,b,_raw[-1]):
		_cursor=best+1
		return
	_record(a,b)
	_cursor=best


func _round_stop(a:Vector2,b:Vector2,c:Vector2) -> bool:
	# A survey cell on the far side of the goal can leave less than a
	# wheelbase for the final turn. Fit a tangent arc on both clear legs.
	var incoming:=a.direction_to(b)
	var outgoing:=b.direction_to(c)
	var bend:=incoming.angle_to(outgoing)
	if absf(bend)<deg_to_rad(60.) or absf(bend)>deg_to_rad(145.):return false
	var approach:=minf(a.distance_to(b),b.distance_to(c))
	var normal:=Vector2(-incoming.y,incoming.x)*signf(bend)
	var slices:=ceili(absf(bend)/deg_to_rad(18.))
	for radius:float in [11.,9.,7.5,6.2]:
		var run:=radius*tan(absf(bend)*.5)
		if run>approach-.65:continue
		var entry:=b-incoming*run
		var pivot:=entry+normal*radius
		var line:=PackedVector2Array([a,entry])
		for i in range(1,slices+1):
			line.append(pivot+(entry-pivot).rotated(bend*float(i)/slices))
		line.append(c)
		var clear:=true
		for i in line.size()-1:
			if is_inf(_surface(line[i],line[i+1],true)):
				clear=false
				break
		if not clear:continue
		for i in line.size()-1:_record(line[i],line[i+1])
		return true
	return false


func _record(a:Vector2,b:Vector2) -> void:
	var n:=ceili(a.distance_to(b)/3.)
	var bend:=0.
	if nodes.size()>1:
		bend=absf(nodes[-2].direction_to(a).angle_to(a.direction_to(b)))
	for j in range(1,n+1):
		var p:=a.lerp(b,float(j)/n)
		var v:=field.ground(p)
		var prev:=path[-1]
		var d:=prev.distance_to(v)
		var grade:=absf(v.y-prev.y)/maxf(.01,p.distance_to(Vector2(prev.x,prev.z)))
		peak=maxf(peak,grade)
		climb+=maxf(0.,v.y-prev.y)
		metres.append(metres[-1]+d)
		travel_time+=d/(8.2*(1.-minf(grade*1.25,.55)))
		path.append(v)
	travel_time+=bend*4.
	nodes.append(b)


func _pace_profile() -> void:
	# Lunar braking distance matters most when a descent ends at a bend.
	# Spread each corner across the length of the wheelbase, then propagate
	# the required braking uphill. These are cues, never steering commands.
	pace.resize(path.size())
	pace.fill(9.)
	if path.size()<2:return
	pace[-1]=1.8
	for i in range(1,path.size()-1):
		var a:=path[i]-path[i-1]
		var b:=path[i+1]-path[i]
		var bend:=absf(Vector2(a.x,a.z).angle_to(Vector2(b.x,b.z)))
		if bend<.16:continue
		var radius:=clampf(7.4/bend,5.8,48.)
		var safe:=clampf(sqrt(.87*radius),2.25,6.2)
		for j in range(maxi(0,i-1),mini(pace.size(),i+3)):pace[j]=minf(pace[j],safe)
	for i in range(pace.size()-2,-1,-1):
		var metres_left:=maxf(.01,metres[i+1]-metres[i])
		var grade:=(path[i+1].y-path[i].y)/metres_left
		var brake:=clampf(.73+grade*1.62,.26,1.12)
		pace[i]=minf(pace[i],sqrt(2.*metres_left*brake+pace[i+1]*pace[i+1]))


func pending() -> bool:
	return state in [SEARCH,REFINE]


func advance(budget_us:=1750) -> void:
	if not pending():return
	var until:=Time.get_ticks_usec()+budget_us
	while true:
		if state==SEARCH:_expand()
		elif state==REFINE:_extend()
		else:break
		if Time.get_ticks_usec()>=until:break


func total() -> float:
	return metres[-1] if metres.size() else 0.


func consumption(kg:float) -> float:
	# The 3.65 km ridge trial consumed 1.73 kWh while coasting between
	# throttle pulses. Budget a 50% duty cycle, extra uphill demand and
	# one charge equivalent for the pilot's auxiliaries throughout the trip.
	var effort:=clampf(.50+.32*climb/maxf(1.,total()),.50,.68)
	return (.84*travel_time+effort*(12.*travel_time+total()*1.50)*(1.+kg*.00036))/3600.
