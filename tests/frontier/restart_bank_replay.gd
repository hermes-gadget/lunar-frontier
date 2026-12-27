extends "res://tests/frontier/settler.gd"
## Copy the original pre-second-bank outage to a temporary profile as
## quick.lfc. Optional --pair adds an empty station to the circuit in RAM
## after reviewing the unchanged checkpoint. This test never writes a save.
const LOAD:=37

func outlook(pair:bool):
	var bus:Dictionary=w.net.grid.networks[w.net.machines[LOAD].bus]
	var diag:Dictionary=w.net.grid.recovery(w.net,bus,w.pilot.cargo.get("cell",0))
	print("DISPATCH ",bus.request," / ",bus.served," ",diag)
	verify(LOAD in bus.shed and 30 not in bus.stores,"Only local banks supply electrolysis")
	verify(diag.cause==("cell" if pair else "capacity"),"Correct recovery")
	var caption:String=w.net.grid.interruption(w.net,LOAD)
	verify("037" in caption and ("040" in caption if pair else "charged bank" in caption),"Time advance identifies the remedy")
	w.book.open("station",{"id":LOAD})
	if w.book.tab==0:await tap(KEY_E)
	if w.book.current().id!="forecast":await tap(KEY_DOWN)
	var entry:Dictionary=w.book.current()
	if not verify(entry.id=="forecast" and diag.action in entry.description,"Power outlook offers the same action"):return
	var label:="02-pair" if pair else "01-original"
	await capture(label+"-network")
	await tap(KEY_ENTER)
	verify(w.book.page=="grid","Open all grids")
	await capture(label+"-grid")
	await close_pages()

func exercise():
	await cold()
	if not verify(shell.menu.latest!="","Copy the pilot's grid outage to quick.lfc"):
		finish()
		return
	await tap(KEY_ENTER)
	if not await settle():
		finish()
		return
	w=shell.world
	await wait(70)
	if not verify(w.net.machines.get(LOAD,{}).get("kind")=="electrolyser","Pre-second-bank save"):
		finish()
		return
	await outlook(false)
	if "--pair" in OS.get_cmdline_user_args():
		var pos:Vector3=w.net.machines[LOAD].pos+Vector3.RIGHT*7.
		verify(w.net.add(40,"battery",pos,0.),"Empty in-memory fixture bank")
		verify(w.net.wire(41,"power",40,LOAD)=="","Wire fixture")
		await wait(50)
		await outlook(true)
	finish()
