extends "res://tests/frontier/field_drawings.gd"
## Build and run the Short shift bill from an independent, unmodified
## arrival. No inventory grants or direct changes to time, player or plant.
func prove()->bool:
	var ice:=await survey("ice",true)
	if not verify(not ice.is_empty() and ice.pos.distance_to(w.actor.position)<15.,"Returned to the permanent seam"):return false
	print("ICE   ",ice.pos,"   ",w.actor.position,"   ",w.pilot.cargo,"   ",w.ops.forge)
	if not await walk(ice.pos,3.78,false):return false
	await face(ice.pos+Vector3.UP*.48)
	await wait(17)
	if not verify(w._resource.get("item")=="ice","Facing the seam "+w.prompt):return false
	await pad(JOY_BUTTON_X)
	var b=w.book
	if not verify(b.visible and b.page=="seam" and b.current().id=="kit/portable","Review before spending"):return false
	var price:Dictionary=b.current().details.quote
	if not verify(price.ready and price.gap=={},"Local stock covers every item"):return false
	await _sheet("10-portable")
	var cargo:Dictionary=w.pilot.cargo.duplicate()
	if not await _row("install"):return false
	await pad(JOY_BUTTON_A)
	await wait(16)
	if not verify(not b.visible and w.work.kind=="digger" and w.work.problem=="","Aim from field estimate · "+w.work.problem):return false
	if not await commit_projection("digger","11-extractor"):return false
	var miner:=last_id
	var pos:Vector3=w.actor.position
	var dir:Vector3=ice.pos-pos
	dir.y=0.
	var side:=dir.normalized().rotated(Vector3.UP,PI*.5)
	var aim:=Vector3.ZERO
	for signum in [1.,-1.]:
		for gap in [5.5,6.5,7.5]:
			var p:=surface(pos+side*signum*gap)
			var fit:Dictionary=w.works.snap("battery",p,0,false,0)
			if w.works.proposal([fit]).error=="":
				aim=p
				break
		if aim!=Vector3.ZERO:break
	if not verify(aim!=Vector3.ZERO,"Room beside the seam"):return false
	if not await place("battery",aim,0,"12-bank"):return false
	var bank:=last_id
	if not await wire("power",bank,miner,"13-lead"):return false
	await tap(KEY_ESCAPE)
	if not await inspect_station(bank) or not await pick("prime"):return false
	await close_pages()
	var expected:=cargo.duplicate()
	w.works.Supply.add(expected,price.parts,-1)
	print("PAID  ",price.parts,"   pack left   ",w.pilot.cargo,"   expected   ",expected)
	if not verify(w.pilot.cargo==expected,"Charged precisely the previewed kit including one actual cell"):return false
	var machine:Dictionary=w.net.machines[miner]
	await wait(65)
	if not verify(machine.powered and machine.ore=="ice" and machine.running and is_equal_approx(machine.kw,price.unit.kw),"Machine draws forecast demand"):return false
	if not await inspect_station(miner):return false
	await capture("14-working")
	await close_pages()
	for i in 76:
		await wait(15)
		if machine.stock.get("ice",0)>0:break
	if not verify(machine.stock.get("ice",0)==1,"One batch from battery power"):return false
	if not await inspect_station(miner) or not await pick("cargo"):return false
	await capture("15-water")
	if not await pick("stack/ice"):return false
	await close_pages()
	if not verify(w.pilot.cargo.get("ice",0)==1,"Carry first ice"):return false
	var before:float=w.net.machines[bank].charge
	print("FIRST ICE   ",price.unit,"   reserve ",before,"   elapsed ",w.elapsed)
	if not await reload():return false
	return verify(w.pilot.cargo.ice==1 and w.net.machines[bank].charge<=before and w.net.machines[miner].ore=="ice","Live miner, charge and ice after restore")

func exercise():
	await cold()
	if not verify(shell.menu.latest!="","Supply a Water and Air save at the ice seam, seed 798855"):finish();return
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	if not verify(w.world_seed==798855 and w.career.era==3,"Water and Air arrival"):finish();return
	w.book.interface_scale=1.1
	await wait(56)
	if not await prove():
		print("ICE SHIFT    ",w.book.page,"  ",w.book.current().get("id"),"  ",w.prompt,"   ",w.work.problem,"  ",w.actor.position)
		await capture("failure")
		verify(false,"Complete the short shift")
	finish()
