extends "res://tests/frontier/interface.gd"
## The original short shipment left the pilot a journey short of zircon.
## Inspect the next two bills here, before driving out of the mining site.

func compare()->bool:
	var cargo:Dictionary=w.pilot.cargo.duplicate()
	var tasks:Dictionary=w.pilot.checklist.duplicate(true)
	var methods:Dictionary=w.net.learned.duplicate()
	var plans:Dictionary=w.career.deliveries.duplicate()
	var log:Dictionary=w.pilot.visited.duplicate()
	var b=w.book
	var estimate:Dictionary=b.haul.quote(w,5,6)
	if not verify(estimate.total.zircon==2 and estimate.total.nickel==4,"Provision both the bit order and the flight racks"):return false
	if not verify(estimate.lines[0].raw.zircon==1 and estimate.lines[1].raw.zircon==1,"Separate era subtotals"):return false
	var gateway:Dictionary=b.haul.quote(w,7,7)
	var mars:Dictionary=b.haul.quote(w,7,8)
	print("FIRST FLIGHT ",gateway.total,"    ALL FLIGHTS ",mars.total)
	if not verify(gateway.total.ilmenite==8 and gateway.total.ore==132 and mars.total.ore>gateway.total.ore,"Pad, qualification and repeat cargo"):return false
	if not verify(mars.lines[0].raw==gateway.total and mars.mass>gateway.mass,"Include the tower only once"):return false
	var mine:int=w.works.nearest("digger",w.actor.position)
	if not verify(mine>0,"This route starts at an ilmenite miner. Use --preview for the isolated site."):return false
	if not await inspect_station(mine) or not await pick("haul"):return false
	if not verify(b.page=="haul" and b.current().id=="ilmenite" and b.current().readout=="×6","Miner opens on its own ore across two eras"):return false
	await capture("01-miner")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(b.tab==1 and b.rows.front().id in ["nickel","zircon"],"Deep minerals first through Mars"):return false
	await capture("02-to-mars")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(b.tab==2 and b.current().id=="ilmenite" and b.current().readout=="×4","Current delivery uses four ilmenite"):return false
	await close_pages()
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	if not verify(b.tab==0,"Open Objectives"):return false
	if not await pick("haul"):return false
	if not verify(b.tab==0 and b.page=="haul","Programme opens two-era estimate"):return false
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(b.tab==1,"Open Shipment"):return false
	if not await pick("haul") or not await pick("ore"):return false
	if not verify(b.page=="sources" and b.context.item=="ore","Look for loose ore from the shipment"):return false
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await pick("6"):return false
	if not verify(b.page=="haul" and b.tabs.is_empty() and b.context.stage==6,"Price the locked flight hardware separately"):return false
	await capture("03-locked")
	if not verify(cargo==w.pilot.cargo and tasks==w.pilot.checklist and plans==w.career.deliveries and methods==w.net.learned,"No transfers, method changes or orders"):return false
	if not verify(log==w.pilot.visited,"Reading an estimate grants no survey knowledge"):return false
	if not await pick("zircon"):return false
	if not verify(not b.visible and w.wheel.seam and w.pilot.preferred=="zircon" and w.pulse>0.,"Pulse industrial zircon"):
		return false
	return verify(not w.returns.is_empty() and w.returns.front().item=="zircon","Real scanner result")

func _focus_haul(key:String)->bool:
	var b=w.book
	for i in b.rows.size():
		if b.current().id==key:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Find "+key+" on "+b.page)

func _press_haul(key:String)->bool:
	if not await _focus_haul(key):return false
	await pad(JOY_BUTTON_A)
	return true

