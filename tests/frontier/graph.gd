extends "res://tests/frontier/heavy.gd"

func view_power()->bool:
	await tap(KEY_TAB)
	if not await pick("grid"):return false
	if not verify(w.book.page=="grid" and w.book.rows.size()>=2,"Separate workshop and home grids"):return false
	print("GRIDS  ",w.book.rows.map(func(e):return e.note))
	var id:=int(w.book.current().id)
	var bus:int=w.net.machines[id].bus
	if not verify(bus==w.net.machines[store].bus,"Nearest circuit selected"):return false
	await capture("01-live")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await capture("02-cycle")
	if not verify(w.book.tab==1,"Full lunar cycle"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="loads","Open equipment"):return false
	await capture("03-equipment")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(w.book.tab==1 and w.book.rows.size()>=5,"Consumers view"):return false
	await capture("04-demand")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(w.book.rows.size()==4,"Correct panel count"):return false
	await capture("05-arrays")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await capture("06-storage")
	if not verify(w.book.rows.size() in [1,2],"Storage filter"):return false
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await capture("07-cabin")
	await close_pages()
	return true

func exercise():
	if not await join_campaign():finish();return
	rig()
	await close_leg(await view_power(),false)
