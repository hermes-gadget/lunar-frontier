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
	if not await pick("orders") or not await pick("haul"):return false
	if not verify(b.tab==0 and b.page=="haul","Programme opens two-era estimate"):return false
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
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

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await compare(),false)
