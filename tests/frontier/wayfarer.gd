extends "res://tests/frontier/room_desk.gd"
## Real field-world test. The sandbox only supplies parts. Drive, braking,
## cabin traversal, fitting and the airlock use the ordinary input path.
const W8:=preload("res://scripts/frontier/range/reliefs.gd")
const FieldState:=preload("res://scripts/frontier/range/record.gd")
var rig
var approach:Vector3
var field_start:=Vector3.ZERO

func capture(label:String):
	if "--rescue-review" in OS.get_cmdline_user_args() and label not in ["patients","seated","clinic"]:return
	if "--expedition-review" in OS.get_cmdline_user_args() and label not in [
		"journal","surface-0","account-0","vault-1","instrument-1","restored-2",
		"choice-3","patients","seated","clinic"]:return
	if "--single-drive" in OS.get_cmdline_user_args() and label!="crawler":return
	await super.capture(label)

func field(x:float,z:float)->Vector3:return w.geo.ground(Vector2(x,z))

func site_at(at:Vector3)->bool:
	var p:Dictionary=w.works.snap("wayfarer",at,0,true,0)
	var reason:String=w.works.place([p])
	if reason:print("BAY   ",at,"   ",reason)
	return not reason

func garage()->bool:
	rig=w.expeditions
	if not rig:return verify(false,"Field service")
	var set_down:=false
	for offset:Vector2 in [Vector2(22.,-15.),Vector2(-23.,13.),Vector2(16.,18.),Vector2(-28.,-21.)]:
		if site_at(field(offset.x,offset.y)):
			set_down=true
			break
	if not verify(set_down and rig.car and rig.mobile,"Built Wayfarer"):return false
	var q:Dictionary=w.works.snap("wayfarer",field(-34.,10.),0,true,0)
	verify(not w.works.place([q]).is_empty(),"Single chassis")
	verify(rig.mobile.cabin.rims.size()==8 and rig.mobile.cabin.shell.collision_layer==4,"Eight wheels, parked deck")
	approach=rig.mobile.transform*rig.mobile.OUT
	w.actor.warp(rig.car.p+Vector3(9.,.28,-12.))
	await wait(19)
	await face(rig.car.p+Vector3.UP*2.53)
	await capture("crawler")
	w.actor.warp(approach+Vector3(0.,.26,.899))
	await wait(20)
	await face(rig.car.p+Vector3.UP*2.71)
	await tap(KEY_E)
	if not verify(w.book.visible and w.book.page=="expedition","Rear suit lock   "+w.prompt+"   /   "+str(w.actor.position)):return false
	await capture("dock")
	if not await pick("hatch"):return false
	await wait(25)
	print("DECK   ",w.actor.position,"   inside  ",rig.inside,"   ",w.prompt)
	if not verify(rig.inside and w.actor.comfortable and w.actor.is_on_floor(),"Breathing on a physical deck"):return false
	await capture("aisle")
	await tap(KEY_TAB)
	if not verify(w.book.page=="expedition" and w.book.context.get("car",false),"Cabin controls"):return false
	w.book.change_tab(1)
	await wait(2)
	if not await pick("module/field_rack"):return false
	if not await pick("module/outrigger"):return false
	if not await pick("module/jump_seats"):return false
	verify(rig.car.modules==["field_rack","outrigger"],"Two sockets, reject third")
	await capture("modules")
	await close_pages()
	verify(rig.lab(),"Mobile lab available")
	var hold:float=w.pilot.mass(w.pilot.cargo)+w.pilot.mass(rig.car.stock)
	var before:int=w.pilot.cargo.cell
	rig.load_item("cell",1)
	verify(w.pilot.cargo.cell==before-1 and rig.car.stock.cell==1,"Pack to trunk")
	verify(w.works.sources(rig.car.p).any(func(stock):return stock.id==rig.car.id and stock.stock.cell==1),"Parked hold contributes to construction")
	rig.load_item("cell",-1)
	verify(is_equal_approx(w.pilot.load_kg(),hold) and w.pilot.cargo.cell==before and rig.car.stock.is_empty(),"Hold to pack without gain")
	w.pilot.reserve-=149.
	var prior:float=rig.car.air
	rig.service("refill")
	verify(is_equal_approx(w.pilot.reserve,w.pilot.capacity()) and is_equal_approx(prior-rig.car.air,149.),"Cabin pays for O₂")
	var save:Dictionary=w.snapshot().duplicate(true)
	if not verify(Manifest.valid(save),"Valid field archive"):return false
	for pair in [["energy",49.],["air",-1.],["stock",{"ore":1000}],["modules",["field_rack","field_rack"]],["p",Vector3(2.,3.,4.)]]:
		var corrupt:Dictionary=save.duplicate(true)
		corrupt.range.vehicle[pair[0]]=pair[1]
		verify(not FieldState.valid(corrupt),"Refuse "+pair[0])
	if not await reload():return false
	rig=w.expeditions
	if not verify(rig.inside and w.actor.comfortable and rig.has_module("outrigger") and rig.car.air<=prior-149.,"Interior, module and air restored"):return false
	return true

