extends "res://tests/frontier/settler.gd"
## Stock the paid sandbox with materials, then use normal receipts, physical
## holds, controller operations, cancellation and quick saves. The berth is
## private storage and must never become a source of construction inputs.
const Locator:=preload("res://scripts/frontier/ui/locator.gd")
var bed:int
var car:int
var cabin:int
var centre:Vector3

func supply(parts:Dictionary)->bool:
	for key in parts:
		var need:=maxi(0,parts[key]-w.pilot.cargo.get(key,0))
		if not verify(w.pilot.retain(key,need)==need,"Controlled stock   "+key):return false
	return true

func fixture(kind:String,x:float,z:float,yaw:=0)->Dictionary:
	return {"kind":kind,"pos":centre+Vector3(x,0.,z),"yaw":yaw,"color":0}

func purchase(p:Dictionary)->bool:
	var cost:Dictionary=w.works.cards[p.kind].cost.duplicate()
	if not supply(cost):return false
	var before:Dictionary=w.pilot.cargo.duplicate()
	var id:int=w.next_id
	var issue:String=w.works.place([p])
	if not verify(issue.is_empty(),"Place "+p.kind+"   "+issue):return false
	for item in cost:
		if not verify(before[item]-w.pilot.cargo.get(item,0)==cost[item],"Debit "+item+" once for "+p.kind):return false
	if p.kind=="hearth":
		# Paid Sandbox immediately commissions the shell. The cartridge
		# becomes gas and no longer belongs to the refundable parts.
		var gas:float=w.hab.zones[id].air+w.hab.state[id].reserve+w.hab.state[id].chamber
		if not verify(cost.get("cartridge")==1 and is_equal_approx(gas,300.),"The full cartridge is inside Hearth"):return false
		cost.erase("cartridge")
	return verify(issue=="" and w.works.bills.get(id)==cost,"Paid for "+p.kind+"   "+issue)

func build()->bool:
	if not verify(w.sandbox and not w.unlimited,"Paid construction mode"):return false
	home=w.next_id
	var entry:Dictionary=w.works.snap("hearth",Vector3(0.,0.,-23.),0,false,0)
	if not purchase(entry):return false
	centre=entry.pos+Vector3.BACK*9.
	cabin=w.next_id
	if not purchase(fixture("room",0.,0.)):return false
	if not supply({"cartridge":1}):return false
	w.hab.tick(8.,{home:true})
	if not verify(w.hab.supply(home,"cartridge",w.pilot.take("cartridge",1))==1,"Pay for expansion air"):return false
	w.hab.tick(19.,{home:true})
	w.actor.warp(centre+Vector3.UP*.05,0.,0.)
	car=w.next_id
	if not purchase(w.works.snap("kestrel",surface(centre+Vector3.RIGHT*7.5),0,false,0)):return false
	await wait(90)
	if not verify(w.freight.vehicle==car and w.ops.within_reach(car) and w.hab.working(cabin),"Park a real rover beside the sealed room"):return false
	if not supply({"plate":1,"tiles":1}):return false
	w.ops.transfer(1,car,"plate",1)
	bed=w.next_id
	var frame:=fixture("bunk",-2.25,3.25)
	var quote:Dictionary=w.works.proposal([frame])
	if not verify(quote.error=="" and quote.receipt.lines.size()==2 and quote.receipt.lines[1].id==car,"Pack and Kestrel share a bill"):return false
	var issue:String=w.works.place([frame])
	if not verify(issue=="" and w.works.bills[bed]=={"plate":1,"tiles":1},"Commission berth   "+issue):return false
	return verify(not w.freight.cargo.has("plate") and not w.pilot.cargo.has("tiles"),"One exact receipt")

func fill()->bool:
	if not supply({"wire":14}):return false
	w.inspect(bed)
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="transfer" and w.book.tab==1,"Empty drawer opens on Store"):return false
	for i in w.book.rows.size():
		if w.book.current().get("id")=="stack/wire":break
		await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(w.book.manifest.projected(w.book,w.book.current()).get("move")==12,"Preview twelve slots"):return false
	await capture("41-partial-load")
	w.ops.transfer(1,bed,"wire",10)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	if not verify(w.ops.stock(bed)=={"wire":12} and w.pilot.cargo.get("wire")==2,"A second move and repeated confirmation cannot overdraw"):return false
	w.book.close()
	if not verify(w.works.undo().contains("drawer") and w.works.dismantle(bed).contains("drawer"),"Undo and dismantle both need an empty drawer"):return false
	w.ops.transfer(1,car,"wire",2)
	verify(w.ops.transfer(bed,car,"wire",5).contains("pack") and w.ops.transfer(car,bed,"wire",2).contains("pack"),"No direct drawer to freight transfer")
	verify(w.freight.cargo=={"wire":2} and w.ops.stock(bed)=={"wire":12},"No debit on rejection")
	if not supply({"frame":1}):return false
	var issue:String=w.works.place([fixture("workbench",2.25,-2.5,2)])
	if not verify(issue=="" and w.freight.cargo.is_empty() and w.ops.stock(bed)=={"wire":12},"Pay for a work bench with rover cargo, never the drawer"):return false
	verify(w.works.place([fixture("lamp",-2.5,0.)]).begins_with("Need"),"A drawer does not supply a build")
	verify(Locator.summary(w,"wire").wire.qty==12 and not w.works.available(centre).has("wire"),"Stock finder and procurement distinguish private stock")
	w.inspect(bed)
	w.book.child("locator")
	if not await pick("wire"):return false
	if not verify(w.book.current().get("id")==str(bed),"Find the paid berth on site"):return false
	await capture("42-finder")
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="transfer" and w.book.current().get("id")=="stack/wire","Open a reachable drawer from Stock finder"):return false
	w.book.close()
	if not verify(w.works.record([bed])=="","Record a furnished design"):return false
	var plan:Dictionary=w.works.stamp(w.works.templates.size()-1,centre+Vector3(2.25,0.,3.25),2)
	var duplicate:int=w.next_id
	if not purchase(plan.parts[0]):return false
	return verify(w.ops.stock(duplicate).is_empty() and w.ops.stock(bed)=={"wire":12},"Blueprint copies the berth without its contents")

