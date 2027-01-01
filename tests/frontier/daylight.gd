extends SceneTree
## This ridge interrupted a real pilot's first motor line. Keep the terrain
## and panel coordinates explicit so that the test runs without their save.
const Region:=preload("res://scripts/frontier/geo/region.gd")
const Network:=preload("res://scripts/frontier/industry/network.gd")
const Sun:=preload("res://scripts/frontier/industry/daylight.gd")
const Outlook:=preload("res://scripts/frontier/industry/outlook.gd")
const Shifts:=preload("res://scripts/frontier/ui/shift_clock.gd")

class Trial extends Node:
	var net:=Network.new()
	var geo:=Region.new()
	var daylight:=Sun.new()
	var actor:=Node3D.new()
	var elapsed:=0.
	var fast:=0
	var messages:=[]
	var halts:=[]
	func solar_position(offset:float)->Vector3:return daylight.direction(elapsed+offset)
	func sunlight(p:Vector3,offset:=0.)->float:return daylight.light(self,p,offset)
	func report(message:String,detail:String)->void:messages.append(message+" · "+detail)
	func _halt(message:String)->void:halts.append(message)
	func visit(t:float)->void:
		elapsed=t
		net.clock=t-.5
		net.sun_direction=solar_position(0.)
		net.step(.5,sunlight)
		daylight.watch(self)

var checks:=0
var failures:=0
func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(note)

func _initialize()->void:
	var w:=Trial.new()
	w.geo.configure(307387)
	w.add_child(w.geo)
	w.add_child(w.actor)
	w.actor.position=Vector3(162.67,.12,53.18)
	var panels:=[Vector3(166.5,-.117,77.),Vector3(154.,.400,51.5),Vector3(164.,-.244,29.5),Vector3(157.5,-.058,36.5)]
	w.net.solar_position=w.solar_position
	w.net.add(1,"depot",Vector3(171.5,-.454,42.),0.)
	for i in panels.size():
		check(w.net.add(i+2,"solar",panels[i],0.),"Place photovoltaic array")
		check(w.net.wire(i+9,"power",1,i+2)=="","Shared bus")
	w.visit(600.)
	var clear:=w.daylight.forecast(w,1)
	check(clear.lit==4 and clear.shade>180. and clear.stable>clear.shade,"Starts illuminated with an approaching shadow")
	check(not w.daylight.hint and w.halts.is_empty(),"No premature halt")
	check(not w.daylight.shade_soon(w.elapsed),"No unconfirmed radio forecast")
	var previous:=0.
	for t in range(608,1489,8):
		w.visit(t)
		if w.halts and previous==0.:
			previous=float(t)
			check("Shade forecast" in w.messages.back() and "within" not in w.messages.back(),"Alarm lead time is not presented as a second ETA")
			var eta:=w.daylight.forecast(w,1)
			w.visit(t+1.)
			check(w.daylight.hint=="SHADOW IN "+Sun.time_text(eta.shade-1.),"Alarm agrees with the confirmed local horizon")
			w.visit(t+4.)
			check(w.daylight.hint=="SHADOW IN "+Sun.time_text(eta.shade-4.),"Countdown advances between terrain samples")
			check(not w.daylight.shade_soon(t+4.) and w.daylight.shade_soon(t+eta.shade-65.),"Radio lead uses the resolved local shadow")
			check(not w.daylight.shade_soon(t+eta.shade-3.),"Do not start a call too late to finish")
	check(w.halts.size()==1 and previous>0.,"One interruption before shadow")
	check(absf(clear.shade+600.-previous-184.)<9.,"Forecast corresponds to the approaching shadow")
	check(w.daylight.nearby(w)==3,"Correct local panel")
	check(w.daylight.hint.begins_with("RIDGE SHADOW"),"Visor distinguishes terrain occlusion")
	w.visit(1489.5)
	var f:=w.daylight.forecast(w,1)
	check(not w.daylight.shade_soon(w.elapsed+f.stable-60.),"Approaching sunrise never triggers a sunset call")
	var snapshot:Dictionary=w.net.snapshot()
	var full:=Outlook.sample(w.net,1,w.sunlight,2160)
	check(full.generation.size()==271 and full.reserve.size()==271,"36-minute forecast, every eight seconds")
	check(full.shortfall==0. and full.recovery>=f.first and full.recovery<=f.first+8.,"Resolve the first sliver of daylight")
	check(full.storm.count(1) in [11,12],"Ninety-second storm inside a full orbit")
	check(w.net.snapshot()==snapshot,"Forecast never changes production or live links")
	print("Ridge forecast  ",f)
	check(f.lit==0 and f.first>0. and f.first<f.stable-300.,"Brief return before reliable power")
	check(w.net.forecast(1,180.,w.sunlight).projected==0.,"Outlook includes terrain")
	check(w.net.forecast(1,f.stable,w.sunlight).projected>0.,"Future solar phase includes rotation and visibility")
	var returns:float=w.elapsed+f.first
	var sunrise:float=w.elapsed+f.stable
	w.visit(returns)
	check(w.daylight.forecast(w,1).lit>0,"First sliver of sunlight arrives when predicted")
	for i in Sun.CLEAR_SLOTS:
		w.visit(sunrise+i*Sun.SLOT)
		check(w.daylight.forecast(w,1).lit>=2,"Sustained light lasts at least six slots")
	check(w.net.machines[1].powered,"Load restarts")
	w.visit(1489.5+Sun.PERIOD)
	var repeat:=w.daylight.forecast(w,1)
	check(f.first==repeat.first and f.stable==repeat.stable and f.lit==repeat.lit,"Repeating forecast keeps absolute timestamps correct")
	w.net.machines[3].enabled=false
	check(w.daylight.forecast(w,1).panels==3,"Disabled panels leave the forecast")
	cold_ridge(w,f)
	guarded(w,previous)
	compare_relief(w)
	w.free()
	storage_limits()
	print("Ridge illumination  %d checks  %d failures"%[checks,failures])
	quit(int(failures>0))