func drive_wayfarer()->bool:
	if not await walk(rig.mobile.transform*Vector3(0.,1.54,-2.),.44,false):return false
	await wait(13)
	await tap(KEY_E)
	if not verify(rig.driving and rig.mobile.cabin.shell.collision_layer==0,"Engage drive    "+w.prompt):return false
	await capture("pilot")
	verify(not w.works.sources(rig.car.p).any(func(stock):return stock.id==rig.car.id),"No spending from a moving hold")
	var p:Vector3=rig.car.p
	var energy:float=rig.car.energy
	key(KEY_W,true)
	await wait(167)
	await tap(KEY_E)
	verify(rig.driving and rig.car.speed>1.,"Cannot stand in motion")
	await tap(KEY_V)
	await wait(12)
	if not verify(rig.mobile.chase,"Chase view"):return false
	await capture("drive")
	key(KEY_D,true)
	await wait(88)
	key(KEY_D,false)
	key(KEY_W,false)
	await wait(8)
	print("ROLL   ",rig.car," springs ",rig.mobile.sag," at ",rig.mobile.grounds)
	verify(rig.car.p.distance_to(p)>5. and absf(rig.car.yaw)>.04 and rig.car.energy<energy and rig.mobile.grounds>1,"Travel, turning, contact, discharge")
	verify(rig.car.p==w.works.sites[rig.car.id].pos,"Current site and vehicle agree")
	verify(Manifest.valid(w.snapshot()),"Moving save")
	await capture("turn")
	var spot:Vector3=rig.car.p
	var moving:float=rig.car.speed
	var previous:int=w.get_instance_id()
	await tap(KEY_F5)
	await tap(KEY_F9)
	await tap(KEY_F9)
	if not await settle():return false
	w=shell.world
	rig=w.expeditions
	if not verify(w.get_instance_id()!=previous and rig.driving and rig.inside,"Pilot still at controls after hot reload"):return false
	verify(rig.mobile.collision_mask==5 and rig.mobile.cabin.shell.collision_layer==0,"Moving hull catches vehicles, not the interior")
	verify(moving>1. and rig.car.speed>0. and rig.car.p.distance_to(spot)<5.,"Rolling restart on same section of road")
	key(KEY_SPACE,true)
	await wait(196)
	key(KEY_SPACE,false)
	await wait(6)
	if not verify(rig.mobile.parked(),"Braked on surface"):return false
	await tap(KEY_E)
	await wait(25)
	if not verify(not rig.driving and rig.inside and w.actor.is_on_floor(),"Return to aisle"):return false
	if not await walk(rig.mobile.transform*Vector3(0.,1.54,4.12),.28,false):return false
	await wait(9)
	await tap(KEY_E)
	await wait(23)
	if not verify(not rig.inside and not w.actor.comfortable and w.actor.is_on_floor(),"Safe exit · "+w.prompt):return false
	rig.car.heat=98.
	rig.car.tripped=true
	verify(rig.service("reset").contains("55%"),"Thermal lockout")
	rig.car.heat=47.
	rig.service("reset")
	verify(not rig.car.tripped,"Manual breaker reset")
	var safe:Vector3=rig.car.p
	rig.mobile.position+=Vector3.UP*4.
	rig.car.p=rig.mobile.position
	rig.car.fall=0.
	rig.mobile._springs(rig.car,.1)
	verify(rig.mobile.grounds==0 and is_equal_approx(rig.car.fall,-.162),"Lunar airborne acceleration")
	rig.car.p=safe
	rig.mobile.position=safe
	rig.car.fall=0.
	return true

func space_weather()->void:
	var before:float=w.net.clock
	var hp:float=w.pilot.health
	var bank:float=rig.car.energy
	var remaining:float=rig.car.air
	w.unlimited=false
	w.net.clock=rig.weather.Grid.EVENT_AT-125.
	verify(rig.weather.sky(w).contains("2 min 05 s"),"Forecast to the second")
	w.net.clock+=126.
	rig.weather.next=0.
	rig.weather.step(rig,31.,true)
	verify(w.pilot.health==hp and rig.weather.exposure==31.,"Grace period for shelter")
	rig.weather.step(rig,4.,true)
	verify(w.pilot.health<hp,"Exposed crew lose health")
	hp=w.pilot.health
	if not verify(not rig.cycle(),"Cabin available for shelter"):return
	rig.car.heat=96.
	rig.weather.next=0.
	rig.weather.step(rig,12.,true)
	verify(rig.car.tripped and w.pilot.health<hp,"Unlined cabin cannot block radiation")
	hp=w.pilot.health
	rig.module("outrigger")
	w.pilot.cargo["storm_lining"]=1
	var fitted:String=rig.module("storm_lining")
	if not verify(rig.has_module("storm_lining") and not w.pilot.cargo.has("storm_lining"),"Pay for shielding   "+fitted):return
	rig.weather.next=0.
	rig.weather.step(rig,64.,true)
	verify(rig.weather.exposure==0. and w.pilot.health==hp and rig.car.heat<80.,"Shielded crew and drive cooling")
	verify(rig.service("reset").contains("55%"),"Breaker stays open in heat")
	w.net.clock=before
	rig.weather.step(rig,76.,true)
	rig.service("reset")
	verify(not rig.car.tripped,"Can restore cooled drive")
	rig.service("sleep")
	verify(w.pilot.health>hp and rig.car.air==remaining-95. and is_equal_approx(rig.car.energy,bank-1.025),"Bunk recovery spends stored air and charge")
	verify(Manifest.valid(w.snapshot()),"Valid shelter after a flare")

func exercise():
	await cold()
	var tier:=2 if "--high" in OS.get_cmdline_user_args() else 0
	shell.options.set_preset(tier)
	shell.options.render(root)
	shell._preferences()
	seed(48211)
	if await fresh(2):
		w=shell.world
		verify(w.quality==tier,"Vehicle quality")
		if await garage() and await drive_wayfarer():await space_weather()
	finish()
