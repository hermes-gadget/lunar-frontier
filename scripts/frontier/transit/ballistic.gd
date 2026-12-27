extends RefCounted
## Skipjack. Metres, kilograms, seconds and kJ. Vertical liftoff and landing
## transition to a canted burn on either side of a gravity-only coast.
## A flight is reversible, so the loaded abort is the worst-case reserve.
const G:=1.62
const DRY_KG:=72.
const EXHAUST:=3880. # effective exhaust velocity for this small hydrolox motor
const PAIR_KG:=4.5 # catalogue parcel of LOX (4 kg) plus LH2 (0.5 kg)
const RADIUS:=2.05
const CHARGE_EFF:=.9
const FEED_KW:=3.2

static func _curve(a:Vector3,b:Vector3,height:float)->Dictionary:
	var delta:=(b-a).slide(Vector3.UP)
	var extent:=delta.length()
	var burn:=.35*sqrt(height)
	var coast:=sqrt(burn*burn+8.*height/G)-burn
	var vertical:=burn*.34
	var angled:=burn-vertical
	var vx:=extent/(coast+angled)
	var vy:=.5*G*coast
	var rise:=(b.y-a.y)/(burn+coast)
	var speed_a:=vy+rise
	var speed_b:=vy-rise
	var ax:=vx/angled
	var ay:=speed_a/burn
	var by:=speed_b/burn
	var apex:=a.y+.21+.5*speed_a*(burn+speed_a/G)
	var dv:=vertical*(2.*G+ay+by)+angled*(Vector2(ax,ay+G).length()+Vector2(ax,by+G).length())
	return {"a":a+Vector3.UP*.21,"b":b+Vector3.UP*.21,"axis":delta/extent,"span":extent,
		"vx":vx,"vy":speed_a,"ax":ax,"ay":ay,"by":by,"vertical":vertical,"burn":burn,
		"coast":coast,"duration":coast+2.*burn,"peak":apex,"peak_at":burn+speed_a/G,
		"side":.5*vx*angled,"dv":dv*1.06+1.5}

static func position(c:Dictionary,t:float)->Vector3:
	if t<c.burn:
		var side:=maxf(0.,t-c.vertical)
		return c.a+c.axis*(.5*c.ax*side*side)+Vector3.UP*(.5*c.ay*t*t)
	if t>c.duration-c.burn:
		var end:float=c.duration-t
		var side:=maxf(0.,end-c.vertical)
		return c.b-c.axis*(.5*c.ax*side*side)+Vector3.UP*(.5*c.by*end*end)
	var free:float=t-c.burn
	return c.a+c.axis*(c.side+c.vx*free)+Vector3.UP*(c.vy*(.5*c.burn+free)-.5*G*free*free)

static func velocity(c:Dictionary,t:float)->Vector3:
	if t<c.burn:return c.axis*c.ax*maxf(0.,t-c.vertical)+Vector3.UP*c.ay*t
	if t>c.duration-c.burn:
		var end:float=c.duration-t
		return c.axis*c.ax*maxf(0.,end-c.vertical)-Vector3.UP*c.by*end
	return c.axis*c.vx+Vector3.UP*(c.vy-G*(t-c.burn))

static func attitude(c:Dictionary,t:float)->Basis:
	# Slew during pitch-over. The four bells stay attached to the hull
	# while the vehicle squares up for the final vertical descent.
	var far_end:bool=t>c.duration*.5
	var s:float=c.duration-t if far_end else t
	var tilt:=atan2(c.ax,G+(c.by if far_end else c.ay))
	var blend:=minf(.4,c.vertical*.48)
	tilt*=smoothstep(c.vertical-blend,c.vertical+blend,s)*(1.-smoothstep(c.burn,c.burn+minf(2.,c.coast*.21),s))
	var axis:Vector3=c.axis
	return Basis(Vector3.UP.cross(axis),-tilt if far_end else tilt)*Basis.looking_at(axis)