func interrupted()->bool:
	w.inspect(bed)
	await pad(JOY_BUTTON_A)
	if not verify(w.book.current().get("id")=="stack/wire","Select loaded drawer"):return false
	var local:Vector3=w.actor.position
	w.actor.warp(w.hab.inside(home),0.,0.)
	await pad(JOY_BUTTON_A)
	verify(w.ops.stock(bed)=={"wire":12} and not w.pilot.cargo.has("wire"),"Leaving the room invalidates an open transfer")
	w.book.close()
	w.actor.warp(local,0.,0.)
	await wait(21)
	if not supply({"ore":4,"silica":3}):return false
	w.ops.transfer(1,car,"silica",3)
	w.ops.craft("field_frame",2)
	await wait(4)
	await tap(KEY_ESCAPE)
	var held:Dictionary=w.ops.forge.duplicate(true)
	var elapsed:float=w.elapsed
	await wait(50)
	verify(not held.is_empty() and w.elapsed==elapsed and held==w.ops.forge,"Pause freezes a paid batch")
	await tap(KEY_ESCAPE)
	if not await reload():return false
	if not verify(w.ops.stock(bed)=={"wire":12} and w.freight.cargo=={"silica":3} and w.ops.forge.escrow==held.escrow,"Drawer, rover and active tool keep their separate stocks"):return false
	w.ops.cancel_craft()
	return verify(w.pilot.cargo.get("ore")==4 and w.pilot.reserved_kg==0. and w.freight.cargo=={"silica":3},"Cancel refunds just the tool escrow")

func collect()->bool:
	var fill:int=w.pilot.room("filter")
	if not verify(fill>2 and w.pilot.retain("filter",fill)==fill,"Fill the pack"):return false
	w.hab.state[home].charge=0.
	w.hab.tick(.5)
	w.inspect(bed)
	if not verify(w.book.current().get("id")=="hull","Power warning before drawer access"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(w.book.manifest.projected(w.book,w.book.current()).get("blocked")=="Pack full","The full pack blocks a new transfer in darkness"):return false
	await capture("43-blackout")
	w.book.close()
	w.ops.transfer(bed,1,"wire",12)
	verify(not w.hab.working(cabin) and w.ops.stock(bed)=={"wire":12},"An overfull pack cannot lose a parcel")
	w.ops.transfer(1,car,"filter",2)
	w.ops.transfer(bed,1,"wire",12)
	if not verify(w.pilot.cargo.get("wire")==2 and w.ops.stock(bed)=={"wire":10},"A mechanical drawer works without power and honours a partial load"):return false
	w.ops.transfer(1,car,"filter",fill-2)
	w.ops.transfer(bed,1,"wire",10)
	verify(w.pilot.cargo.get("wire")==12 and w.freight.cargo=={"silica":3,"filter":fill},"Account for all loose goods after a blackout")
	var issue:String=w.works.salvage([bed])
	if not verify(issue=="" and not w.hab.drawers.holds.has(bed),"Remove an empty berth   "+issue):return false
	verify(w.pilot.cargo.get("tiles")==1 and w.pilot.cargo.get("plate")==1 and w.pilot.cargo.wire==12,"Refund only paid materials")
	if not await reload():return false
	return verify(not w.hab.drawers.holds.has(bed) and not Locator.summary(w,"wire").has("wire") and w.pilot.cargo.wire==12,"No stale drawer or duplicate stack after removal")

func exercise():
	await cold()
	seed(48211)
	if await fresh(1):
		w=shell.world
		if not await build() or not await fill() or not await interrupted() or not await collect():
			print("STOP   ",w.actor.position,"   ",w.pilot.cargo,"   ",w.freight.cargo,"   ",w.book.page,"   ",w.book.current())
			await capture("failure")
	finish()
