extends "res://tests/frontier/field_drawings.gd"
## Independent pilot's Frost Basin save at 2,909 s as quick.lfc.
## The press has sent its last two seals. Electrolysis is still running.
const CELL:=22

func follow()->bool:
	var b=w.book
	var m:Dictionary=w.net.machines[CELL]
	if not verify(m.recipe=="oxygen_pack" and m.jobs.size()==1 and m.stock.get("seal")==2,"Single cartridge order preloaded with two seals"):return false
	await pad(JOY_BUTTON_X)
	if not verify(b.visible and b.subject()==CELL,"Inspect the precision cell"):return false
	if not await _row("config"):return false
	verify("1 order" in b.current().description and "1 orders" not in b.current().description and "1 runs" not in b.current().description,"Singular job and cycle")
	if not await _row("trace"):return false
	print("CELL  ",b.current().note,"  ",b.current().description)
	await pad(JOY_BUTTON_A)
	if not await _row("seal"):return false
	var entry:Dictionary=b.current()
	print("STOCKED  ",entry.readout,"  ",entry.description)
	await _sheet("10-stocked")
	verify(entry.readout=="In buffer" and entry.tint==b.OKAY and entry.details.get("focus")==CELL,"Highlight the stocked cell")
	verify("Oxygen" in entry.description and "Inspect production" not in entry.description,"Point to oxygen without sending the pilot to an empty press")
	if not await _row("oxygen"):return false
	await _sheet("11-producing")
	for i in 85:
		if not m.batch.is_empty():break
		await wait(12)
	await wait(35)
	if not verify(m.batch.get("seal")==2 and m.batch.get("oxygen")==1,"Cartridge starts on its own"):return false
	print("PAID  ",b.current().readout,"  ",b.current().description)
	for row in b.rows:verify(row.readout=="In batch" and row.details.focus==CELL,"Both inputs stay with the active batch")
	await _sheet("12-running")
	for i in 100:
		if m.jobs.is_empty():break
		await wait(12)
	await wait(35)
	if not verify(m.jobs.is_empty() and m.stock.get("oxygen_pack")==4,"Sealed cartridges available"):return false
	await _sheet("13-complete")
	for row in b.rows:verify(row.readout=="Complete","Do not report a missing input on an empty queue")
	return true

func exercise():
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	if not verify(w.world_seed==798855 and CELL in w.net.machines,"Frost Basin workshop"):finish();return
	w.book.interface_scale=1.25 if "--large" in OS.get_cmdline_user_args() else 1.1
	await wait(8)
	if not await follow():
		print("SCENE  ",w.book.page,"  ",w.book.current().get("id"),"  ",w.net.machines[CELL])
		await capture("failure")
		verify(false,"Follow a single batch")
	finish()
