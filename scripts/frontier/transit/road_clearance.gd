extends RefCounted
## A recorded route can end right under the rover that surveyed it.
## Inspect the same 3-D path the hauler follows, even at a remote stop
## with no rendered vehicles. The result is distance along the road.
const Profile:=preload("res://scripts/frontier/transit/profile.gd")
const HAULER:=Vector3(3.76,2.76,7.44)
const CAB:=AABB(Vector3(-1.89,0.,-2.98),Vector3(3.78,3.04,6.02))
const APRON:=16.
const BRAKE:=1.1
const GAP:=.75
const STEP:=.4
const MARGIN:=.23
const RANGE:=10.

static func shape(pose:Transform3D,bounds:AABB,name:String)->Dictionary:
	return {"centre":pose*bounds.get_center(),"axes":pose.basis,"half":bounds.size*.5,"name":name}

static func _extent(axis:Vector3,basis:Basis,half:Vector3)->float:
	return absf(axis.dot(basis.x))*half.x+absf(axis.dot(basis.y))*half.y+absf(axis.dot(basis.z))*half.z

static func touches(pose:Transform3D,obstacle:Dictionary)->bool:
	var a:=pose.basis
	var b:Basis=obstacle.axes
	var delta:Vector3=obstacle.centre-(pose.origin+a.y*1.54)
	var ha:=HAULER*.5
	var hb:Vector3=obstacle.half
	# Reject separated road and deck levels as well as left/right misses.
	# For the few close pairs, test edge planes on a banked or angled road.
	for axis:Vector3 in [a.x,a.z,a.y,b.x,b.z,b.y]:
		if absf(axis.dot(delta))>_extent(axis,a,ha)+_extent(axis,b,hb)+MARGIN:return false
	for i in 3:
		for j in 3:
			var axis:=a[i].cross(b[j])
			if axis.length_squared()<.00001:continue
			axis=axis.normalized()
			if absf(axis.dot(delta))>_extent(axis,a,ha)+_extent(axis,b,hb)+MARGIN:return false
	return true

static func ahead(line:Dictionary,s:float,back:bool,reach:float,obstacles:Array)->Dictionary:
	if not obstacles or line.kind!="terminal":return {}
	var span:=minf(reach,s if back else line.length-s)
	var sign:=-1. if back else 1.
	var offset:=0.
	var prior:=0.
	while true:
		var at:=clampf(s+offset*sign,0.,line.length)
		var p:=Profile.sample(line,at)
		var step:=INF
		for item:Dictionary in obstacles:
			# Arc length bounds the maximum displacement. Skip distant
			# stretches in one operation, even on multi-kilometre routes.
			var separation:=p.distance_to(item.centre)-RANGE
			step=minf(step,separation)
			if separation>0.:continue
			if touches(Profile.pose(line,{"s":at}),item):
				# Lock the stop to a point on the road. Using the first
				# sample alone moves the stop by up to STEP on every tick.
				var lo:=prior
				var hi:=offset
				for i in 13:
					var mid:=(lo+hi)*.5
					if touches(Profile.pose(line,{"s":s+mid*sign}),item):hi=mid
					else:lo=mid
				return {"name":item.name,"distance":maxf(0.,lo-GAP),"at":s+lo*sign}
		if offset>=span or offset+step>span:break
		prior=offset
		offset=minf(span,offset+maxf(STEP,step))
	return {}

static func horizon(speed:float,dt:float)->float:
	return maxf(APRON,speed*speed/(2.*BRAKE)+speed*dt*2.+GAP+3.)

static func safe_speed(distance:float,dt:float)->float:
	# Leave one tick of reaction distance before a stop. The movement
	# clamp still covers a suddenly occupied crossing within this tick.
	var reaction:=BRAKE*dt
	return maxf(0.,sqrt(reaction*reaction+2.*BRAKE*maxf(0.,distance))-reaction)
