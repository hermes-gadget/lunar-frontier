extends Node3D
## Physical expedition state is separate from Kestrel dispatch. Parking
## exposes the hold to the same local bill used by every other vehicle.
const Parts:=preload("res://scripts/frontier/range/reliefs.gd")
const Vehicle:=preload("res://scripts/frontier/range/traction.gd")
const Archive:=preload("res://scripts/frontier/range/archive.gd")
const Weather:=preload("res://scripts/frontier/range/climate.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Field:=preload("res://scripts/frontier/range/equipment.gd")
const Scenery:=preload("res://scripts/frontier/range/furniture.gd")
const Record:=preload("res://scripts/frontier/range/record.gd")
const Link:=preload("res://scripts/frontier/range/rescue.gd")
var w
var story:=Archive.new()
var weather:=Weather.new()
var tools:=Field.new()
var art:=Scenery.new()
var convoy:=Link.new()
var mobile:Vehicle
var car:={}
var inside:=false
var driving:=false
var in_tent:=0
var kit:={}
var serial:=1
var target:={}
var _air_urgent:=false

func setup(context)->void:
	w=context
	name="Traverse"
	story.setup(w.geo)
	tools.r=self
	convoy.r=self
	add_child(art)
	art.r=self

func snapshot()->Dictionary:
	return {"archive":story.snapshot(),"climate":[weather.exposure,weather.thermal,weather.shake],
		"vehicle":car.duplicate(true),"inside":inside,"drive":driving,"tent":in_tent,
		"kit":kit.duplicate(true),"serial":serial,"clip":tools.snapshot(),"team":convoy.snapshot()}

func restore(s:Dictionary)->void:
	if s.is_empty():return
	story.restore(s.archive)
	weather.exposure=s.climate[0]
	weather.thermal=s.climate[1]
	weather.shake=s.climate[2]
	inside=s.inside
	driving=s.drive
	in_tent=s.tent
	kit=s.kit.duplicate(true)
	serial=s.serial
	if story.done(3):enable_heat(story.progress[3].result)
	if s.vehicle:
		car=s.vehicle.duplicate(true)
		if not mobile:_new_vehicle()
		else:
			mobile.transform=Transform3D(Vehicle._basis(car),car.p)
			mobile.engage(driving)
			mobile.reset_physics_interpolation()
		if driving:
			w.actor.seat(true)
			mobile.view(0.,false)
	tools.restore(s.clip)
	convoy.restore(s.team)
	art.refresh()

func departure()->void:
	if driving:
		driving=false
		mobile.engage(false)
	inside=false
	in_tent=0
	tools.release(false)
	w.actor.seat(false)
	if story.rescue in ["window","escort"]:story.abort(self)

func check(p:Dictionary)->String:
	if car:return "Wayfarer is already in service"
	var frame:=Basis(Vector3.UP,p.yaw*PI*.5)
	for s:float in [-1.,1.]:
		for z:float in [-5.,0.,5.,7.]:
			var q:Vector3=p.pos+frame*Vector3(s*2.41,0.,z)
			if absf(w.geo.floor_at(q+Vector3.UP*1.47)-q.y)>.46:return "Grade a 6 × 14 m vehicle bay"
	for z:float in [6.33,7.42]:
		var q:Vector3=p.pos+frame*Vector3(0.,0.,z)
		if not tools.clear(q,.49,1.94):return "Clear the rear suit lock"
	return ""

func install(p:Dictionary)->void:
	car={"id":p.id,"p":p.pos,"yaw":p.yaw*PI*.5,"pitch":0.,"roll":0.,"speed":0.,"fall":0.,
		"stock":{},"modules":[],"air":Parts.AIR,"energy":Parts.CHARGE,"heat":0.,"tripped":false,"alert":false,"travel":0.}
	_new_vehicle()

func _new_vehicle()->void:
	mobile=Vehicle.new()
	add_child(mobile)
	mobile.setup(self)

func can_remove()->String:
	if driving or inside:return "Leave Wayfarer first"
	if story.rescue in ["window","escort","aboard"]:return "Complete the rescue first"
	if car.energy<Parts.CHARGE-.15 or car.air<Parts.AIR-1.:return "Refill air and charge to recover the installed tanks"
	if car.tripped:return "Reset the traction breaker"
	return ""

func contents()->Dictionary:
	var cargo:Dictionary=car.stock.duplicate()
	for gear:String in car.modules:cargo[gear]=cargo.get(gear,0)+1
	return cargo

func remove()->Dictionary:
	var cargo:=contents()
	car={}
	remove_child(mobile)
	mobile.queue_free()
	mobile=null
	return cargo

func has_module(key:String)->bool:return car.has("modules") and key in car.modules
func usable()->bool:return not w.work.mast and not w.freight.riding and not w.port.in_flight() and not w.thrust and not w.descent
func at_hatch()->bool:return not car.is_empty() and not inside and not driving and reach(mobile.transform*Vehicle.OUT,2.85)
func at_rack()->bool:return not car.is_empty() and (inside or at_hatch() or reach(car.p,7.7))
func sealed()->bool:
	if inside:return not car.is_empty() and car.air>0. and car.energy>0.
	return in_tent in kit and kit[in_tent].air>0.

func pay(where:Vector3,cost:Dictionary,free_ok:=true)->String:
	var sources:Array=w.works.sources(where)
	var plan:=Supply.preview(cost,sources,free_ok and w.unlimited)
	if plan.missing:
		var key:String=plan.missing.keys()[0]
		return "Need %d more %s here"%[plan.missing[key],w.item(key)]
	if not Supply.commit(plan,sources):return "Supplies changed"
	if plan.paid:w.pilot.credit_supplies(plan.paid)
	return ""

func load_item(key:String,n:int)->String:
	if not at_rack() or driving:return "Park and stand at Wayfarer"
	if key not in w.pilot.items or w.pilot.items[key].fluid:return "Solid freight only"
	if n>0:
		var capacity:float=Parts.TONNES-w.pilot.mass(car.stock)
		var room:=maxi(0,floori((capacity+.0001)/maxf(.01,w.pilot.items[key].kg)))
		var q:int=w.pilot.take(key,mini(n,room))
		if not q:return "Check pack or free cargo capacity"
		car.stock[key]=car.stock.get(key,0)+q
		return "%d × %s loaded"%[q,w.item(key)]
	var q:int=w.pilot.retain(key,mini(-n,car.stock.get(key,0)))
	if not q:return "Clear space in the pack"
	if q==car.stock[key]:car.stock.erase(key)
	else:car.stock[key]-=q
	return "%d × %s collected"%[q,w.item(key)]

func module(key:String)->String:
	if not at_rack() or driving or key not in Parts.HARDPOINTS:return "Use the rack on a parked Wayfarer"
	if has_module(key):
		if key=="jump_seats" and story.rescue in ["window","escort","aboard"]:return "Rescue in progress"
		if not w.pilot.retain(key,1):return "Make room for the module in Pack"
		car.modules.erase(key)
		return "Module returned to pack"
	if car.modules.size()>=2:return "Clear one of two sockets"
	var cost:={key:1}
	var why:=pay(car.p,cost)
	if why:return why
	car.modules.append(key)
	return Parts.KIT[key][0]+" fitted"

func service(command:String)->String:
	if not at_rack() or driving:return "Stand beside the equipment rack"
	match command:
		"reset":
			if not car.tripped:return "Breaker closed"
			if car.heat>55.:return "Park until drive heat falls below 55%"
			car.tripped=false
		"battery","oxygen":
			var air:=command=="oxygen"
			if air and car.air>=Parts.AIR-1.:return "Tank full"
			if not air and car.energy>=Parts.CHARGE-.01:return "Bank full"
			var reason:=pay(car.p,{"oxygen_pack":1} if air else {"cell":1})
			if reason:return reason
			if air:car.air=minf(Parts.AIR,car.air+600.)
			else:car.energy=minf(Parts.CHARGE,car.energy+12.)
		"refill":
			var p=w.pilot
			var amount:=minf(maxf(0.,car.air-60.),p.capacity()-p.reserve)
			if amount<.01:return "Tank full or cabin down to reserve"
			if car.energy<.25:return "Fit a cell first"
			p.reserve+=amount
			car.air-=amount
			car.energy-=.25
			return "Transferred %d s of breathing gas"%roundi(amount)
		"sleep":
			if not inside or not sealed():return "Enter the pressurised cabin"
			if car.air<180. or car.energy<2.:return "Keep air and power in reserve"
			if story.rescue in ["window","escort"]:return "Resolve the live rescue first"
			if w.pilot.health>=100.:return "Fully rested"
			car.air-=90.
			car.energy-=1.
			w.pilot.health=minf(100.,w.pilot.health+15.)
			return "Recovery cycle complete   ·   90 s of air"
		_:return "Unknown service"
	return "Wayfarer   ·   %02d%%   /   %d s air"%[car.energy*100./48.,car.air]

func cycle()->String:
	if not car or driving or not usable() or in_tent or tools.clip:return "Clear the transfer first"
	if not inside:
		if not at_hatch():return "Approach the rear suit lock"
		if car.air<10. or car.energy<.05:return "Recharge the tank and bank outside first"
		if story.rescue=="escort":return "Seat both surveyors before boarding"
		inside=true
		car.air-=5.
		car.energy-=.025
		w.actor.warp(mobile.transform*Vehicle.ENTRY,car.yaw)
	else:
		var out:=mobile.transform*Vehicle.OUT
		if not reach(out,4.38):return "Approach the rear suit lock"
		var dest:=tools.exit_point(out,mobile.basis.z)
		if not dest.is_finite():return "Suit lock obstructed   ·   move the vehicle"
		inside=false
		w.actor.warp(dest,car.yaw+PI)
	weather.next=0.
	w.camera.transform=w.actor.eye_transform()
	w.audio.one("latch")
	return ""

func seat()->String:
	if not inside or not usable():return "Enter through the rear suit lock"
	if not driving:
		if (mobile.transform.affine_inverse()*w.actor.position).z> -1.02:return "Walk to the driving console"
		if car.energy<.02 or car.tripped:return "Check the bank and breaker"
		driving=true
		w.actor.seat(true)
		mobile.engage(true)
		mobile.view(0.,false)
	else:
		if not mobile.parked():return "Brake to a stop first"
		driving=false
		mobile.engage(false)
		w.actor.seat(false)
		w.actor.warp(mobile.transform*Vector3(0.,1.61,-2.485),car.yaw+PI)
		w.camera.transform=w.actor.eye_transform()
	w.audio.one("latch")
	return ""

func clinic()->int:
	if w.career.crew==0:return 0
	var closest:=INF
	var chosen:=0
	for id:int in w.career.housing.by_home:
		if not w.career.housing.by_home[id].has("clinic") or id not in w.works.sites:continue
		if w.districts and id not in w.districts.roster.values() and id!=w.career.housing.home:continue
		var gap:float=w.works.sites[id].pos.distance_to(car.get("p",w.actor.position))
		if gap<closest:
			closest=gap
			chosen=id
	return chosen

func clinic_help(id:int)->bool:
	if story.rescue!="home" or not id:return false
	var local:int=story.home if w.career.housing.by_home.get(story.home,{}).has("clinic") else clinic()
	return local==id

func reach(p:Vector3,distance:float)->bool:
	if not usable() or w.actor.position.distance_to(p)>distance:return false
	var a:Vector3=w.actor.position+Vector3.UP*1.45
	var b:=p+Vector3.UP*.69
	var steps:=maxi(2,ceili(a.distance_to(b)*4.))
	for j in range(1,steps):
		if w.geo.solid(a.lerp(b,float(j)/steps)):return false
	return true

func near_gear(kind:String,radius:float,p:Vector3)->int:
	for id:int in kit:
		var item:Dictionary=kit[id]
		if item.kind==kind and item.p.distance_to(p)<=radius and (kind!="survey_lamp" or item.air>0.):return id
	return 0

func braced(i:int)->bool:return near_gear("rock_jack",20.,story.records[i])!=0
func together()->bool:return convoy.together()

func enable_heat(side:int)->void:
	w.net.reclaimed=side==0
	w.net.reinforced=side==1
	for m:Dictionary in w.net.machines.values():
		if m.kind=="district_heat":m.reclaimed=w.net.reclaimed

func reply(i:int,replay:=false)->void:
	var id:String=["kite_return","kite_clock","arun_ticket","arun_lever","kite_signal"][i]
	if replay:w.channel.replay(id)
	else:w.channel.offer(id)
	w.report(Parts.TITLES[i],"2071   /   "+("Kite Sable" if i in [0,1,4] else "Arun Morrow"))

func restriction()->bool:return inside or in_tent>0 or tools.clip>0
func lab()->bool:return inside and not driving and sealed() and has_module("field_rack") and car.energy>.25
func next_occupant()->String:
	if story.rescue=="escort":return "Escort   ·   %d m behind"%roundi(convoy.distance())
	if story.rescue=="window":return "Transfer   ·   %d s remaining"%ceili(story.left)
	if story.rescue=="aboard":return "Two aboard   ·   return to clinic"
	return ""

func step(dt:float,local:=true)->void:
	if w.era()>=2 or car or kit:
		story.step(self,dt)
		weather.step(self,dt,local)
		if car:
			var solar:=0. if driving else weather.car_sun*(1.15+(3.8 if has_module("outrigger") else 0.))
			var hotel:=1.05 if inside else 0.
			car.energy=clampf(car.energy+(solar-hotel)*dt/3600.,0.,Parts.CHARGE)
			if car.energy>6.:car.alert=false
			if inside and car.energy>0.:car.air=maxf(0.,car.air-dt)
		for prop:Dictionary in kit.values():
			if prop.kind=="survey_lamp" and prop.air>0.:
				prop.air=maxf(0.,prop.air-dt)
				if not prop.air:art.refresh()
		if in_tent:kit[in_tent].air=maxf(0.,kit[in_tent].air-dt)
		var low:bool=(in_tent and kit[in_tent].air<65.) or (inside and (car.air<65. or car.energy<.15))
		if low and not _air_urgent:
			w._halt("Cabin reserve")
			w.report("Low cabin reserve","Fit a pack or return to EVA")
		_air_urgent=low

func pilot(dt:float,active:bool)->bool:
	if driving:mobile.tick(dt,active)
	if mobile and (driving or w.actor.position.distance_squared_to(car.p)<160.*160.):
		mobile.cabin.sample(dt,car,mobile.spin,mobile.steer,mobile.sag)
	if w.era()>=2 or kit:
		art.tick(dt)
		if story.rescue!="" or convoy._mode!="":convoy.step(dt)
	if tools.clip:tools.drive(dt,active)
	if driving or tools.clip:
		w._jump=false
		return true
	return false

func focus(look:Dictionary)->bool:
	target={}
	if w.freight.riding or w.work.mast or w.work.tool!="" or w.survival.station:return false
	if tools.clip:
		target={"action":"clip"}
		w.prompt="Unclip at landing" if tools.line==0. or tools.line==1. else "Winch     %d%%"%roundi(tools.line*100.)
		w.detail=tools.last_stop if tools.last_stop else "Forward pays out   /   reverse hoists   /   release to brake"
		return true
	if driving:
		target={"action":"park"}
		w.prompt="Park Wayfarer" if mobile.parked() else "%d km/h   ·   %d of 8 wheels down"%[roundi(absf(car.speed)*3.6),mobile.grounds]
		w.detail="%s brake    %s view    %d%% cell    %d%% heat"%[w.controls.hint("jump"),w.controls.hint("camera"),car.energy*100./48.,car.heat]
		return true
	if inside:
		var p:Vector3=mobile.transform.affine_inverse()*w.actor.position
		if p.z>=3.17:
			target={"action":"exit"}
			w.prompt="Cycle to EVA"
		elif p.z<=-1.04:
			target={"action":"seat"}
			w.prompt="Take the controls"
		else:
			target={"action":"rack"}
			w.prompt="Wayfarer   /   "+("Lab and bunks" if p.z<0. else "Equipment rack")
		w.detail="%d:%02d air   ·   %d%% bank   /   cab forward   ·   lock aft"%[int(car.air)/60,int(car.air)%60,car.energy*100./48.]
		return true
	var p:Vector3=w.actor.position
	if car and at_hatch():
		target={"action":"hatch"}
		w.prompt="Wayfarer   /   Suit lock"
		w.detail=next_occupant() if next_occupant() else "%d s air    /    cycle or load"%car.air
		return true
	var match_id:int=look.get("collider").get_meta("expedition",0) if look and is_instance_valid(look.get("collider")) else 0
	if in_tent:match_id=in_tent
	if in_tent or (match_id>0 and match_id in kit and reach(kit[match_id].p,tools.REACH)):
		return _gear(match_id)
	if w.era()>=2:
		for below:bool in [false,true]:
			var i:=story.nearest(p,4.77,below)
			if i<0:continue
			var point:Vector3=story.records[i] if below else story.posts[i]
			if not reach(point,4.78):continue
			if not match_id and p.distance_to(point)>2.87 and (point+Vector3.UP-w.camera.position).normalized().dot(-w.camera.global_basis.z)<.68:continue
			target={"action":"site","i":i,"below":below}
			w.prompt=Parts.TITLES[i]+"   /   "+("Recorder" if below else Parts.ROLES[i])
			w.detail=story.NEXT[story.progress[i].phase] if story.unlocked(i) else "No carrier lock   ·   see Expeditions"
			if i==4 and story.rescue=="window":w.detail="Begin escort" if below else "Hurry to the refuge"
			elif i==4 and story.rescue in ["escort","aboard"]:w.detail=next_occupant()
			return true
	var near:=tools.nearest(p,2.37)
	if near:return _gear(near)
	if car and w._target==car.id and at_rack():
		target={"action":"rack"}
		w.prompt="Wayfarer   /   Running gear"
		w.detail="Rear suit lock   ·   %d m"%roundi(p.distance_to(mobile.transform*Vehicle.OUT))
		return true
	return false

func _gear(id:int)->bool:
	if not kit.has(id):return false
	var prop:Dictionary=kit[id]
	target={"action":"gear","tool":id}
	w.prompt=Parts.KIT[prop.kind][0]
	w.detail=("%d s remaining"%prop.air) if prop.kind in ["field_tent","survey_lamp"] else "Field controls"
	return true

func interact()->bool:
	if not target:return false
	var why:=""
	match target.action:
		"clip":why=tools.release()
		"exit":why=cycle()
		"seat","park":why=seat()
		"hatch","rack":w.book.open("expedition",{"car":true})
		"gear":w.book.open("expedition",{"gear":target.tool})
		"site":w.book.open("expedition",{"site_index":target.i,"below":target.below})
		_:return false
	if why:w.report("Expedition",why)
	w._timer=0.
	return true

func handle(event:InputEvent)->bool:
	if not restriction():return false
	if w.controls.pressed(event,"use"):
		w._interact(true)
		return true
	if driving and w.controls.pressed(event,"camera"):
		mobile.chase=not mobile.chase
		return true
	if w.controls.pressed(event,"log"):
		if inside:w.book.open("expedition",{"car":true})
		else:w.book.open("expedition",{"gear":in_tent} if in_tent else {})
		return true
	if w.controls.pressed(event,"map"):
		w.map.open()
		return true
	if w.controls.pressed(event,"light"):
		w.pilot.lamp=not w.pilot.lamp
		return true
	if not driving and not tools.clip and w.controls.pressed(event,"jump"):
		return true
	return driving or tools.clip>0 or w.controls.pressed(event,"build") or w.controls.pressed(event,"camera")
