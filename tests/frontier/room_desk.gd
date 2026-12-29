extends "res://tests/frontier/settler.gd"
const Manifest:=preload("res://scripts/frontier/sim/manifest.gd")
const Locator:=preload("res://scripts/frontier/ui/locator.gd")
## Controlled sandbox build. Use the ordinary plans, tools, D-pad, saves,
## reservations, watch clock, commissioning and recovery paths.
var room:int
var table:int
var clinic:int
var garden:int
var workbench:int
var berth:int
var carried:=0
var centre:Vector3

func _fit(kind:String,x:float,z:float,yaw:=0)->Dictionary:
	return {"kind":kind,"pos":centre+Vector3(x,0,z),"yaw":yaw,"color":0}

func build_house()->bool:
	var issue:=""
	for at in [Vector3(0.,0.,-23.),Vector3(-22.,0.,-14.),Vector3(18.,0.,-11.),Vector3(0.,0.,18.)]:
		var entry:Dictionary=w.works.snap("hearth",at,0,false,0)
		centre=entry.pos+Vector3.BACK*9.
		var parts:=[entry,_fit("room",0,0),_fit("mess",.25,1.5,1),_fit("clinic",-2.25,-2.5,2),
			_fit("greenhouse",2.25,3.25),_fit("workbench",2.25,-2.5,2),_fit("bunk",-2.25,3.25),
			_fit("lamp",-2.5,0.),_fit("plant",2.5,0.)]
		home=w.next_id
		issue=w.works.place(parts)
		if issue.is_empty():break
		print("Site rejected ",at,"  ",issue)
	if not verify(issue.is_empty(),"Build a furnished house   "+issue):return false
	room=home+1
	table=home+2
	clinic=home+3
	garden=home+4
	workbench=home+5
	berth=home+6
	w.hab.tick(7.,{home:true})
	verify(not w.hab.working(room) and w.career.crew==0,"No free atmosphere or staff")
	w.hab.supply(home,"cartridge",1)
	w.net.machines[home].stock.water=2
	w.hab.tick(20.,{home:true})
	w.actor.warp(centre+Vector3(.95,.04,-1.2),PI,-.17)
	await wait(126)
	check_task_light(home+7)
	print("House ",centre,"  deck ",w.actor.position,"   ",w.hab.inspect(room).status,"  crew ",w.career.crew)
	if not verify(w.actor.is_on_floor() and w.hab.zone_at(w.actor.position)==room and w.actor.comfortable,"Standing on the pressure deck"):return false
	return verify(w.career.crew==1 and w.crew.assisted(home),"An actual arrival can reach the treatment room")

func check_task_light(id:int)->void:
	var view=w.hab_view
	var task:Light3D=view.animate[id].lamps.front()[0]
	var lighting:int=view._lighting
	var energy:=task.light_energy
	var range_m:=0.
	for level in 4:
		view.set_lighting(level)
		verify(task.distance_fade_enabled and task.distance_fade_begin>range_m,"Increasing local lamp radius at tier "+str(level))
		verify(task.shadow_enabled==(level>=2),"Near task light shadows at tier "+str(level))
		verify(task.visible and task.light_energy==energy,"Settings preserve the powered lamp in the room")
		range_m=task.distance_fade_begin
	view.set_lighting(lighting)

func inspect(id:int,key:String)->bool:
	w.inspect(id)
	await wait(2)
	return verify(w.book.visible and w.book.page=="station" and w.book.current().get("id")==key,"First action "+key+"   "+str(w.book.current()))

func plan()->bool:
	if not await inspect(room,"floor"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.book.lettering.active,"Controller opens the hatch lettering editor"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	verify(w.book.lettering.draft=="BL" and w.works.site_name(room)=="Living module","Controller draft isolated")
	await pad(JOY_BUTTON_B)
	await tap(KEY_ENTER)
	await write_text("LOW TIDE")
	await tap(KEY_ENTER)
	await wait(4)
	if not verify(w.works.site_name(room)=="LOW TIDE" and w.hab_view.animate[room].cabin._inscription.text=="LOW TIDE","A physical room name"):return false
	await capture("10-floor")
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.current().id=="crew","Common table follows the plan"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.current().id=="cook/"+str(table),"Prepare personal meals separately from a communal supper"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_X)
	verify(w.hab.state[room].get("lighting")==3,"Reverse light wraps")
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	verify(w.hab.state[room].get("lighting")==1,"Select daylight")
	await capture("11-light")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	await capture("12-print")
	verify(w.hab.state[room].get("edition")==2 and w.hab_view.models[room].has_node("WallPrint"),"Selected art is on the wall")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(w.book.tab==1 and w.book.current().details.get("supply")==home,"Follow this room to the actual air supply")
	await pad(JOY_BUTTON_A)
	verify(not w.book.visible and w.pilot.pin.get("site")==home,"Pin supply from the network")
	if not await inspect(garden,"design/greenhouse/"+str(garden)):return false
	await pad(JOY_BUTTON_X)
	verify(w.hab.galley.beds[garden].next==2 and w.hab.galley.beds[garden].crop==0,"A crop choice preserves current growth")
	await capture("13-nursery")
	await pad(JOY_BUTTON_B)
	return true