# --extraction uses a private copy of Northglass Manual 06, or the
# ordinary drive_test / nickel checkpoints before and after a paid cut.
func _extraction()->bool:
	await cold()
	if not verify(shell.menu.latest!="","Load an Era 06 colony"):return false
	await tap(KEY_ENTER)
	if not await settle():return false
	w=shell.world
	if not verify(w.career.era==5 and not w.sandbox,"Beneath the Surface"):return false
	if w.freight.riding:await pad(JOY_BUTTON_X)
	var b=w.book
	if "--large" in OS.get_cmdline_user_args():b.interface_scale=1.25
	var held:Dictionary=w.pilot.cargo.duplicate()
	var due:Dictionary=w.career.outstanding()
	await pad(JOY_BUTTON_BACK)
	if not await _press_haul("orders") or not await _press_haul("haul"):return false
	var orders:={"nickel":[4,7,3],"zircon":[2,3,1]}
	for tab in 3:
		if tab:await pad(JOY_BUTTON_RIGHT_SHOULDER)
		for key in orders:
			if not await _focus_haul(key):return false
			var row:Dictionary=b.current()
			var raw:Dictionary=row.details.haul
			var goal:Dictionary=raw.extraction
			var made:int=w.net.produced.get(key,0)
			var target:=8 if key=="nickel" else 6
			print(b.tabs[tab],"  ",row.name,"  ",row.readout,"  ",row.note,"  ",goal)
			verify(b.tab==tab and raw.qty==orders[key][tab] and raw.mass==raw.qty*w.net.items[key].kg,"Unchanged order and mass")
			verify(goal.made==made and goal.target==target and goal.left==maxi(0,target-made),"Separate extraction progress")
			verify(b.measure(row.note,19)<=326.,"Key facts fit the narrow index")
			if key==("zircon" if tab==1 else "nickel"):await capture("haul-%d-%s"%[tab,key])
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await _press_haul("haul") or not await _focus_haul("zircon"):return false
	verify(b.current().details.haul.extraction.target==6,"Same goal from Shipment")
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await _press_haul("5") or not await _focus_haul("nickel"):return false
	verify(b.tabs.is_empty() and b.current().details.haul.extraction.target==8,"Single era from Unlocks")
	await close_pages()
	var mine:int=w.works.nearest("bore",w.actor.position)
	if mine and w.works.sites[mine].pos.distance_to(w.actor.position)<8.:
		if not await inspect_station(mine) or not await _focus_haul("haul"):return false
		var ore:String=w.net.machines[mine].ore
		var pending:bool=w.net.produced.get(ore,0)<{"nickel":8,"zircon":6}.get(ore,0)
		verify(("to extract" in b.current().note)==pending,"Operation row distinguishes completed cuts")
		await capture("haul-operation")
		await pad(JOY_BUTTON_LEFT_SHOULDER)
		if not await _focus_haul("remove"):return false
		verify(("to extract" in b.current().note)==pending,"Warn before leaving an unfinished seam")
		await capture("haul-service")
		await pad(JOY_BUTTON_A)
		verify(mine in w.net.machines and b.current().verb=="Confirm removal","Review never dismantles")
		verify(("to extract" in b.current().note)==pending,"Keep guidance through confirmation")
		await pad(JOY_BUTTON_B)
	return verify(w.pilot.cargo==held and w.career.outstanding()==due,"No stock or order changes")

# The optional saved route remains useful for field recordings. A clean
# preview builds the two prerequisites out of an isolated, paid parts kit.
func _preview()->bool:
	await cold()
	seed(48211)
	if not await fresh():return false
	w=shell.world
	w.career.era=4
	w.career.refresh(w)
	var strike:=await survey("ilmenite",true)
	if not verify(strike.get("kind")=="seam","Locate an industrial ilmenite seam"):return false
	var pos:Vector3=strike.pos
	w.actor.warp(surface(pos+Vector3.BACK*5.)+Vector3.UP*.09,0.,-.12)
	await wait(34)
	w.pilot.cargo=w.works.cards.digger.cost.duplicate()
	var issue:String=w.works.place([w.works.snap("digger",pos,0,false,0)])
	if not verify(not issue and not w.pilot.cargo,"Pay for the surface miner   "+issue):return false
	var depot:int=w.next_id
	w.pilot.cargo=w.works.cards.depot.cost.duplicate()
	for i in 16:
		var point:=surface(pos+Vector3.FORWARD.rotated(Vector3.UP,i*TAU/16.)*12.)
		issue=w.works.place([w.works.snap("depot",point,0,false,0)])
		if not issue:break
	if not verify(not issue and not w.pilot.cargo,"Pay for storage   "+issue):return false
	if not verify(w.net.deposit(depot,"ore",1)==1,"One parcel available to find"):return false
	await wait(28)
	return await compare()

func exercise()->void:
	if "--extraction" in OS.get_cmdline_user_args():
		if not await _extraction():verify(false,"Extraction review")
		finish()
		return
	if "--preview" in OS.get_cmdline_user_args():
		if not await _preview():verify(false,"Surface estimate preview")
		finish()
		return
	if not await join_campaign():finish();return
	await close_leg(await compare(),false)
