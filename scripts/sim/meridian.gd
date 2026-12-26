extends RefCounted
## One satellite time-shares an optical downlink across the entire district.
## The day and the orbit each use their own compressed game time. Angles and
## range come from spherical geometry in the local tangent frame.
const RADIUS:=1737400.
const ALTITUDE:=300000.
const PERIOD:=720.
const PEAK_AT:=120.
const CROSS:=.059
const ALONG:=Vector3(.8,0.,-.6)
const ACROSS:=Vector3(.6,0.,.8)
const HEAD:=Vector3(0.,4.78,0.)
const LOW:=PI/12.
const WAKE:=PI/36.
const MIN_FIX:=7.5
const LINK_KW:=28.
const HEAD_KW:=16.
const OFF:=0
const SEEK:=1
const LINK:=2


static func position(time:float) -> Vector3:
	var omega:=TAU*fposmod(time-PEAK_AT,PERIOD)/PERIOD
	var zenith:=Vector3.UP*cos(CROSS)+ACROSS*sin(CROSS)
	return (zenith*cos(omega)+ALONG*sin(omega))*(RADIUS+ALTITUDE)-Vector3.UP*RADIUS


static func from_head(point:Vector3,time:float) -> Vector3:
	return position(time)-(point+HEAD)


static func elevation(point:Vector3,time:float) -> float:
	return asin(clampf(from_head(point,time).normalized().y,-1.,1.))


static func _event(point:Vector3,peak:float,sign_side:float) -> float:
	var lo:=0.
	var hi:=.17*PERIOD
	for _n in 14:
		var sec:=(lo+hi)*.5
		if elevation(point,peak+sign_side*sec)>LOW:lo=sec
		else:hi=sec
	return peak+sign_side*(lo+hi)*.5


static func window(point:Vector3,now:float) -> Dictionary:
	var peak:=PEAK_AT+PERIOD*floorf((now-PEAK_AT)/PERIOD+.5)
	var end:=_event(point,peak,1.)
	if end<=now:
		peak+=PERIOD
		end+=PERIOD
	var start:=_event(point,peak,-1.)
	return {"start":start,"end":end,"peak":peak,"open":now>=start,"duration":end-start,
		"remaining":maxf(0.,end-now),"until":maxf(0.,start-now)}


static func budget(vec:Vector3) -> float:
	# Angular spot growth reduces capture on both ends of the pass. The
	# station's converter and the orbital bus each have a finite rating.
	var km2:=vec.length_squared()*.000001
	return LINK_KW*clampf(1.42/(1.+km2/247000.),0.,1.)


static func status_label(u:Dictionary) -> String:
	if not u.enabled:return "Isolated"
	if u.deploy>0.:return "Deploying"
	if u.get("blind","")!="":return "View blocked"
	match u.get("link",OFF):
		LINK:return "Receiving"
		SEEK:return "Acquiring"
	return "Between passes"


static func _eligible(u:Dictionary,elapsed:float) -> bool:
	return u.enabled and not u.get("fault",false) and u.get("deploy",0.)<=elapsed


static func distribute(sites:Array,now:float,obstruction:Callable,elapsed:float=0.,write:=false,commissions=null) -> Dictionary:
	var active:={}
	if sites.is_empty():return active
	var relay:=position(now)
	var weight:=0.
	for u:Dictionary in sites:
		var offset:Vector3=relay-(u.position+HEAD)
		var ray:=offset.normalized()
		var visible:=_eligible(u,elapsed) and ray.y>=sin(WAKE)
		var score:=0.
		var state:=OFF
		var reason:=""
		if visible:
			# A small local buffer can wake tracking before a power link.
			# It cannot feed anything else. Allow a full acquisition delay
			# after the receiver clears deployment or its isolator reopens.
			state=SEEK
			var wait:float=u.get("acquire",0.)+u.get("deploy",0.)
			if ray.y>=sin(LOW) and elapsed>=wait:
				reason=obstruction.call(u.position+HEAD,ray,u.id)
				if reason=="":
					state=LINK
					score=2. if u.get("priority_beam",false) else 1.
					active[u.id]={"kw":0.,"weight":score,"limit":budget(offset)}
					weight+=score
		if write:
			u.link=state
			u.blind=reason
			u.optical_kw=0.
			u.recovered_kw=0.
			u.channels=0
	if weight>0.:
		for signal_data:Dictionary in active.values():
			signal_data.kw=minf(HEAD_KW,signal_data.limit*signal_data.weight/weight)
		if commissions:commissions.rebalance(active,HEAD_KW)
		if write:
			for u:Dictionary in sites:
				if not active.has(u.id):continue
				u.optical_kw=active[u.id].kw
				u.recovered_kw=active[u.id].get("extra",0.)
				u.channels=active.size()
	return active