func bench_and_cot()->bool:
	if not await inspect(workbench,"design/workbench/"+str(workbench)):return false
	await capture("14-bench")
	await pad(JOY_BUTTON_A)
	verify(w.book.page=="craft" and w.ops.craft_rate()==3.,"Bench and parallel dies stack")
	await capture("15-fabricate")
	w.book.close()
	w.pilot.retain("ore",4)
	var pack:Dictionary=w.pilot.cargo.duplicate()
	var result:String=w.ops.craft("field_frame",2)
	if not verify(not w.ops.forge.is_empty(),"Start a real batch   "+result):return false
	w.ops.step(.1)
	var held:Dictionary=w.ops.forge.escrow.duplicate()
	var charge:float=w.hab.state[home].charge
	w.hab.state[home].charge=0.
	w.hab.tick(.2)
	w.ops.step(.1)
	verify(is_equal_approx(w.ops.forge.time,.5) and w.ops.forge.escrow==held and w.ops.craft_rate()==2.,"Cut power mid-batch, keep time and escrow")
	if not await inspect(workbench,"hull"):return false
	await capture("16-atmosphere")
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.current().get("id")=="design/workbench/"+str(workbench),"Offline station follows the atmosphere warning"):return false
	await capture("16-offline")
	w.book.close()
	w.hab.state[home].charge=charge
	w.hab.tick(.1)
	w.ops.cancel_craft()
	verify(w.pilot.cargo==pack and w.ops.forge.is_empty() and w.pilot.reserved_kg==0.,"Clean refund after the outage")
	w.pilot.reserve=460.
	w.pilot.charge=.49
	if not await inspect(clinic,"design/clinic/"+str(clinic)):return false
	await capture("17-treatment")
	await pad(JOY_BUTTON_A)
	await wait(26)
	verify(w.pilot.reserve==460. and w.pilot.charge==1. and not w.fast,"Rest charges the battery but cannot create oxygen")
	w.advance(130)
	await wait(155)
	if not verify(w.hab.galley.ripe(garden),"Working rack grows without a needs timer"):return false
	return true

func drawer()->bool:
	w.pilot.retain("wire",16)
	carried=w.pilot.cargo.get("wire",0)
	if not await inspect(berth,"design/bunk/"+str(berth)):return false
	if not verify(w.book.current().details.caption=="Drawer empty","Empty personal storage identified"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="transfer" and w.book.tab==1,"An empty drawer opens on Store"):return false
	for i in w.book.rows.size():
		if w.book.current().get("id")=="stack/wire":break
		await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.current().get("id")=="stack/wire","Select wire"):return false
	await pad(JOY_BUTTON_RIGHT_STICK)
	var projected:Dictionary=w.book.manifest.projected(w.book,w.book.current())
	if not verify(projected.get("move")==12,"Preview capacity on a larger stack"):return false
	await capture("17a-drawer")
	await pad(JOY_BUTTON_A)
	if not verify(w.ops.stock(berth)=={"wire":12} and w.pilot.cargo.wire==carried-12,"A full drawer holds twelve parcels"):return false
	await pad(JOY_BUTTON_A)
	verify(w.ops.stock(berth)=={"wire":12} and w.book.manifest.projected(w.book,w.book.current()).get("disabled",false),"Cannot overfill or lose cargo")
	await capture("17b-full")
	w.book.close()
	verify(w.hab_view.animate[berth].drawer._used==12,"Physical drawer counter")
	verify(w.hab.site_hint(berth).contains("12 / 12"),"Look at a full drawer")
	var charge:float=w.hab.state[home].charge
	w.hab.state[home].charge=0.
	w.hab.tick(.1)
	verify(w.hab.site_hint(berth).contains("power") and w.hab.site_hint(garden)==w.hab.inspect(garden).status,"Emergency hints override the stored count and crop")
	verify(w.ops.within_reach(berth),"Access personal supplies through a blackout")
	w.hab.state[home].charge=charge
	w.hab.tick(.1)
	verify(w.works.can_remove(berth).contains("drawer") and w.works.can_remove_group([berth,table]).contains("drawer"),"Single and group dismantling guards")
	var ledger:Dictionary=w.snapshot()
	verify(Manifest.valid(ledger),"Stock belongs to a real berth")
	for bad in [{"wire":13},{"wire":-1},{"wire":1.5},{"air":1},{"instrument":1},{"imaginary":1}]:
		ledger.hab.drawers[berth]=bad
		verify(not Manifest.valid(ledger),"Reject invalid drawer "+str(bad))
	ledger.hab.drawers={workbench:{"wire":1}}
	verify(not Manifest.valid(ledger),"Cannot store supplies in a random model")
	ledger.hab.erase("drawers")
	ledger.hab.erase("galley")
	verify(Manifest.valid(ledger),"Older saves without household records remain valid")
	verify(w.ops.stock(berth)=={"wire":12},"Snapshot does not alias live cargo")
	var at:Vector3=w.actor.position
	w.actor.position=w.hab.inside(home)
	verify(not w.ops.within_reach(berth) and not w.ops.transfer(berth,1,"wire",1).begins_with("Moved"),"No transfer through an adjacent room")
	verify(Locator.summary(w,"wire").has("wire"),"Stored stock remains locatable")
	w.actor.position=at
	return true

