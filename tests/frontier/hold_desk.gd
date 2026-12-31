extends "res://tests/frontier/rail_ride.gd"
## Select station, actual stack, return rule and service with the live ledger.
## Use a sandbox for the yard and regular stock transfers at the hold.

func check_holds()->bool:
	var book=w.book
	var p:=at(14,-16)
	var q:=at(-348.3466,-1368.296)
	departure=site("station",p)
	arrival=site("station",q)
	var a:=site("cargo_bay",at(p.x-13,p.z))
	var z:=site("warehouse",at(q.x-13,q.z))
	if not (a and z and departure and arrival):return false
	for f in [.22,.5,.77]:
		var pt:=p.lerp(q,f)
		via.append(site("signal",at(pt.x,pt.z)))
	if failures:return false
	var point:Vector3=w.works.sites[a].pos
	if not await walk(point+Vector3(-5.5,0.,7.5),.6,false):return false
	await face(point+Vector3.UP*1.65)
	await wait(9)
	await capture("00-loading")
	if not await walk(point+Vector3(0.,0.,4.),.44,false):return false
	await face(point+Vector3.UP*1.5)
	await capture("01-bay")
	if not await inspect_station(a):return false
	if not verify(book.current().id=="cargo","Lead with the real hold"):return false
	await capture("02-access")
	if not await pick("feed"):return false
	if not verify(not w.net.machines[a].feed,"Close input independently"):return false
	await tap(KEY_UP)
	if not await pick("release"):return false
	if not verify(not w.net.machines[a].release,"Close output independently"):return false
	await close_pages()
	w.net.deposit(a,"ore",72)
	w.net.deposit(a,"frame",16)
	w.net.deposit(a,"wire",34)
	w.net.deposit(z,"tiles",23)
	if not await inspect_station(a) or not await pick("cargo"):return false
	if not verify(book.page=="transfer" and book.rows.size()>=3,"Manifest accessible from field"):return false
	var slots:Dictionary=book.manifest.receiving_slots(w,a,true)
	if not verify(slots.stored==6 and slots.capacity==32 and slots.free==26,"Actual stack capacity"):return false
	await capture("03-stacks")
	var key:String=book.current().id.trim_prefix("stack/")
	var stock:int=w.net.machines[a].stock.get(key,0)
	var pack:Dictionary=w.pilot.cargo.duplicate()
	w.net.machines[a].lashed=true
	var issue:String=w.ops.transfer(a,1,key,1)
	if not verify(issue.contains("secured") and pack==w.pilot.cargo and w.net.machines[a].stock.get(key,0)==stock,"Hands off a sealed load"):return false
	w.net.machines[a].erase("lashed")
	await tap(KEY_ENTER)
	if not verify(w.net.machines[a].stock.get(key,0)<stock,"Take with belts closed"):return false
	await tap(KEY_E)
	await capture("04-deposit")
	await close_pages()
	book.open("dispatch",{"id":departure})
	if not await pick("new") or not await pick("mixed_new"):return false
	await tap(KEY_E)
	for post in via:
		if not await pick("via/%d"%post):return false
	await tap(KEY_Q)
	if not await pick("target/%d"%arrival) or not await pick("confirm"):return false
	if not verify(book.context.get("stage")=="waybill","Commission and select freight"):return false
	var line:Dictionary=w.freight.transit.lines.values().front()
	if not verify(not line.enabled,"No dispatch before review"):return false
	await capture("05-waybill")
	await tap(KEY_E)
	if not await pick("cap/ore") or not await pick("cap/frame"):return false
	await capture("06-outbound")
	await tap(KEY_E)
	if not await pick("cap/tiles"):return false
	await tap(KEY_E)
	if not await pick("agree"):return false
	if not verify(line.enabled and line.mixed.a==a and line.mixed.b==z and line.mixed.outgoing=={"ore":10,"frame":10} and line.mixed.returns=={"tiles":10},"Actual route has the visible waybill"):return false
	await tap(KEY_E)
	await capture("07-schedule")
	var record:Dictionary=w.snapshot()
	return verify(preload("res://scripts/frontier/sim/manifest.gd").valid(record),"Whole save validates")

func exercise()->void:
	await cold()
	var tier:=2 if "--high" in OS.get_cmdline_user_args() else 0
	shell.options.set_preset(tier)
	shell.options.render(root)
	shell._preferences()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	verify(w.quality==tier,"Field quality applied")
	if not await check_holds() and not failures:verify(false,"Complete the rail manifest")
	finish()
