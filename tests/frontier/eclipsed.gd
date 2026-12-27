extends "res://tests/frontier/settler.gd"
## Resume a normal player save at a stalled factory. Check the real clock,
## local shadow, power forecast, reserve bank input and the interrupted run.

func rescue_line()->bool:
	var machine:int=w.works.nearest("assembler",w.actor.position)
	var bank:int=w.works.nearest("battery",w.actor.position)
	if not verify(machine!=0 and bank!=0,"Factory and bank exist"):return false
	await wait(96)
	var m:Dictionary=w.net.machines[machine]
	var f:Dictionary=w.daylight.forecast(w,machine)
	print("SHADOW ",f,"  ",m.status,"  ",m.progress," player ",w.pilot.cargo," reserve ",w.pilot.reserve)
	if not verify(f.lit==0 and f.first>0 and f.stable>f.first and not m.powered,"Brief return before sustained light"):return false
	await capture("00-blackout")
	if not await inspect_station(machine):return false
	await tap(KEY_E)
	await tap(KEY_DOWN)
	if not verify(w.book.current().id=="forecast","Forecast page"):return false
	await capture("01-ridge")
	await close_pages()
	await tap(KEY_TAB)
	if not await pick("shift"):return false
	await capture("02-shift")
	if not verify(w.book.current().id=="sunrise","Sunrise shift offered"):return false
	await close_pages()
	var origin:Vector3=w.actor.position
	var site:Dictionary=w.works.sites[bank]
	if not await walk(site.pos,3.75,false):return false
	if not await inspect_station(bank):return false
	if not await pick("prime"):return false
	print("BANK ",w.book.message," stock ",w.pilot.cargo)
	await capture("03-bank")
	await close_pages()
	await wait(60)
	var level:float=w.net.machines[bank].charge
	if not verify(level>0. and level<=.94 and m.powered,"One emergency cell provides real power"):return false
	if not await walk(origin,.45,false):return false
	await wait(420)
	if not await inspect_station(machine):return false
	await capture("04-recovered")
	print("RESUME  ",m.status,"  ",m.stock,"  ",m.progress," charge ",w.net.machines[bank].charge)
	if not verify(m.stock.get("traction",0)==1 and w.net.machines[bank].charge<level,"Rim production resumes with remaining work"):return false
	await close_pages()
	return await reload()

func exercise():
	await cold()
	if not verify(shell.menu.latest!="","Supply a saved factory in shadow"):
		finish()
		return
	await tap(KEY_ENTER)
	if not await settle():
		finish()
		return
	w=shell.world
	starting_time=w.elapsed
	await close_leg(await rescue_line())
