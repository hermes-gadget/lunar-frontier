extends RefCounted
## C16 solar dynamic power block. All thermal quantities below are measured
## as electricity recoverable at the alternator, before cable losses.
## One set of mirrors feeds one engine. Direct light and recovered heat
## share its 16 kW limit. There is no electrical path into the heat store.
const CENTER:=Vector3(0.,6.86,0.)
const RING:=3.28
const RATING:=16.
const CLEAR:=18.5
const CAPACITY:=1.4
const PREHEAT:=9.5
const EFFICIENCY:=.92
const LEAK:=.06


static func commission(u:Dictionary) -> void:
	u.hot_kwh=0.
	u.heat_first=false
	u.draw_kw=0.
	u.capture_kw=0.
	u.aperture=0.


static func valid(u:Dictionary) -> bool:
	var heat:Variant=u.get("hot_kwh")
	return heat is float and is_finite(heat) and heat>=0. and heat<=CAPACITY and u.get("heat_first") is bool


static func inspect(point:Vector3,ray:Vector3,id:int,blocked:Callable) -> Dictionary:
	# The hub represents a quarter of the mirror. Sample the other six
	# equal sectors on an outer ring perpendicular to the optical axis.
	# A ridge can uncover the crown before it clears the power cabinet.
	var right:=ray.cross(Vector3.UP).normalized()
	if right.length_squared()<.01:right=Vector3.RIGHT
	var up:=right.cross(ray)
	var origin:=point+CENTER
	var weight:=0
	var most:=""
	var tally:={}
	for i in 7:
		var angle:=PI*.5+i*(TAU/6.)
		var pos:=origin
		var area:=2 if i==0 else 1
		if i:pos+=(right*cos(angle)+up*sin(angle))*RING
		var why:String=blocked.call(pos,ray,id)
		if why.is_empty():weight+=area
		else:
			tally[why]=tally.get(why,0)+area
			if tally[why]>tally.get(most,0):most=why
	return {"aperture":weight*.125,"kw":CLEAR*weight*.125,"reason":most}


static func illuminate(u:Dictionary,ray:Vector3,blocked:Callable) -> void:
	var reading:=inspect(u.position,ray,u.id,blocked)
	u.sun_kw=reading.kw
	u.light_note=reading.reason
	u.aperture=reading.aperture


static func _room(u:Dictionary,hours:float) -> float:
	return maxf(0.,CAPACITY-u.hot_kwh)/(maxf(hours,.00000001)*EFFICIENCY)


static func start(u:Dictionary,online:bool,dt:float) -> float:
	var h:=dt/3600.
	u.powered=online
	u.hot_kwh=maxf(0.,u.hot_kwh-h*LEAK)
	u.limit=0.
	u.flex_kw=0.
	u.flow=0.
	u.capture_kw=0.
	u.draw_kw=0.
	u.running=false
	if not online:return 0.
	var daylight:float=u.sun_kw
	# In advance of shadow the operator can divert up to 9.5 kW of
	# collection. Stop diverting as soon as the tank has been filled.
	var head:=minf(PREHEAT,_room(u,h)) if u.heat_first else 0.
	u.flow=clampf(daylight-head,0.,RATING)
	# Heat first can defer battery charging and let firm sources take the
	# load. Reclaim diverted sunlight before shedding a live load at dawn.
	u.flex_kw=minf(daylight,RATING)-u.flow
	u.limit=minf(maxf(0.,RATING-daylight),u.hot_kwh/maxf(h,.00000001))
	return u.flow


static func direct(u:Dictionary,shortage:float) -> float:
	var redirected:=clampf(shortage,0.,u.flex_kw)
	u.flow+=redirected
	u.flex_kw-=redirected
	return redirected


static func discharge(u:Dictionary,shortage:float,dt:float) -> float:
	u.draw_kw=clampf(shortage,0.,u.limit)
	u.hot_kwh=maxf(0.,u.hot_kwh-u.draw_kw*dt/3600.)
	u.flow+=u.draw_kw
	return u.draw_kw


static func finish(u:Dictionary,spilled:float,dt:float) -> float:
	# Prefer useful electricity. Collection above the engine rating plus
	# any share of output that would otherwise go unused can heat the core.
	if not u.powered:return 0.
	var diverted:=0.
	if u.draw_kw<=0.:
		var h:=dt/3600.
		var free:=maxf(0.,u.sun_kw-u.flow)
		var rejected:=clampf(spilled,0.,u.flow)
		var store:=minf(_room(u,h),free+rejected)
		diverted=clampf(store-free,0.,rejected)
		u.flow-=diverted
		u.capture_kw=store*EFFICIENCY
		u.hot_kwh=minf(CAPACITY,u.hot_kwh+u.capture_kw*h)
	u.running=u.flow>.000001
	if u.running:u.shaft+=dt*u.flow/RATING
	return diverted


static func condition(u:Dictionary) -> String:
	if u.draw_kw>.001:return "heat_out"
	if u.aperture>0.:return "heat_in" if u.capture_kw>.001 else "generating"
	return "standby" if u.hot_kwh>.0001 else "shadow"