func guarded(w:Trial,alarm:float)->void:
	w.daylight=Sun.new()
	w.fast=60
	w.halts.clear()
	w.daylight.begin_shift(true)
	w.visit(alarm)
	check(w.halts.size()==1 and "shortfall in" in w.halts.back(),"Unprotected load interrupts before darkness")
	check(w.net.machines[1].powered,"The guard can intervene before power is lost")
	w.halts.clear()
	check(w.net.add(20,"battery",w.actor.position,0.) and w.net.wire(21,"power",20,1)=="","Wire a bank into the real array")
	w.net.machines[20].charge=1.4
	w.daylight=Sun.new()
	w.daylight.begin_shift(true)
	w.visit(alarm)
	var guard=w.daylight.supervision
	check(w.halts.is_empty() and guard.forecasts==1 and "Loads covered" in w.messages.back(),"Adequate storage keeps the shift moving")
	w.visit(alarm+8.)
	check(guard.forecasts==1,"No duplicate model for the same event")
	w.visit(1489.5)
	check(guard.forecasts==2 and w.halts.is_empty(),"Refresh while arrays are shaded")
	var before:=w.net.snapshot()
	var periods:=Shifts.windows(w,3,3600)
	var matches:=true
	var m:Dictionary=w.net.machines[3]
	for t in 3600:
		var lit:=w.sunlight(m.pos+Vector3.UP*m.size.y*.7,float(t))>0.
		var shown:=false
		for span in periods:
			if span.x<=t and t<span.y:shown=true
		if shown!=lit:matches=false
	check(matches and periods.size()>=2 and w.net.snapshot()==before,"Hour chart agrees at every second without drawing power")
	check(Shifts.windows(w,999,10).is_empty(),"No misleading array when removed")
	check(Shifts.events(1910.,3600)==[Vector2(0,40),Vector2(2110,2200)],"An event in progress and the next event")
	check(Shifts.events(1799.,60).is_empty() and Shifts.events(1801.,60)==[Vector2(59,60)],"Respect the right edge of short shifts")
	w.net.machines[20].charge=.004
	w.visit(1592.)
	check(guard.forecasts==3 and w.halts.size()==1 and "shortfall in" in w.halts.back(),"A draining bank re-arms the warning inside shadow")
	w.halts.clear()
	w.daylight.begin_shift(true)
	w.visit(1593.)
	check(guard.forecasts==1 and w.halts.size()==1,"Resuming inside the same slot still checks actual reserves")
	check("unavailable" in guard.inspect(w,999),"No supervised shift on a missing forecast")
	w.daylight.begin_shift(false)
	check(not guard.enabled and guard.forecasts==0,"Ordinary shift clears supervision")
	w.net=Network.new()
	w.net.add(1,"fission",Vector3.ZERO,0.)
	w.net.step(.5)
	guard.begin(true)
	check("Heat trip at 001 in" in guard.inspect(w,1),"Uncooled dispatch projects a trip even without shed loads")
	w.net.add(2,"radiator",Vector3.FORWARD*7.,0.)
	w.net.wire(3,"power",1,2)
	w.net.step(.5)
	check(guard.inspect(w,1)=="","Powered cooling protects the reactor")
	check(Outlook.sample(w.net,1,1.,24).cooling==18.,"Unstaffed radiator contributes nominal cooling")
	w.net.serviced_radiators[2]=true
	check(Outlook.sample(w.net,1,1.,24).cooling==22.5,"Forecast includes the active service crew")
	check(w.net.grid.networks[w.net.machines[1].bus].cooling==18.,"Forecast never edits the live circuit")

