extends RefCounted
## Field warnings share the grid's flare clock. The exposure meter measures
## suit stress, not medical dose. A warned player can reverse every fault.
const Grid:=preload("res://scripts/frontier/industry/grid.gd")
const Parts:=preload("res://scripts/frontier/range/reliefs.gd")
var exposure:=0.
var thermal:=0.
var shake:=0.
var unstable:=-1
var temp:=0.
var sun:=0.
var sheltered:=false
var next:=0.
var trouble:=""
var car_sun:=0.
var alarm:=""
var second:=0.

static func sky(w)->String:
	var wait:float=w.net.event_in()
	if wait==0.:
		var left:float=Grid.EVENT_AT+Grid.EVENT_DURATION-fposmod(w.net.clock,Grid.CYCLE)
		return "Solar event    /    %d s to clear"%ceili(left)
	return "Solar event in %d min %02d s"%[int(wait/60.),int(wait)%60]

func _read(r)->void:
	var w=r.w
	var p:Vector3=w.actor.position
	unstable=r.story.nearest(p,17.,true)
	if unstable!=-1 and (not r.story.unstable(unstable) or r.braced(unstable)):unstable=-1
	var rock:float=w.geo.height(p.x,p.z)-p.y
	sun=0. if rock>2. else clampf(w.sunlight(p+Vector3.UP*1.5),0.,1.)
	if r.car:
		var point:Vector3=r.car.p
		car_sun=0. if w.geo.height(point.x,point.z)>point.y+4. else clampf(w.sunlight(point+Vector3.UP*4.),0.,1.)
	# In a vacuum the suit has no ambient air temperature. This is the
	# exposed regolith temperature the radiator and feet are looking at.
	var cold:float=clampf((-p.y-25.)/85.,0.,1.)
	temp=lerpf(-144.-54.*cold,32.+maxf(0.,p.y*.046),sun)
	if rock>6.:temp=-43.
	sheltered=rock>=2. or w.hab.can_stow(p) or r.in_tent>0 or (r.inside and r.has_module("storm_lining"))

func _warn(r,title:String,line:String)->void:
	if alarm==title:return
	alarm=title
	r.w._halt(title)
	r.w.report(title,line)

func step(r,dt:float,local:bool)->void:
	var w=r.w
	if w.elapsed>=next:
		next=w.elapsed+2.
		_read(r)
	if r.car:
		var shielding:bool=r.has_module("storm_lining")
		var solar:float=w.net.event_in()
		var heat:float=absf(r.car.speed)*.024
		if solar==0. and not shielding and r.inside and r.car.p.y>w.geo.height(r.car.p.x,r.car.p.z)-2.:heat+=.72
		var cool:=.13+(.18 if shielding else 0.)+(.16 if not r.driving else 0.)
		if r.story.rescue=="home":cool+=.09
		r.car.heat=clampf(r.car.heat+(heat-cool)*dt,0.,100.)
		if r.car.heat>=100. and not r.car.tripped:
			r.car.tripped=true
			if local:_warn(r,"Traction isolated","Park to cool   ·   reset at the rack below 55%")
		elif r.car.heat>=75. and r.driving and not r.car.tripped and local:_warn(r,"Hot drive","Slow down or fit a storm liner")
	if not local or w.era()<2:return
	var danger:bool=w.net.event_in()<=.001 and not sheltered
	exposure=clampf(exposure+dt*(1. if danger else -.75),0.,120.)
	if exposure>=32. and danger:w.survival.hurt(.36*dt,"Solar exposure")
	var extreme:bool=not (r.inside or r.in_tent or w.actor.comfortable or w.freight.riding) and (temp<-178. or temp>40.)
	thermal=clampf(thermal+dt*(1. if extreme else -2.),0.,180.)
	if extreme and thermal>90.:
		w.pilot.charge=maxf(0.,w.pilot.charge-dt*.00065)
		if not w.pilot.charge:w.survival.hurt(dt*.21,"Suit thermal limit")
	shake=clampf(shake+(dt if unstable>=0 else -dt*3.),0.,20.)
	if unstable>=0 and shake>=15.:
		w.survival.hurt(dt*1.7,"Loose gallery roof")
		w.pilot.charge=maxf(0.,w.pilot.charge-.003*dt)
	if unstable>=0:
		_warn(r,"Loose roof","Withdraw or deploy a roof prop inside 20 m")
	elif danger:_warn(r,"Solar exposure","Move underground, into a refuge or a lined cabin")
	elif extreme and thermal>=25.:_warn(r,"Thermal load","Seek shelter before the suit cell starts draining")
	elif not r.car or r.car.heat<68.:alarm=""

func status(r)->String:
	if unstable>=0:return "Loose roof   /   %d m from recorder"%roundi(r.story.records[unstable].distance_to(r.w.actor.position))
	if r.w.net.event_in()<=.001 and not sheltered:return "Exposed   /   solar event"
	return ("Shielded" if sheltered else "Surface")+"    /    %+.0f °C ground"%temp