func collect()->bool:
	if not verify(w.ops.stock(berth)=={"wire":12},"Save and load the personal drawer"):return false
	w.actor.warp(centre+Vector3(-2.25,.06,1.05),PI,-.31)
	await wait(24)
	await face(w.hab.pieces[berth].pos+Vector3.UP*.27)
	await wait(19)
	await capture("21-drawer")
	await tap(KEY_E)
	if not verify(w.book.visible and w.book.subject()==berth and w.book.current().details.get("caption")=="Drawer full","Inspect a full drawer in person"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.book.tab==0 and w.book.current().get("id")=="stack/wire","A full drawer opens on Take"):return false
	await pad(JOY_BUTTON_RIGHT_STICK)
	await pad(JOY_BUTTON_A)
	await wait(4)
	verify(w.ops.stock(berth).is_empty() and w.pilot.cargo.wire==carried and w.hab_view.animate[berth].drawer._used==0,"Take everything, restore pack and reset the number plate")
	w.book.close()
	verify(not w.works.can_remove(berth).contains("drawer"),"Drawer no longer prevents dismantling")
	return true

func supper()->bool:
	await face(w.hab.pieces[table].pos+Vector3.UP*.71)
	await wait(16)
	await tap(KEY_E)
	if not verify(w.book.visible and w.book.subject()==table and w.book.current().get("id")=="crew","Open the actual Galley table   "+w.prompt):return false
	if not verify(w.book.current().verb=="Share supper","Supper offered for this harvest"):return false
	await capture("18-harvest")
	await pad(JOY_BUTTON_A)
	if not verify(not w.book.visible and w.hab.galley.harvests==1 and w.hab.galley.beds[garden].crop==2,"Serve one crop and replant red sorrel"):return false
	await wait(19)
	await tap(KEY_ESCAPE)
	var dawn:float=w.elapsed
	var before:Dictionary=w.hab.galley.snapshot()
	var seats:Array=w.crew.staff.duplicate(true)
	await wait(38)
	verify(w.elapsed==dawn and w.hab.galley.snapshot()==before and w.crew.staff==seats,"Pause holds the crop, route and watch")
	await tap(KEY_ESCAPE)
	await wait(3)
	if not await reload():return false
	var rig:Dictionary=w.hab_view.animate[room]
	verify(rig.cabin._inscription.text=="LOW TIDE" and w.hab.state[room].lighting==1 and rig.cabin._edition==2,"Finish, inscription and light survive F9")
	verify(w.hab.galley.harvests==1 and w.hab.galley.servings[table].crop==0 and w.crew.staff[0].post.get("tea",false),"Resume a served supper")
	w.advance(16)
	await wait(52)
	await face(w.hab.pieces[table].pos+Vector3.UP*1.24)
	await wait(213)
	await capture("19-supper")
	verify(w.crew.staff[0].seat>.98 and w.crew.models[0].inside,"A reserved place is occupied")
	if not await inspect(room,"floor"):return false
	for i in 4:await pad(JOY_BUTTON_DPAD_DOWN)
	for i in 2:await pad(JOY_BUTTON_A)
	await capture("20-night-garden")
	verify(w.hab.state[room].edition==4,"Serving supper unlocks the botanical print")
	w.book.close()
	return true

func rescue()->void:
	var elapsed:float=w.elapsed
	var cargo:int=w.pilot.cargo.get("ore",0)
	var point:=centre+Vector3.RIGHT*19.
	point.y=w.geo.floor_at(point+Vector3.UP)
	w.actor.warp(point,0.,0.)
	w.recover("Staffed drill")
	verify(w.elapsed==elapsed and w.pilot.health==50. and w.hab.zone_at(w.actor.position)==home,"Recover at the sandbox home without skipping time")
	var cache:Dictionary=w.caches.values().back()
	verify(cache.rescue and cache.stock.get("ore")==cargo and cache.pos.distance_to(point)<.2,"Ordinary cargo stays at the incident")
	var old:float=w.hab.state[home].charge
	w.hab.state[home].charge=1.
	elapsed=w.elapsed
	w.actor.warp(point,0.,0.)
	w.recover("Outage drill")
	verify(w.elapsed==elapsed and w.pilot.reserve==900.,"Emergency berth does not advance the factory clock")
	w.hab.state[home].charge=old

func exercise():
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		if await build_house() and await plan() and await bench_and_cot() and await drawer() and await supper() and await collect():
			await rescue()
		else:
			print("STOP ",w.actor.position,"   ",w.book.page,"   ",w.book.current(),"  ",w.prompt,"  ",w.visor.headline)
			await capture("failure")
	finish()