func cold_ridge(w:Trial,f:Dictionary)->void:
	w.daylight=Sun.new()
	w.net.machines[3].enabled=true
	w.visit(1489.5)
	check(w.daylight.hint.begins_with("RIDGE SHADOW"),"Cold reload warns on the first tick")
	check(w.daylight._traced<=4+Sun.RAYS_PER_TICK,"Only current power and a small part of the local report")
	var worst:=0
	for i in 150:
		var total:=w.daylight._traced
		w.daylight.watch(w)
		worst=maxi(worst,w.daylight._traced-total)
	check(worst<=Sun.RAYS_PER_TICK and w.daylight._preview.is_empty(),"Bounded work through a long ridge shadow")
	check(w.daylight.hint.ends_with(Sun.time_text(f.stable)),"Deferred visor and on-demand report agree on the long window")
	var before:=w.daylight._traced
	var current:=w.daylight.forecast(w,1)
	check(current==f and w.daylight._traced==before,"Opening the completed local forecast reuses the result")
	w.visit(1493.5)
	check(w.daylight.hint.ends_with(Sun.time_text(f.stable-4.)),"Return-of-sun countdown also advances between samples")

func direct(bed:Region.Bed,origin:Vector3,direction:Vector3)->bool:
	if direction.y<=0.:return false
	var distance:=.4
	while distance<24000.:
		var p:=origin+direction*distance
		if absf(p.x)>bed.LIMIT or absf(p.z)>bed.LIMIT:return true
		if bed.solid(p):return false
		distance+=.4 if distance<80. and bed.sectors.has(Region.Bed.key(p.x,p.z)) else clampf(distance*.026,1.,24.)
	return true

func compare_relief(w:Trial)->void:
	var bed:=w.geo.bed
	var rng:=RandomNumberGenerator.new()
	rng.seed=4811
	for i in 1500:
		var p:=Vector3(rng.randf_range(-8000.,8000.),0.,rng.randf_range(-8000.,8000.))
		if i%3==0:p=w.geo.survey.landings[i%5]
		if i%17==0:p.x=8000. if i%2==0 else -8000.
		p.y=w.geo.height(p.x,p.z)+rng.randf_range(-.1,11.)
		var d:=Sun.direction(rng.randf()*Sun.PERIOD)
		check(bed.sun_visible(p,d)==direct(bed,p,d),"Same horizon at %s looking %s"%[p,d])
	var eye:=Vector3(0,4,0)
	var north:=Vector3(0,.128,-.991774)
	check(bed.sun_visible(eye,north),"Clear before backfill")
	# Insert a distant obstruction inside a block that was clear. Both
	# the fine and wide bounds must be invalidated before the next frame.
	var mound:=eye+north*1107.
	bed.add(Region.Bed.prepare({"mode":"fill","pos":mound,"size":Vector3.ONE*40.}))
	check(not direct(bed,eye,north) and not bed.sun_visible(eye,north),"Distant raised ground interrupts a low ray")
	bed.add(Region.Bed.prepare({"mode":"dig","pos":mound,"size":Vector3.ONE*42.}))
	check(direct(bed,eye,north) and bed.sun_visible(eye,north),"Reopen the cut through edited ground")
	var near:=eye+north*11.2
	bed.add(Region.Bed.prepare({"mode":"fill","pos":near,"size":Vector3.ONE*.5}))
	check(not direct(bed,eye,north) and not bed.sun_visible(eye,north),"Sub-metre edited shadows keep the smaller step")

func storage_limits()->void:
	var n:=Network.new()
	n.consumer(1,Vector3.ZERO,5.8)
	n.consumer(2,Vector3.RIGHT*10.,.48,0)
	n.machines[1].priority=2
	n.add(3,"battery",Vector3.FORWARD*10.,0.)
	n.machines[3].charge=1.4
	n.wire(4,"power",3,1)
	n.wire(5,"power",3,2)
	n.step(1.,0.)
	var s:=Outlook.sample(n,1,0.)
	check(s.deficit.count(1)==46 and s.shortfall==0.,"Output limit alone can cause shedding")
	check(s.reserve[-1]>1.34 and s.reserve[-1]<1.36,"The disconnected load does not empty the bank")
	n.add(6,"battery",Vector3.BACK*10.,0.)
	n.machines[6].charge=.94
	n.wire(7,"power",3,6)
	n.step(.5,0.)
	var dual:=Outlook.sample(n,1,0.)
	check(dual.shortfall<0. and dual.reserve[-1]>1.6 and dual.reserve[-1]<1.8,"Two banks cover six minutes of demand")
	var home:=Network.new()
	home.consumer(1,Vector3.ZERO,1.2)
	home.step(.5)
	var local:=Outlook.sample(home,1,0.,360,{"charge":.06,"capacity":3.})
	check(local.local and absf(local.shortfall-180.)<=8.,"Cabin backup separated from external power")
	var cell:=Network.new()
	cell.add(1,"fuel_cell",Vector3.ZERO,0.)
	cell.consumer(2,Vector3.RIGHT*7.,3.)
	cell.wire(3,"power",1,2)
	cell.deposit(1,"oxygen",2)
	cell.deposit(1,"hydrogen",2)
	cell.step(.5)
	var before:=cell.snapshot()
	var fuel:=Outlook.sample(cell,2,0.)
	check(fuel.shortfall>90. and fuel.shortfall<125. and cell.snapshot()==before,"Forecast uses copied reactants only")
