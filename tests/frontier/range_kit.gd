extends "res://tests/frontier/wayfarer.gd"
## Test field equipment as carried items. Include a real cable over
## excavated regolith and a crossing of the solar clock while sheltered.
var platform:Vector3

func prepare_site()->bool:
	platform=field(20.,-24.)
	var op:={"mode":"grade","pos":platform-Vector3.UP*4.,"size":Vector3(14.,8.,24.),"yaw":0.,"slope":0.}
	var result:Dictionary=w.geo.edit(op)
	print("GRADE   ",result)
	if not verify(result.ok,"Excavate the lower landing"):return false
	var lip:=platform+Vector3.BACK*13.21
	w.actor.warp(field(lip.x,lip.z)+Vector3.UP*.115)
	w.geo.follow(w.actor.position,w.actor.position)
	await wait(41)
	await look(0.,-.34)
	return true

func winch()->bool:
	w.pilot.retain("drop_anchor",1)
	var before:float=w.pilot.charge
	var origin:Vector3=w.actor.position
	w.unlimited=false
	var problem:String=rig.tools.deploy("drop_anchor")
	print("WINCH   ",problem,"   ",origin,"   ",rig.kit)
	if not verify(rig.kit.size()==1 and not w.pilot.cargo.has("drop_anchor"),"Deploy paid anchor   "+problem):return false
	var id:int=rig.serial-1
	var item:Dictionary=rig.kit[id]
	await wait(12)
	if not verify(item.p.distance_to(item.end)<=75. and item.end.y<origin.y-1.5,"Cable within rated length"):return false
	if not verify(not rig.tools.use(id,"ride"),"Attach at upper landing"):return false
	key(KEY_W,true)
	await wait(51)
	key(KEY_W,false)
	await wait(25)
	print("CLIP   ",rig.tools.line,"  ",rig.tools.last_stop)
	if not verify(rig.tools.line>.01 and rig.tools.line<.99,"Suspended on cable"):return false
	verify(not rig.tools.release().is_empty(),"Refuse airborne release")
	verify(rig.tools.use(id,"pack")!="Equipment in pack","Occupied line cannot return to inventory")
	await capture("on-cable")
	if not await reload():return false
	rig=w.expeditions
	if not verify(rig.tools.clip==id,"Reattach at saved station"):return false
	key(KEY_W,true)
	await wait(580)
	key(KEY_W,false)
	if not verify(rig.tools.line==1.,"Pay out to landing   "+rig.tools.last_stop):return false
	if not verify(not rig.tools.release(),"Lower release"):return false
	await wait(9)
	verify(rig.tools.use(id,"pack").contains("upper"),"Pack only at the upper anchor")
	if not verify(not rig.tools.use(id,"ride"),"Lower landing connection"):return false
	key(KEY_S,true)
	await wait(574)
	key(KEY_S,false)
	verify(not rig.tools.release() and not rig.tools.clip and w.pilot.charge<before,"Hoist to lip draws power")
	if not verify(rig.tools.use(id,"pack").contains("in pack") and w.pilot.cargo.drop_anchor==1,"Recover the winch"):return false
	verify(not rig.kit and rig.tools.use(id,"pack").contains("packed") and w.pilot.cargo.drop_anchor==1,"Single owner")
	return true

func camp()->bool:
	w.actor.warp(field(-13.,-14.)+Vector3.UP*.2)
	await wait(25)
	await look(0.,-.076)
	w.unlimited=false
	w.pilot.retain("field_tent",1)
	w.pilot.retain("oxygen_pack",1)
	w.pilot.retain("survey_lamp",1)
	var id:int=rig.serial
	var why:String=rig.tools.deploy("field_tent")
	if not verify(id in rig.kit,"Place a refuge   "+why):return false
	await wait(19)
	await capture("camp")
	if not await walk(rig.kit[id].p,2.57,false):return false
	why=rig.tools.use(id,"enter")
	if not verify(rig.in_tent==id,"Enter refuge    "+why):return false
	await wait(17)
	if not verify(w.actor.comfortable and w.actor.is_on_floor(),"Sealed refuge deck"):return false
	await capture("refuge")
	var start:float=w.pilot.reserve
	var saved_clock:float=w.net.clock
	w.net.clock=1870.
	rig.weather.next=0.
	rig.weather.step(rig,40.,true)
	verify(rig.weather.sheltered and rig.weather.exposure==0.,"Flare shield")
	w.net.clock=saved_clock
	if not await reload():return false
	rig=w.expeditions
	verify(rig.in_tent==id and rig.sealed() and w.pilot.reserve>=start-.5,"Sealed through restart")
	rig.step(601.)
	if not verify(not rig.sealed() and rig.kit[id].air==0.,"Finite oxygen supply"):return false
	verify(rig.tools.use(id,"pack").contains("Exit"),"Cannot pack occupied refuge")
	var confirm:String=rig.tools.use(id,"enter")
	if not verify(not confirm and not rig.in_tent,"Exit even when out of air   "+confirm):return false
	await wait(15)
	verify(rig.tools.use(id,"pack").contains("oxygen"),"No free cylinder")
	verify(rig.tools.use(id,"fill").contains("filled") and not w.pilot.cargo.has("oxygen_pack"),"Refill from real supply")
	verify(rig.tools.use(id,"pack")=="Equipment in pack","Refuge recovered")
	var meter:float=w.pilot.health
	w.net.clock=1871.
	rig.weather.next=0.
	rig.weather.step(rig,34.,true)
	verify(w.pilot.health<meter and not rig.weather.sheltered,"Flare exposure")
	w.net.clock=saved_clock
	rig.weather.step(rig,51.,true)
	verify(rig.weather.exposure==0.,"Exposure falls after the event")
	var lamp:int=rig.serial
	rig.tools.deploy("survey_lamp")
	if not verify(rig.kit.has(lamp),"Set a tripod"):return false
	rig.step(1801.)
	verify(rig.kit[lamp].air==0. and not rig.near_gear("survey_lamp",14.,w.actor.position),"Expired work light")
	verify(rig.tools.use(lamp,"pack").contains("cell"),"No free cell")
	var cells:int=w.pilot.cargo.get("cell",0)
	verify(rig.tools.use(lamp,"fill").contains("cell") and w.pilot.cargo.get("cell",0)==cells-1,"Paid lamp recharge")
	verify(rig.tools.use(lamp,"pack")=="Equipment in pack","Lamp recovered")
	return true

func exercise():
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		rig=w.expeditions
		if await prepare_site() and await winch():await camp()
	finish()
