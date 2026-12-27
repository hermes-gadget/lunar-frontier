extends "res://tests/frontier/field_drawings.gd"
## Optional real save. Frost Basin Manual 06 at 3,167 s. Nothing spawned.
func crew_sheet()->bool:
	await tap(KEY_TAB)
	if not await pick("orders") or not await pick("crew/1"):return false
	var b=w.book
	var row:Dictionary=b.current()
	print("CREW  ",row.id,"   ",row.verb,"  ",row.aux,"  ",row.description)
	await _sheet("10-crew")
	verify(row.verb=="Plan gas" and row.aux=="Air reserve","Prioritise gas and link the local console")
	if not await _row("design/bunk"):return false
	row=b.current()
	print("BERTH  ",row.readout,"  ",row.verb,"   ",row.aux)
	await _sheet("11-berth")
	if not verify(row.verb=="Plan gas" and "Gas cartridge" in row.description,"A fitted berth needs air, not a duplicate bed"):return false
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="plan" and w.works.target_items(b.context)=={"cartridge":1},"Request only the 62-unit shortfall, rounded to one gas cartridge"):return false
	if not verify(b.context.get("portable") and b.current().details.plan.runs.has("field_cartridge"),"Prefer the field method offered on the crew sheet"):return false
	await _sheet("12-bill")
	await pad(JOY_BUTTON_B)
	if not verify(b.current().id=="design/bunk","Keep the berth selected on return"):return false
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="station" and b.current().id=="air","Inspect Air reserve on site"):return false
	await _sheet("13-reserve")
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="plan" and b.context.get("portable") and w.works.target_items(b.context)=={"cartridge":1},"Plan gas without a nearby charged reservoir"):return false
	await close_pages()
	return true

## Second copy taken by the same pilot after crafting the planned gas,
## at 3,266 s outside the airlock. Use --supply with this save.
func supply()->bool:
	var b=w.book
	await tap(KEY_TAB)
	if not await pick("orders") or not await pick("crew/1"):return false
	var item:Dictionary=b.current()
	if not verify(item.id=="design/crew_wing" and item.verb=="Air reserve","Pack is ready and player is on site"):return false
	await _sheet("14-bring")
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="station" and b.current().id=="air" and b.current().aux=="Use cartridge","Open the existing air bank"):return false
	var heard:=[]
	w.channel.started.connect(func(cue):heard.append(cue))
	await pad(JOY_BUTTON_X)
	await _sheet("15-supplied")
	if not verify(w.pilot.checklist.is_empty(),"Spending the planned cartridge finishes its pin"):return false
	await close_pages()
	var first:=0
	while first<345 and w.channel.current!="inez_aboard":
		await wait()
		first+=1
	if not verify(first<345 and w.visor.caption.ends_with("Hearth, this is Inez."),"Arrival and first subtitle agree"):return false
	await capture("15a-aboard")
	await wait(345-first)
	if not verify(heard.slice(0,2)==["inez_aboard","inez_seals"] and "inez_ramp" not in heard,"Both calls describe the pressurised side"):return false
	await capture("16-arrival")
	if not verify(not w.pilot.cargo.has("cartridge") and w.career.staff_ok and w.career.crew==1 and w.crew.staff.size()==1,"Pay one cartridge and admit Inez"):return false
	var earlier:float=w.career.stable
	if not await reload():return false
	await wait(40)
	return verify(w.career.crew==1 and w.career.stable>=earlier and w.crew.staff.size()==1 and not w.pilot.cargo.has("cartridge"),"Keep paid stock, crew and watch on reload")

func exercise():
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	w.book.interface_scale=1.25 if "--large" in OS.get_cmdline_user_args() else 1.1
	await wait(30)
	var h=w.career.housing
	print("HOUSING  ",h.home,"   ",h.rooms,"  ",h.blocked,"   target ",w._target,"   at ",w.hab.zone_at(w.actor.position),"    ",w.actor.position,"   pack ",w.pilot.cargo)
	for p in w.hab.pieces.values():
		if p.kind in ["hearth","crew_wing"]:print("HAB  ",p,"   ",w.hab.inspect(p.id))
	if not (await supply() if "--supply" in OS.get_cmdline_user_args() else await crew_sheet()):
		print("SCENE  ",w.book.page,"  ",w.book.current().get("id"))
		await capture("failure")
		verify(false,"Find missing gas")
	finish()
