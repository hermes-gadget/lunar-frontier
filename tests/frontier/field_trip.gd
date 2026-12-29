extends "res://tests/frontier/underpass.gd"
## Frost Basin at 3,266 s. The pilot has a cell and one just-made
## cartridge. The first specialist lacks a breathable crew wing.
func choose_entry(id:String)->bool:
	var b=w.book
	for i in b.rows.size():
		if b.current().id==id:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Choose "+id+" from "+b.page)

func crossing()->bool:
	var b=w.book
	b.interface_scale=1.25 if "--large" in OS.get_cmdline_user_args() else 1.1
	var p=w.pilot
	var original:Dictionary=p.cargo.duplicate()
	if not p.lamp:await tap(w.controls.keys.light)
	await tap(KEY_TAB)
	if not await pick("packing"):return false
	if not await pick("clear"):return false
	await tap(KEY_ENTER)
	if not verify(p.packing.is_empty() and p.checklist.get("item")=="cartridge","List editing keeps a distinct item pin"):return false
	await pad(JOY_BUTTON_X)
	if not await pick("example/cabin") or not await choose_entry("item/cartridge"):return false
	await pad(JOY_BUTTON_X)
	if not await choose_entry("trip"):return false
	await capture("01-once")
	if not verify(b.current().verb=="Track once" and not b.note_count,"Explain a single expedition"):return false
	await pad(JOY_BUTTON_A)
	var needed:={"item/cell":1,"item/cartridge":1}
	if not verify(p.checklist=={"trip":needed} and p.packing==needed,"Pin one set"):return false
	if not await choose_entry("item/cartridge"):return false
	await tap(KEY_ENTER)
	var template:=needed.duplicate()
	template["item/cartridge"]=2
	if not verify(p.checklist=={"trip":needed} and p.packing==template and original==p.cargo,"Keep the live copy separate from later edits"):return false
	await close_pages()
	await tap(KEY_TAB)
	if not await pick("orders") or not await pick("crew/1"):return false
	await pad(JOY_BUTTON_A)
	if not verify(b.current().id=="air","Service the live circuit"):return false
	await pad(JOY_BUTTON_X)
	await close_pages()
	var left:={"trip":{"item/cell":1}}
	print("BALANCE  ",p.checklist,"    ",p.packing)
	if not verify(not p.cargo.has("cartridge") and p.checklist==left,"Only the cell remains after supplying the crew"):return false
	for i in 50:
		if w.career.crew==1:break
		await wait(9)
	if not verify(w.career.crew==1,"Wait for the wing to fill"):return false
	await wait(42)
	await capture("02-gas")
	if not await reload():return false
	p=w.pilot
	b=w.book
	if not verify(p.checklist==left and p.packing==template,"Trip and template survived reload"):return false
	await tap(KEY_TAB)
	if not await pick("packing") or not await choose_entry("trip"):return false
	await capture("03-owed")
	if not verify(b.current().verb=="Plan remainder","Open the remaining load"):return false
	var collect:Array=b.rows.filter(func(row):return row.id=="collect")
	if not verify(collect.size()==1 and collect[0].name=="Pack for trip" and collect[0].quote.missing.is_empty() and collect[0].quote.parts.is_empty(),"Exclude the spent cartridge and later edits from Collect"):return false
	await tap(KEY_ENTER)
	if not verify(b.page=="plan" and not b.has_amount() and w.works.target_items(b.context)=={"cell":1},"Plan only the outstanding item"):return false
	await capture("04-plan")
	await close_pages()
	if not p.lamp:await tap(w.controls.keys.light)
	for i in 53:
		if p.charge<=.999:break
		await wait(14)
	await tap(KEY_I)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await pick("cell"):return false
	await close_pages()
	if not verify(not p.cargo.has("cell") and p.checklist.is_empty() and p.packing==template,"Use the last supply and retain the reusable list"):return false
	await tap(KEY_TAB)
	if not await pick("packing") or not await choose_entry("trip"):return false
	await capture("05-next")
	await pad(JOY_BUTTON_A)
	if not verify(p.checklist.trip==template,"Second trip starts with all entries"):return false
	await pad(JOY_BUTTON_X)
	if not verify(p.checklist.is_empty() and p.packing==template,"End the next trip without removing the saved list"):return false
	await close_pages()
	return await reload()
