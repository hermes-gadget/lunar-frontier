extends "res://tests/frontier/harrier.gd"
## Start with an isolated copy of a real third flight preflight. The instant
## archive checkpoint must agree with the first playable post-burn frame.
func skip_flight()->bool:
	await tap(KEY_TAB)
	if not await pick("port") or not await pick("launch"):return false
	if not verify(w.port.live_voyage(),"Accept final transfer"):return false
	await wait(17)
	await tap(KEY_F9)
	verify(shell._confirm_quick>0. and w.visor._archive_label=="Load quick save?" and w.visor._archive_flight,"First F9 requests confirmation on the flight monitor")
	await tap(KEY_E)
	await wait(7)
	verify(shell._confirm_quick==0. and w.visor._archive_time==0.,"Returning to the settlement clears the pending load")
	return verify(w.port.flights==3 and not w.port.in_flight(),"Skip only the film")

func receipt()->bool:
	if not verify(w.career.era==8 and w.port.flights==2 and w.port.loaded(),"Ready for Mars"):return false
	var found:=false
	for task in w.career.checks(w):
		if task.topic=="watch":
			found=true
			if not verify(task.note=="300 / 300 s","Keep the five-minute target legible"):return false
	if not verify(found,"Crew watch applies to this transfer"):return false
	if "--skip" in OS.get_cmdline_user_args():
		if not await skip_flight():return false
	else:
		if not await fly(3):return false
	if not verify(w.career.era==9 and w.visor.order=="Free play","Hand over directly to the free colony"):return false
	var receipts:=0
	for row in w.career.receipts:
		if row.era==8:receipts+=1
	if not verify(receipts==1,"One Mars campaign receipt"):return false
	var saved:=false
	for id in shell.archive.AUTOS:
		var slot:Dictionary=shell.archive.read(id)
		if slot.is_empty() or slot.state.port.flights!=3:continue
		print("ARCHIVE ",id,"  ",slot.info.order,"   ",slot.state.career.era,"   ",slot.state.port.flights)
		if not verify(slot.info.order=="Free play" and slot.state.career.era==9,"Atomic departure label and era"):return false
		if not verify(slot.state.port.history.size()==3 and slot.state.port.voyage.is_empty(),"No repeat on load"):return false
		saved=true
	if not verify(saved,"Departure creates a checkpoint"):return false
	await tap(KEY_TAB)
	if not await pick("port"):return false
	var covered:=0
	for e in w.book.rows:
		if e.id=="crew" or e.id=="launch":
			covered+=1
			if not verify(not "Flight 03 sends" in e.description and not "300" in e.note,"Free play wording for "+e.id):return false
	await capture("143-contract")
	await close_pages()
	return verify(covered==2,"Both flight and crew guidance remain available")

func exercise()->void:
	await cold()
	if not verify(not shell.menu.latest.is_empty(),"Start from a third flight save"):finish();return
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	starting_time=w.elapsed
	home=w.works.nearest("hearth",w.actor.position)
	print("Colony ",w.world_seed," at ",w.actor.position," / ",w.career.name_for()," / ",w.port.flights)
	if not verify(not w.sandbox and home>0,"Commissioned campaign"):finish();return
	await close_leg(await receipt())
