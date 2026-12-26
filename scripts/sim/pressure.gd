class_name PressureSystem
extends RefCounted
## Local door controllers run on a hand-pumped reserve even when their feed
## has failed. Wearers near either sill keep that hatch from closing.
const OUTER := -8.42
const INNER := -4.82
const SAFE := .92
const REAR := 4.75


static func prime(u: Dictionary) -> void:
	if u.has("lock"): return
	u.lock={"inner":0.,"outer":0.,"rear":0.,"chamber":0.,"request":0,
		"hold":0.,"from":0,"backup":180. if u.position.length()<42. else 0.}


static func step_room(u: Dictionary, dt: float) -> void:
	prime(u)
	if u.deploy>0.: return
	if u.powered:
		u.pressure=minf(1.,u.pressure+dt*.084)
		if u.position.length()<42.: u.lock.backup=minf(180.,u.lock.backup+dt*.6)
	elif u.enabled and u.lock.backup>0.:
		# Shearwater can protect the seal while an engineer goes outside
		# to repair a cable. It never supplies industry through the bus.
		u.lock.backup=maxf(0.,u.lock.backup-dt)
		u.pressure=minf(1.,u.pressure+dt*.022)
	else:
		u.pressure=maxf(0.,u.pressure-dt*.0029)


static func cycle(u: Dictionary, feet: Vector3, connected: bool, dt: float, crew_open := false, passenger := INF) -> String:
	prime(u)
	var c: Dictionary=u.lock
	var speed := 2.03 if u.powered or c.backup>0. else 1.13
	var near: bool = absf(feet.x)<1.34 and feet.y>-.12 and feet.y<3.64 and u.deploy<=0.
	var opening := connected and (crew_open or (near and absf(feet.z-REAR)<2.58))
	c.rear=move_toward(c.rear,float(opening),dt*speed)
	if u.kind=="gallery":
		# Match the shorter G01 lock to the established interlock zones.
		# Its door sills are 2.76 m apart, centred at local Z -2.22 m.
		feet.z=(feet.z+2.22)*((INNER-OUTER)/2.76)+(OUTER+INNER)*.5
	elif u.kind!="hearth":return ""
	var previous: int = c.request
	var room := near and feet.z>-11.1 and feet.z<-2.5
	if not room:
		c.request=0
		c.from=0
	elif feet.z<OUTER+.78:
		c.request=-1
		c.from=-1
	elif feet.z>INNER-.78:
		c.request=1
		c.from=1
	elif c.from==-1 and feet.z>OUTER+1.49: c.request=1
	elif c.from==1 and feet.z<INNER-1.49: c.request=-1
	elif c.request==0: c.request=1 if feet.z>(OUTER+INNER)*.5 else -1
	# An inbound specialist uses the other side of the same lock. Hold
	# either door until both people are clear of that sill. When both are
	# in the chamber the arriving passenger gets the first inner cycle.
	if passenger>=-11.1 and passenger<=-3.48:
		var player_at_sill:=room and minf(absf(feet.z-OUTER),absf(feet.z-INNER))<.76
		var crew_at_sill:=minf(absf(passenger-OUTER),absf(passenger-INNER))<.71
		var inbound:=1 if passenger>=-6.77 else -1
		var in_chamber:=passenger>OUTER+.69 or not room
		if crew_at_sill and (c.inner>0. if inbound==1 else c.outer>0.):
			c.request=inbound
		elif not player_at_sill and in_chamber:c.request=inbound
	if c.request!=previous: c.hold=.13
	if (c.request==1 and c.inner>0.) or (c.request==-1 and c.outer>0.): c.hold=0.
	if c.request!=-1: c.outer=move_toward(c.outer,0.,speed*dt)
	if c.request!=1: c.inner=move_toward(c.inner,0.,speed*dt)
	# During initial pressurisation the station may still be gaining
	# pressure after the hatch opens. Both volumes now share the air.
	if c.inner>0.:c.chamber=u.pressure
	if c.inner==0. and c.outer==0.:
		c.hold=maxf(0.,c.hold-dt)
		if c.hold==0.:
			var target: float=u.pressure if c.request==1 else 0.
			c.chamber=move_toward(c.chamber,target,speed*dt*.49)
	if c.request==-1 and c.inner==0. and c.chamber<.01 and c.hold==0.:
		c.outer=move_toward(c.outer,1.,speed*dt)
	elif c.request==1 and c.outer==0. and (c.chamber>=u.pressure-.01 or c.inner>0.) and c.hold==0.:
		c.inner=move_toward(c.inner,1.,speed*dt)
	if not room: return ""
	if c.request==1:
		if c.outer>.001: return "Sealing outer hatch"
		if c.inner==0.: return "Equalising lock   %d%%" % roundi(c.chamber*100.)
		if c.inner<SAFE: return "Opening inner hatch"
	elif c.request==-1:
		if c.inner>.001: return "Sealing inner hatch"
		if c.outer==0.: return "Recovering air   %d%%" % roundi(c.chamber*100.)
		if c.outer<SAFE: return "Opening outer hatch"
	return ""
