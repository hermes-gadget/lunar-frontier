extends "res://tests/frontier/hearth_entry.gd"
## Disposable format-2 saves at two campaign navigation boundaries.

func exercise()->void:
	await cold()
	shell.options.data.autosave=0
	for i in 3:await tap(KEY_ENTER)
	shell.menu.world_seed=606183
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	await tap(KEY_E)
	await wait(36)
	_check_history()
	await _bill_resume()
	await _hatch_resume()
	finish()

func _check_history()->void:
	var path=preload("res://scripts/frontier/ui/recipe_path.gd")
	var bill:=["plan",{"item":"frame","n":9999999,"drop_confirm":true,"quote":{"ore":99}},0,0,0,"","bill",0]
	var receipt:=["delivery",{"confirmed":true},0,0,0,"","accept",0]
	var cleaned:Array=path.clean(w,[bill,receipt,bill])
	verify(cleaned.size()==1 and cleaned[0][1]=={"item":"frame","n":99999},"Restore bounded recipe context only and stop at a transaction")
	verify(bill[1].has("quote") and bill[1].n==9999999,"Snapshot cleanup leaves the live page alone")
	verify(path.clean(w,[null,bill]).is_empty() and path.clean(w,{}).is_empty(),"Ignore malformed or absent navigation")
	var repeated:=[]
	for i in 12:repeated.append(bill)
	verify(path.clean(w,repeated).size()==8,"Bound the number of restored links")

func _load_fixture(slot:String)->bool:
	await shell._load(slot)
	if not verify(shell.world!=w and shell.world!=null and not shell.loading,"Reload fixture "+slot):return false
	w=shell.world
	return true

func _open_bill()->bool:
	w.survival.select_project("hearth")
	w.book.open("build")
	if not verify(w.book.current().get("id")=="hearth","Select Hearth in Architecture"):return false
	w.book.accept("design_plan")
	return verify(w.book.page=="plan" and w.book.current().get("id")=="bill","Open the Hearth materials bill")

func _bill_resume()->void:
	if not _open_bill():return
	var bill:Dictionary=w.book.context.duplicate(true)
	w.book.accept("bill_scan/silica")
	if not verify(not w.book.visible and w.resume_recipe=="field_seal","Scan silica from the bill"):return
	await tap(KEY_C)
	await tap(KEY_ESCAPE)
	if not verify(w.book.visible and w.book.page=="plan" and w.book.context==bill,"Without a reload, Back restores the Hearth bill"):return
	w.book.accept("bill_scan/silica")
	var cargo:Dictionary=w.pilot.cargo.duplicate()
	var contact:Variant=w.focus.get("id")
	if not verify(contact!=null and shell._save("slot1",true),"Save during the silica survey"):return
	if not await _load_fixture("slot1"):return
	verify(w.focus.get("id")==contact and w.pilot.preferred=="silica","Restore the original scan focus")
	await tap(KEY_C)
	verify(w.book.visible and w.book.page=="craft" and w.book.current().get("id")=="field_seal","Resume the seals recipe from Craft")
	await tap(KEY_ESCAPE)
	verify(w.book.visible and w.book.page=="plan" and w.book.current().get("id")=="bill" and w.book.context==bill,"After a reload, Back restores the original Hearth bill")
	if w.book.visible:
		await tap(KEY_ESCAPE)
		verify(w.book.visible and w.book.page=="build" and w.book.current().get("id")=="hearth","Back again restores the original design")
		w.book.close()
	verify(w.pilot.cargo==cargo and w.ops.forge.is_empty(),"Scan, save and resume do not spend stock")

func _hatch_resume()->void:
	if not await _fixture():return
	var id:int=w.works.nearest("hearth",w.actor.position)
	var home:Dictionary=w.hab.pieces[id]
	await tap(KEY_E)
	await wait(62)
	key(KEY_W,true)
	await wait(195)
	key(KEY_W,false)
	await wait(18)
	if not verify(w.hab.chamber_at(w.actor.position)==id,"Walk to the Hearth chamber"):return
	await tap(KEY_E)
	await wait(245)
	if not verify(w.hab.state[id].inner>.98 and w.hab.breathable(w.actor.position) and w.career.era==0,"Wait in the pressurised chamber for the inner door"):return
	# The electrical and water proof is isolated in oxygen_plant. Begin
	# this save boundary with the test recorded and no previous entry.
	w.net.machines[id].life.seconds=120.
	await wait(10)
	if not verify(w.survival.proven() and w.career.era==0,"Utilities alone do not advance this chapter"):return
	# Stop on the last real walk tick before the saved velocity crosses the plane.
	var local:=Vector3.ZERO
	var ready:=false
	key(KEY_W,true)
	for i in 140:
		await wait()
		local=w.hab._local(home,w.actor.position)
		if local.z< -5. and local.z+w.actor.velocity.z/60.>= -5.:
			ready=true
			break
	key(KEY_W,false)
	if not verify(ready,"Capture the final step inside the lock"):return
	if not verify(shell._save("slot2",true),"Save the live position and velocity just before the threshold"):return
	var saved:Dictionary=shell.archive.read("slot2").get("state",{})
	if not verify(not saved.is_empty(),"Decode the threshold save"):return
	print("Threshold save · local z %.6f · velocity z %.6f"%[local.z,saved.actor.v.z])
	await wait(8)
	if not verify(w.hab.can_stow(w.actor.position) and w.career.counts.get("cabin_entered")==1,"Without a reload, momentum completes the crossing"):return
	await wait(120)
	if not verify(w.career.era==1 and w.career.receipts.size()==1,"Continuing normally earns one Foundations receipt"):return
	var legacy:Dictionary=w.snapshot().duplicate(true)
	legacy.erase("task")
	legacy.construction.erase("plans")
	legacy.construction.erase("next_plan")
	legacy.pilot.erase("journal")
	legacy.port.erase("selected_pad")
	legacy.career.counts.erase("cabin_entered")
	if not verify(shell.archive.save("slot3",legacy,"Landing Bench","Foundations"),"Write synthetic 2.0-shaped Foundations fixture"):return
	if not await _load_fixture("slot2"):return
	verify(w.hab.chamber_at(w.actor.position)==id and w.career.era==0 and w.career.receipts.is_empty(),"Restore the chamber without awarding progress on load")
	await wait(2)
	print("First resumed step · local z %.6f"%w.hab._local(home,w.actor.position).z)
	verify(w.hab.can_stow(w.actor.position),"Restored velocity enters the cabin on the first tick")
	verify(w.career.counts.get("cabin_entered",0)==1,"Recognise the first crossing after reload")
	await wait(120)
	verify(w.career.era==1 and w.career.receipts.size()==1,"Reloaded crossing earns exactly one Foundations receipt")
	if not await _load_fixture("slot3"):return
	await wait(120)
	verify(w.career.era==1 and w.career.receipts==legacy.career.receipts,"Existing Foundations and its receipt survive the legacy shape")
	verify(w.works.plans.is_empty() and w.pilot.cargo==legacy.pilot.cargo and id in w.works.sites,"Legacy defaults preserve the installed home and stock")
