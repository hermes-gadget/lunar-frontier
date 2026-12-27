extends "res://tests/frontier/foundry.gd"
## Optional replay with a private copy of the independent 798855 Frost
## Basin Manual 05. Resume after the first frame reaches the depot. No
## inventory, power, production or placement fixtures.

func _focus(id:String)->bool:
	for i in w.book.rows.size():
		if w.book.current().id==id:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Find "+id+" on "+w.book.page)

func inspector()->bool:
	var b=w.book
	await tap(KEY_M)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(w.map.visible and w.map.layer==2,"Power on the atlas"):return false
	var note:=""
	for row in w.map.rows:
		if "Backup cell" in row.name:note=row.detail
	verify("kWh left" in note,"Map sees Hearth's battery")
	await capture("10-backup")
	for i in 3:await pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(w.map.layer==5,"All installations")
	var site:Dictionary=w.map.rows[0]
	print("HEARTH  ",site.name,"   ",site.detail,"   ",note)
	verify(site.pin.site==home and "Backup cell" in site.detail and not site.alarm,"Site status matches")
	await capture("11-sites")
	await pad(JOY_BUTTON_B)
	await tap(KEY_TAB)
	if not await pick("sites") or not await _focus(str(home)):return false
	verify("Backup cell" in b.current().note,"Field desk sees the same reserve")
	await capture("12-desk")
	await close_pages()
	await tap(KEY_TAB)
	if not await pick("locator") or not await _focus("frame"):return false
	verify(b.current().details.stored==1,"One frame")
	await capture("13-stock")
	await close_pages()
	return true

func supply()->bool:
	var first:Vector3=w.actor.position
	var battery:int=w.works.nearest("battery",first)
	var pos:Vector3=w.works.sites[battery].pos
	var receiver:int=w.works.nearest("depot",first)
	if not await walk(surface(pos+Vector3(-5,0,-4)),.7):return false
	if not await inspect_station(battery) or not await pick("prime"):return false
	await wait(45)
	if not verify(w.pilot.cargo.cell==1 and w.net.machines[battery].charge>.8,"Balance of a portable cell"):return false
	if not verify("1 cell carried" in w.book.current().note,"Singular cell count"):return false
	await capture("14-fitted")
	await close_pages()
	if not await harvest("basalt",3) or not await craft("tiles",3):return false
	# The direct return crosses the depot. Use the loading apron beyond
	# its southern wall, then approach the original handover desk.
	if not await walk(surface(first+Vector3.FORWARD*9.),1.) or not await walk(first,1.):return false
	for i in 7:
		if w.net.machines[receiver].stock.get("frame",0)>=12:break
		if not await rest("1"):return false
	var offer:Dictionary=w.career.handover(w)
	print("OFFER ",offer.giving,"  ",offer.missing,"  ",offer.distance)
	if not verify(offer.near and offer.giving=={"frame":12,"tiles":8},"On foot delivery from production and pack"):return false
	var count:int=w.career.receipts.size()
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await capture("15-final")
	if not await _focus("deliver"):return false
	await pad(JOY_BUTTON_A)
	verify(w.book.tab==0 and w.book.title=="Heavy Industry" and w.career.era==2,"Show next era on the confirmation frame")
	verify(w.career.receipts.size()==count+1 and w.career.receipts.back().delivered==offer.giving,"One exact receipt")
	await capture("16-unlocked")
	await wait(125)
	verify(w.career.receipts.size()==count+1,"No duplicate after programme tick")
	await close_pages()
	if not await reload():return false
	return verify(w.career.era==2 and w.career.receipts.size()==count+1,"Heavy Industry retained across reload")

func exercise():
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	home=w.works.nearest("hearth",w.actor.position)
	if not verify(home>0 and w.world_seed==798855 and w.career.era==1,"Frost Basin Foundations"):finish();return
	w.book.interface_scale=1.1
	await wait(60)
	if not await inspector() or not await supply():verify(false,"Complete field feedback")
	finish()