static func fuel(c:Dictionary,payload:float)->Dictionary:
	# Integrate the powered intervals, including gravity losses, for both
	# legs. Allow six percent steering margin and final centre corrections.
	var kg:=(DRY_KG+payload)*(exp(2.*c.dv/EXHAUST)-1.)
	var pairs:=maxi(1,ceili(kg/PAIR_KG))
	# Electrical work covers tank conditioning, cargo transfer, avionics
	# and controls for both legs. The rocket itself uses chemical work.
	var kj:float=14.+6.2*pairs+.035*payload+2.*c.duration*.18
	return {"pairs":pairs,"kg":kg,"payload":payload,"kj":kj,"grid_kj":kj/CHARGE_EFF}

static func _at_distance(c:Dictionary,x:float)->float:
	if x<=.0:return 0.
	if x>=c.span:return c.duration
	if x<=c.side:return c.vertical+sqrt(2.*x/c.ax)
	if x>=c.span-c.side:return c.duration-c.vertical-sqrt(2.*(c.span-x)/c.ax)
	return c.burn+(x-c.side)/c.vx

static func overlaps(c:Dictionary,zone:AABB)->bool:
	# Clip horizontally first. The vertical path is monotone either side
	# of its apex, including the vertical segments at both pads.
	var lower:=zone.position-Vector3.ONE*RADIUS
	var upper:=zone.end+Vector3.ONE*RADIUS
	# Keep the last sixteen metres above each pad available for a
	# vertical landing correction as well as the nominal descent path.
	for pad:Vector3 in [c.a,c.b]:
		if pad.x<lower.x or pad.x>upper.x or pad.z<lower.z or pad.z>upper.z:continue
		if zone.end.y>pad.y-.8 and zone.position.y<pad.y+16.:return true
	var lo:=0.
	var hi:float=c.span
	for n in [0,2]:
		var k:float=c.axis[n]
		var zero:float=c.a[n]
		if absf(k)<.0000001:
			if zero<lower[n] or zero>upper[n]:return false
			continue
		var x:float=(lower[n]-zero)/k
		var y:float=(upper[n]-zero)/k
		lo=maxf(lo,minf(x,y))
		hi=minf(hi,maxf(x,y))
		if hi<lo:return false
	var first:=_at_distance(c,lo)
	var last:=_at_distance(c,hi)
	var y0:=position(c,first).y
	var y1:=position(c,last).y
	var peak:float=c.peak if first<c.peak_at and last>c.peak_at else maxf(y0,y1)
	return zone.end.y>=minf(y0,y1)-1.55 and zone.position.y<=peak+3.25

static func shared(c:Dictionary,peer:Dictionary)->bool:
	var a:Vector3=c.a.slide(Vector3.UP)
	var b:Vector3=c.b.slide(Vector3.UP)
	var p:Vector3=peer.a.slide(Vector3.UP)
	var q:Vector3=peer.b.slide(Vector3.UP)
	var close:=Geometry3D.get_closest_points_between_segments(a,b,p,q)
	if close[0].distance_to(close[1])>6.:return false
	if absf(c.axis.dot(peer.axis))>.96:return true
	# Test the tighter of the two projected paths near the crossing.
	var x:=a.distance_to(close[0])
	var z:=p.distance_to(close[1])
	var window:=minf(24.,7./maxf(.25,c.axis.cross(peer.axis).length()))
	var a0:=position(c,_at_distance(c,x-window)).y
	var a1:=position(c,_at_distance(c,x+window)).y
	var b0:=position(peer,_at_distance(peer,z-window)).y
	var b1:=position(peer,_at_distance(peer,z+window)).y
	return minf(a0,a1)<=maxf(b0,b1)+7. and minf(b0,b1)<=maxf(a0,a1)+7.


