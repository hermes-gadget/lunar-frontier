extends "res://tests/frontier/settler.gd"
## Disposable copy of the first pilot's Manual 05. A borer in full shade
## with two connected banks is just below the threshold for a cold start.

func drill()->bool:
	await wait(92)
	var id:int=w.works.nearest("bore",w.actor.position)
	if not verify(id>0,"Northglass borer present"):return false
	var m:Dictionary=w.net.machines[id]
	var bus:Dictionary=w.net.grid.networks[m.bus]
	var d:Dictionary=w.net.grid.recovery(w.net,bus)
	print("BEFORE  ",id,"   ",w.actor.position,"   target ",m.pos,"    ",m.recipe,"  ",d,"  ",bus.shortfall)
	if not verify(not m.powered and d.cause=="cable" and d.note.contains("90%") and d.action.contains(" W"),"Power outlook offers a speed matching cable delivery"):return false
	if not verify(bus.stores.size()==2 and bus.discharge==12. and absf(bus.loss)<.00001 and d.draw==0.,"Unused lines draw nothing"):return false
	if not await inspect_station(id):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.current().id=="forecast" and w.book.current().description.contains(d.action),"Shortfall in power outlook"):return false
	await capture("01-watts")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.current().id=="pace","Drive control on Service"):return false
	await pad(JOY_BUTTON_A)
	await wait(95)
	await capture("02-drive")
	if not verify(m.pace==90 and m.powered and is_equal_approx(m.kw,10.92) and m.progress>0.,"Commission borer at reduced peak"):return false
	var charge:float=bus.charge
	var progress:float=m.progress
	await close_pages()
	if not await reload():return false
	m=w.net.machines[id]
	if not verify(m.pace==90 and m.progress>=progress,"Drive and batch survive reload"):return false
	await wait(2000)
	bus=w.net.grid.networks[m.bus]
	print("DRILL  ",m.stock,"  ",m.kw," kW, ",bus.loss," losses   ",charge," → ",bus.charge)
	await capture("03-yield")
	return verify(m.stock.get(m.ore,0)>0 and bus.loss>0 and bus.charge<charge,"Extraction paid from both banks")

func exercise()->void:
	await cold()
	await tap(KEY_ENTER)
	if await settle():
		w=shell.world
		verify(await drill(),"Borer restart from Northglass Manual 05")
	finish()