static func _obstacles(w,start:int,finish:int)->Array:
	var obstacles:=[]
	for site:Dictionary in w.works.sites.values():
		if site.id==start or site.id==finish:continue
		var box:AABB
		if site.kind in w.works.cards:box=w.works.box(site)
		else:
			var size:Vector3=w.net.cards.get(site.kind,{}).get("size",Vector3.ONE)
			box=AABB(site.pos-Vector3(size.x,0.,size.z)*.5,size)
		obstacles.append([box,"installation %d"%site.id])
	return obstacles

static func _touches(c:Dictionary,a:Vector3,b:Vector3,r:float,up:float)->bool:
	var zone:=AABB(a,Vector3.ZERO).expand(b)
	zone.size.y+=up
	if not overlaps(c,zone.grow(r)):return false
	# Long diagonal wires cannot be replaced by one enormous bounding box.
	if a.distance_squared_to(b)<.49:return true
	var mid:=(a+b)*.5
	return _touches(c,a,mid,r,up) or _touches(c,mid,b,r,up)

static func cuts(c:Dictionary,line:Dictionary)->bool:
	var land:bool=line.kind in ["station","terminal"]
	var r:=1.97 if land else .10 if line.kind=="power" else .35
	for i in range(1,line.path.size()):
		if _touches(c,line.path[i-1],line.path[i],r,1.4 if land else 0.):return true
	return false

static func plan(w,origin:Dictionary,target:Dictionary,traffic:Dictionary={})->Dictionary:
	var a:Vector3=origin.pos
	var b:Vector3=target.pos
	var axis:=(b-a).slide(Vector3.UP)
	var span:=axis.length()
	if span<48.:return {"error":"Space launch pads at least 48 m apart horizontally"}
	for pad in [origin,target]:
		if w.geo.height(pad.pos.x,pad.pos.z)>pad.pos.y+.5:
			return {"error":"Open the sky over pad %d"%pad.id}
	axis/=span
	var side:=axis.cross(Vector3.UP)*1.57
	var terrain:=PackedVector2Array()
	var x:=2.65
	while x<span-2.6:
		var pt:=a+axis*x
		var ground:float=maxf(w.geo.height(pt.x,pt.z),maxf(w.geo.height(pt.x+side.x,pt.z+side.z),w.geo.height(pt.x-side.x,pt.z-side.z)))
		terrain.append(Vector2(x,ground))
		x+=.8 if minf(x,span-x)<70. else 3.
	var obstacles:=_obstacles(w,origin.id,target.id)
	var routes:Array=w.net.links.values()
	for line:Dictionary in traffic.values():
		if line.kind!="hopper":routes.append(line)
	var height:=maxf(20.,maxf(span*.21,absf(b.y-a.y)*.72))
	var reason:="Too much rise between pads"
	var course:={}
	var limit:=span*.68+42.
	while height<=limit:
		var c:=_curve(a,b,height)
		var clear:=true
		for sample in terrain:
			var high:=_at_distance(c,sample.x-1.55 if sample.x<span*.5 else sample.x+1.55)
			if position(c,high).y<sample.y+2.:
				var spot:=a+axis*sample.x
				reason="Terrain near E%.0f N%.0f"%[spot.x,-spot.z]
				clear=false
				break
		if clear:
			for block in obstacles:
				if overlaps(c,block[0]):
					reason="Clear "+block[1]
					clear=false
					break
		if clear:
			for line in routes:
				if cuts(c,line):
					reason=("Move route %d" if line.kind in ["terminal","station"] else "Reroute connection %d")%line.id
					clear=false
					break
		if clear:
			course=c
			break
		if height==limit:break
		height=minf(height*1.32,limit)
	if course.is_empty():return {"error":reason+" · move a pad or clear the launch corridor"}
	var path:=PackedVector3Array()
	var n:=maxi(64,ceili(span/12.))
	for j in n+1:path.append(position(course,course.duration*j/n))
	return {"path":path,"duration":course.duration,"ballistic":course}
